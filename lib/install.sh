# Toutes les commandes qui modifient la machine passent par run (compatible --dry-run)
DRY_RUN=${DRY_RUN:-0}
run() {
  if [ "$DRY_RUN" = 1 ]; then printf '+ %s\n' "$*"; return 0; fi
  if [ "$(id -u)" -eq 0 ]; then "$@"; else sudo "$@"; fi
}

apt_refresh() { run apt-get update -qq; }
apt_add() { run env DEBIAN_FRONTEND=noninteractive apt-get install -y "$@"; }

# add_repo nom url_cle "url suite composants" [empreinte]
add_repo() {
  local name=$1 key_url=$2 source=$3 fpr=${4:-} tmp got
  apt_add ca-certificates curl gnupg
  run install -m 0755 -d /etc/apt/keyrings
  if [ "$DRY_RUN" = 1 ]; then
    echo "+ télécharger la clé $key_url"
  else
    tmp=$(mktemp)
    curl -fsSL "$key_url" -o "$tmp"
    if [ -n "$fpr" ]; then
      got=$(gpg --show-keys --with-colons "$tmp" | awk -F: '$1=="fpr"{print $10; exit}')
      [ "$got" = "$fpr" ] || { echo "Empreinte de clé inattendue pour $name" >&2; rm -f "$tmp"; return 1; }
    fi
    gpg --dearmor < "$tmp" > "$tmp.gpg" 2>/dev/null || cp "$tmp" "$tmp.gpg"
    run install -m 0644 "$tmp.gpg" "/etc/apt/keyrings/devtools-$name.gpg"
    rm -f "$tmp" "$tmp.gpg"
  fi
  run sh -c "echo 'deb [signed-by=/etc/apt/keyrings/devtools-$name.gpg] $source' > /etc/apt/sources.list.d/devtools-$name.list"
  apt_refresh_strict || { run rm -f "/etc/apt/sources.list.d/devtools-$name.list"; return 1; }
}

apt_refresh_strict() { run apt-get update -qq -o APT::Update::Error-Mode=any; }

codename() { . /etc/os-release; echo "${UBUNTU_CODENAME:-$VERSION_CODENAME}"; }

# Un dépôt déjà configuré à la main n'est pas ajouté une deuxième fois
has_source() { grep -rqs "$1" /etc/apt/sources.list /etc/apt/sources.list.d; }

ensure_repo() {
  case $1 in
    docker) has_source download.docker.com || add_repo docker https://download.docker.com/linux/ubuntu/gpg \
      "https://download.docker.com/linux/ubuntu $(codename) stable" ;;
    hashicorp) has_source apt.releases.hashicorp.com || add_repo hashicorp https://apt.releases.hashicorp.com/gpg \
      "https://apt.releases.hashicorp.com $(codename) main" ;;
    kubernetes)
      has_source pkgs.k8s.io && return 0
      local v=${K8S_VERSION:-}
      if [ -z "$v" ]; then
        if [ "$DRY_RUN" = 1 ]; then v="<derniere-version>"
        else v=$(curl -fsSL https://dl.k8s.io/release/stable.txt | cut -d. -f1,2); fi
      fi
      [ -n "$v" ] || { echo "Version Kubernetes introuvable" >&2; return 1; }
      add_repo kubernetes "https://pkgs.k8s.io/core:/stable:/$v/deb/Release.key" \
        "https://pkgs.k8s.io/core:/stable:/$v/deb/ /" ;;
    helm) has_source helm-debian || add_repo helm https://packages.buildkite.com/helm-linux/helm-debian/gpgkey \
      "https://packages.buildkite.com/helm-linux/helm-debian/any/ any main" DDF78C3E6EBB2D2CC223C95C62BA89D07698DBC6 ;;
    azure) has_source repos/azure-cli || add_repo azure https://packages.microsoft.com/keys/microsoft.asc \
      "https://packages.microsoft.com/repos/azure-cli/ $(codename) main" ;;
    google) has_source packages.cloud.google.com || add_repo google https://packages.cloud.google.com/apt/doc/apt-key.gpg \
      "https://packages.cloud.google.com/apt cloud-sdk main" ;;
    github) has_source cli.github.com || add_repo github https://cli.github.com/packages/githubcli-archive-keyring.gpg \
      "https://cli.github.com/packages stable main" ;;
  esac
}

