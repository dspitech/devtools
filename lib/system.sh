STATE_DIR=${XDG_STATE_HOME:-$HOME/.local/state}/devtools

start_log() {
  ( umask 077; mkdir -p "$STATE_DIR" )
  LOG_FILE="$STATE_DIR/install-$(date +%Y%m%d-%H%M%S).log"
  ( umask 077; : >"$LOG_FILE" )
}

# Une seule installation à la fois
acquire_lock() {
  ( umask 077; mkdir -p "$STATE_DIR" )
  exec 9>"$STATE_DIR/lock"
  flock -n 9 || { echo "Une autre installation devtools est en cours" >&2; return 1; }
}

is_ubuntu() { grep -qE '^ID=ubuntu$' /etc/os-release; }
free_gb() { df -Pk / | awk 'NR==2{print int($4/1048576)}'; }

preflight() {
  is_ubuntu || { echo "Système non pris en charge : Ubuntu requis" >&2; return 1; }
  [ "$(free_gb)" -ge 3 ] || { echo "Espace disque insuffisant : 3 Go libres minimum" >&2; return 1; }
  [ "$(id -u)" -eq 0 ] || command -v sudo >/dev/null || { echo "sudo est requis" >&2; return 1; }
}

is_installed() {
  local tool method arg
  IFS='|' read -r _ tool method arg <<<"$1"
  case $method in
    apt) dpkg-query -W -f='${Status}' "$arg" 2>/dev/null | grep -q 'ok installed' ;;
    repo|pipx) [ "$(tool_version "$tool" "$method" "$arg")" != - ] ;;
    github) command -v "$tool" >/dev/null 2>&1 ;;
    script) command -v aws >/dev/null 2>&1 ;;
  esac
}

cmd_doctor() {
  local rc=0
  check() { if eval "$2" >/dev/null 2>&1; then echo "  OK     $1"; else echo "  ECHEC  $1"; rc=1; fi; }
  . /etc/os-release
  echo "Système : $PRETTY_NAME ($(uname -m))"
  check "Ubuntu" is_ubuntu
  check "Espace disque (3 Go minimum, $(free_gb) Go libres)" '[ "$(free_gb)" -ge 3 ]'
  check "Droits administrateur" '[ "$(id -u)" -eq 0 ] || command -v sudo'
  check "Accès à github.com" 'curl -fsSI --max-time 10 https://github.com'
  check "Accès à api.github.com" 'github_api rate_limit'
  return $rc
}
