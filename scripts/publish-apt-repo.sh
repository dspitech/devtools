#!/usr/bin/env bash
# Usage : GPG_KEY_ID=<empreinte> [GPG_PASSPHRASE=...] publish-apt-repo.sh <dossier_debs> <sortie>
set -euo pipefail
: "${GPG_KEY_ID:?GPG_KEY_ID absent : publication refusée, le dépôt doit être signé}"
debs=$(readlink -f "$1"); mkdir -p "$2"; cd "$2"
mkdir -p pool/main dists/stable/main/binary-{all,amd64,arm64}
cp "$debs"/*.deb pool/main/
for a in all amd64 arm64; do
  dpkg-scanpackages --multiversion pool/main /dev/null > "dists/stable/main/binary-$a/Packages"
  gzip -9kf "dists/stable/main/binary-$a/Packages"
done
rel=$(mktemp)
apt-ftparchive -o APT::FTPArchive::Release::Suite=stable -o APT::FTPArchive::Release::Codename=stable \
  -o APT::FTPArchive::Release::Components=main \
  -o "APT::FTPArchive::Release::Architectures=all amd64 arm64" release dists/stable > "$rel"
install -m 644 "$rel" dists/stable/Release; rm -f "$rel"
sign() {
  printf '%s' "${GPG_PASSPHRASE:-}" | gpg --batch --yes --pinentry-mode loopback --passphrase-fd 0 \
    --local-user "$GPG_KEY_ID" "$@"
}
sign --armor --detach-sign -o dists/stable/Release.gpg dists/stable/Release
sign --clearsign -o dists/stable/InRelease dists/stable/Release
gpg --batch --export "$GPG_KEY_ID" > devtools.gpg
echo "Dépôt signé avec la clé $GPG_KEY_ID"
