#!/bin/bash
# mailcow_framework.sh - Interface principale TUI pour la gestion mailcow
# Version simplifiée et ergonomique

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/config.sh"
source "$SCRIPT_DIR/helpers.sh"
source "$SCRIPT_DIR/commands.sh"
source "$SCRIPT_DIR/exec.sh"
source "$SCRIPT_DIR/install.sh"
source "$SCRIPT_DIR/service.sh"
source "$SCRIPT_DIR/migration.sh"
source "$SCRIPT_DIR/sympa.sh"

cleanup_and_exit() {
  cleanup_terminal
  exit 0
}
trap cleanup_and_exit INT TERM

pos=0
page=0
old_pos=-1
term_rows=$(tput lines)
term_cols=$(tput cols)

LINES_TOTAL=${#MAIN_MENU_ITEMS[@]}
MAX_MENU_LINES=$((term_rows - HEADER_HEIGHT - FOOTER_HEIGHT - RESULT_LINES))
total_pages=$(( (LINES_TOTAL + MAX_MENU_LINES - 1) / MAX_MENU_LINES ))

update_terminal_size() {
  term_rows=$(tput lines)
  term_cols=$(tput cols)
  MAX_MENU_LINES=$((term_rows - HEADER_HEIGHT - FOOTER_HEIGHT - RESULT_LINES))
  total_pages=$(( (LINES_TOTAL + MAX_MENU_LINES - 1) / MAX_MENU_LINES ))
}

print_head() {
  tput civis
  clear
  tput cup 0 0
  echo -e "${BOLD}${CYAN}╔════════════════════════════════════════════════════════════════╗${RESET}"
  echo -e "${BOLD}${CYAN}║${RESET} ${BOLD}FRAMEWORK TUI MAILCOW - Gestion et Migration${RESET}                   ${CYAN}${BOLD}║${RESET}"
  echo -e "${BOLD}${CYAN}╚════════════════════════════════════════════════════════════════╝${RESET}"
  echo -e "${YELLOW}Flèches ↑↓ pour naviguer | Numéro + Entrée pour sélectionner | h: aide | Ctrl+C: quitter${RESET}\n"
}

print_foot() {
  update_terminal_size
  tput cup $((HEADER_HEIGHT + MAX_MENU_LINES)) 0
  echo -e "${YELLOW}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${RESET}"
  if [[ $total_pages -gt 1 ]]; then
    echo -e "${YELLOW}Page $((page+1))/$total_pages | n/p: page suivante/précédente | h: aide | Ctrl+C: quitter${RESET}"
  else
    echo -e "${YELLOW}h: aide | Ctrl+C: quitter${RESET}"
  fi
}

print_menu_page() {
  update_terminal_size
  for ((j=page*MAX_MENU_LINES; j < (page+1)*MAX_MENU_LINES && j < LINES_TOTAL; j++)); do
    local line=$((HEADER_HEIGHT + j - page * MAX_MENU_LINES))
    tput cup "$line" 0
    IFS='|' read -r CMD DESC <<< "${MAIN_MENU_ITEMS[j]}"
    tput el
    if (( j == pos )); then
      echo -ne "${REVERSE}${GREEN}▶${RESET} "
      echo -ne "${REVERSE}${GREEN}"
    else
      echo -ne "  "
    fi
    printf "%-2d) %-30s  %s" $((j+1)) "$CMD" "$DESC"
    if (( j == pos )); then
      echo -ne "${RESET}"
    fi
    echo
  done
  old_pos=$pos
}

print_menu_diff() {
  update_terminal_size
  if (( old_pos != -1 && old_pos != pos )); then
    local old_idx=$old_pos
    if (( old_idx >= page * MAX_MENU_LINES && old_idx < (page+1) * MAX_MENU_LINES )); then
      local line=$((HEADER_HEIGHT + old_idx - page * MAX_MENU_LINES))
      tput cup "$line" 0
      IFS='|' read -r CMD DESC <<< "${MAIN_MENU_ITEMS[old_idx]}"
      tput el
      printf "  %-2d) %-30s  %s" $((old_idx+1)) "$CMD" "$DESC"
      echo
    fi
  fi
  
  local new_idx=$pos
  if (( new_idx >= page * MAX_MENU_LINES && new_idx < (page+1) * MAX_MENU_LINES )); then
    local line=$((HEADER_HEIGHT + new_idx - page * MAX_MENU_LINES))
    tput cup "$line" 0
    IFS='|' read -r CMD DESC <<< "${MAIN_MENU_ITEMS[new_idx]}"
    tput el
    echo -ne "${REVERSE}${GREEN}▶${RESET} "
    echo -ne "${REVERSE}${GREEN}"
    printf "%-2d) %-30s  %s" $((new_idx+1)) "$CMD" "$DESC"
    echo -ne "${RESET}"
    echo
  fi
  old_pos=$pos
}

read_input() {
  IFS= read -rsn1 key || return

  if [[ $key == $'\x1b' ]]; then
    IFS= read -rsn2 -t 0.05 tail || tail=""
    key+=$tail
    case "$key" in
      $'\x1b[A') echo up ;;
      $'\x1b[B') echo down ;;
      *) ;;
    esac
    while IFS= read -rsn1 -t 0.01 trash; do :; done
    return
  fi

  if [[ $key =~ [0-9] ]]; then
    local num="$key"
    while IFS= read -rsn1 -t 0.3 k; do
      [[ -z $k ]] && break
      if [[ $k =~ [0-9] ]]; then
        num+=$k
      else
        break
      fi
    done
    echo "number:$num"
    return
  fi

  case "$key" in
    "") echo enter ;;
    "h"|"H") echo help ;;
    "n"|"N") echo next ;;
    "p"|"P") echo prev ;;
    *) ;;
  esac
}

