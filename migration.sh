#!/bin/bash
# migration.sh - Outil de migration automatisé mailcow

prepare_migration() {
  info_msg "Préparation de la migration..."
  
  echo -e "${BOLD}Collecte des informations du serveur source :${RESET}"
  echo -n "Adresse IP ou hostname du serveur source : "
  read -r SOURCE_HOST
  
  echo -n "Utilisateur SSH pour la connexion [root] : "
  read -r SOURCE_USER
  SOURCE_USER=${SOURCE_USER:-root}
  
  echo -n "Port SSH [22] : "
  read -r SOURCE_PORT
  SOURCE_PORT=${SOURCE_PORT:-22}
  
  echo -n "Chemin d'installation mailcow sur le serveur source [/opt/mailcow-dockerized] : "
  read -r SOURCE_MAILCOW_DIR
  SOURCE_MAILCOW_DIR=${SOURCE_MAILCOW_DIR:-/opt/mailcow-dockerized}
  
  info_msg "Vérification de la connectivité..."
  if ssh -p "$SOURCE_PORT" -o ConnectTimeout=5 "$SOURCE_USER@$SOURCE_HOST" "echo 'Connexion OK'" &> /dev/null; then
    success_msg "Connexion au serveur source réussie"
  else
    err_msg "Impossible de se connecter au serveur source"
    return 1
  fi
  
  info_msg "Vérification de l'installation mailcow sur le serveur source..."
  if ssh -p "$SOURCE_PORT" "$SOURCE_USER@$SOURCE_HOST" "test -d $SOURCE_MAILCOW_DIR"; then
    success_msg "mailcow trouvé sur le serveur source"
  else
    err_msg "mailcow non trouvé dans $SOURCE_MAILCOW_DIR sur le serveur source"
    return 1
  fi
  
  local source_version
  source_version=$(ssh -p "$SOURCE_PORT" "$SOURCE_USER@$SOURCE_HOST" "cd $SOURCE_MAILCOW_DIR && git describe --tags 2>/dev/null || echo 'inconnue'")
  info_msg "Version mailcow source : $source_version"
  
  if check_mailcow_dir; then
    local dest_version
    dest_version=$(cd "$MAILCOW_DIR" && git describe --tags 2>/dev/null || echo "non installé")
    info_msg "Version mailcow destination : $dest_version"
  fi
  
  MIGRATION_INFO_FILE="/tmp/mailcow_migration_info.txt"
  cat > "$MIGRATION_INFO_FILE" <<EOF
SOURCE_HOST=$SOURCE_HOST
SOURCE_USER=$SOURCE_USER
SOURCE_PORT=$SOURCE_PORT
SOURCE_MAILCOW_DIR=$SOURCE_MAILCOW_DIR
SOURCE_VERSION=$source_version
BACKUP_DIR=$BACKUP_DIR
EOF
  
  success_msg "Informations de migration enregistrées"
  return 0
}

backup_source() {
  if [[ ! -f "$MIGRATION_INFO_FILE" ]]; then
    err_msg "Informations de migration non trouvées. Exécutez 'Préparer Migration' d'abord."
    return 1
  fi
  
  source "$MIGRATION_INFO_FILE"
  
  info_msg "Création de la sauvegarde sur le serveur source..."
  
  local backup_name="mailcow_backup_$(date +%Y%m%d_%H%M%S)"
  local remote_backup_dir="/tmp/$backup_name"
  
  info_msg "Sauvegarde en cours sur le serveur source..."
  
  ssh -p "$SOURCE_PORT" "$SOURCE_USER@$SOURCE_HOST" <<REMOTE_SCRIPT
cd $SOURCE_MAILCOW_DIR
mkdir -p $remote_backup_dir

echo "Sauvegarde des bases de données..."
docker-compose exec -T mysql-mailcow mysqldump --all-databases > $remote_backup_dir/mysql_all.sql

echo "Sauvegarde de la configuration..."
cp mailcow.conf $remote_backup_dir/
cp -r data/conf $remote_backup_dir/conf 2>/dev/null || true

echo "Sauvegarde des certificats..."
cp -r data/web/inc/vars.local.inc.php $remote_backup_dir/ 2>/dev/null || true

echo "Création de l'archive..."
cd /tmp
tar czf ${backup_name}.tar.gz $backup_name
echo "$remote_backup_dir.tar.gz"
REMOTE_SCRIPT

  local remote_backup_file
  remote_backup_file=$(ssh -p "$SOURCE_PORT" "$SOURCE_USER@$SOURCE_HOST" "ls -t /tmp/mailcow_backup_*.tar.gz | head -1")
  
  if [[ -z "$remote_backup_file" ]]; then
    err_msg "Échec de la création de la sauvegarde"
    return 1
  fi
  
  echo "$remote_backup_file" > "$MIGRATION_INFO_FILE.backup_file"
  success_msg "Sauvegarde créée : $remote_backup_file"
  return 0
}

