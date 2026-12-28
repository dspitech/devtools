# Publier devtools sur GitHub, de zéro

Exécutez les blocs dans l'ordre, sur une VM Ubuntu 22.04 ou 24.04, avec un compte qui a les droits `sudo`.
Après chaque étape, vérifiez le résultat attendu avant de continuer.

## Les trois accès à ne pas confondre

| Accès | Sert à | Où il est créé |
|---|---|---|
| Connexion `gh` | Créer le dépôt, pousser le code, gérer les secrets | `gh auth login` (étape 2) |
| Jeton devtools | Télécharger les outils sans limite de 60 requêtes | Page GitHub (étape 5) |
| Clé GPG | Signer le dépôt APT | `gpg` sur la VM (étape 7) |

Le workflow GitHub Actions reçoit son propre jeton automatiquement : vous n'avez rien à créer pour lui.
Ne placez jamais un jeton ou une clé privée dans un fichier du projet, une issue ou une conversation.

## 1. Installer les outils nécessaires

```bash
sudo apt update
sudo apt install -y git gh make shellcheck dpkg-dev apt-utils gnupg jq curl unzip util-linux
```

## 2. Se connecter à GitHub

```bash
gh auth login -h github.com -p https -w -s repo,workflow
gh auth setup-git
gh auth status
```

`gh` affiche un code à saisir sur <https://github.com/login/device> depuis n'importe quel navigateur.
La portée `workflow` est obligatoire pour envoyer les fichiers de `.github/workflows/`.

Attendu : `Logged in to github.com account <votre compte>`.

## 3. Préparer le projet

Copiez `devtools.zip` dans votre dossier personnel, puis :

```bash
mkdir -p ~/devtools
unzip -o ~/devtools.zip -d ~/devtools
cd ~/devtools
export COMPTE="$(gh api user --jq .login)"
export DEPOT="$COMPTE/devtools"
echo "DEPOT=[$DEPOT]"
```

Attendu : `DEPOT=[votrecompte/devtools]`.
Si vous ouvrez un nouveau terminal, relancez les lignes `cd` et `export`.

Si votre compte n'est pas `dspitech`, remplacez les adresses :

```bash
grep -rl dspitech README.md LICENSE | xargs -r sed -i "s/dspitech/$COMPTE/g"
```

## 4. Tester en local

```bash
make lint test deb
sudo apt install -y ./dist/devtools_1.0.0_all.deb
devtools version
devtools profiles
devtools install --dry-run --profile developpeur
```

Attendu : aucune ligne `KO`, puis `1.0.0`. Le mode `--dry-run` n'installe rien.

## 5. Créer le jeton devtools

1. Ouvrez <https://github.com/settings/personal-access-tokens/new>.
2. **Token name** : `devtools-vm`.
3. **Expiration** : 90 jours.
4. **Repository access** : `Public repositories` (lecture seule).
5. **Permissions** : n'en ajoutez aucune.
6. Cliquez sur **Generate token** et copiez-le : il n'est affiché qu'une fois.

Puis, sur la VM :

```bash
devtools auth login
devtools auth status
devtools doctor
```

Attendu : `Jeton : configuré`, une limite de `5000` requêtes et uniquement des lignes `OK`.
`devtools auth logout` supprime le jeton de la VM.

## 6. Essayer une vraie installation

```bash
devtools install tree yq k9s kubectl terraform
devtools report
```

Attendu : `Échecs : 0`. En cas d'échec, lisez le journal indiqué et corrigez avant de publier.

## 7. Préparer la clé GPG

Listez vos clés :

```bash
export GPG_TTY="$(tty)"
gpg --list-secret-keys --keyid-format=long
```

Vous pouvez réutiliser la clé de `raccourci`. Si la liste est vide, créez une clé et choisissez une phrase secrète :

```bash
gpg --quick-generate-key "devtools <$COMPTE@users.noreply.github.com>" rsa4096 sign 2y
gpg --list-secret-keys --keyid-format=long
```

L'empreinte est la suite de 40 caractères sous la ligne `sec`. Collez-la entre les guillemets :

```bash
export EMPREINTE="COLLEZ_ICI"
echo test | gpg --local-user "$EMPREINTE" --clearsign > /dev/null && echo "Clé OK"
```

Attendu : `Clé OK`.

## 8. Créer le dépôt public et envoyer le code

```bash
git config --global user.name "$COMPTE"
git config --global user.email "$COMPTE@users.noreply.github.com"
git init -b main
git add .
git status
```

Vérifiez qu'aucun fichier `.asc`, jeton ou dossier `dist/` n'apparaît. Ensuite :

