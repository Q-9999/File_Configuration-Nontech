#!/bin/bash
# Lưu tại: ~/Project_OSG/mod_perm.sh

log_changes() {
    local target="$1"
    local old_num="$2"
    local old_str="$3"
    local old_user="$4"
    local old_group="$5"
    
    # Ẩn mọi lỗi có thể xì ra CLI bằng 2>/dev/null
    local new_num=$(sudo stat -c "%a" "$target" 2>/dev/null)
    local new_str=$(sudo stat -c "%A" "$target" 2>/dev/null)
    local new_user=$(sudo stat -c "%U" "$target" 2>/dev/null)
    local new_group=$(sudo stat -c "%G" "$target" 2>/dev/null)
    
    local current_user=$(whoami)
    local current_time=$(date +"%d/%m/%Y %H:%M:%S")
    local log_file="$DIR/permission_audit.log"
    
    {
        echo "[$current_user - $current_time]"
        echo "- Old permission: $old_num - $old_str"
        echo "- New permission: $new_num - $new_str"
        echo "- Owner: $new_user"
        echo "- Group: $new_group"
        echo "- Location: $target"
        echo "--------------------------------------------------"
    } >> "$log_file"
}

view_permission() {
    select_target_path
    local target_path="$SELECTED_PATH"
    
    if [ -z "$target_path" ]; then return; fi

    # --- FIX: bắt lỗi thật của sudo/test thay vì nuốt mất nó ---
    # Trước đây "sudo test -e" fail (ví dụ do sudo hết cache, cần nhập lại
    # mật khẩu) sẽ luôn rơi vào thông báo chung chung "không tồn tại" rồi
    # return, khiến người dùng tưởng màn hình bị "quay về main" vô cớ.
    local test_err
    test_err=$(sudo test -e "$target_path" 2>&1)
    if [ $? -ne 0 ]; then
        whiptail --title "LỖI" --msgbox -- "Không thể truy cập:\n$target_path\n\nChi tiết: ${test_err:-Không có phản hồi từ sudo (có thể do phiên sudo đã hết hạn hoặc bị hỏi mật khẩu nhưng không nhận được input trong lúc whiptail đang hiển thị)}" 14 70
        return
    fi

    # Lấy thông tin, đồng thời bắt lỗi thay vì chỉ 2>/dev/null cho im lặng
    local stat_err
    stat_err=$(sudo stat -c "%y|%a|%A" "$target_path" 2>&1)
    if [ $? -ne 0 ]; then
        whiptail --title "LỖI" --msgbox -- "Không lấy được thông tin quyền hạn:\n$target_path\n\nChi tiết: $stat_err" 14 70
        return
    fi

    local file_time perm_num perm_str
    IFS='|' read -r file_time perm_num perm_str <<< "$stat_err"
    file_time=$(cut -d'.' -f1 <<< "$file_time")

    # Gộp toàn bộ nội dung vào một biến duy nhất (Không dùng file tạm nữa)
    # --- FIX GỐC CỦA LỖI ---
    # Chuỗi này TRƯỚC ĐÂY bắt đầu bằng ký tự "-" (bullet "- ["). whiptail dùng
    # popt để parse tham số dòng lệnh: nếu argument truyền cho --msgbox bắt đầu
    # bằng "-", nó hiểu nhầm thành một option không xác định -> in ra
    # "unknown option" thẳng ra terminal và THOÁT NGAY, không mở hộp thoại nào
    # cả -> hàm return -> quay lại menu chính, y hệt như bug bạn gặp.
    # Cách sửa: (1) không để ký tự đầu tiên của chuỗi là "-", và (2) luôn
    # thêm "--" trước tham số text để chặn whiptail hiểu nhầm option.
    local display_info=" - [Ngày tạo/sửa - $file_time]
 - Permission: $perm_num - $perm_str
 - Location: $target_path"

    # Đọc trực tiếp biến lên msgbox (dùng "--" để chặn whiptail hiểu nhầm option)
    whiptail --title "THÔNG TIN QUYỀN HẠN" --msgbox -- "$display_info" 12 70
}

