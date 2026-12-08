# OSG203 File Configuration

A Bash-based Linux file management and security utility with a terminal UI built using `whiptail`. It provides permission inspection and editing, security scanning, backup and restore operations, and optional real-time auditing of filesystem changes.

## Features

- View file and directory permissions
- Change file modes with numeric permissions such as `755` or `644`
- Change owner and group
- Add or remove SUID permissions
- Scan files and directories for unsafe write permissions (`777`, `o+w`)
- Automatically remediate unsafe permissions
- Create and restore `.tar.gz` backups
- View backup history and restore archives
- Monitor permission changes, file content changes, and deletions in real time
- Store permission and filesystem activity logs

## Requirements

- Linux
- Bash
- `sudo`
- `whiptail`
- `inotifywait` (optional, required for real-time monitoring)
- Standard tools including `tar`, `stat`, `find`, `chmod`, `chown`, and `awk`

On Debian/Ubuntu, install the optional dependencies with:

```bash
sudo apt update
sudo apt install whiptail inotify-tools
```

## Installation

Clone the repository:

```bash
git clone https://github.com/Q-9999/File_Configuration-Nontech.git
cd File_Configuration-Nontech
```

Make the scripts executable:

```bash
chmod +x *.sh
```

## Usage

Run the main menu:

```bash
bash main.sh
```

The application requests elevated privileges and opens a terminal menu with five options:

1. **View file permissions**  
2. **Edit file permissions**  
3. **Scan files**  
4. **Create backup or restore**  
5. **View or configure AutoLog**

Use the arrow keys to navigate and Enter to select an option.

## Backup and Restore

Backups are stored in the `backups/` directory and named using the original file or directory name and a timestamp:

```text
backups/<name>_<YYYYMMDD_HHMMSS>.tar.gz
```

A summary of created backups is written to:

```text
backups/backup_history.log
```

Restoring an archive extracts it to the original absolute paths recorded in the archive. Restore prompts include a warning because existing files may be overwritten.

## Security Scanning

The scanner checks the selected path recursively and reports items with other-write permissions. It can automatically change detected directories to `755` and detected files to `644` after confirmation.

This operation does not modify permissions outside the selected path.

## Real-Time Monitoring

Real-time AutoLog monitoring uses `inotifywait` to detect:

- Permission changes
- Owner or group changes
- File content changes
- File and directory deletions
- File creation and moves

Audit entries are appended to:

```text
permission_audit.log
```

The monitor creates temporary state and PID files in the project directory. Internal tool operations are marked to avoid duplicate audit entries.

## Project Structure

| File | Purpose |
|---|---|
| `main.sh` | Application entry point and main menu |
| `opt_common.sh` | Shared path selection helpers |
| `opt_perm.sh` | Permission viewing and editing |
| `opt_scan.sh` | Permission and write-access scanning |
| `opt_backup.sh` | Backup and restore features |
| `opt_watch.sh` | Real-time filesystem monitoring |
| `opt_autolog.sh` | Audit log viewing and monitoring controls |
| `permission_audit.log` | Recorded permission and filesystem changes |
| `Test1.sh`, `Test2.sh` | Sample shell test files |
| `MainTool.rar` | Included archive artifact |

## Logs and Generated Files

The application may create the following files and directories:

- `permission_audit.log` — filesystem and permission audit history
- `backups/` — compressed backup archives and backup history
- `.state.db` — real-time monitoring state
- `.watch.pid` — real-time monitor process ID
- `.watch_error.log` — real-time monitor errors
- `.self_change_marker` — markers for changes made by the tool itself

## Security Notes

- Administrative operations require `sudo`.
- Backup restore overwrites existing files at their original locations.
- Changing permissions, ownership, or SUID bits can affect system security and application behavior.
- Review the target path carefully before scanning, editing, or restoring.
- Real-time monitoring is intended for Linux systems supported by `inotifywait`.

## Language

This repository is primarily written in Bash/Shell and uses `whiptail` for its interactive terminal interface.