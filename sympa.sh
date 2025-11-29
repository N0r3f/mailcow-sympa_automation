#!/bin/bash
# sympa.sh - Gestion des listes de diffusion Sympa

# Variables de configuration Sympa
SYMPA_DIR="${SYMPA_DIR:-/etc/sympa}"
SYMPA_BIN="${SYMPA_BIN:-/usr/bin/sympa.pl}"
SYMPA_WWSCMD="${SYMPA_WWSCMD:-/usr/bin/wwsympa.pl}"
SYMPA_LIST_DIR="${SYMPA_LIST_DIR:-/var/lib/sympa/list_data}"

check_sympa_installed() {
  if command -v sympa.pl &>/dev/null || [[ -f "$SYMPA_BIN" ]]; then
    return 0
  elif [[ -d "$SYMPA_DIR" ]]; then
    return 0
  else
    return 1
  fi
}

check_sympa_installation() {
  show_result_area
  echo -e "${BOLD}${CYAN}=== Vérification de l'installation Sympa ===${RESET}"
  echo ""
  
  local installed=false
  
  if check_sympa_installed; then
    success_msg "Sympa semble être installé"
    installed=true
    
    if [[ -f "$SYMPA_BIN" ]]; then
      info_msg "Binaire principal trouvé : $SYMPA_BIN"
    fi
    
    if [[ -d "$SYMPA_DIR" ]]; then
      info_msg "Répertoire de configuration trouvé : $SYMPA_DIR"
    fi
    
    if [[ -d "$SYMPA_LIST_DIR" ]]; then
      local list_count
      list_count=$(find "$SYMPA_LIST_DIR" -mindepth 1 -maxdepth 1 -type d 2>/dev/null | wc -l)
      info_msg "Nombre de listes trouvées : $list_count"
    fi
  else
    err_msg "Sympa ne semble pas être installé"
    echo ""
    info_msg "Pour installer Sympa, vous pouvez utiliser :"
    echo "  - apt install sympa (Debian/Ubuntu)"
    echo "  - yum install sympa (RHEL/CentOS)"
    echo ""
    info_msg "Note : Sympa nécessite une configuration spécifique avec votre serveur mail"
  fi
  
  echo ""
  echo "Appuyez sur une touche pour continuer..."
  read -rsn1
}

create_list() {
  show_result_area
  echo -e "${BOLD}${CYAN}=== Création d'une nouvelle liste de diffusion ===${RESET}"
  echo ""
  
  if ! check_sympa_installed; then
    err_msg "Sympa n'est pas installé"
    echo ""
    echo "Appuyez sur une touche pour continuer..."
    read -rsn1
    return 1
  fi
  
  echo "Veuillez fournir les informations suivantes :"
  echo ""
  
  read -p "Nom de la liste (ex: ma-liste) : " list_name
  if [[ -z "$list_name" ]]; then
    err_msg "Le nom de la liste est requis"
    read -rsn1
    return 1
  fi
  
  read -p "Domaine (ex: example.com) : " list_domain
  if [[ -z "$list_domain" ]]; then
    err_msg "Le domaine est requis"
    read -rsn1
    return 1
  fi
  
  read -p "Description de la liste : " list_desc
  read -p "Email du propriétaire : " owner_email
  
  if [[ -z "$owner_email" ]]; then
    err_msg "L'email du propriétaire est requis"
    read -rsn1
    return 1
  fi
  
  echo ""
  info_msg "Création de la liste ${list_name}@${list_domain}..."
  
  # Commande Sympa pour créer une liste
  # Note: Cette commande peut varier selon la version et la configuration
  local cmd="sympa.pl --create_list ${list_name}@${list_domain}"
  
  if [[ -f "$SYMPA_BIN" ]]; then
    if execute_with_log "$SYMPA_BIN --create_list ${list_name}@${list_domain}" "Création de la liste"; then
      success_msg "Liste créée avec succès"
      info_msg "Vous devrez peut-être configurer la liste via l'interface web ou les fichiers de configuration"
    else
      err_msg "Erreur lors de la création de la liste"
      info_msg "Vérifiez les logs et la configuration Sympa"
    fi
  else
    err_msg "Impossible de trouver le binaire Sympa"
    info_msg "Veuillez vérifier l'installation de Sympa"
  fi
  
  echo ""
  echo "Appuyez sur une touche pour continuer..."
  read -rsn1
}