edit_permission() {
    select_target_path
    local target_path="$SELECTED_PATH"
    
    if [ -z "$target_path" ]; then return; fi
    
    if ! sudo test -e "$target_path"; then 
        whiptail --msgbox "Lỗi: File/Thư mục không tồn tại hoặc sai đường dẫn!" 10 50
        return
    fi
    
    local o_num=$(sudo stat -c "%a" "$target_path" 2>/dev/null)
    local o_str=$(sudo stat -c "%A" "$target_path" 2>/dev/null)
    local o_user=$(sudo stat -c "%U" "$target_path" 2>/dev/null)
    local o_group=$(sudo stat -c "%G" "$target_path" 2>/dev/null)

    local edit_choice
    edit_choice=$(whiptail --title "CHỈNH SỬA QUYỀN HẠN" --menu "Chọn thao tác:" 15 60 3 \
        "1" "Đổi quyền (Owner/Group/User - VD: 644)" \
        "2" "Thay đổi Owner/Group (VD: root:root)" \
        "3" "Bật/Tắt SUID" 3>&1 1>&2 2>&3)

    case $edit_choice in
        1)
            local new_perm=$(whiptail --inputbox "Nhập quyền số mới (VD: 644):" 10 50 3>&1 1>&2 2>&3)
            if [ -n "$new_perm" ]; then
                # Đánh dấu "tự thay đổi" để mod_watch.sh (nếu đang bật) không
                # log trùng khi phát hiện sự kiện ATTRIB do chính lệnh này gây ra
                echo "$target_path" >> "$DIR/.self_change_marker" 2>/dev/null
                sudo chmod "$new_perm" "$target_path" 2>/dev/null
                if [ $? -eq 0 ]; then
                    log_changes "$target_path" "$o_num" "$o_str" "$o_user" "$o_group"
                    whiptail --msgbox "Đã cập nhật quyền và ghi Log thành công!" 10 40
                else
                    whiptail --msgbox "Lỗi: Không thể đổi quyền (Thiếu đặc quyền)!" 10 50
                fi
            fi
            ;;
        2)
            local new_owner=$(whiptail --inputbox "Nhập Owner:Group mới (VD: admin:admin):" 10 50 3>&1 1>&2 2>&3)
            if [ -n "$new_owner" ]; then
                echo "$target_path" >> "$DIR/.self_change_marker" 2>/dev/null
                sudo chown "$new_owner" "$target_path" 2>/dev/null
                if [ $? -eq 0 ]; then
                    log_changes "$target_path" "$o_num" "$o_str" "$o_user" "$o_group"
                    whiptail --msgbox "Đã cập nhật Owner/Group và ghi Log thành công!" 10 40
                else
                    whiptail --msgbox "Lỗi: Không thể đổi Owner/Group!" 10 50
                fi
            fi
            ;;
        3)
            local sp_choice=$(whiptail --menu "Tùy chọn SUID:" 12 40 2 "a" "Thêm SUID (u+s)" "b" "Gỡ SUID (u-s)" 3>&1 1>&2 2>&3)
            if [ "$sp_choice" == "a" ]; then 
                echo "$target_path" >> "$DIR/.self_change_marker" 2>/dev/null
                sudo chmod u+s "$target_path" 2>/dev/null
                if [ $? -eq 0 ]; then
                    log_changes "$target_path" "$o_num" "$o_str" "$o_user" "$o_group"
                    whiptail --msgbox "Đã thêm SUID và ghi log." 10 40
                fi
            fi
            if [ "$sp_choice" == "b" ]; then 
                echo "$target_path" >> "$DIR/.self_change_marker" 2>/dev/null
                sudo chmod u-s "$target_path" 2>/dev/null
                if [ $? -eq 0 ]; then
                    log_changes "$target_path" "$o_num" "$o_str" "$o_user" "$o_group"
                    whiptail --msgbox "Đã gỡ SUID và ghi log." 10 40
                fi
            fi
            ;;
    esac
}
