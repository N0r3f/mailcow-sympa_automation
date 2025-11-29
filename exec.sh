#!/bin/bash
# exec.sh - Fonctions d'exécution et journalisation pour le framework TUI mailcow

log_command() {
  local datetime cmd
  datetime=$(date '+%Y-%m-%d %H:%M:%S')
  cmd="$1"
  if [[ -n "$LOG_FILE" ]]; then
    echo "[$datetime] $cmd" >> "$LOG_FILE" 2>/dev/null || true
  fi
}

execute_with_log() {
  local cmd="$1"
  local desc="${2:-}"
  local output_file
  output_file=$(mktemp "/tmp/mailcow_exec_XXXX.log")

  if [[ -n "$desc" ]]; then
    info_msg "$desc"
  fi

  log_command "$cmd"
  
  if eval "$cmd" > "$output_file" 2>&1; then
    success_msg "Commande exécutée avec succès"
    cat "$output_file"
    rm -f "$output_file"
    return 0
  else
    err_msg "Erreur lors de l'exécution"
    cat "$output_file"
    rm -f "$output_file"
    return 1
  fi
}

execute_mailcow_cmd() {
  local cmd="$1"
  local desc="${2:-}"

  if ! check_mailcow_dir; then
    err_msg "mailcow n'est pas installé dans $MAILCOW_DIR"
    return 1
  fi

  cd "$MAILCOW_DIR" || return 1

  tput cup $((HEADER_HEIGHT + MAX_MENU_LINES + 1)) 0
  tput ed

  echo -e "${BOLD}${CYAN}Commande mailcow :${RESET} $cmd"
  if [[ -n "$desc" ]]; then
    echo -e "${BOLD}${CYAN}Description     :${RESET} $desc"
  fi
  echo "------------------------------------------------------------"

  log_command "mailcow: $cmd"
  
  if docker-compose "$cmd"; then
    success_msg "Opération réussie"
  else
    err_msg "Erreur lors de l'opération"
  fi

  echo "------------------------------------------------------------"
  echo ""
  echo "Appuyez sur une touche pour continuer..."
  read -rsn1
}

show_logs() {
  local service="${1:-}"
  
  tput cnorm
  tput sgr0
  clear
  
  echo -e "${CYAN}=== Logs mailcow${service:+ - $service} ===${RESET}"
  
  if ! check_mailcow_dir; then
    err_msg "mailcow n'est pas installé"
    read -rsn1 -p "Appuyez sur une touche pour revenir..."
    clear
    hide_cursor
    return
  fi

  cd "$MAILCOW_DIR" || return

  if [[ -n "$service" ]]; then
    docker-compose logs -f "$service"
  else
    docker-compose logs -f
  fi

  clear
  hide_cursor
}

show_help() {
  clear
  cat <<EOF
${BOLD}${BLUE}=== Aide - Framework TUI Mailcow ===${RESET}

${BOLD}Navigation :${RESET}
- Flèches ↑ / ↓ : naviguer dans le menu
- Entrée       : exécuter l'option sélectionnée
- h            : afficher cette aide
- Saisie directe du numéro de l'option, puis Entrée
- Ctrl+C       : quitter

${BOLD}Fonctionnalités :${RESET}
- Installation : Installation complète de mailcow et dépendances
- Gestion Service : Contrôle du cycle de vie des services
- Migration : Outil automatisé de migration depuis un autre serveur
- Maintenance : Sauvegardes, mises à jour, nettoyage
- Monitoring : Surveillance et diagnostic des services
- Configuration : Modification de la configuration mailcow

${BOLD}Journalisation :${RESET}
Toutes les actions sont enregistrées dans : $LOG_FILE

${BOLD}Documentation :${RESET}
Consultez DOCUMENTATION_TECHNIQUE.md pour plus de détails

Appuyez sur une touche pour revenir au menu...
EOF
  read -rsn1
  clear
  hide_cursor
}