list_all_lists() {
  show_result_area
  echo -e "${BOLD}${CYAN}=== Liste des listes de diffusion ===${RESET}"
  echo ""
  
  if ! check_sympa_installed; then
    err_msg "Sympa n'est pas installé"
    echo ""
    echo "Appuyez sur une touche pour continuer..."
    read -rsn1
    return 1
  fi
  
  if [[ -d "$SYMPA_LIST_DIR" ]]; then
    local lists
    lists=$(find "$SYMPA_LIST_DIR" -mindepth 1 -maxdepth 1 -type d -exec basename {} \; 2>/dev/null | sort)
    
    if [[ -n "$lists" ]]; then
      echo -e "${BOLD}Listes trouvées :${RESET}"
      echo ""
      local count=1
      while IFS= read -r list; do
        printf "  %2d) %s\n" "$count" "$list"
        ((count++))
      done <<< "$lists"
      echo ""
      info_msg "Total : $((count - 1)) liste(s)"
    else
      info_msg "Aucune liste trouvée"
    fi
  else
    err_msg "Répertoire des listes non trouvé : $SYMPA_LIST_DIR"
    info_msg "Vérifiez la configuration Sympa"
  fi
  
  echo ""
  echo "Appuyez sur une touche pour continuer..."
  read -rsn1
}

manage_subscribers() {
  show_result_area
  echo -e "${BOLD}${CYAN}=== Gestion des abonnés ===${RESET}"
  echo ""
  
  if ! check_sympa_installed; then
    err_msg "Sympa n'est pas installé"
    echo ""
    echo "Appuyez sur une touche pour continuer..."
    read -rsn1
    return 1
  fi
  
  read -p "Nom de la liste (ex: ma-liste@example.com) : " list_name
  if [[ -z "$list_name" ]]; then
    err_msg "Le nom de la liste est requis"
    read -rsn1
    return 1
  fi
  
  echo ""
  echo "Actions disponibles :"
  echo "  1) Ajouter un abonné"
  echo "  2) Retirer un abonné"
  echo "  3) Lister les abonnés"
  echo "  4) Ajouter plusieurs abonnés (fichier)"
  echo ""
  read -p "Choisissez une action (1-4) : " action
  
  case "$action" in
    1)
      read -p "Email de l'abonné à ajouter : " subscriber_email
      if [[ -n "$subscriber_email" ]]; then
        info_msg "Ajout de $subscriber_email à $list_name..."
        if [[ -f "$SYMPA_BIN" ]]; then
          execute_with_log "$SYMPA_BIN --add_list_member $list_name $subscriber_email" "Ajout de l'abonné"
        else
          err_msg "Binaire Sympa non trouvé"
        fi
      fi
      ;;
    2)
      read -p "Email de l'abonné à retirer : " subscriber_email
      if [[ -n "$subscriber_email" ]]; then
        info_msg "Retrait de $subscriber_email de $list_name..."
        if [[ -f "$SYMPA_BIN" ]]; then
          execute_with_log "$SYMPA_BIN --del_list_member $list_name $subscriber_email" "Retrait de l'abonné"
        else
          err_msg "Binaire Sympa non trouvé"
        fi
      fi
      ;;
    3)
      info_msg "Liste des abonnés de $list_name :"
      if [[ -f "$SYMPA_BIN" ]]; then
        execute_with_log "$SYMPA_BIN --list_members $list_name" "Liste des abonnés"
      else
        # Alternative : lire directement depuis les fichiers
        local members_file="${SYMPA_LIST_DIR}/${list_name}/subscribers"
        if [[ -f "$members_file" ]]; then
          cat "$members_file"
        else
          err_msg "Fichier des abonnés non trouvé"
        fi
      fi
      ;;
    4)
      read -p "Chemin du fichier contenant les emails (un par ligne) : " file_path
      if [[ -f "$file_path" ]]; then
        info_msg "Ajout des abonnés depuis $file_path..."
        while IFS= read -r email; do
          [[ -z "$email" ]] && continue
          if [[ -f "$SYMPA_BIN" ]]; then
            execute_with_log "$SYMPA_BIN --add_list_member $list_name $email" "Ajout de $email"
          fi
        done < "$file_path"
      else
        err_msg "Fichier non trouvé : $file_path"
      fi
      ;;
    *)
      err_msg "Action invalide"
      ;;
  esac
  
  echo ""
  echo "Appuyez sur une touche pour continuer..."
  read -rsn1
}

