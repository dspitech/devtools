# Sécurité

Signalez une faille via l'onglet *Security* du dépôt (signalement privé), pas dans une issue publique.

## Garanties

- Le jeton GitHub n'est envoyé qu'à `api.github.com`, jamais en argument de commande. Son fichier est en mode 600.
- Les binaires GitHub sont vérifiés par leur empreinte SHA-256 publiée par GitHub. Sans empreinte, l'installation est refusée.
- Le dépôt APT de devtools est signé ; la publication échoue sans clé.

## Limites connues

- L'empreinte GitHub protège contre un téléchargement altéré, pas contre un projet amont compromis.
- AWS CLI est téléchargé en HTTPS sans vérification de sa signature PGP.
- Les paquets pipx proviennent de PyPI sans version figée.
- Les versions installées sont les dernières disponibles : deux machines peuvent différer.
