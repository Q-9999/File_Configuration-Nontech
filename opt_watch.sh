#!/bin/bash
# Lưu tại: ~/Project_OSG/opt_watch.sh

STATE_DB="$DIR/.state.db"
WATCH_PID_FILE="$DIR/.watch.pid"
WATCH_ERR_LOG="$DIR/.watch_error.log"
# Ghi đè log xóa file thẳng vào permission_audit.log để xem chung trong Tool
DELETED_LOG="$DIR/permission_audit.log"
SELF_CHANGE_MARKER="$DIR/.self_change_marker"

WATCH_EXCLUDE_REGEX='(^|/)(\.git|backups|\.state\.db(\.tmp)?|\.watch\.pid|\.watch_error\.log|permission_audit\.log|deleted_files\.log|\.self_change_marker(\.tmp)?)(/|$)'
WATCH_INOTIFY_EXCLUDE='/(\.git|backups)(/|$)|/\.state\.db(\.tmp)?$|/\.watch\.pid$|/\.watch_error\.log$|/permission_audit\.log$|/deleted_files\.log$|/\.self_change_marker(\.tmp)?$'

build_state_snapshot() {
    : > "$STATE_DB"
    while IFS= read -r -d '' f; do
        [[ "$f" =~ $WATCH_EXCLUDE_REGEX ]] && continue
        local info num str usr grp
        # Đổi thành stat thông thường, tránh treo sudo
        info=$(stat -c "%a|%A|%U|%G" "$f" 2>/dev/null)
        [ -z "$info" ] && continue
        IFS='|' read -r num str usr grp <<< "$info"
        printf '%s\t%s\t%s\t%s\t%s\n' "$f" "$num" "$str" "$usr" "$grp" >> "$STATE_DB"
    done < <(find "$DIR" -mindepth 1 \( -name ".git" -o -name "backups" \) -prune -o -print0 2>/dev/null)
}

get_state_line() {
    local path="$1"
    awk -F'\t' -v p="$path" '$1==p{print; exit}' "$STATE_DB" 2>/dev/null
}

update_state_line() {
    local path="$1" num="$2" str="$3" usr="$4" grp="$5"
    local tmp="${STATE_DB}.tmp"
    awk -F'\t' -v p="$path" '$1!=p' "$STATE_DB" > "$tmp" 2>/dev/null
    printf '%s\t%s\t%s\t%s\t%s\n' "$path" "$num" "$str" "$usr" "$grp" >> "$tmp"
    mv "$tmp" "$STATE_DB"
}

remove_state_line() {
    local path="$1"
    local tmp="${STATE_DB}.tmp"
    awk -F'\t' -v p="$path" '$1!=p' "$STATE_DB" > "$tmp" 2>/dev/null
    mv "$tmp" "$STATE_DB"
}

consume_self_marker() {
    local path="$1"
    [ -f "$SELF_CHANGE_MARKER" ] || return 1
    grep -qxF "$path" "$SELF_CHANGE_MARKER" 2>/dev/null || return 1
    local tmp="${SELF_CHANGE_MARKER}.tmp"
    awk -v p="$path" '$0==p && !d{d=1; next} {print}' "$SELF_CHANGE_MARKER" > "$tmp" 2>/dev/null
    mv "$tmp" "$SELF_CHANGE_MARKER"
    return 0
}

log_external_perm_change() {
    local target="$1" old_num="$2" old_str="$3"
    local new_num new_str new_user new_group current_time
    new_num=$(stat -c "%a" "$target" 2>/dev/null)
    new_str=$(stat -c "%A" "$target" 2>/dev/null)
    new_user=$(stat -c "%U" "$target" 2>/dev/null)
    new_group=$(stat -c "%G" "$target" 2>/dev/null)
    current_time=$(date +"%d/%m/%Y %H:%M:%S")

    {
        echo "[HỆ THỐNG PHÁT HIỆN - $current_time] (Đổi quyền qua CLI, ngoài tool)"
        echo "- Old permission: $old_num - $old_str"
        echo "- New permission: $new_num - $new_str"
        echo "- Owner: $new_user"
        echo "- Group: $new_group"
        echo "- Location: $target"
        echo "--------------------------------------------------"
    } >> "$DIR/permission_audit.log"
}