configure_list() {
  show_result_area
  echo -e "${BOLD}${CYAN}=== Configuration d'une liste ===${RESET}"
  echo ""
  
  if ! check_sympa_installed; then
    err_msg "Sympa n'est pas installé"
    echo ""
    echo "Appuyez sur une touche pour continuer..."
    read -rsn1
    return 1
  fi
  
  read -p "Nom de la liste (ex: ma-liste@example.com) : " list_name
  if [[ -z "$list_name" ]]; then
    err_msg "Le nom de la liste est requis"
    read -rsn1
    return 1
  fi
  
  local config_file="${SYMPA_LIST_DIR}/${list_name}/config"
  
  if [[ -f "$config_file" ]]; then
    info_msg "Ouverture du fichier de configuration : $config_file"
    echo ""
    info_msg "Vous pouvez modifier :"
    echo "  - Description de la liste"
    echo "  - Modes de diffusion (send, reply_to, subject_prefix)"
    echo "  - Droits d'accès (subscribe, send, review)"
    echo "  - Configuration des archives"
    echo "  - Gestion des bounces"
    echo ""
    ${EDITOR:-nano} "$config_file"
    success_msg "Configuration modifiée"
    info_msg "Redémarrez Sympa ou rechargez la configuration pour appliquer les changements"
  else
    err_msg "Fichier de configuration non trouvé : $config_file"
    info_msg "Vérifiez que la liste existe"
  fi
  
  echo ""
  echo "Appuyez sur une touche pour continuer..."
  read -rsn1
}

manage_owners() {
  show_result_area
  echo -e "${BOLD}${CYAN}=== Gestion des propriétaires ===${RESET}"
  echo ""
  
  if ! check_sympa_installed; then
    err_msg "Sympa n'est pas installé"
    echo ""
    echo "Appuyez sur une touche pour continuer..."
    read -rsn1
    return 1
  fi
  
  read -p "Nom de la liste (ex: ma-liste@example.com) : " list_name
  if [[ -z "$list_name" ]]; then
    err_msg "Le nom de la liste est requis"
    read -rsn1
    return 1
  fi
  
  echo ""
  echo "Actions disponibles :"
  echo "  1) Ajouter un propriétaire"
  echo "  2) Retirer un propriétaire"
  echo "  3) Lister les propriétaires"
  echo ""
  read -p "Choisissez une action (1-3) : " action
  
  local owners_file="${SYMPA_LIST_DIR}/${list_name}/config"
  
  case "$action" in
    1)
      read -p "Email du propriétaire à ajouter : " owner_email
      if [[ -n "$owner_email" ]]; then
        info_msg "Ajout de $owner_email comme propriétaire..."
        # Note: La méthode exacte dépend de la version de Sympa
        if [[ -f "$owners_file" ]]; then
          if grep -q "owner" "$owners_file"; then
            # Ajouter à la section owner existante
            sed -i "/^owner /a $owner_email" "$owners_file" 2>/dev/null || err_msg "Erreur lors de l'ajout"
          else
            echo "owner $owner_email" >> "$owners_file"
          fi
          success_msg "Propriétaire ajouté"
        fi
      fi
      ;;
    2)
      read -p "Email du propriétaire à retirer : " owner_email
      if [[ -n "$owner_email" ]]; then
        info_msg "Retrait de $owner_email comme propriétaire..."
        if [[ -f "$owners_file" ]]; then
          sed -i "/^owner.*$owner_email/d" "$owners_file" 2>/dev/null || err_msg "Erreur lors du retrait"
          success_msg "Propriétaire retiré"
        fi
      fi
      ;;
    3)
      info_msg "Propriétaires de $list_name :"
      if [[ -f "$owners_file" ]]; then
        grep "^owner " "$owners_file" | sed 's/^owner //' || info_msg "Aucun propriétaire trouvé"
      else
        err_msg "Fichier de configuration non trouvé"
      fi
      ;;
    *)
      err_msg "Action invalide"
      ;;
  esac
  
  echo ""
  echo "Appuyez sur une touche pour continuer..."
  read -rsn1
}

