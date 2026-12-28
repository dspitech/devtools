#!/usr/bin/env bash
set -uo pipefail
cd "$(dirname "$0")/.." || exit 1
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
export XDG_CONFIG_HOME="$tmp/config" XDG_STATE_HOME="$tmp/state"
unset GITHUB_TOKEN GH_TOKEN
fail=0
expect() {  # expect <code> <commande...>
  local want=$1 got; shift
  "$@" </dev/null >/dev/null 2>&1; got=$?
  if [ "$got" = "$want" ]; then echo "OK  $*"; else echo "KO  $* (code $got, attendu $want)"; fail=1; fi
}
expect 0 bin/devtools help
expect 2 bin/devtools nimporte
expect 0 bin/devtools list
expect 0 bin/devtools profiles
expect 1 bin/devtools install --dry-run inconnu
expect 1 bin/devtools report
. lib/catalog.sh; . lib/profiles.sh; . lib/auth.sh
for p in $PROFILES; do expect 0 bin/devtools install --dry-run --profile "$p"; done
for p in $PROFILES; do
  for t in $(profile_tools "$p"); do
    catalog | awk -F'|' -v t="$t" '$2==t && $3!="prevu"{f=1} END{exit !f}' || { echo "KO  $p : outil invalide $t"; fail=1; }
  done
done
for t in $(catalog | awk -F'|' '$3=="github"{print $2}'); do
  [ -n "$(github_spec "$t")" ] || { echo "KO  source GitHub manquante : $t"; fail=1; }
done
dup=$(catalog | cut -d'|' -f2 | sort | uniq -d)
[ -z "$dup" ] || { echo "KO  doublons : $dup"; fail=1; }
# Le jeton ne doit jamais apparaître dans les arguments de curl
curl() { printf '%s\n' "$*" >"$tmp/args"; cat >"$tmp/stdin"; }
GITHUB_TOKEN=secret_123 github_api rate_limit
if grep -q secret_123 "$tmp/args" || ! grep -q secret_123 "$tmp/stdin"; then echo "KO  transmission du jeton"; fail=1; else echo "OK  jeton hors des arguments"; fi
if GITHUB_TOKEN='x"; url="y' github_token >/dev/null 2>&1; then echo "KO  jeton malformé accepté"; fail=1; else echo "OK  jeton malformé refusé"; fi
if GITHUB_TOKEN='ghs_1_ab.cd-ef' github_token >/dev/null 2>&1; then echo "OK  jeton GitHub Actions accepté"; else echo "KO  jeton GitHub Actions refusé"; fail=1; fi
exit $fail