log_file_deletion() {
    local target="$1" old_num="$2" old_str="$3" old_user="$4" old_group="$5"
    local current_time base_name has_backup
    current_time=$(date +"%d/%m/%Y %H:%M:%S")
    base_name=$(basename "$target")

    has_backup="Không"
    compgen -G "$BACKUP_DIR/${base_name}_*.tar.gz" > /dev/null 2>&1 && has_backup="Có"

    {
        echo "[PHÁT HIỆN XÓA QUA CLI - $current_time]"
        echo "- Permission trước khi xóa: $old_num - $old_str"
        echo "- Owner/Group: $old_user:$old_group"
        echo "- Location: $target"
        echo "- Có bản Backup phù hợp: $has_backup"
        echo "--------------------------------------------------"
    } >> "$DELETED_LOG"
}

log_content_change() {
    local target="$1"
    local current_time=$(date +"%d/%m/%Y %H:%M:%S")

    {
        echo "[HỆ THỐNG PHÁT HIỆN - $current_time] (Thay đổi NỘI DUNG file)"
        echo "- Location: $target"
        echo "--------------------------------------------------"
    } >> "$DIR/permission_audit.log"
}

watch_events_loop() {
    inotifywait -m -r -e attrib,delete,moved_from,create,moved_to,close_write \
        --exclude "$WATCH_INOTIFY_EXCLUDE" \
        --format '%w%f|%e' "$DIR" |
    while IFS='|' read -r fullpath events; do
        [[ "$fullpath" =~ $WATCH_EXCLUDE_REGEX ]] && continue

        if [[ "$events" == *CLOSE_WRITE* ]]; then
            if [[ ! "$fullpath" =~ (\.log|\.db|\.pid|\.tmp)$ ]]; then
                log_content_change "$fullpath"
            fi
        elif [[ "$events" == *DELETE* || "$events" == *MOVED_FROM* ]]; then
            local old_line
            old_line=$(get_state_line "$fullpath")
            if [ -n "$old_line" ]; then
                local o_num o_str o_user o_group
                IFS=$'\t' read -r _ o_num o_str o_user o_group <<< "$old_line"
                if ! consume_self_marker "$fullpath"; then
                    log_file_deletion "$fullpath" "$o_num" "$o_str" "$o_user" "$o_group"
                fi
                remove_state_line "$fullpath"
            fi
        elif [[ "$events" == *CREATE* || "$events" == *MOVED_TO* ]]; then
            if test -e "$fullpath"; then
                consume_self_marker "$fullpath" > /dev/null
                local info n s u g
                info=$(stat -c "%a|%A|%U|%G" "$fullpath" 2>/dev/null)
                if [ -n "$info" ]; then
                    IFS='|' read -r n s u g <<< "$info"
                    update_state_line "$fullpath" "$n" "$s" "$u" "$g"
                fi
            fi
        elif [[ "$events" == *ATTRIB* ]]; then
            if test -e "$fullpath"; then
                local is_self="no"
                consume_self_marker "$fullpath" && is_self="yes"

                local old_line cur_info cur_num cur_str cur_user cur_group
                old_line=$(get_state_line "$fullpath")
                cur_info=$(stat -c "%a|%A|%U|%G" "$fullpath" 2>/dev/null)
                [ -z "$cur_info" ] && continue
                IFS='|' read -r cur_num cur_str cur_user cur_group <<< "$cur_info"

                if [ "$is_self" == "no" ]; then
                    if [ -n "$old_line" ]; then
                        local o_num o_str o_user o_group
                        IFS=$'\t' read -r _ o_num o_str o_user o_group <<< "$old_line"
                        if [ "$cur_num" != "$o_num" ] || [ "$cur_user" != "$o_user" ] || [ "$cur_group" != "$o_group" ]; then
                            log_external_perm_change "$fullpath" "$o_num" "$o_str"
                        fi
                    else
                        # File mới chưa lưu DB, cho phép ghi log luôn tránh sót
                        log_external_perm_change "$fullpath" "Không rõ" "(File Mới)"
                    fi
                fi
                update_state_line "$fullpath" "$cur_num" "$cur_str" "$cur_user" "$cur_group"
            fi
        fi
    done
}

