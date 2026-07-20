#!/bin/bash
# Lưu tại: ~/Project_OSG/opt_autolog.sh

LOG_FILE="$DIR/permission_audit.log"

menu_autolog() {
    local status_label="TẮT"
    is_watch_running && status_label="BẬT"

    local auto_choice
    auto_choice=$(whiptail --title "AUTOLOG (Real-time: $status_label)" --menu "Chọn chức năng:" 15 60 3 \
        "1" "Xem Log" \
        "2" "Xóa toàn bộ log" \
        "3" "Bật/Tắt real time log" 3>&1 1>&2 2>&3)

    case $auto_choice in
        1)
            if [ -f "$LOG_FILE" ] && [ -s "$LOG_FILE" ]; then
                whiptail --title "PERMISSION AUDIT LOG" --scrolltext --textbox "$LOG_FILE" 22 70
            else
                whiptail --msgbox "File log hiện đang trống." 10 40
            fi
            ;;
        2)
            if whiptail --title "XÁC NHẬN" --yesno "Bạn có chắc chắn muốn xóa toàn bộ log không?" 10 50; then
                cat /dev/null | sudo tee "$LOG_FILE" > /dev/null
                whiptail --msgbox "Đã xóa trắng log." 10 40
            fi
            ;;
        3)
            menu_watch_toggle
            ;;
    esac
}