show_result_area() {
  local start_line=$((HEADER_HEIGHT + MAX_MENU_LINES + 1))
  tput cup $start_line 0
  tput ed
}

handle_menu_action() {
  IFS='|' read -r CMD DESC <<< "${MAIN_MENU_ITEMS[pos]}"
  
  case "$CMD" in
    "Installation")
      show_result_area
      info_msg "Démarrage de l'installation complète de mailcow..."
      echo ""
      if check_prerequisites; then
        echo ""
        if yes_no_prompt "Voulez-vous installer les dépendances maintenant ?"; then
          install_dependencies
        fi
        echo ""
        if yes_no_prompt "Voulez-vous installer mailcow maintenant ?"; then
          install_mailcow
        fi
        echo ""
        if check_mailcow_dir && ! [[ -f "$MAILCOW_CONF" ]]; then
          if yes_no_prompt "Voulez-vous configurer mailcow maintenant ?"; then
            configure_mailcow
          fi
        fi
        echo ""
        if check_mailcow_dir && [[ -f "$MAILCOW_CONF" ]] && ! check_mailcow_running; then
          if yes_no_prompt "Voulez-vous démarrer mailcow maintenant ?"; then
            start_mailcow
          fi
        fi
      fi
      echo ""
      echo "Appuyez sur une touche pour revenir au menu..."
      read -rsn1
      ;;
      
    "Gestion Service")
      show_result_area
      local service_menu=(
        "Statut|Afficher le statut des conteneurs"
        "Démarrer|Démarrer tous les services"
        "Arrêter|Arrêter tous les services"
        "Redémarrer|Redémarrer tous les services"
        "Logs|Afficher les logs en temps réel"
        "Retour|Retour au menu principal"
      )
      local service_pos=0
      local service_choice
      
      while true; do
        clear
        print_head
        echo -e "${BOLD}Gestion du Service mailcow${RESET}\n"
        for ((i=0; i<${#service_menu[@]}; i++)); do
          IFS='|' read -r s_cmd s_desc <<< "${service_menu[i]}"
          if [[ $i -eq $service_pos ]]; then
            echo -e "${REVERSE}${GREEN}▶ $((i+1))) $s_cmd${RESET} - $s_desc"
          else
            echo "  $((i+1))) $s_cmd - $s_desc"
          fi
        done
        echo ""
        echo "Flèches ↑↓, numéro + Entrée, q: retour"
        read -rsn1 key
        
        if [[ $key == $'\x1b' ]]; then
          IFS= read -rsn2 -t 0.05 tail
          case "$key$tail" in
            $'\x1b[A') ((service_pos--)); [[ $service_pos -lt 0 ]] && service_pos=$((${#service_menu[@]}-1)) ;;
            $'\x1b[B') ((service_pos++)); [[ $service_pos -ge ${#service_menu[@]} ]] && service_pos=0 ;;
          esac
        elif [[ $key =~ [0-9] ]]; then
          local num="$key"
          while IFS= read -rsn1 -t 0.3 k; do [[ -z $k ]] && break; [[ $k =~ [0-9] ]] && num+=$k || break; done
          local idx=$((num - 1))
          if [[ $idx -ge 0 && $idx -lt ${#service_menu[@]} ]]; then
            service_pos=$idx
            IFS='|' read -r s_cmd s_desc <<< "${service_menu[service_pos]}"
            case "$s_cmd" in
              "Statut") show_status; read -rsn1 ;;
              "Démarrer") start_service; read -rsn1 ;;
              "Arrêter") stop_service; read -rsn1 ;;
              "Redémarrer") restart_service; read -rsn1 ;;
              "Logs") show_logs_menu ;;
              "Retour") break ;;
            esac
          fi
        elif [[ $key == "" ]]; then
          IFS='|' read -r s_cmd s_desc <<< "${service_menu[service_pos]}"
          case "$s_cmd" in
            "Statut") show_status; read -rsn1 ;;
            "Démarrer") start_service; read -rsn1 ;;
            "Arrêter") stop_service; read -rsn1 ;;
            "Redémarrer") restart_service; read -rsn1 ;;
            "Logs") show_logs_menu ;;
            "Retour") break ;;
          esac
        elif [[ $key == "q" || $key == "Q" ]]; then
          break
        fi
      done
      ;;
      
    "Migration")
      show_result_area
      info_msg "Outil de migration mailcow"
      echo ""
      local migration_steps=(
        "1) Préparer la migration"
        "2) Sauvegarder le serveur source"
        "3) Transférer les données"
        "4) Restaurer les données"
        "5) Valider la migration"
      )
      for step in "${migration_steps[@]}"; do
        echo "  $step"
      done
      echo ""
      echo "Souhaitez-vous commencer la migration ?"
      if yes_no_prompt "Démarrer le processus de migration"; then
        if prepare_migration; then
          echo ""
          if yes_no_prompt "Créer la sauvegarde sur le serveur source maintenant"; then
            backup_source && transfer_backup && restore_backup && validate_migration
          fi
        fi
      fi
      echo ""
      echo "Appuyez sur une touche pour revenir au menu..."
      read -rsn1
      ;;
      
    "Maintenance")
      show_result_area
      info_msg "Menu de maintenance"
      echo ""
      if check_mailcow_dir; then
        cd "$MAILCOW_DIR" || return
        if [[ -f "./helper-scripts/backup_and_restore.sh" ]]; then
          if yes_no_prompt "Créer une sauvegarde complète maintenant"; then
            ./helper-scripts/backup_and_restore.sh backup all
          fi
        fi
        echo ""
        if yes_no_prompt "Vérifier l'espace disque disponible"; then
          local disk_usage
          disk_usage=$(df -h / | awk 'NR==2 {print $5}' | sed 's/%//')
          local disk_avail
          disk_avail=$(df -h / | awk 'NR==2 {print $4}')
          info_msg "Espace disque utilisé : ${disk_usage}%"
          info_msg "Espace disponible : $disk_avail"
          if [[ $disk_usage -gt 80 ]]; then
            err_msg "Attention : espace disque critique !"
          fi
        fi
      else
        err_msg "mailcow n'est pas installé"
      fi
      echo ""
      echo "Appuyez sur une touche pour revenir au menu..."
      read -rsn1
      ;;
      
    "Monitoring")
      show_result_area
      if check_mailcow_dir; then
        show_status
      else
        err_msg "mailcow n'est pas installé"
        echo ""
        echo "Appuyez sur une touche pour revenir au menu..."
        read -rsn1
      fi
      ;;
      
    "Configuration")
      show_result_area
      if check_mailcow_dir && [[ -f "$MAILCOW_CONF" ]]; then
        info_msg "Ouverture de la configuration mailcow..."
        ${EDITOR:-nano} "$MAILCOW_CONF"
        info_msg "Redémarrez mailcow pour appliquer les changements"
      else
        err_msg "mailcow n'est pas installé ou configuré"
      fi
      echo ""
      echo "Appuyez sur une touche pour revenir au menu..."
      read -rsn1
      ;;
      
    "Sympa")
      show_result_area
      local sympa_menu=(
        "Vérifier Installation|Vérifier si Sympa est installé et configuré"
        "Créer Liste|Créer une nouvelle liste de diffusion"
        "Lister Listes|Afficher toutes les listes de diffusion"
        "Gérer Abonnés|Ajouter, retirer ou lister les abonnés d'une liste"
        "Configurer Liste|Modifier la configuration d'une liste"
        "Gérer Propriétaires|Gérer les propriétaires d'une liste"
        "Gérer Modérateurs|Gérer les modérateurs d'une liste"
        "Archives|Consulter et gérer les archives d'une liste"
        "Statistiques|Afficher les statistiques d'une liste"
        "Synchroniser|Synchroniser les données Sympa"
        "Vérifier Configuration|Vérifier la configuration Sympa"
        "Retour|Retour au menu principal"
      )
      local sympa_pos=0
      local sympa_choice
      
      while true; do
        clear
        print_head
        echo -e "${BOLD}Gestion des listes de diffusion Sympa${RESET}\n"
        for ((i=0; i<${#sympa_menu[@]}; i++)); do
          IFS='|' read -r s_cmd s_desc <<< "${sympa_menu[i]}"
          if [[ $i -eq $sympa_pos ]]; then
            echo -e "${REVERSE}${GREEN}▶ $((i+1))) $s_cmd${RESET} - $s_desc"
          else
            echo "  $((i+1))) $s_cmd - $s_desc"
          fi
        done
        echo ""
        echo "Flèches ↑↓, numéro + Entrée, q: retour"
        read -rsn1 key
        
        if [[ $key == $'\x1b' ]]; then
          IFS= read -rsn2 -t 0.05 tail
          case "$key$tail" in
            $'\x1b[A') ((sympa_pos--)); [[ $sympa_pos -lt 0 ]] && sympa_pos=$((${#sympa_menu[@]}-1)) ;;
            $'\x1b[B') ((sympa_pos++)); [[ $sympa_pos -ge ${#sympa_menu[@]} ]] && sympa_pos=0 ;;
          esac
        elif [[ $key =~ [0-9] ]]; then
          local num="$key"
          while IFS= read -rsn1 -t 0.3 k; do [[ -z $k ]] && break; [[ $k =~ [0-9] ]] && num+=$k || break; done
          local idx=$((num - 1))
          if [[ $idx -ge 0 && $idx -lt ${#sympa_menu[@]} ]]; then
            sympa_pos=$idx
            IFS='|' read -r s_cmd s_desc <<< "${sympa_menu[sympa_pos]}"
            case "$s_cmd" in
              "Vérifier Installation") check_sympa_installation ;;
              "Créer Liste") create_list ;;
              "Lister Listes") list_all_lists ;;
              "Gérer Abonnés") manage_subscribers ;;
              "Configurer Liste") configure_list ;;
              "Gérer Propriétaires") manage_owners ;;
              "Gérer Modérateurs") manage_moderators ;;
              "Archives") view_archives ;;
              "Statistiques") show_statistics ;;
              "Synchroniser") synchronize_sympa ;;
              "Vérifier Configuration") check_sympa_config ;;
              "Retour") break ;;
            esac
          fi
        elif [[ $key == "" ]]; then
          IFS='|' read -r s_cmd s_desc <<< "${sympa_menu[sympa_pos]}"
          case "$s_cmd" in
            "Vérifier Installation") check_sympa_installation ;;
            "Créer Liste") create_list ;;
            "Lister Listes") list_all_lists ;;
            "Gérer Abonnés") manage_subscribers ;;
            "Configurer Liste") configure_list ;;
            "Gérer Propriétaires") manage_owners ;;
            "Gérer Modérateurs") manage_moderators ;;
            "Archives") view_archives ;;
            "Statistiques") show_statistics ;;
            "Synchroniser") synchronize_sympa ;;
            "Vérifier Configuration") check_sympa_config ;;
            "Retour") break ;;
          esac
        elif [[ $key == "q" || $key == "Q" ]]; then
          break
        fi
      done
      ;;
      
    "Aide")
      show_help
      ;;
      
    "Quitter")
      cleanup_and_exit
      ;;
  esac
}