is_watch_running() {
    [ -f "$WATCH_PID_FILE" ] && kill -0 "$(cat "$WATCH_PID_FILE" 2>/dev/null)" 2>/dev/null
}

start_watch_daemon() {
    if ! command -v inotifywait &> /dev/null; then
        whiptail --title "THIẾU CÔNG CỤ" --msgbox "Cần cài đặt inotify-tools.\nChạy: sudo apt install inotify-tools" 10 55
        return
    fi

    if is_watch_running; then
        whiptail --msgbox "Giám sát Real-time đang chạy rồi (PID: $(cat "$WATCH_PID_FILE"))." 10 50
        return
    fi

    whiptail --infobox "Đang khởi tạo dữ liệu giám sát ban đầu...\nVui lòng đợi." 9 60
    build_state_snapshot

    # Reset cache "Tool thao tác" để tránh lỗi không bắt được file
    : > "$SELF_CHANGE_MARKER"

    : > "$WATCH_ERR_LOG"
    ( watch_events_loop ) &>"$WATCH_ERR_LOG" &
    local pid=$!
    echo "$pid" > "$WATCH_PID_FILE"
    disown

    sleep 1
    if ! kill -0 "$pid" 2>/dev/null; then
        rm -f "$WATCH_PID_FILE"
        local err_detail
        err_detail=$(cat "$WATCH_ERR_LOG" 2>/dev/null)
        whiptail --title "LỖI GIÁM SÁT" --msgbox "Không thể khởi động giám sát Real-time.\n\nChi tiết lỗi:\n${err_detail:-Không rõ nguyên nhân.}" 14 70
        return
    fi

    whiptail --msgbox "Đã bật giám sát Real-time.\n\nTừ giờ nếu chmod/chown/rm hoặc CHỈNH SỬA FILE ngoài tool, hệ thống sẽ tự động ghi vào Log và chạy ngầm vĩnh viễn." 12 65
}

stop_watch_daemon() {
    local pid
    if [ -f "$WATCH_PID_FILE" ]; then
        pid=$(cat "$WATCH_PID_FILE" 2>/dev/null)
        if [ -n "$pid" ] && kill -0 "$pid" 2>/dev/null; then
            pkill -P "$pid" 2>/dev/null
            kill "$pid" 2>/dev/null
            rm -f "$WATCH_PID_FILE"
            return 0
        fi
        rm -f "$WATCH_PID_FILE"
    fi
    return 1
}

menu_watch_toggle() {
    if is_watch_running; then
        if whiptail --title "GIÁM SÁT REAL-TIME" --yesno "Đang BẬT (PID: $(cat "$WATCH_PID_FILE")).\nBạn có muốn TẮT giám sát không?" 10 55; then
            if stop_watch_daemon; then
                whiptail --msgbox "Đã tắt giám sát Real-time." 10 40
            fi
        fi
    else
        if whiptail --title "GIÁM SÁT REAL-TIME" --yesno "Đang TẮT.\nBạn có muốn BẬT giám sát Real-time không?\n(Tự động theo dõi chỉnh sửa, đổi quyền, xóa qua CLI)" 11 65; then
            start_watch_daemon
        fi
    fi
}
