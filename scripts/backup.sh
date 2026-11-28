#!/usr/bin/env bash
set -Eeuo pipefail

umask 077

PROJECT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
DATA_DIR="/opt/vaultwarden/data"
BACKUP_DIR="$PROJECT_DIR/backups"
TIMESTAMP="$(date +'%Y%m%d_%H%M%S')"
STAGING_DIR="$(mktemp -d)"
TEMP_ARCHIVE="$BACKUP_DIR/.vaultwarden-$TIMESTAMP.tmp"
FINAL_ARCHIVE="$BACKUP_DIR/vaultwarden-$TIMESTAMP.tar.gz"

cleanup() {
    rm -rf "$STAGING_DIR"
    rm -f "$TEMP_ARCHIVE"
}
trap cleanup EXIT

if [[ ! -f "$DATA_DIR/db.sqlite3" ]]; then
    echo "ERROR: Vaultwarden SQLite database not found."
    exit 1
fi

command -v sqlite3 >/dev/null || {
    echo "ERROR: sqlite3 is not installed."
    exit 1
}

command -v tar >/dev/null || {
    echo "ERROR: tar is not installed."
    exit 1
}

mkdir -p "$BACKUP_DIR"

# Copy application files, excluding SQLite database runtime files.
tar -C "$DATA_DIR" \
    --exclude='./db.sqlite3*' \
    -cf - . | tar -C "$STAGING_DIR" -xf -

# Create a consistent SQLite database backup.
sqlite3 "$DATA_DIR/db.sqlite3" ".backup '$STAGING_DIR/db.sqlite3'"

# Create compressed backup archive.
tar -czf "$TEMP_ARCHIVE" -C "$STAGING_DIR" .

mv "$TEMP_ARCHIVE" "$FINAL_ARCHIVE"

echo "Backup completed successfully."
echo "Backup file: $FINAL_ARCHIVE"
echo "Backup size: $(du -h "$FINAL_ARCHIVE" | cut -f1)"
