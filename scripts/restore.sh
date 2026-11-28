
#!/usr/bin/env bash
set -Eeuo pipefail

BACKUP_FILE="${1:-}"
RESTORE_DIR="/opt/vaultwarden/restore-final"
STAGING_DIR="$(mktemp -d)"

cleanup() {
    rm -rf "$STAGING_DIR"
}
trap cleanup EXIT

if [[ -z "$BACKUP_FILE" || ! -f "$BACKUP_FILE" ]]; then
    echo "Usage: $0 <backup-file.tar.gz>"
    exit 1
fi

if [[ -n "$(find "$RESTORE_DIR" -mindepth 1 -maxdepth 1 -print -quit)" ]]; then
    echo "ERROR: Restore directory is not empty."
    exit 1
fi

tar -tzf "$BACKUP_FILE" >/dev/null

tar -xzf "$BACKUP_FILE" -C "$STAGING_DIR"

if [[ ! -f "$STAGING_DIR/db.sqlite3" ]]; then
    echo "ERROR: SQLite database missing from backup."
    exit 1
fi

sqlite3 "$STAGING_DIR/db.sqlite3" "PRAGMA integrity_check;" |
    grep -qx "ok" || {
        echo "ERROR: SQLite database integrity check failed."
        exit 1
    }

sudo cp -a "$STAGING_DIR/." "$RESTORE_DIR/"

echo "Restore completed successfully."
echo "Restored location: $RESTORE_DIR"
