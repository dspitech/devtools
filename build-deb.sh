#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
V=$(sed -n 's/^VERSION=//p' bin/devtools)
R=$(mktemp -d); chmod 755 "$R"
install -Dm755 bin/devtools "$R/usr/bin/devtools"
install -Dm644 -t "$R/usr/share/devtools" lib/*.sh
install -Dm644 packaging/completion/devtools "$R/usr/share/bash-completion/completions/devtools"
mkdir "$R/DEBIAN"
install -m755 packaging/postinst "$R/DEBIAN/postinst"
sed "s/@VERSION@/$V/" packaging/control > "$R/DEBIAN/control"
mkdir -p dist
dpkg-deb --root-owner-group --build "$R" "dist/devtools_${V}_all.deb"
rm -rf "$R"
