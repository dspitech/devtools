# Architecture

| Fichier | Rôle |
|---|---|
| `bin/devtools` | Interface en ligne de commande |
| `lib/catalog.sh` | Catalogue des outils et sources GitHub |
| `lib/profiles.sh` | Composition des profils |
| `lib/install.sh` | Méthodes d'installation (APT, dépôt officiel, pipx, GitHub) |
| `lib/auth.sh` | Jeton GitHub |
| `lib/system.sh` | Contrôles préalables, verrou, journaux |
| `lib/report.sh` | Rapports texte et JSON |

Chaque outil est installé dans un sous-shell : un échec est journalisé et n'interrompt pas les autres.
