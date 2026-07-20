#!/bin/bash
# Lưu tại: ~/Project_OSG/mod_scan.sh

scan_security() {
    select_target_path
    local scan_dir="$SELECTED_PATH"
    if [ -z "$scan_dir" ] || [ ! -e "$scan_dir" ]; then return; fi

    local danger_items=()
    local report_file="/tmp/scan_danger_report.txt"
    echo -e "CÁC FILE/FOLDER NGUY HIỂM (Quyền 777 hoặc o+w):\n" > "$report_file"
    
    while IFS= read -r line; do
        if [ -n "$line" ]; then
            stat -c "Nguy hiểm: %n (Quyền: %a)" "$line" >> "$report_file"
            danger_items+=("$line")
        fi
    done < <(find "$scan_dir" -perm -0002 2>/dev/null)

    if [ ${#danger_items[@]} -eq 0 ]; then
        whiptail --msgbox "An toàn. Không phát hiện file nguy hiểm." 10 50
        rm -f "$report_file"
        return
    fi

    # Dùng textbox cho an toàn để tránh chuỗi quá dài làm hỏng màn hình
    whiptail --title "CẢNH BÁO RỦI RO" --scrolltext --textbox "$report_file" 20 70

    if whiptail --title "XỬ LÝ" --yesno "Bạn có muốn hệ thống tự động khắc phục (Ép file -> 644, Folder -> 755) không?" 10 60; then
        local fix_log="Kết quả khắc phục:\n"
        for item in "${danger_items[@]}"; do
            local o_num o_str o_user o_group
            o_num=$(sudo stat -c "%a" "$item" 2>/dev/null)
            o_str=$(sudo stat -c "%A" "$item" 2>/dev/null)
            o_user=$(sudo stat -c "%U" "$item" 2>/dev/null)
            o_group=$(sudo stat -c "%G" "$item" 2>/dev/null)
            # Đánh dấu "tự thay đổi" để mod_watch.sh (nếu đang bật) không
            # log trùng khi phát hiện sự kiện ATTRIB do chmod dưới đây gây ra
            echo "$item" >> "$DIR/.self_change_marker" 2>/dev/null
            if [ -d "$item" ]; then
                sudo chmod 755 "$item"
                fix_log+="Sửa thư mục $item -> 755\n"
                log_changes "$item" "$o_num" "$o_str" "$o_user" "$o_group"
            elif [ -f "$item" ]; then
                sudo chmod 644 "$item"
                fix_log+="Sửa file $item -> 644\n"
                log_changes "$item" "$o_num" "$o_str" "$o_user" "$o_group"
            fi
        done
        echo -e "$fix_log" > /tmp/scan_fix.txt
        whiptail --title "ĐÃ KHẮC PHỤC" --scrolltext --textbox /tmp/scan_fix.txt 20 70
        rm -f /tmp/scan_fix.txt
    fi
    rm -f "$report_file"
}
