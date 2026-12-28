# categorie methode outils (outil ou outil:argument)
catalog() {
  local cat method items item tool arg
  while read -r cat method items; do
    [ -n "$cat" ] || continue
    for item in $items; do
      tool=${item%%:*}; arg=${item#*:}
      echo "$cat|$tool|$method|$arg"
    done
  done <<'LIST'
base        apt    git curl wget vim nano htop tmux tree zip unzip jq make build-essential zsh fzf bat fd-find ripgrep btop ncdu direnv rsync
base        github yq
conteneurs  repo   docker:docker compose:docker buildx:docker
conteneurs  apt    podman
conteneurs  github lazydocker dive
kubernetes  repo   kubectl:kubernetes kubeadm:kubernetes helm:helm
kubernetes  github kubectx kubens k9s kind kustomize kubeconform popeye stern
iac         repo   terraform:hashicorp packer:hashicorp vagrant:hashicorp
iac         pipx   ansible ansible-lint
iac         github terragrunt tflint terraform-docs
cloud       script aws-cli:aws
cloud       repo   azure-cli:azure gcloud:google
cicd        repo   gh:github
cicd        github argocd act lazygit
securite    repo   vault:hashicorp
securite    apt    age fail2ban ufw lynis clamav auditd
securite    pipx   checkov semgrep
securite    github gitleaks trivy conftest cosign
qualite     apt    shellcheck
qualite     pipx   pre-commit
qualite     github hadolint
pentest     apt    nikto hydra sqlmap john sslscan dirb nbtscan whatweb binwalk radare2 masscan tshark netdiscover arp-scan
pentest     github nuclei subfinder httpx naabu dnsx katana ffuf gobuster feroxbuster
reseau      apt    nginx certbot nmap net-tools traceroute tcpdump dnsutils whois mtr-tiny iperf3 netcat-openbsd socat httpie sshpass autossh openvpn wireguard
langages    apt    python3 pipx python3-venv golang:golang-go java:default-jdk maven nodejs npm rustc cargo
donnees     apt    psql:postgresql-client redis-cli:redis-tools sqlite3
donnees     pipx   jupyterlab dvc streamlit
donnees     github duckdb
stockage    apt    rclone restic
prevu       prevu  k3s minikube helmfile skaffold opentofu pulumi azd bicep oci-cli doctl gitlab-runner jenkins flux grype syft sops prometheus grafana loki metasploit amass crowdsec osquery
LIST
}

# Dépôt GitHub et motif du fichier à télécharger (amd64)
github_spec() {
  case $1 in
    yq)             echo 'mikefarah/yq ^yq_linux_amd64$' ;;
    lazydocker)     echo 'jesseduffield/lazydocker _linux_x86_64\.tar\.gz$' ;;
    lazygit)        echo 'jesseduffield/lazygit _linux_x86_64\.tar\.gz$' ;;
    dive)           echo 'wagoodman/dive _linux_amd64\.tar\.gz$' ;;
    kubectx)        echo 'ahmetb/kubectx ^kubectx_.*_linux_x86_64\.tar\.gz$' ;;
    kubens)         echo 'ahmetb/kubectx ^kubens_.*_linux_x86_64\.tar\.gz$' ;;
    k9s)            echo 'derailed/k9s ^k9s_linux_amd64\.tar\.gz$' ;;
    popeye)         echo 'derailed/popeye ^popeye_linux_amd64\.tar\.gz$' ;;
    kind)           echo 'kubernetes-sigs/kind ^kind-linux-amd64$' ;;
    kustomize)      echo 'kubernetes-sigs/kustomize ^kustomize_v.*_linux_amd64\.tar\.gz$' ;;
    kubeconform)    echo 'yannh/kubeconform ^kubeconform-linux-amd64\.tar\.gz$' ;;
    stern)          echo 'stern/stern _linux_amd64\.tar\.gz$' ;;
    terragrunt)     echo 'gruntwork-io/terragrunt ^terragrunt_linux_amd64$' ;;
    tflint)         echo 'terraform-linters/tflint ^tflint_linux_amd64\.zip$' ;;
    terraform-docs) echo 'terraform-docs/terraform-docs -linux-amd64\.tar\.gz$' ;;
    gitleaks)       echo 'gitleaks/gitleaks _linux_x64\.tar\.gz$' ;;
    trivy)          echo 'aquasecurity/trivy _linux-64bit\.tar\.gz$' ;;
    conftest)       echo 'open-policy-agent/conftest _linux_x86_64\.tar\.gz$' ;;
    cosign)         echo 'sigstore/cosign ^cosign-linux-amd64$' ;;
    argocd)         echo 'argoproj/argo-cd ^argocd-linux-amd64$' ;;
    act)            echo 'nektos/act ^act_linux_x86_64\.tar\.gz$' ;;
    hadolint)       echo 'hadolint/hadolint ^hadolint-linux-x86_64$' ;;
    duckdb)         echo 'duckdb/duckdb ^duckdb-cli-linux-amd64\.tar\.gz$' ;;
    nuclei|subfinder|httpx|naabu|dnsx|katana) echo "projectdiscovery/$1 _linux_amd64\\.zip\$" ;;
    ffuf)           echo 'ffuf/ffuf _linux_amd64\.tar\.gz$' ;;
    gobuster)       echo 'OJ/gobuster _linux_x86_64\.tar\.gz$' ;;
    feroxbuster)    echo 'epi052/feroxbuster ^x86_64-linux-feroxbuster\.zip$' ;;
  esac
}
