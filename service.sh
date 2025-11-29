#!/bin/bash
# service.sh - Gestion du cycle de vie du service mailcow

get_mailcow_status() {
  if ! check_mailcow_dir; then
    echo "non_installe"
    return
  fi

  cd "$MAILCOW_DIR" || return

  if docker-compose ps | grep -q "Up"; then
    echo "en_cours"
  else
    echo "arrete"
  fi
}

show_status() {
  if ! check_mailcow_dir; then
    err_msg "mailcow n'est pas installé dans $MAILCOW_DIR"
    return 1
  fi

  tput cup $((HEADER_HEIGHT + MAX_MENU_LINES + 1)) 0
  tput ed

  echo -e "${BOLD}${CYAN}=== Statut mailcow ===${RESET}"
  echo ""

  cd "$MAILCOW_DIR" || return 1

  echo -e "${BOLD}Conteneurs :${RESET}"
  docker-compose ps

  echo ""
  echo -e "${BOLD}Utilisation ressources :${RESET}"
  docker stats --no-stream --format "table {{.Container}}\t{{.CPUPerc}}\t{{.MemUsage}}\t{{.NetIO}}"

  echo ""
  echo "Appuyez sur une touche pour continuer..."
  read -rsn1
}

start_service() {
  if ! check_mailcow_dir; then
    err_msg "mailcow n'est pas installé"
    return 1
  fi

  if check_mailcow_running; then
    info_msg "mailcow est déjà démarré"
    return 0
  fi

  info_msg "Démarrage des services mailcow..."
  cd "$MAILCOW_DIR" || return 1

  execute_mailcow_cmd "up -d" "Démarrage des conteneurs"

  if check_mailcow_running; then
    success_msg "Services démarrés avec succès"
  else
    err_msg "Erreur lors du démarrage"
    return 1
  fi
}

stop_service() {
  if ! check_mailcow_dir; then
    err_msg "mailcow n'est pas installé"
    return 1
  fi

  if ! check_mailcow_running; then
    info_msg "mailcow est déjà arrêté"
    return 0
  fi

  if ! yes_no_prompt "Êtes-vous sûr de vouloir arrêter mailcow ?"; then
    return 0
  fi

  info_msg "Arrêt des services mailcow..."
  cd "$MAILCOW_DIR" || return 1

  execute_mailcow_cmd "down" "Arrêt des conteneurs"

  if ! check_mailcow_running; then
    success_msg "Services arrêtés avec succès"
  else
    err_msg "Erreur lors de l'arrêt"
    return 1
  fi
}

restart_service() {
  if ! check_mailcow_dir; then
    err_msg "mailcow n'est pas installé"
    return 1
  fi

  if ! yes_no_prompt "Redémarrer mailcow maintenant ?"; then
    return 0
  fi

  info_msg "Redémarrage des services mailcow..."
  cd "$MAILCOW_DIR" || return 1

  execute_mailcow_cmd "restart" "Redémarrage des conteneurs"

  sleep 3

  if check_mailcow_running; then
    success_msg "Services redémarrés avec succès"
  else
    err_msg "Erreur lors du redémarrage"
    return 1
  fi
}

show_logs_menu() {
  local services=("nginx" "postfix" "dovecot" "mysql" "redis" "rspamd" "sogo" "tous")
  local selected=0
  local key

  while true; do
    clear
    echo -e "${BOLD}${CYAN}=== Sélection du service pour les logs ===${RESET}"
    echo ""

    for ((i=0; i<${#services[@]}; i++)); do
      if [[ $i -eq $selected ]]; then
        echo -e "${REVERSE}${GREEN}  ${services[i]}${RESET}"
      else
        echo -e "  ${services[i]}"
      fi
    done

    echo ""
    echo "Flèches ↑↓ pour naviguer, Entrée pour sélectionner, q pour quitter"

    IFS= read -rsn1 key

    case "$key" in
      $'\x1b')
        IFS= read -rsn2 key2
        case "$key2" in
          "[A") ((selected--)); [[ $selected -lt 0 ]] && selected=$((${#services[@]}-1)) ;;
          "[B") ((selected++)); [[ $selected -ge ${#services[@]} ]] && selected=0 ;;
        esac
        ;;
      "")
        if [[ "${services[$selected]}" == "tous" ]]; then
          show_logs
        else
          show_logs "${services[$selected]}"
        fi
        return
        ;;
      "q"|"Q")
        return
        ;;
    esac
  done
}

