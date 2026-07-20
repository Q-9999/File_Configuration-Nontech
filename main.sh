#!/bin/bash
# Lưu tại: ~/Project_OSG/main.sh

DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" &> /dev/null && pwd)"

if ! sudo -v; then
    echo "Không thể xác thực sudo. Thoát chương trình."
    exit 1
fi

( while true; do sudo -n true; sleep 60; kill -0 "$$" 2>/dev/null || exit; done ) &
SUDO_KEEPALIVE_PID=$!

source "$DIR/opt_common.sh"
source "$DIR/opt_perm.sh"
source "$DIR/opt_scan.sh"
source "$DIR/opt_backup.sh"
source "$DIR/opt_watch.sh"
source "$DIR/opt_autolog.sh"

trap 'kill "$SUDO_KEEPALIVE_PID" 2>/dev/null' EXIT

while true; do
    choice=$(whiptail --title "HỆ THỐNG QUẢN LÝ & BẢO MẬT (OSG)" --menu "Menu chính:" 20 60 5 \
        "1" "Xem Permission của File" \
        "2" "Edit Permission của File" \
        "3" "Scan File" \
        "4" "Tạo Backup/Restore" \
        "5" "AutoLog" 3>&1 1>&2 2>&3)
    
    if [ -z "$choice" ] || [ "$choice" == "0" ]; then
        clear
        exit 0
    fi

    case $choice in
        1) view_permission ;;
        2) edit_permission ;;
        3) scan_security ;;
        4) menu_backup ;;
        5) menu_autolog ;;
    esac
done