transfer_backup() {
  if [[ ! -f "$MIGRATION_INFO_FILE" ]]; then
    err_msg "Informations de migration non trouvées"
    return 1
  fi
  
  source "$MIGRATION_INFO_FILE"
  
  local remote_backup_file
  if [[ -f "$MIGRATION_INFO_FILE.backup_file" ]]; then
    remote_backup_file=$(cat "$MIGRATION_INFO_FILE.backup_file")
  else
    err_msg "Fichier de sauvegarde non trouvé. Exécutez 'Sauvegarder Source' d'abord."
    return 1
  fi
  
  info_msg "Transfert de la sauvegarde vers ce serveur..."
  
  mkdir -p "$BACKUP_DIR"
  
  local local_backup_file="$BACKUP_DIR/$(basename "$remote_backup_file")"
  
  info_msg "Téléchargement en cours (cela peut prendre du temps)..."
  scp -P "$SOURCE_PORT" "$SOURCE_USER@$SOURCE_HOST:$remote_backup_file" "$local_backup_file"
  
  if [[ -f "$local_backup_file" ]]; then
    success_msg "Sauvegarde transférée : $local_backup_file"
    echo "$local_backup_file" >> "$MIGRATION_INFO_FILE"
    return 0
  else
    err_msg "Échec du transfert"
    return 1
  fi
}

restore_backup() {
  if [[ ! -f "$MIGRATION_INFO_FILE" ]]; then
    err_msg "Informations de migration non trouvées"
    return 1
  fi
  
  source "$MIGRATION_INFO_FILE"
  
  local backup_file
  backup_file=$(grep "\.tar\.gz$" "$MIGRATION_INFO_FILE" | tail -1)
  
  if [[ -z "$backup_file" ]] || [[ ! -f "$backup_file" ]]; then
    err_msg "Fichier de sauvegarde non trouvé. Exécutez 'Transférer Données' d'abord."
    return 1
  fi
  
  if ! yes_no_prompt "Restaurer la sauvegarde maintenant ? Cette opération va écraser les données existantes."; then
    return 0
  fi
  
  info_msg "Restauration de la sauvegarde..."
  
  local temp_dir
  temp_dir=$(mktemp -d)
  
  info_msg "Extraction de l'archive..."
  tar xzf "$backup_file" -C "$temp_dir" --strip-components=1
  
  if ! check_mailcow_dir; then
    err_msg "mailcow n'est pas installé. Installez-le d'abord."
    rm -rf "$temp_dir"
    return 1
  fi
  
  cd "$MAILCOW_DIR" || return 1
  
  if [[ -f "$temp_dir/mysql_all.sql" ]]; then
    info_msg "Restauration des bases de données..."
    if check_mailcow_running; then
      docker-compose exec -T mysql-mailcow mysql < "$temp_dir/mysql_all.sql"
    else
      err_msg "mailcow doit être démarré pour restaurer les bases de données"
      rm -rf "$temp_dir"
      return 1
    fi
  fi
  
  if [[ -f "$temp_dir/mailcow.conf" ]]; then
    info_msg "Restauration de la configuration..."
    cp "$temp_dir/mailcow.conf" "$MAILCOW_CONF"
  fi
  
  if [[ -d "$temp_dir/conf" ]]; then
    info_msg "Restauration des configurations personnalisées..."
    cp -r "$temp_dir/conf"/* data/conf/ 2>/dev/null || true
  fi
  
  rm -rf "$temp_dir"
  
  info_msg "Redémarrage des services pour appliquer les changements..."
  docker-compose restart
  
  success_msg "Restauration terminée"
  return 0
}

validate_migration() {
  info_msg "Validation de la migration..."
  
  if ! check_mailcow_running; then
    err_msg "mailcow n'est pas démarré"
    return 1
  fi
  
  cd "$MAILCOW_DIR" || return 1
  
  echo -e "${BOLD}Vérifications :${RESET}"
  
  echo -n "Statut des conteneurs... "
  if docker-compose ps | grep -q "Up"; then
    success_msg "OK"
  else
    err_msg "ERREUR"
    return 1
  fi
  
  echo -n "Connexion MySQL... "
  if docker-compose exec -T mysql-mailcow mysql -e "SELECT 1" &> /dev/null; then
    success_msg "OK"
  else
    err_msg "ERREUR"
    return 1
  fi
  
  echo -n "Interface web... "
  local hostname
  hostname=$(grep MAILCOW_HOSTNAME "$MAILCOW_CONF" | cut -d= -f2 | tr -d ' ')
  if curl -k -s -o /dev/null -w "%{http_code}" "https://$hostname/" | grep -q "200\|302"; then
    success_msg "OK"
    info_msg "Interface accessible sur https://$hostname/"
  else
    err_msg "ERREUR"
    return 1
  fi
  
  success_msg "Migration validée avec succès"
  info_msg "N'oubliez pas de mettre à jour les enregistrements DNS si nécessaire"
  return 0
}

