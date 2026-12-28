# Jeton GitHub : variable d'environnement, puis fichier privé. Jamais en argument de commande.
TOKEN_FILE=${XDG_CONFIG_HOME:-$HOME/.config}/devtools/token

github_token() {
  local t=${GITHUB_TOKEN:-${GH_TOKEN:-}}
  if [ -z "$t" ] && [ -r "$TOKEN_FILE" ]; then t=$(<"$TOKEN_FILE"); fi
  [[ $t =~ ^[A-Za-z0-9._-]*$ ]] || { echo "Jeton GitHub au format invalide" >&2; return 1; }
  printf '%s' "$t"
}

# Le jeton n'est envoyé qu'à api.github.com, via l'entrée standard de curl
github_api() {
  local token; token=$(github_token) || return 1
  if [ -n "$token" ]; then
    printf 'header = "Authorization: Bearer %s"\n' "$token" \
      | curl -fsS --retry 2 --max-time 30 -K - "https://api.github.com/$1"
  else
    curl -fsS --retry 2 --max-time 30 "https://api.github.com/$1"
  fi
}

auth_login() {
  local t
  echo "Créez un jeton à accès limité (fine-grained), dépôts publics en lecture seule, sans autre permission :"
  echo "  https://github.com/settings/personal-access-tokens/new"
  read -r -s -p "Collez le jeton (saisie masquée) : " t; echo
  [[ $t =~ ^[A-Za-z0-9_]+$ ]] || { echo "Format invalide" >&2; return 1; }
  GITHUB_TOKEN=$t github_api rate_limit >/dev/null || { echo "Jeton refusé par GitHub" >&2; return 1; }
  ( umask 077; mkdir -p "$(dirname "$TOKEN_FILE")"; printf '%s\n' "$t" > "$TOKEN_FILE" )
  chmod 600 "$TOKEN_FILE"
  echo "Jeton enregistré dans $TOKEN_FILE"
}

auth_status() {
  local json
  json=$(github_api rate_limit) || { echo "API GitHub inaccessible ou jeton refusé" >&2; return 1; }
  if [ -n "$(github_token)" ]; then echo "Jeton : configuré"; else echo "Jeton : absent"; fi
  jq -r '.resources.core | "Requêtes restantes : \(.remaining)/\(.limit)"' <<<"$json"
}

cmd_auth() {
  case ${1:-status} in
    login) auth_login ;;
    status) auth_status ;;
    logout) rm -f "$TOKEN_FILE"; echo "Jeton supprimé" ;;
    *) echo "Usage : devtools auth login|status|logout" >&2; return 2 ;;
  esac
}
