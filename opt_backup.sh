#!/bin/bash
# Lưu tại: ~/Project_OSG/opt_backup.sh

BACKUP_DIR="$DIR/backups"
mkdir -p "$BACKUP_DIR"

menu_backup() {
    local bk_choice
    bk_choice=$(whiptail --title "TẠO BACKUP/RESTORE" --menu "Chọn chức năng:" 15 60 3 \
        "1" "Tạo Backup" \
        "2" "Danh sách backup" \
        "3" "Restore File" 3>&1 1>&2 2>&3)

    case $bk_choice in
        1)
            select_target_path
            if [ -n "$SELECTED_PATH" ] && [ -e "$SELECTED_PATH" ]; then
                local timestamp=$(date +"%Y%m%d_%H%M%S")
                local base_name=$(basename "$SELECTED_PATH")
                local backup_file="$BACKUP_DIR/${base_name}_${timestamp}.tar.gz"
                
                if sudo tar -czPf "$backup_file" "$SELECTED_PATH" 2>/dev/null; then
                    local current_user=$(whoami)
                    local current_time=$(date +"%d/%m/%Y %H:%M:%S")
                    local perm_num=$(stat -c "%a" "$SELECTED_PATH")
                    local perm_str=$(stat -c "%A" "$SELECTED_PATH")
                    local history_file="$BACKUP_DIR/backup_history.log"
                    
                    {
                        echo "- [$current_user - $current_time]"
                        echo "- Permission: $perm_num - $perm_str"
                        echo "- Location: $SELECTED_PATH"
                        echo "--------------------------------------------------"
                    } >> "$history_file"
                    
                    whiptail --msgbox "Đã tạo bản sao lưu thành công tại:\n$backup_file" 10 70
                else
                    whiptail --msgbox "Lỗi: Không thể tạo file nén backup!" 10 50
                fi
            fi
            ;;
        2)
            local history_file="$BACKUP_DIR/backup_history.log"
            if [ -f "$history_file" ] && [ -s "$history_file" ]; then
                whiptail --title "DANH SÁCH BACKUP" --scrolltext --textbox "$history_file" 22 70
            else
                whiptail --msgbox "Chưa có bản backup nào!" 10 50
            fi
            ;;
        3)
            local files=("$BACKUP_DIR"/*.tar.gz)
            if [ ! -e "${files[0]}" ]; then
                whiptail --msgbox "Không có bản backup nào để khôi phục!" 10 50
                return
            fi
            
            local menu_items=()
            for f in "${files[@]}"; do
                local fname=$(basename "$f")
                local fsize=$(du -h "$f" | cut -f1)
                menu_items+=("$fname" "$fsize")
            done
            
            local selected_bkp
            selected_bkp=$(whiptail --title "RESTORE FILE" --menu "Chọn file để khôi phục đè:" 20 75 10 "${menu_items[@]}" 3>&1 1>&2 2>&3)
            
            if [ -n "$selected_bkp" ]; then
                if whiptail --title "CẢNH BÁO GHI ĐÈ" --yesno "DỮ LIỆU SẼ GHI ĐÈ TRỰC TIẾP LÊN VỊ TRÍ GỐC.\nBạn có chắc chắn muốn khôi phục bản backup này không?" 10 70; then
                    while IFS= read -r p; do
                        [ -n "$p" ] && echo "$p" >> "$DIR/.self_change_marker" 2>/dev/null
                    done < <(sudo tar -tzPf "$BACKUP_DIR/$selected_bkp" 2>/dev/null)

                    if sudo tar -xzPf "$BACKUP_DIR/$selected_bkp" 2>/dev/null; then
                        whiptail --msgbox "ĐÃ KHÔI PHỤC VÀ GHI ĐÈ THÀNH CÔNG!" 10 50
                    else
                        whiptail --msgbox "Lỗi: Khôi phục thất bại!" 10 50
                    fi
                fi
            fi
            ;;
    esac
}
