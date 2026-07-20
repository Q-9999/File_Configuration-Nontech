#!/bin/bash
# Lưu tại: ~/Project_OSG/opt_common.sh

select_target_path() {
    SELECTED_PATH=""
    
    if ! command -v whiptail &> /dev/null; then
        echo "Cần cài đặt whiptail. Chạy: sudo apt install whiptail"
        exit 1
    fi

    local path_method
    path_method=$(whiptail --title "CHỌN FILE/FOLDER" --menu "Chọn phương thức:" 15 60 2 \
        "1" "Danh sách các file" \
        "2" "Nhập đường dẫn thủ công" 3>&1 1>&2 2>&3)

    if [ -z "$path_method" ]; then return; fi

    if [ "$path_method" == "1" ]; then
        local items=()
        mapfile -t items < <(ls -1 "$DIR")
        
        if [ ${#items[@]} -eq 0 ]; then
            whiptail --title "LỖI" --msgbox "Không tìm thấy dữ liệu!" 10 40
            return
        fi

        local menu_items=()
        for i in "${!items[@]}"; do
            menu_items+=("$((i+1))" "${items[$i]}")
        done

        local item_id
        item_id=$(whiptail --title "DANH SÁCH CÁC FILE" --menu "Sử dụng phím mũi tên để chọn:" 20 60 10 "${menu_items[@]}" 3>&1 1>&2 2>&3)

        if [ -n "$item_id" ]; then
            SELECTED_PATH="$DIR/${items[$((item_id-1))]}"
        fi
    elif [ "$path_method" == "2" ]; then
        SELECTED_PATH=$(whiptail --title "NHẬP ĐƯỜNG DẪN THỦ CÔNG" --inputbox "Nhập đường dẫn tuyệt đối:" 10 60 3>&1 1>&2 2>&3)
    fi
}
