#!/bin/bash
# helpers.sh - Fonctions utilitaires communes pour le framework TUI mailcow

RED=$(tput setaf 1)
GREEN=$(tput setaf 2)
YELLOW=$(tput setaf 3)
BLUE=$(tput setaf 4)
CYAN=$(tput setaf 6)
WHITE=$(tput setaf 7)
BOLD=$(tput bold)
RESET=$(tput sgr0)
REVERSE=$(tput rev)

print_boxed_message() {
  local msg="$1"
  local color=${2:-$WHITE}
  local lines width box_width left top line_count i

  IFS=$'\n' read -rd '' -a lines <<< "$msg"
  line_count=${#lines[@]}
  width=0

  for ((i=0; i<line_count; i++)); do
    (( ${#lines[i]} > width )) && width=${#lines[i]}
  done

  box_width=$((width + 4))
  term_cols=$(tput cols)
  term_rows=$(tput lines)

  left=$(( (term_cols - box_width) / 2 ))
  (( left < 0 )) && left=0
  top=$(( (term_rows / 2) - (line_count / 2) ))
  (( top < 0 )) && top=0

  tput civis
  tput cup $top $left
  echo -e "${color}╔$(printf '═%.0s' $(seq 1 $width))╗${RESET}"

  for ((i=0; i<line_count; i++)); do
    tput cup $((top + i + 1)) $left
    printf "║ %-*s ║\n" "$width" "${lines[i]}"
  done

  tput cup $((top + line_count + 1)) $left
  echo -e "╚$(printf '═%.0s' $(seq 1 $width))╝${RESET}"
  tput cnorm
}

err_msg() {
  local msg="$1"
  echo -e "${BOLD}${RED}Erreur :${RESET} $msg"
}

info_msg() {
  local msg="$1"
  echo -e "${BOLD}${YELLOW}Info :${RESET} $msg"
}

success_msg() {
  local msg="$1"
  echo -e "${BOLD}${GREEN}Succès :${RESET} $msg"
}

warn_msg() {
  local msg="$1"
  echo -e "${BOLD}${YELLOW}Attention :${RESET} $msg"
}

cleanup_terminal() {
  tput cnorm
  tput sgr0
  clear
  tput cup $(tput lines) 0
}

hide_cursor() {
  tput civis
}

show_cursor() {
  tput cnorm
}

check_terminal_size() {
  term_rows=$(tput lines)
  term_cols=$(tput cols)
  local max_menu_lines=$((term_rows - HEADER_HEIGHT - FOOTER_HEIGHT - RESULT_LINES))
  if (( term_cols < MIN_TERM_COLS || max_menu_lines < 5 )); then
    clear
    print_boxed_message "Terminal trop petit !\nMerci d'agrandir (min ${MIN_TERM_COLS}x${MIN_TERM_LINES})" "$RED"
    echo -e "\nAppuyez sur une touche pour réessayer..."
    read -rsn1
    return 1
  fi
  return 0
}

yes_no_prompt() {
  local prompt="$1"
  local answer
  echo -n "$prompt [O/n] : "
  read -r -n1 answer
  echo
  if [[ "$answer" =~ ^([oOyY]|)$ ]]; then
    return 0
  else
    return 1
  fi
}

pause_message() {
  local msg="$1"
  local color=${2:-$WHITE}
  print_boxed_message "$msg" "$color"
  read -rsn1 -p "Appuyez sur une touche pour continuer..."
}

log_action() {
  local action="$1"
  local datetime
  datetime=$(date '+%Y-%m-%d %H:%M:%S')
  echo "[$datetime] $action" >> "$LOG_FILE" 2>/dev/null || true
}

show_progress() {
  local current=$1
  local total=$2
  local message=${3:-"Progression"}
  local percent=$((current * 100 / total))
  local bar_length=50
  local filled=$((percent * bar_length / 100))
  local bar=""
  local i

  for ((i=0; i<filled; i++)); do
    bar+="█"
  done
  for ((i=filled; i<bar_length; i++)); do
    bar+="░"
  done

  printf "\r${CYAN}%s${RESET} [${GREEN}%s${RESET}] %d%% (%d/%d)" "$message" "$bar" "$percent" "$current" "$total"
}

check_command() {
  local cmd="$1"
  if ! command -v "$cmd" &> /dev/null; then
    return 1
  fi
  return 0
}

check_root() {
  if [[ $EUID -ne 0 ]]; then
    err_msg "Cette opération nécessite les privilèges root"
    return 1
  fi
  return 0
}

check_mailcow_dir() {
  if [[ ! -d "$MAILCOW_DIR" ]]; then
    return 1
  fi
  return 0
}

check_mailcow_running() {
  if ! check_mailcow_dir; then
    return 1
  fi
  cd "$MAILCOW_DIR" || return 1
  if docker-compose ps | grep -q "Up"; then
    return 0
  fi
  return 1
}