main_loop() {
  until check_terminal_size; do :; done

  print_head
  print_menu_page
  print_foot

  while true; do
    input=$(read_input)
    case "$input" in
      up)
        ((pos--))
        ((pos < 0)) && pos=$((LINES_TOTAL - 1))
        local new_page=$((pos / MAX_MENU_LINES))
        if ((new_page != page)); then
          page=$new_page
          print_menu_page
          print_foot
        else
          print_menu_diff
        fi
        ;;
      down)
        ((pos++))
        ((pos >= LINES_TOTAL)) && pos=0
        local new_page=$((pos / MAX_MENU_LINES))
        if ((new_page != page)); then
          page=$new_page
          print_menu_page
          print_foot
        else
          print_menu_diff
        fi
        ;;
      next)
        ((page++))
        ((page >= total_pages)) && page=0
        pos=$((page * MAX_MENU_LINES))
        print_menu_page
        print_foot
        ;;
      prev)
        ((page--))
        ((page < 0)) && page=$((total_pages - 1))
        pos=$((page * MAX_MENU_LINES))
        print_menu_page
        print_foot
        ;;
      enter)
        handle_menu_action
        print_head
        print_menu_page
        print_foot
        ;;
      help)
        show_help
        print_head
        print_menu_page
        print_foot
        ;;
      number:*)
        local num_input=${input#number:}
        if [[ $num_input =~ ^[0-9]+$ ]]; then
          local selected_index=$((num_input - 1))
          if (( selected_index >= 0 && selected_index < LINES_TOTAL )); then
            pos=$selected_index
            page=$((pos / MAX_MENU_LINES))
            print_head
            print_menu_page
            print_foot
            handle_menu_action
            print_head
            print_menu_page
            print_foot
          else
            show_result_area
            err_msg "Numéro invalide. Appuyez sur une touche..."
            read -rsn1
            print_head
            print_menu_page
            print_foot
          fi
        fi
        ;;
    esac
  done
}

tput civis
main_loop