install_repo() {
  local tool=$1 repo=$2
  ensure_repo "$repo"
  case $tool in
    docker)    apt_add docker-ce docker-ce-cli containerd.io ;;
    compose)   apt_add docker-compose-plugin ;;
    buildx)    apt_add docker-buildx-plugin ;;
    gcloud)    apt_add google-cloud-cli ;;
    *)         apt_add "$tool" ;;
  esac
}

install_pipx() {
  local extra=()
  case $1 in ansible|jupyterlab) extra=(--include-deps) ;; esac
  apt_add pipx
  run env PIPX_HOME=/opt/pipx PIPX_BIN_DIR=/usr/local/bin pipx install --force "${extra[@]}" "$1"
}

BIN_DIR=${DEVTOOLS_BIN:-/usr/local/bin}

# Télécharge la dernière version stable d'un binaire GitHub et vérifie son empreinte
install_github() {
  local tool=$1 repo pattern tmp json url digest file bin
  read -r repo pattern <<<"$(github_spec "$tool")"
  if [ "$DRY_RUN" = 1 ]; then echo "+ installer $tool depuis github.com/$repo"; return 0; fi
  [ "$(uname -m)" = x86_64 ] || { echo "$tool : disponible en amd64 seulement" >&2; return 1; }
  apt_add_missing curl jq unzip bzip2
  json=$(github_api "repos/$repo/releases?per_page=20") || {
    echo "$tool : API GitHub refusée. Vérifiez avec : devtools auth status" >&2; return 1; }
  read -r url digest <<<"$(jq -r --arg p "$pattern" '[.[] | select(.draft or .prerelease | not) | .assets[]
    | select(.name | test($p; "i"))][0] | "\(.browser_download_url) \(.digest // "")"' <<<"$json")"
  [ -n "$url" ] && [ "$url" != null ] || { echo "$tool : fichier introuvable dans les releases" >&2; return 1; }
  if [ -z "$digest" ]; then
    local sums sum
    sums=$(jq -r --arg u "$url" '[.[] | select(any(.assets[]; .browser_download_url == $u))][0].assets
      | [.[] | select(.name | test("checksums"; "i"))][0].browser_download_url // ""' <<<"$json")
    if [ -n "$sums" ]; then
      sum=$(curl -fsSL --retry 3 "$sums" | awk -v f="${url##*/}" '$2==f || $2=="*"f {print $1; exit}')
      [ -z "$sum" ] || digest="sha256:$sum"
    fi
  fi
  tmp=$(mktemp -d); file="$tmp/${url##*/}"
  curl -fsSL --retry 3 "$url" -o "$file"
  if [[ $digest == sha256:* ]]; then
    echo "${digest#sha256:}  $file" | sha256sum -c --quiet - || { rm -rf "$tmp"; return 1; }
  elif [ "${DEVTOOLS_ALLOW_UNVERIFIED:-0}" != 1 ]; then
    echo "$tool : aucune empreinte publiée, installation refusée (DEVTOOLS_ALLOW_UNVERIFIED=1 pour forcer)" >&2
    rm -rf "$tmp"; return 1
  fi
  mkdir "$tmp/x"
  case $file in
    *.tar.gz)  tar xzf "$file" -C "$tmp/x" ;;
    *.tar.bz2) tar xjf "$file" -C "$tmp/x" ;;
    *.zip)     unzip -q "$file" -d "$tmp/x" ;;
    *)         cp "$file" "$tmp/x/$tool" ;;
  esac
  bin=$(find "$tmp/x" -type f \( -name "$tool" -o -name "${tool}_*" \) | head -n 1)
  [ -n "$bin" ] || { echo "$tool : binaire absent de l'archive" >&2; rm -rf "$tmp"; return 1; }
  run install -m 0755 "$bin" "$BIN_DIR/$tool"
  rm -rf "$tmp"
}

apt_add_missing() {
  local p
  for p in "$@"; do command -v "$p" >/dev/null 2>&1 || apt_add "$p"; done
}

install_aws() {
  local arch tmp
  arch=$(uname -m)   # x86_64 ou aarch64
  apt_add curl unzip
  if [ "$DRY_RUN" = 1 ]; then echo "+ installer AWS CLI v2 ($arch)"; return 0; fi
  tmp=$(mktemp -d)
  curl -fsSL "https://awscli.amazonaws.com/awscli-exe-linux-$arch.zip" -o "$tmp/aws.zip"
  unzip -q "$tmp/aws.zip" -d "$tmp"
  run "$tmp/aws/install" --update
  rm -rf "$tmp"
}