manage_moderators() {
  show_result_area
  echo -e "${BOLD}${CYAN}=== Gestion des modérateurs ===${RESET}"
  echo ""
  
  if ! check_sympa_installed; then
    err_msg "Sympa n'est pas installé"
    echo ""
    echo "Appuyez sur une touche pour continuer..."
    read -rsn1
    return 1
  fi
  
  read -p "Nom de la liste (ex: ma-liste@example.com) : " list_name
  if [[ -z "$list_name" ]]; then
    err_msg "Le nom de la liste est requis"
    read -rsn1
    return 1
  fi
  
  echo ""
  echo "Actions disponibles :"
  echo "  1) Ajouter un modérateur"
  echo "  2) Retirer un modérateur"
  echo "  3) Lister les modérateurs"
  echo ""
  read -p "Choisissez une action (1-3) : " action
  
  local config_file="${SYMPA_LIST_DIR}/${list_name}/config"
  
  case "$action" in
    1)
      read -p "Email du modérateur à ajouter : " moderator_email
      if [[ -n "$moderator_email" ]]; then
        info_msg "Ajout de $moderator_email comme modérateur..."
        if [[ -f "$config_file" ]]; then
          if grep -q "moderator" "$config_file"; then
            sed -i "/^moderator /a $moderator_email" "$config_file" 2>/dev/null || err_msg "Erreur lors de l'ajout"
          else
            echo "moderator $moderator_email" >> "$config_file"
          fi
          success_msg "Modérateur ajouté"
        fi
      fi
      ;;
    2)
      read -p "Email du modérateur à retirer : " moderator_email
      if [[ -n "$moderator_email" ]]; then
        info_msg "Retrait de $moderator_email comme modérateur..."
        if [[ -f "$config_file" ]]; then
          sed -i "/^moderator.*$moderator_email/d" "$config_file" 2>/dev/null || err_msg "Erreur lors du retrait"
          success_msg "Modérateur retiré"
        fi
      fi
      ;;
    3)
      info_msg "Modérateurs de $list_name :"
      if [[ -f "$config_file" ]]; then
        grep "^moderator " "$config_file" | sed 's/^moderator //' || info_msg "Aucun modérateur trouvé"
      else
        err_msg "Fichier de configuration non trouvé"
      fi
      ;;
    *)
      err_msg "Action invalide"
      ;;
  esac
  
  echo ""
  echo "Appuyez sur une touche pour continuer..."
  read -rsn1
}

view_archives() {
  show_result_area
  echo -e "${BOLD}${CYAN}=== Archives d'une liste ===${RESET}"
  echo ""
  
  if ! check_sympa_installed; then
    err_msg "Sympa n'est pas installé"
    echo ""
    echo "Appuyez sur une touche pour continuer..."
    read -rsn1
    return 1
  fi
  
  read -p "Nom de la liste (ex: ma-liste@example.com) : " list_name
  if [[ -z "$list_name" ]]; then
    err_msg "Le nom de la liste est requis"
    read -rsn1
    return 1
  fi
  
  local archive_dir="${SYMPA_LIST_DIR}/${list_name}/archive"
  
  if [[ -d "$archive_dir" ]]; then
    info_msg "Archives de $list_name :"
    echo ""
    local archive_count
    archive_count=$(find "$archive_dir" -type f 2>/dev/null | wc -l)
    info_msg "Nombre de messages archivés : $archive_count"
    echo ""
    echo "Les archives sont généralement accessibles via l'interface web Sympa"
    info_msg "Répertoire des archives : $archive_dir"
  else
    err_msg "Répertoire d'archives non trouvé : $archive_dir"
    info_msg "Les archives peuvent ne pas être activées pour cette liste"
  fi
  
  echo ""
  echo "Appuyez sur une touche pour continuer..."
  read -rsn1
}

