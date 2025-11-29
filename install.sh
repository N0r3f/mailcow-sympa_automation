#!/bin/bash
# install.sh - Scripts d'installation des dépendances et de mailcow

check_prerequisites() {
  local missing=()
  local cmd

  info_msg "Vérification des prérequis système..."

  for cmd in "${REQUIRED_COMMANDS[@]}"; do
    if ! check_command "$cmd"; then
      missing+=("$cmd")
    fi
  done

  if [[ ${#missing[@]} -gt 0 ]]; then
    err_msg "Commandes manquantes : ${missing[*]}"
    return 1
  fi

  local ram_gb
  ram_gb=$(free -g | awk '/^Mem:/{print $2}')
  if [[ $ram_gb -lt $MIN_RAM_GB ]]; then
    err_msg "RAM insuffisante : ${ram_gb}GB (minimum ${MIN_RAM_GB}GB requis)"
    return 1
  fi

  local disk_gb
  disk_gb=$(df -BG / | awk 'NR==2 {print $4}' | sed 's/G//')
  if [[ $disk_gb -lt $MIN_DISK_GB ]]; then
    err_msg "Espace disque insuffisant : ${disk_gb}GB (minimum ${MIN_DISK_GB}GB requis)"
    return 1
  fi

  success_msg "Tous les prérequis sont satisfaits"
  info_msg "RAM disponible : ${ram_gb}GB"
  info_msg "Espace disque disponible : ${disk_gb}GB"
  return 0
}

install_docker() {
  if check_command docker; then
    info_msg "Docker est déjà installé"
    docker --version
    return 0
  fi

  if ! check_root; then
    return 1
  fi

  info_msg "Installation de Docker..."

  execute_with_log "curl -fsSL https://get.docker.com -o /tmp/get-docker.sh" "Téléchargement du script d'installation Docker"
  if [[ $? -ne 0 ]]; then
    return 1
  fi

  execute_with_log "sh /tmp/get-docker.sh" "Installation de Docker"
  if [[ $? -ne 0 ]]; then
    return 1
  fi

  execute_with_log "systemctl enable docker" "Activation de Docker au démarrage"
  execute_with_log "systemctl start docker" "Démarrage de Docker"
  
  success_msg "Docker installé avec succès"
  return 0
}

install_docker_compose() {
  if check_command docker-compose; then
    info_msg "Docker Compose est déjà installé"
    docker-compose --version
    return 0
  fi

  if ! check_root; then
    return 1
  fi

  info_msg "Installation de Docker Compose..."

  local compose_version="v2.24.0"
  local compose_url="https://github.com/docker/compose/releases/download/${compose_version}/docker-compose-linux-x86_64"

  execute_with_log "curl -L $compose_url -o /usr/local/bin/docker-compose" "Téléchargement de Docker Compose"
  if [[ $? -ne 0 ]]; then
    return 1
  fi

  execute_with_log "chmod +x /usr/local/bin/docker-compose" "Rendre Docker Compose exécutable"
  
  success_msg "Docker Compose installé avec succès"
  return 0
}

install_dependencies() {
  if ! check_root; then
    err_msg "Les privilèges root sont nécessaires pour installer les dépendances"
    return 1
  fi

  info_msg "Installation des dépendances système..."

  if ! install_docker; then
    return 1
  fi

  if ! install_docker_compose; then
    return 1
  fi

  local packages=("curl" "wget" "git" "openssl")
  local missing_packages=()

  for pkg in "${packages[@]}"; do
    if ! check_command "$pkg"; then
      missing_packages+=("$pkg")
    fi
  done

  if [[ ${#missing_packages[@]} -gt 0 ]]; then
    info_msg "Installation des paquets : ${missing_packages[*]}"
    if command -v apt-get &> /dev/null; then
      execute_with_log "apt-get update && apt-get install -y ${missing_packages[*]}" "Installation des paquets"
    elif command -v yum &> /dev/null; then
      execute_with_log "yum install -y ${missing_packages[*]}" "Installation des paquets"
    else
      err_msg "Gestionnaire de paquets non supporté"
      return 1
    fi
  fi

  success_msg "Toutes les dépendances sont installées"
  return 0
}

install_mailcow() {
  if check_mailcow_dir; then
    info_msg "mailcow est déjà installé dans $MAILCOW_DIR"
    if yes_no_prompt "Voulez-vous le réinstaller ?"; then
      info_msg "Suppression de l'installation existante..."
      rm -rf "$MAILCOW_DIR"
    else
      return 0
    fi
  fi

  info_msg "Installation de mailcow-dockerized..."

  if [[ ! -d "$(dirname "$MAILCOW_DIR")" ]]; then
    if ! check_root; then
      err_msg "Les privilèges root sont nécessaires pour créer $MAILCOW_DIR"
      return 1
    fi
    mkdir -p "$(dirname "$MAILCOW_DIR")"
  fi

  execute_with_log "git clone https://github.com/mailcow/mailcow-dockerized.git $MAILCOW_DIR" "Clonage du dépôt mailcow"
  if [[ $? -ne 0 ]]; then
    return 1
  fi

  success_msg "mailcow-dockerized téléchargé avec succès"
  return 0
}

configure_mailcow() {
  if ! check_mailcow_dir; then
    err_msg "mailcow n'est pas installé. Installez-le d'abord."
    return 1
  fi

  if [[ -f "$MAILCOW_CONF" ]]; then
    info_msg "Le fichier de configuration existe déjà"
    if ! yes_no_prompt "Voulez-vous le régénérer ?"; then
      return 0
    fi
  fi

  info_msg "Génération de la configuration mailcow..."
  cd "$MAILCOW_DIR" || return 1

  if [[ -f "./generate_config.sh" ]]; then
    execute_with_log "./generate_config.sh" "Génération de mailcow.conf"
    if [[ $? -ne 0 ]]; then
      return 1
    fi
  else
    err_msg "Script generate_config.sh introuvable"
    return 1
  fi

  if [[ -f "$MAILCOW_CONF" ]]; then
    success_msg "Configuration générée : $MAILCOW_CONF"
    info_msg "Vous pouvez maintenant éditer la configuration si nécessaire"
    if yes_no_prompt "Voulez-vous éditer la configuration maintenant ?"; then
      ${EDITOR:-nano} "$MAILCOW_CONF"
    fi
  else
    err_msg "La configuration n'a pas été générée"
    return 1
  fi

  return 0
}

start_mailcow() {
  if ! check_mailcow_dir; then
    err_msg "mailcow n'est pas installé"
    return 1
  fi

  if ! [[ -f "$MAILCOW_CONF" ]]; then
    err_msg "La configuration n'existe pas. Configurez mailcow d'abord."
    return 1
  fi

  info_msg "Démarrage de mailcow..."
  cd "$MAILCOW_DIR" || return 1

  execute_with_log "docker-compose up -d" "Démarrage des conteneurs mailcow"
  if [[ $? -ne 0 ]]; then
    return 1
  fi

  info_msg "Attente du démarrage des services..."
  sleep 5

  if check_mailcow_running; then
    success_msg "mailcow est démarré et fonctionne"
    info_msg "Interface web disponible sur https://$(grep MAILCOW_HOSTNAME "$MAILCOW_CONF" | cut -d= -f2 | tr -d ' ')/"
  else
    err_msg "Certains services ne sont pas démarrés"
    return 1
  fi

  return 0
}

