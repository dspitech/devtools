tool_version() {
  local tool=$1 method=$2 arg=$3 v="" pkg
  case $method in
    apt|repo)
      pkg=$arg
      if [ "$method" = repo ]; then
        case $tool in
          docker) pkg=docker-ce ;; compose) pkg=docker-compose-plugin ;; buildx) pkg=docker-buildx-plugin ;;
          gcloud) pkg=google-cloud-cli ;; *) pkg=$tool ;;
        esac
      fi
      v=$(dpkg-query -W -f='${Version}' "$pkg" 2>/dev/null) ;;
    pipx) v=$(PIPX_HOME=/opt/pipx pipx list --short 2>/dev/null | awk -v t="$tool" '$1==t{print $2}') ;;
    *)
      [ "$tool" = aws-cli ] && tool=aws
      v=$( (timeout 10 "$tool" --version || timeout 10 "$tool" version) </dev/null 2>&1 \
        | grep -oE '[0-9]+\.[0-9]+\.[0-9]+' | head -n 1) ;;
  esac
  echo "${v:--}"
}

report() {
  local profile=$1 line cat tool method arg rc ok=0 ko=0 present=0 out sep v state json
  shift
  out=$(mktemp); json=$(mktemp)
  sep='+----------------+--------------------+--------------------------+--------+'
  {
    echo
    echo "RAPPORT D'INSTALLATION devtools"
    echo "Profil  : $profile"
    echo "Machine : $(hostname)"
    echo "Date    : $(date '+%d/%m/%Y %H:%M')"
    echo "$sep"
    printf '| %-14s | %-18s | %-24s | %-6s |\n' Categorie Outil Version Etat
    echo "$sep"
    for line in "$@"; do
      IFS='|' read -r cat tool method arg rc <<<"$line"
      v=-
      case $rc in
        0) ok=$((ok+1)); state=OK; v=$(tool_version "$tool" "$method" "$arg") ;;
        present) present=$((present+1)); state=DEJA; v=$(tool_version "$tool" "$method" "$arg") ;;
        *) ko=$((ko+1)); state=ECHEC ;;
      esac
      printf '| %-14s | %-18s | %-24.24s | %-6s |\n' "$cat" "$tool" "$v" "$state"
      printf '%s\t%s\t%s\t%s\n' "$cat" "$tool" "$v" "$state" >>"$json"
    done
    echo "$sep"
    echo "Installés : $ok    Déjà présents : $present    Échecs : $ko"
  } | tee "$out"
  mkdir -p "$STATE_DIR"
  cp "$out" "$STATE_DIR/report.txt"
  jq -R -s 'split("\n") | map(select(length>0) | split("\t") | {category:.[0], tool:.[1], version:.[2], status:.[3]})' \
    "$json" > "$STATE_DIR/report.json" 2>/dev/null || true
  echo "Rapport enregistré : $STATE_DIR/report.txt (et report.json)"
  rm -f "$out" "$json"
  case " $* " in *"|docker|"*) echo "Docker : utilisez sudo, ou ajoutez-vous au groupe docker (ce groupe donne un accès équivalent à root)." ;; esac
}

cmd_report() {
  local f="$STATE_DIR/report.txt"
  [ "$1" != --json ] || f="$STATE_DIR/report.json"
  [ -r "$f" ] || { echo "Aucun rapport disponible" >&2; return 1; }
  cat "$f"
}