show_statistics() {
  show_result_area
  echo -e "${BOLD}${CYAN}=== Statistiques d'une liste ===${RESET}"
  echo ""
  
  if ! check_sympa_installed; then
    err_msg "Sympa n'est pas installé"
    echo ""
    echo "Appuyez sur une touche pour continuer..."
    read -rsn1
    return 1
  fi
  
  read -p "Nom de la liste (ex: ma-liste@example.com) : " list_name
  if [[ -z "$list_name" ]]; then
    err_msg "Le nom de la liste est requis"
    read -rsn1
    return 1
  fi
  
  local list_dir="${SYMPA_LIST_DIR}/${list_name}"
  
  if [[ -d "$list_dir" ]]; then
    echo -e "${BOLD}Statistiques pour $list_name :${RESET}"
    echo ""
    
    # Nombre d'abonnés
    local subscribers_file="${list_dir}/subscribers"
    if [[ -f "$subscribers_file" ]]; then
      local sub_count
      sub_count=$(wc -l < "$subscribers_file" 2>/dev/null || echo "0")
      info_msg "Nombre d'abonnés : $sub_count"
    else
      info_msg "Nombre d'abonnés : 0 (fichier non trouvé)"
    fi
    
    # Nombre de messages archivés
    local archive_dir="${list_dir}/archive"
    if [[ -d "$archive_dir" ]]; then
      local archive_count
      archive_count=$(find "$archive_dir" -type f 2>/dev/null | wc -l)
      info_msg "Messages archivés : $archive_count"
    fi
    
    # Taille des archives
    if [[ -d "$archive_dir" ]]; then
      local archive_size
      archive_size=$(du -sh "$archive_dir" 2>/dev/null | cut -f1)
      info_msg "Taille des archives : $archive_size"
    fi
    
    # Date de création (approximative)
    local creation_date
    creation_date=$(stat -c %y "$list_dir" 2>/dev/null | cut -d' ' -f1)
    if [[ -n "$creation_date" ]]; then
      info_msg "Date de création (approximative) : $creation_date"
    fi
  else
    err_msg "Liste non trouvée : $list_name"
  fi
  
  echo ""
  echo "Appuyez sur une touche pour continuer..."
  read -rsn1
}

synchronize_sympa() {
  show_result_area
  echo -e "${BOLD}${CYAN}=== Synchronisation Sympa ===${RESET}"
  echo ""
  
  if ! check_sympa_installed; then
    err_msg "Sympa n'est pas installé"
    echo ""
    echo "Appuyez sur une touche pour continuer..."
    read -rsn1
    return 1
  fi
  
  info_msg "Synchronisation des données Sympa..."
  echo ""
  
  # Synchronisation des listes avec la base de données
  if [[ -f "$SYMPA_BIN" ]]; then
    execute_with_log "$SYMPA_BIN --sync_list" "Synchronisation des listes"
  fi
  
  # Synchronisation des abonnés
  if [[ -f "$SYMPA_BIN" ]]; then
    execute_with_log "$SYMPA_BIN --sync_subscribers" "Synchronisation des abonnés"
  fi
  
  success_msg "Synchronisation terminée"
  
  echo ""
  echo "Appuyez sur une touche pour continuer..."
  read -rsn1
}

check_sympa_config() {
  show_result_area
  echo -e "${BOLD}${CYAN}=== Vérification de la configuration Sympa ===${RESET}"
  echo ""
  
  if ! check_sympa_installed; then
    err_msg "Sympa n'est pas installé"
    echo ""
    echo "Appuyez sur une touche pour continuer..."
    read -rsn1
    return 1
  fi
  
  local config_file="${SYMPA_DIR}/sympa.conf"
  local robot_config="${SYMPA_DIR}/robot.conf"
  
  echo -e "${BOLD}Vérification des fichiers de configuration :${RESET}"
  echo ""
  
  if [[ -f "$config_file" ]]; then
    success_msg "Fichier de configuration principal trouvé : $config_file"
    
    # Vérifier quelques paramètres importants
    if grep -q "^db_name" "$config_file" 2>/dev/null; then
      info_msg "  - Base de données configurée"
    else
      warn_msg "  - Base de données non configurée"
    fi
    
    if grep -q "^wwsympa_url" "$config_file" 2>/dev/null; then
      info_msg "  - URL web configurée"
    else
      warn_msg "  - URL web non configurée"
    fi
  else
    err_msg "Fichier de configuration principal non trouvé : $config_file"
  fi
  
  if [[ -f "$robot_config" ]]; then
    success_msg "Fichier de configuration robot trouvé : $robot_config"
  else
    warn_msg "Fichier de configuration robot non trouvé (peut être normal)"
  fi
  
  # Vérifier les permissions
  if [[ -d "$SYMPA_LIST_DIR" ]]; then
    if [[ -r "$SYMPA_LIST_DIR" ]] && [[ -w "$SYMPA_LIST_DIR" ]]; then
      success_msg "Répertoire des listes accessible en lecture/écriture"
    else
      err_msg "Problème de permissions sur le répertoire des listes"
    fi
  fi
  
  echo ""
  echo "Appuyez sur une touche pour continuer..."
  read -rsn1
}