```bash
git commit -m "Version 1.0.0"
gh repo create "$DEPOT" --public --source=. --remote=origin --push \
  --description "Installateur d'outils DevOps pour Ubuntu"
```

Le dépôt doit être public : GitHub Pages ne publie pas un dépôt privé avec l'offre gratuite.

## 9. Enregistrer les secrets GPG

```bash
(umask 077; gpg --armor --export-secret-keys "$EMPREINTE" > ~/private.asc)
head -n 1 ~/private.asc
```

Attendu : `-----BEGIN PGP PRIVATE KEY BLOCK-----`. Sinon, revenez à l'étape 7.

```bash
gh secret set GPG_PRIVATE_KEY --repo "$DEPOT" < ~/private.asc
gh secret set GPG_PASSPHRASE --repo "$DEPOT"
shred -u ~/private.asc
gh secret list --repo "$DEPOT"
```

La deuxième commande demande la phrase secrète de la clé. Si la clé n'en a pas, ne lancez pas cette ligne.
Conservez une sauvegarde de votre clé GPG dans un endroit sûr.

## 10. Activer GitHub Pages et autoriser les tags

```bash
gh api -X POST "repos/$DEPOT/pages" -f build_type=workflow
gh api -X PUT "repos/$DEPOT/environments/github-pages" \
  -F "deployment_branch_policy[protected_branches]=false" \
  -F "deployment_branch_policy[custom_branch_policies]=true"
gh api -X POST "repos/$DEPOT/environments/github-pages/deployment-branch-policies" \
  -f 'name=v*' -f type=tag
```

Une réponse `409` à la première commande signifie que Pages est déjà actif.

## 11. Attendre que la CI soit verte

```bash
gh run list --repo "$DEPOT" --workflow ci.yml --limit 1
gh run watch --repo "$DEPOT"
```

`gh run watch` propose les exécutions en cours ; choisissez `CI`. Ne publiez pas tant qu'elle échoue :

```bash
gh run view --repo "$DEPOT" --log-failed
```

## 12. Publier la version 1.0.0

```bash
git tag v1.0.0
git push origin v1.0.0
sleep 15
RUN_ID="$(gh run list --repo "$DEPOT" --workflow release.yml --limit 1 --json databaseId -q '.[0].databaseId')"
gh run watch "$RUN_ID" --repo "$DEPOT" --exit-status
gh run view "$RUN_ID" --repo "$DEPOT" --log | grep "Dépôt signé"
```

Attendu : le workflow réussit et affiche `Dépôt signé avec la clé ...`.

## 13. Vérifier la publication

```bash
gh release view v1.0.0 --repo "$DEPOT"
curl -I "https://$COMPTE.github.io/devtools/dists/stable/InRelease"
curl -I "https://$COMPTE.github.io/devtools/devtools.gpg"
```

Attendu : la release contient le fichier `.deb` et `SHA256SUMS`, et les deux `curl` répondent `200`.
La mise en ligne peut prendre quelques minutes.

## 14. Installer comme un utilisateur

Sur une **autre VM Ubuntu**, suivez la section Installation du `README.md`, puis :

```bash
devtools doctor
devtools setup
```

## Dépannage

| Message | Solution |
|---|---|
| `refusing to allow ... workflow` au push | `gh auth refresh -h github.com -s workflow` |
| `404` sur `gh api` | Vérifiez `echo "$DEPOT"` et vos droits sur le dépôt |
| `Secret GPG_PRIVATE_KEY vide` | Refaites l'étape 9 |
| `Bad passphrase` | `gh secret set GPG_PASSPHRASE --repo "$DEPOT"` |
| Tag non autorisé à déployer | Refaites l'étape 10 |
| `API GitHub refusée` | `devtools auth status`, puis `devtools auth login` |

Après correction d'un **secret** ou d'un réglage : `gh run rerun "$RUN_ID" --repo "$DEPOT"`.

Après correction du **code**, tant que la version n'a jamais été publiée avec succès :

```bash
git add .
git commit -m "Corrige la publication"
git push
git tag -d v1.0.0
git push origin :refs/tags/v1.0.0
git tag v1.0.0
git push origin v1.0.0
```

## Versions suivantes

1. Changez `VERSION` dans `bin/devtools` et complétez `CHANGELOG.md`.
2. `git add . && git commit -m "Version 1.0.1" && git push`
3. Attendez que la CI soit verte.
4. `git tag v1.0.1 && git push origin v1.0.1`

Ne réutilisez jamais un numéro déjà publié.