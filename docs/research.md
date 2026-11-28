# Vaultwarden Storage, Database, Backup and Admin Token Research

## 1. Overview

Vaultwarden is an unofficial Bitwarden-compatible server implementation written in Rust. It provides a self-hosted password management service that supports compatible Bitwarden clients.

This research documents Vaultwarden's data storage structure, supported database backends, backup requirements, and Admin Token security.

Official Repository: https://github.com/dani-garcia/vaultwarden

## 2. Vaultwarden Storage Structure

By default, Vaultwarden stores application data in a directory named `data`.

The data directory location can be changed using the `DATA_FOLDER` environment variable.

In this project, the persistent data directory is:

```text
/opt/vaultwarden/data
```

It is mounted into the Vaultwarden container at:

```text
/data
```

### Important Data Files and Directories

| File / Directory | Purpose | Backup Required |
|---|---|---|
| `db.sqlite3` | Main SQLite database containing vault data and application metadata | Yes |
| `db.sqlite3-wal` | SQLite Write-Ahead Log file | Depends on backup method |
| `db.sqlite3-shm` | SQLite shared-memory file | No |
| `rsa_key.pem` | RSA private key used for authentication token signing | Yes |
| `attachments/` | Stores uploaded file attachments | Yes |
| `sends/` | Stores Bitwarden Send files | Yes |
| `config.json` | Stores Admin Panel configuration when applicable | Yes |
| `icon_cache/` | Cached website icons | Optional |

The SQLite database stores most important application data, including vault entries, user information, organizations, and device metadata.

Attachments and Send files are stored separately in the filesystem and must also be included in a complete backup.

Source: https://github.com/dani-garcia/vaultwarden/wiki/Backing-up-your-vault

## 3. Database Backend

Vaultwarden supports multiple database backends:

- SQLite
- MySQL / MariaDB
- PostgreSQL

### SQLite

SQLite is the default and commonly used database backend.

It stores the database in a single file:

```text
db.sqlite3
```

Advantages:

- Simple configuration.
- No separate database server required.
- Suitable for lightweight self-hosted deployments.

### MySQL / MariaDB and PostgreSQL

These database backends use an external database service.

When using MySQL or PostgreSQL, the database must be backed up separately using an appropriate database dump procedure. The application data directory must also be backed up.

### Database Used in This Project

This deployment uses SQLite.

Verified database location:

```text
/opt/vaultwarden/data/db.sqlite3
```

The database was inspected using SQLite3:

```bash
sudo sqlite3 /opt/vaultwarden/data/db.sqlite3 ".tables"
```

The database contains application tables such as:

- users
- ciphers
- folders
- attachments
- devices
- organizations
- twofactor

Source: https://github.com/dani-garcia/vaultwarden/wiki/Backing-up-your-vault

## 4. Backup Requirements

Vaultwarden data should be backed up regularly using an automated process.

A complete backup should include:

1. SQLite database.
2. RSA key files.
3. File attachments.
4. Send files.
5. Application configuration files.
6. Other required application data.

### SQLite Database Backup

Vaultwarden's official documentation recommends using SQLite's Online Backup API through the `.backup` command when the database is actively in use.

Example:

```bash
sqlite3 /opt/vaultwarden/data/db.sqlite3 \
  ".backup '/path/to/backups/db-backup.sqlite3'"
```

This method creates a consistent database backup without requiring a direct copy of an active SQLite database file.

### Backup Security

Vault backups contain sensitive password-manager information.

Recommended precautions:

- Restrict access to backup files.
- Encrypt backups before storing them remotely.
- Keep at least one backup copy separate from the primary server.
- Perform periodic restore tests.
- Never commit backup files containing sensitive data to Git.

Source: https://github.com/dani-garcia/vaultwarden/wiki/Backing-up-your-vault

## 5. Admin Token

The Vaultwarden Admin Panel is available through:

```text
https://vaultwarden.local/admin
```

The Admin Token is an authentication secret used to protect access to the administrative interface.

The Admin Panel allows an administrator to:

- Configure Vaultwarden settings.
- View registered users and organizations.
- Manage user-related settings.
- Access diagnostics information.
- Manage certain administrative operations.

The Admin Token must remain confidential because anyone possessing a valid token can authenticate to the Admin Panel.

### Admin Token Configuration in This Project

A random token was generated using OpenSSL and stored in:

```text
secrets/admin-token.vars
```

File permissions were restricted:

```bash
chmod 600 secrets/admin-token.vars
```

The Nomad job references the token through a variable:

```hcl
variable "admin_token" {
  type = string
}
```

The token is passed to Vaultwarden through the `ADMIN_TOKEN` environment variable.

The secret value is not hardcoded in the Nomad job source file.

**Security note:** The current deployment reports a warning because the configured Admin Token is plain text. Vaultwarden recommends using an Argon2id PHC hash instead of storing the raw token.

Production deployments should use secure secret management and protect the Nomad state and job data accordingly.

Source: https://github.com/dani-garcia/vaultwarden/wiki/Enabling-admin-page

## 6. Project Implementation Summary

| Research Area | Project Implementation |
|---|---|
| Persistent storage | Nomad host volume |
| Data directory | `/opt/vaultwarden/data` |
| Database backend | SQLite |
| Database file | `db.sqlite3` |
| Backup method | SQLite `.backup` API |
| Backup archive | Compressed TAR.GZ |
| Restore destination | `/opt/vaultwarden/restore-data` |
| Admin authentication | Admin Token |
| Secret file | `secrets/admin-token.vars` |

## 7. References

1. Vaultwarden Official Repository: https://github.com/dani-garcia/vaultwarden
2. Vaultwarden — Backing up your vault: https://github.com/dani-garcia/vaultwarden/wiki/Backing-up-your-vault
3. Vaultwarden — Enabling admin page: https://github.com/dani-garcia/vaultwarden/wiki/Enabling-admin-page
4. SQLite Online Backup API: https://www.sqlite.org/backup.html

---

*This document is prepared for Springer Capital Assignment #3. It combines official Vaultwarden documentation with the configuration and implementation details observed in this project.*