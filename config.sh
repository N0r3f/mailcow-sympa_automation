#!/bin/bash
# config.sh - Configuration globale pour le framework TUI mailcow

setup_signal_traps() {
  trap 'cleanup_terminal; exit 0' INT TERM
}
setup_signal_traps

# --- Chemins et fichiers ---
LOG_FILE="/var/log/mailcow_framework.log"
MAILCOW_DIR="/opt/mailcow-dockerized"
MAILCOW_CONF="${MAILCOW_DIR}/mailcow.conf"
BACKUP_DIR="/var/backups/mailcow"

if [[ ! -w "$(dirname "$LOG_FILE")" ]]; then
  LOG_FILE="$HOME/mailcow_framework.log"
fi

if [[ ! -d "$(dirname "$BACKUP_DIR")" ]]; then
  BACKUP_DIR="$HOME/backups/mailcow"
fi

# --- Configuration terminal ---
MIN_TERM_LINES=24
MIN_TERM_COLS=80

# --- Couleurs ANSI ---
RED=$(tput setaf 1)
GREEN=$(tput setaf 2)
YELLOW=$(tput setaf 3)
BLUE=$(tput setaf 4)
MAGENTA=$(tput setaf 5)
CYAN=$(tput setaf 6)
WHITE=$(tput setaf 7)
BOLD=$(tput bold)
RESET=$(tput sgr0)
REVERSE=$(tput rev)

# --- Définition hauteurs réservées aux zones UI ---
HEADER_HEIGHT=3
FOOTER_HEIGHT=3
RESULT_LINES=7

# --- Éditeur par défaut ---
: "${EDITOR:=nano}"

# --- Options diverses ---
READ_NUM_TIMEOUT=0.3

# --- Prérequis système ---
REQUIRED_COMMANDS=("docker" "docker-compose" "git" "curl" "wget")
MIN_RAM_GB=4
MIN_DISK_GB=20
