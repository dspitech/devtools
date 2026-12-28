# shellcheck disable=SC2034
PROFILES="developpeur fullstack devops dataops cybersecurite reseau complet"

profile_label() {
  case $1 in
    developpeur)   echo "Développeur (langages, Git, Docker)" ;;
    fullstack)     echo "Développeur fullstack (développeur + web, bases de données, cloud)" ;;
    devops)        echo "DevOps / SRE (Kubernetes, IaC, CI/CD, cloud)" ;;
    dataops)       echo "DataOps (Python, Jupyter, DuckDB, bases de données)" ;;
    cybersecurite) echo "Cybersécurité (audit, reconnaissance, pentest, défense)" ;;
    reseau)        echo "Administrateur réseau" ;;
    complet)       echo "Complet (tous les outils automatisés)" ;;
  esac
}

# Liste les outils des catégories données
cats() { local c; for c in "$@"; do catalog | awk -F'|' -v c="$c" '$1==c{print $2}'; done; }

profile_tools() {
  local dev="docker compose buildx lazydocker lazygit gh pre-commit shellcheck"
  case $1 in
    developpeur)   cats base langages; printf '%s\n' $dev sqlite3 ;;
    fullstack)     cats base langages donnees; printf '%s\n' $dev nginx certbot aws-cli azure-cli ;;
    devops)        cats base conteneurs kubernetes iac cloud cicd qualite
                   printf '%s\n' python3 pipx vault trivy gitleaks checkov cosign conftest ;;
    dataops)       cats base donnees; printf '%s\n' python3 pipx python3-venv docker compose ;;
    cybersecurite) cats base securite pentest reseau; printf '%s\n' python3 pipx golang docker ;;
    reseau)        cats base reseau; printf '%s\n' ufw fail2ban ;;
    complet)       catalog | awk -F'|' '$3!="prevu"{print $2}' ;;
    *) return 1 ;;
  esac | awk '!seen[$0]++'
}
