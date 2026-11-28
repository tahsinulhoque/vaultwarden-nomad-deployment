# Vaultwarden on HashiCorp Nomad

A self-hosted password manager deployment using **Vaultwarden**,
**HashiCorp Nomad**, **Docker**, **Nginx**, **SQLite**, and **Cron**.
This project demonstrates persistent storage, HTTPS access through a
reverse proxy, restricted registration, scheduled backups, and
restoration into a separate fresh Nomad allocation.

> **Project status:** Implementation and the documented verification
> steps are complete. The scheduled backup was tested through Cron, and
> a restored test vault entry was confirmed in the Bitwarden client.

------------------------------------------------------------------------

## Table of Contents

-   [Overview](#overview)
-   [Architecture](#architecture)
-   [Technology Stack](#technology-stack)
-   [Repository Structure](#repository-structure)
-   [Prerequisites](#prerequisites)
-   [Deployment Overview](#deployment-overview)
-   [Persistent Storage](#persistent-storage)
-   [HTTPS Reverse Proxy](#https-reverse-proxy)
-   [Security Configuration](#security-configuration)
-   [Backup Strategy](#backup-strategy)
-   [Restore Procedure](#restore-procedure)
-   [Verification and Test Results](#verification-and-test-results)
-   [Secrets Management](#secrets-management)
-   [Storage and Database Research](#storage-and-database-research)
-   [License and Internal Use](#license-and-internal-use)
-   [Limitations and Operational
    Notes](#limitations-and-operational-notes)

------------------------------------------------------------------------

## Overview

The goal of this assignment is to deploy Vaultwarden as a self-hosted
password manager on a single-node Nomad environment and demonstrate that
its data can be backed up and restored.

The implementation includes:

-   A primary Vaultwarden service managed by Nomad.
-   Persistent application data stored on a host volume.
-   HTTPS access through Nginx reverse proxy.
-   Registration and invitation restrictions.
-   Admin-panel access protected by an Admin Token.
-   SQLite-consistent backup archives.
-   Automated daily backup scheduling with Cron.
-   A separate restore instance using a fresh host volume.
-   A client-side check confirming that a test vault entry survives
    restoration.

## Architecture

``` text
                         Bitwarden Client
                                |
                         HTTPS / TLS
                                |
                         Nginx Reverse Proxy
                         /               \
                        /                 \
             vaultwarden.local     vaultwarden-restore.local
                     |                       |
              Nomad allocation        Nomad allocation
              vaultwarden             vaultwarden-restore
                     |                       |
              /opt/vaultwarden/data   /opt/vaultwarden/restore-final
                     |                       |
                 SQLite DB              Restored SQLite DB

              Cron (daily at 02:00)
                       |
                 scripts/backup.sh
                       |
                backups/*.tar.gz
                       |
                scripts/restore.sh
```

The primary and restore services are separate Nomad jobs/allocations.
The restore job uses a distinct host volume so that the restore
demonstration does not overwrite the primary instance's data.

## Technology Stack

  Component         Purpose
  ----------------- ----------------------------------------------
  Vaultwarden       Self-hosted Bitwarden-compatible server
  HashiCorp Nomad   Workload scheduling and lifecycle management
  Docker            Container runtime
  Nginx             HTTPS reverse proxy
  SQLite            Application database
  OpenSSL           Local TLS certificate and secret generation
  Cron              Scheduled backup execution
  Bash              Backup and restore automation
  Ubuntu on WSL2    Development and test environment

## Repository Structure

``` text
vaultwarden-nomad-deployment/
├── nomad/
│   ├── vaultwarden.nomad
│   └── vaultwarden-restore.nomad
├── scripts/
│   ├── backup.sh
│   └── restore.sh
├── docs/
│   ├── research.md
│   ├── security.md
│   └── license.md
├── secrets/
│   └── admin-token.vars        # Local only; ignored by Git
├── backups/                    # Generated backup archives
├── logs/                       # Backup logs
├── screenshots/                # Assignment evidence
├── .gitignore
└── README.md
```

The exact set of files in the working copy may vary. Do not commit local
secrets, generated private keys, or backup archives containing real
vault data.

## Prerequisites

-   Ubuntu environment (the implementation was tested in Ubuntu on
    WSL2).
-   Nomad installed and configured as a single-node server/client.
-   Docker available to the Nomad client.
-   Nginx installed.
-   SQLite CLI available for database checks.
-   Cron service installed and running.
-   A local test domain mapped to `127.0.0.1` on the host and WSL
    environment.

The domains used in this implementation are:

-   `vaultwarden.local` --- primary instance.
-   `vaultwarden-restore.local` --- restored instance.

The TLS certificates used for these local domains are self-signed. A
browser may therefore show a certificate warning unless the local
certificate is explicitly trusted.

## Deployment Overview

### 1. Primary Nomad deployment

The primary job is defined in:

``` text
nomad/vaultwarden.nomad
```

The job runs the Vaultwarden container and mounts the persistent host
volume:

``` text
/opt/vaultwarden/data
```

The Nomad host volume is named:

``` text
vaultwarden-data
```

Deploy or inspect the job with:

``` bash
nomad job validate nomad/vaultwarden.nomad
nomad job run nomad/vaultwarden.nomad
nomad job status vaultwarden
```

### 2. Restore Nomad deployment

The restore job is defined in:

``` text
nomad/vaultwarden-restore.nomad
```

It uses a separate host volume named:

``` text
vaultwarden-restore-final
```

mounted from:

``` text
/opt/vaultwarden/restore-final
```

The restore instance is exposed locally through
`vaultwarden-restore.local`. It is separate from the primary Vaultwarden
data directory.

Validate and deploy it with:

``` bash
nomad job validate nomad/vaultwarden-restore.nomad
nomad job run nomad/vaultwarden-restore.nomad
nomad job status vaultwarden-restore
```

> The host volume definitions are configured on the Nomad client in
> `/etc/nomad.d/nomad.hcl`. Adapt paths and host-volume configuration to
> your own Nomad environment before deployment.

## Persistent Storage

Vaultwarden stores its application data in its data directory. In this
implementation, the primary data directory is:

``` text
/opt/vaultwarden/data
```

The directory includes the SQLite database and other application data,
including cryptographic key material.

The directory is mounted into the container at `/data` through a Nomad
host volume. This keeps application data outside the container's
writable layer.

### Persistence test

The persistence test was performed by:

1.  Checking the user record count in the SQLite database.
2.  Restarting the primary Nomad job.
3.  Checking the database again.
4.  Confirming that the user record remained present.

The observed user count was `1` before and after the restart. This
demonstrated that the primary instance's data remained available across
the tested Nomad restart.

## HTTPS Reverse Proxy

Nginx provides HTTPS access to both local instances.

  Instance   Local hostname
  ---------- -------------------------------------
  Primary    `https://vaultwarden.local`
  Restored   `https://vaultwarden-restore.local`

The Nginx configuration terminates TLS and proxies requests to the
corresponding Nomad allocation's dynamic HTTP port.

The local TLS certificates were generated for development/testing. They
are self-signed and are not equivalent to a publicly trusted production
certificate.

When a Nomad allocation is replaced, its dynamic port can change. The
Nginx upstream must then be updated to the new allocation address and
port, followed by:

``` bash
sudo nginx -t
sudo systemctl reload nginx
```

The restored instance required this update after its Nomad allocation
changed. The endpoint subsequently returned `HTTP/1.1 200 OK`.

## Security Configuration

### Registration restrictions

The primary job sets:

``` hcl
SIGNUPS_ALLOWED     = "false"
INVITATIONS_ALLOWED = "false"
```

The API configuration was checked and returned:

``` json
"disableUserRegistration": true
```

This verified that public user registration was disabled at the server
configuration level.

### Admin panel

The Admin Token is supplied to the Nomad job through a variable rather
than being written as a literal token in the job file.

The admin route was checked without supplying the token and displayed an
authentication-key requirement. This verified that access to the Admin
Panel was protected.

### HTTPS

Client access is routed through the Nginx HTTPS endpoints. The local
environment uses self-signed certificates, so browser trust warnings may
occur.

More details are documented in:

``` text
docs/security.md
```

## Backup Strategy

The backup script is:

``` text
scripts/backup.sh
```

The script creates a compressed archive in:

``` text
backups/
```

It uses SQLite's online backup mechanism to create a consistent database
copy, then packages the database and required Vaultwarden data files
into a `.tar.gz` archive. The script also uses a restrictive
file-creation mask for generated backup files.

Run a manual backup:

``` bash
bash scripts/backup.sh
```

Backup output is redirected to:

``` text
logs/backup.log
```

### Automated schedule

Cron is configured to run the backup every day at 02:00:

``` cron
0 2 * * * /bin/bash /mnt/c/Users/DCL/Desktop/vaultwarden-nomad-deployment/scripts/backup.sh >> /mnt/c/Users/DCL/Desktop/vaultwarden-nomad-deployment/logs/backup.log 2>&1
```

This is the path used in the WSL working environment. Update it if the
repository is located elsewhere.

The Cron service was confirmed running. Automatic execution was tested
by temporarily scheduling the job every minute. A new archive was
created and the log reported `Backup completed successfully.` The
schedule was then restored to the daily 02:00 entry and checked with
`crontab -l`.

## Restore Procedure

The restore script is:

``` text
scripts/restore.sh
```

It validates the supplied archive, extracts it into a staging location,
checks the SQLite database integrity, and restores the data into the
configured restore directory.

Example:

``` bash
bash scripts/restore.sh backups/<backup-archive>.tar.gz
```

For the completed demonstration, the restore destination was:

``` text
/opt/vaultwarden/restore-final
```

The restore instance's Nomad host volume was configured to mount this
directory at `/data`.

### Restore validation

The restored database was checked using SQLite:

``` bash
sudo sqlite3 /opt/vaultwarden/restore-final/db.sqlite3 \
  "PRAGMA integrity_check; SELECT COUNT(*) FROM ciphers;"
```

The observed result was:

``` text
ok
1
```

This confirmed database integrity and the presence of one cipher record
in the restored database.

### Bitwarden client verification

A test vault entry was created in the primary instance:

  Field        Test value
  ------------ ---------------------------
  Entry name   `Assignment Restore Test`
  Username     `restore-test`

The backup was restored into the separate restore directory and served
by the restore Nomad instance. After correcting the Nginx upstream to
the new allocation port, the Bitwarden client connected to
`vaultwarden-restore.local` and displayed the `Assignment Restore Test`
entry.

This provided an end-to-end demonstration that the test entry was
included in the backup and was available in the restored instance.

> The test account and entry are for assignment verification only. Never
> use demonstration credentials as real credentials.

## Verification and Test Results

  --------------------------------------------------------------------------
  Requirement             Verification               Result
  ----------------------- -------------------------- -----------------------
  Nomad deployment        Nomad job status and       Passed
                          deployment health          

  Persistent storage      User record checked before Passed
                          and after Nomad restart    

  HTTPS reverse proxy     Local HTTPS endpoint       Passed
                          returned HTTP 200          

  Registration disabled   `/api/config` reported     Passed
                          registration disabled      

  Admin protection        Admin route required       Passed
                          authentication key         

  Manual backup           Backup archive created     Passed
                          successfully               

  Scheduled backup        Cron-triggered archive     Passed
                          creation and success log   
                          verified                   

  Backup integrity        SQLite                     Passed
                          `PRAGMA integrity_check`   
                          returned `ok`              

  Fresh restore           Restore directory mounted  Passed
                          by separate Nomad          
                          allocation                 

  Client-side restore     Test vault entry visible   Passed
                          in Bitwarden client on     
                          restore hostname           

  Secret exclusion        Local secrets directory    Verified
                          ignored by Git and not     
                          tracked in the checked     
                          repository state           

  License research        AGPL-3.0 implications      Completed
                          documented                 
  --------------------------------------------------------------------------

## Secrets Management

The Admin Token is stored locally in:

``` text
secrets/admin-token.vars
```

The file is excluded from Git using `.gitignore`. The Nomad job
references a variable instead of containing the token as a literal
value.

Example deployment pattern:

``` bash
nomad job run \
  -var-file=secrets/admin-token.vars \
  nomad/vaultwarden.nomad
```

Do not commit:

-   `secrets/admin-token.vars`
-   Admin Token values
-   Private TLS keys
-   Real Vaultwarden database files
-   Backup archives containing real user vault data

**Important security note:** A local variable file and Git ignore rules
are not a complete secrets-management system. Supplying a variable at
deployment time does not, by itself, guarantee that the value is absent
from Nomad server state, job metadata, logs, or backups. Protect Nomad
access and state storage accordingly. For production, use a dedicated
secrets-management solution and follow Vaultwarden's guidance for secure
Admin Token configuration.

## Storage and Database Research

Vaultwarden's data directory contains more than just the database. It
can include the database, attachments, cryptographic key material, and
other application data. A backup strategy must therefore protect the
complete data directory and create a consistent database backup.

This project uses SQLite. SQLite is straightforward to operate for a
single-node, small-scale deployment and avoids managing a separate
database service. Its suitability depends on workload, concurrency, and
operational requirements.

Other database backends such as MariaDB/MySQL and PostgreSQL may be
considered when deployment scale or operational requirements justify a
separate database service.

The Admin Token protects access to the administrative interface. It
should be treated as a secret and must not be committed to source
control.

Further research is available in:

``` text
docs/research.md
```

## License and Internal Use

Vaultwarden is distributed under the **GNU Affero General Public License
v3.0 (AGPL-3.0)**. Review the upstream project's license and notices
before modifying or redistributing it.

AGPL-3.0 includes obligations that can apply when users interact with a
modified version over a network. Internal deployment does not
automatically remove all license obligations. Whether a particular
deployment or modification triggers specific obligations depends on the
facts and should be assessed using the license text and appropriate
legal advice.

Project notes:

``` text
docs/license.md
```

This repository's own license and the licenses of its
scripts/configuration should be stated separately if the repository
distributes original code beyond configuration and deployment materials.
Do not imply that this repository changes Vaultwarden's upstream
license.

## Limitations and Operational Notes

-   This implementation was tested in a local Ubuntu/WSL2 environment,
    not as a production-hardened public service.
-   Local TLS uses self-signed certificates.
-   Nomad uses a single-node setup. The test environment displayed
    warnings that mTLS was not configured and bootstrap mode was
    enabled. Do not treat this configuration as production-secure.
-   The Nginx upstream must be updated when a Nomad allocation's dynamic
    port changes, unless a stable service-discovery mechanism is
    configured.
-   Cron paths are environment-specific and must be updated if the
    repository location changes.
-   Backups contain sensitive password-manager data. Store them with
    strict filesystem permissions, protect the host, and test recovery
    regularly.
-   The local Admin Token variable file is not a substitute for a
    production secrets manager.
-   The test vault entry is demonstration data only.

------------------------------------------------------------------------

## References

-   [Vaultwarden GitHub
    repository](https://github.com/dani-garcia/vaultwarden)
-   [Vaultwarden Wiki](https://github.com/dani-garcia/vaultwarden/wiki)
-   [HashiCorp Nomad
    Documentation](https://developer.hashicorp.com/nomad/docs)
-   [Nginx Documentation](https://nginx.org/en/docs/)
-   [SQLite Online Backup API](https://www.sqlite.org/backup.html)
-   [GNU AGPL-3.0 License](https://www.gnu.org/licenses/agpl-3.0.html)

------------------------------------------------------------------------

## Author

**Project:** Vaultwarden --- Self-Hosted Password Manager on Nomad\
**Environment:** Ubuntu on WSL2\
**Purpose:** Assignment implementation and demonstration
