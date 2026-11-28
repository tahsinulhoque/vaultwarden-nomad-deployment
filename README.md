# Vaultwarden --- Self-Hosted Password Manager on HashiCorp Nomad

A self-hosted password manager deployment using **Vaultwarden, Docker,
HashiCorp Nomad, persistent host storage, and Nginx**.

This project is part of **Springer Capital Assignment #3**.

## Project Overview

The objective is to deploy Vaultwarden on a single-node HashiCorp Nomad
cluster, configure persistent storage, provide HTTPS access through an
Nginx reverse proxy, and implement backup and restore procedures.

The deployment uses a local testing environment with a self-signed SSL
certificate and test credentials only.

## Technology Stack

-   **Vaultwarden** --- Self-hosted Bitwarden-compatible password
    manager
-   **Docker** --- Container runtime
-   **HashiCorp Nomad** --- Workload orchestration
-   **Consul** --- Service discovery integration
-   **Nginx** --- HTTPS reverse proxy
-   **SQLite3** --- Database inspection and backup operations
-   **OpenSSL** --- Self-signed SSL certificate generation
-   **Ubuntu WSL2** --- Deployment environment

## Architecture

``` text
Bitwarden-Compatible Client
          |
         HTTPS
          |
   Nginx Reverse Proxy
          |
         HTTP
          |
   Vaultwarden Service
     (Docker Container)
          |
    HashiCorp Nomad
          |
   Persistent Host Volume
   /opt/vaultwarden/data
          |
   SQLite Database & Application Data
          |
    Backup Archive (local project storage)
```

-   **Local domain:** `vaultwarden.local`
-   **HTTPS configuration:** Local self-signed certificate
-   **Nomad deployment:** Single-node local environment
-   **Persistent container path:** `/data`
-   **Persistent host path:** `/opt/vaultwarden/data`

> **Local testing notice:** The self-signed certificate is not
> automatically trusted by browsers. This setup demonstrates HTTPS
> transport for local testing; it is not a production-ready public TLS
> configuration.

## Project Structure

``` text
vaultwarden-nomad-deployment/
├── nomad/
│   ├── vaultwarden.nomad
│   └── vaultwarden-restore.nomad
├── nginx/
│   └── vaultwarden.conf
├── scripts/
│   ├── backup.sh
│   └── restore.sh
├── docs/
│   ├── research.md
│   ├── architecture.md
│   ├── storage-design.md
│   ├── security.md
│   ├── backup-restore.md
│   └── license.md
├── screenshots/
├── secrets/                 # Local secret files; do not commit
├── backups/                 # Backup archives; do not commit
├── .gitignore
└── README.md
```

The structure above describes the intended project layout. Files should
only be considered implemented when present in the repository.

## Implementation Progress

### 1. Environment Preparation --- Completed

-   Prepared the Ubuntu WSL2 environment.
-   Configured the Nomad server and client.
-   Verified Consul integration.
-   Enabled Docker Desktop WSL integration.
-   Verified the Nomad Docker driver.
-   Installed and used Nginx, SQLite3, OpenSSL, curl, and Git.

### 2. Persistent Storage Configuration --- Completed

Created the Vaultwarden data directory:

``` bash
sudo mkdir -p /opt/vaultwarden/data
```

Configured a Nomad host volume:

``` hcl
host_volume "vaultwarden-data" {
  path      = "/opt/vaultwarden/data"
  read_only = false
}
```

The host volume is mounted inside the Vaultwarden container at `/data`.

Persistent application data observed in the host directory includes:

-   `db.sqlite3` --- SQLite database
-   `rsa_key.pem` --- RSA key file
-   SQLite runtime files, when present
-   Other Vaultwarden application data, when created

Verified the host volume using:

``` bash
nomad node status -self -verbose
```

### 3. Vaultwarden Deployment --- Completed

Pulled the Vaultwarden Docker image:

``` bash
docker pull vaultwarden/server:latest
```

Validated the Nomad job:

``` bash
nomad job validate -var-file=secrets/admin-token.vars nomad/vaultwarden.nomad
```

Deployed Vaultwarden:

``` bash
nomad job run -var-file=secrets/admin-token.vars nomad/vaultwarden.nomad
```

Verified the deployment:

``` bash
nomad job status vaultwarden
```

Deployment details:

-   **Job ID:** `vaultwarden`
-   **Orchestrator:** HashiCorp Nomad
-   **Driver:** Docker
-   **Container image:** `vaultwarden/server:latest`
-   **Observed job status:** Running
-   **Observed allocation status:** Running

Allocation IDs and dynamically assigned host ports may change after a
redeployment or restart. Check the current allocation and port before
updating the Nginx upstream.

### 4. Application Verification --- Completed

Checked application logs:

``` bash
nomad alloc logs <allocation-id> vaultwarden
```

Confirmed that Vaultwarden started and Rocket listened on port 80 inside
the container.

Verified the application response through the HTTPS endpoint:

``` bash
curl -k -I https://vaultwarden.local
```

Observed response:

``` text
HTTP/1.1 200 OK
```

### 5. Persistent Storage Restart Test --- Passed

Inspected the persistent data directory:

``` bash
sudo ls -lah /opt/vaultwarden/data
```

Inspected the SQLite database tables:

``` bash
sudo sqlite3 /opt/vaultwarden/data/db.sqlite3 ".tables"
```

Recorded the user count before restarting the allocation:

``` bash
sudo sqlite3 /opt/vaultwarden/data/db.sqlite3 "SELECT COUNT(*) FROM users;"
```

Observed user count before restart:

``` text
1
```

Restarted the Vaultwarden job:

``` bash
nomad job restart vaultwarden
```

Nomad reported that the job restarted successfully.

Checked the user count again:

``` bash
sudo sqlite3 /opt/vaultwarden/data/db.sqlite3 "SELECT COUNT(*) FROM users;"
```

Observed user count after restart:

``` text
1
```

**Test result: PASSED**

The test user record remained in the SQLite database after the
Vaultwarden allocation restarted. This verifies persistence of the
database through the configured Nomad host volume.

Evidence location: `screenshots/persistent-storage-restart-test.png`
(save the terminal evidence at this path).

### 6. Nginx Reverse Proxy and HTTPS --- Completed for Local Testing

Configured Nginx as a reverse proxy for Vaultwarden using the local
domain `vaultwarden.local`.

Generated a self-signed certificate:

``` bash
sudo mkdir -p /etc/nginx/ssl

sudo openssl req -x509 -nodes -days 365 \
  -newkey rsa:2048 \
  -keyout /etc/nginx/ssl/vaultwarden.key \
  -out /etc/nginx/ssl/vaultwarden.crt \
  -subj "/CN=vaultwarden.local" \
  -addext "subjectAltName=DNS:vaultwarden.local"
```

The Nginx configuration provides:

-   HTTP-to-HTTPS redirection
-   HTTPS listener on port 443
-   SSL certificate and private key
-   Reverse proxying to the current Vaultwarden Nomad allocation
-   Proxy headers and WebSocket support as configured

Validated and reloaded Nginx:

``` bash
sudo nginx -t
sudo systemctl reload nginx
```

Verified HTTPS access:

``` bash
curl -k -I https://vaultwarden.local
```

Observed response:

``` text
HTTP/1.1 200 OK
```

**Limitation:** The certificate is self-signed, so browsers may display
a certificate warning. Nomad's dynamically assigned host port can also
change; the Nginx upstream must point to the current allocation port
after such changes.

### 7. Bitwarden-Compatible Client Login --- Completed

-   Installed the Bitwarden browser extension.
-   Configured the extension to use the self-hosted Vaultwarden server
    at `https://vaultwarden.local`.
-   Used the test account created for this deployment.
-   Updated the Nginx upstream to the current Nomad allocation port when
    the previous port became stale.
-   Successfully logged in through the Bitwarden client over the HTTPS
    endpoint.

This verifies client connectivity and login in the local test
environment.

### 8. Registration Restriction --- Server-Side Verified

The Nomad job environment is configured with:

``` hcl
env {
  DOMAIN              = "https://vaultwarden.local"
  SIGNUPS_ALLOWED     = "false"
  INVITATIONS_ALLOWED = "false"
}
```

Verified the effective server configuration through the API:

``` bash
curl -k -s https://vaultwarden.local/api/config \\
  | grep -o '"disableUserRegistration":[^,}]*'
```

Observed result:

``` text
"disableUserRegistration":true
```

**Verification result: PASSED**

The API configuration confirms that user registration is disabled
server-side. The registration page route may still be visible in the
client interface; this check verifies the server configuration rather
than whether the page is visually hidden.

### 9. Admin Token and Secret Handling --- Configured, With Security Limitations

-   Generated a random Admin Token using OpenSSL.
-   Stored it locally in `secrets/admin-token.vars`.
-   Restricted the local file permissions using `chmod 600`.
-   Declared an `admin_token` Nomad variable in the job configuration.
-   Passed the variable file during validation and deployment.
-   Successfully authenticated to the Vaultwarden Admin Panel.

Deployment command:

``` bash
nomad job run \\
  -var-file=secrets/admin-token.vars \\
  nomad/vaultwarden.nomad
```

The token is not hardcoded in the Nomad job source file.

**Important security limitations:**

-   The local variable file is not a dedicated secrets manager.
-   Sensitive variable values may be retained in Nomad job
    metadata/state depending on the deployment and Nomad configuration.
-   Vaultwarden logs reported that the configured Admin Token was plain
    text and recommended a PHC-formatted Argon2 hash.
-   The current setup should therefore be treated as a local assignment
    environment, not a production secrets-management design.

See `docs/security.md` for the documented configuration and limitations.
Never commit `secrets/admin-token.vars` or disclose the token.

### 10. Backup --- Script and Manual Backup Tested

Implemented `scripts/backup.sh`.

The script:

-   Checks that the Vaultwarden SQLite database exists.
-   Creates a consistent SQLite database copy using SQLite's `.backup`
    command.
-   Copies the other application data files into a staging directory.
-   Creates a compressed `tar.gz` archive in the project `backups/`
    directory.
-   Uses restrictive file permissions for the backup operation.

Run the backup manually:

``` bash
./scripts/backup.sh
```

A manual backup was successfully created and inspected. The archive
contained the SQLite database and the application data files present at
the time of backup.

**Current status:** Manual backup script tested. Automated scheduled
execution (for example, with a cron job or systemd timer) has not yet
been configured or verified.

Backup archives contain sensitive password-manager data. Keep `backups/`
excluded from Git and protect the files appropriately.

### 11. Restore --- Script and Isolated Restore Tested

Implemented `scripts/restore.sh`.

The script:

-   Accepts a backup archive as an argument.
-   Checks that the archive exists and can be read.
-   Extracts the archive into a temporary staging directory.
-   Checks that `db.sqlite3` exists.
-   Runs SQLite's `PRAGMA integrity_check`.
-   Copies the restored data into `/opt/vaultwarden/restore-data`.

Run the restore script:

``` bash
./scripts/restore.sh backups/<backup-file>.tar.gz
```

A restore was successfully completed into the separate directory
`/opt/vaultwarden/restore-data`.

The restored SQLite database was checked:

``` bash
sudo sqlite3 /opt/vaultwarden/restore-data/db.sqlite3 \\
  "PRAGMA integrity_check;"
```

The restored user count was checked:

``` bash
sudo sqlite3 /opt/vaultwarden/restore-data/db.sqlite3 \\
  "SELECT COUNT(*) FROM users;"
```

Observed restored user count:

``` text
1
```

**Current status:** Restore into an isolated data directory passed. A
fresh Vaultwarden Nomad instance using this restored directory has not
yet been launched and verified. The same test account and vault entries
have therefore not yet been demonstrated through a fresh running
instance.

### 12. Research, Security, and License Documentation --- Completed

The following documentation files have been prepared:

-   `docs/research.md` --- Vaultwarden storage, database options, backup
    considerations, and Admin Token purpose.
-   `docs/security.md` --- Admin Token handling, registration
    restrictions, HTTPS, and security limitations.
-   `docs/license.md` --- Vaultwarden's AGPL-3.0 license and
    considerations for internal use.

Refer to those documents for the detailed explanations and source
references.

## Acceptance Criteria and Current Status

  ---------------------------------------------------------------------------------
  Assignment requirement  Status                  Notes
  ----------------------- ----------------------- ---------------------------------
  Research Vaultwarden    Completed               `docs/research.md`
  storage and database                            

  Explain backup          Completed               `docs/research.md`
  requirements and Admin                          
  Token purpose                                   

  Deploy Vaultwarden on   Completed               Job observed running
  Nomad                                           

  Configure persistent    Completed               Host volume mounted at `/data`
  storage                                         

  Demonstrate persistence Passed                  User count remained `1`
  after restart                                   

  Provide client access   Completed for local     Self-signed certificate
  through HTTPS reverse   testing                 
  proxy                                           

  Demonstrate Bitwarden   Passed                  Successful test-account login
  client login                                    

  Disable open            Server-side verified    API returned
  registration                                    `disableUserRegistration: true`

  Restrict Admin Panel    Authentication          Admin Token login succeeded
                          configured              

  Implement backup        Passed manually         Backup script and archive tested
  procedure                                       

  Configure scheduled     Pending                 No scheduled execution verified
  backups                                         

  Restore backup into a   Pending                 So far restored into isolated
  fresh Vaultwarden                               data directory
  instance                                        

  Verify same test        Pending                 Fresh running instance not yet
  entries after                                   tested
  fresh-instance restore                          

  Keep secrets out of job Partially completed     Local variable file used; Nomad
  source and Git                                  state and secret-manager
                                                  limitations documented

  Document AGPL-3.0       Completed               `docs/license.md`
  license                                         

  Capture final           In progress             Save screenshots under
  assignment evidence                             `screenshots/`
  ---------------------------------------------------------------------------------

## Security Considerations

-   Use test credentials and test data only in this local environment.
-   Never commit Admin Tokens, credentials, or other sensitive values to
    Git.
-   Keep `secrets/` and `backups/` excluded from version control.
-   Restrict access to local secret and backup files.
-   Disable open registration after creating the required test account.
-   Protect the Admin Panel with a strong Admin Token.
-   Review the plain-text Admin Token warning and use a PHC-formatted
    Argon2 hash before production use.
-   Treat the local Nomad variable file and Nomad state as sensitive.
-   Use a trusted TLS certificate for any real deployment.
-   Verify backups and perform a full restore test before relying on
    them.
-   Configure and test automated backup scheduling before considering
    the backup requirement complete.

## Useful Commands

Check Nomad job status:

``` bash
nomad job status vaultwarden
```

Check the current allocation:

``` bash
nomad job allocs vaultwarden
```

View allocation logs:

``` bash
nomad alloc logs <allocation-id> vaultwarden
```

Validate the job:

``` bash
nomad job validate \\
  -var-file=secrets/admin-token.vars \\
  nomad/vaultwarden.nomad
```

Run the job:

``` bash
nomad job run \\
  -var-file=secrets/admin-token.vars \\
  nomad/vaultwarden.nomad
```

Run a manual backup:

``` bash
./scripts/backup.sh
```

Restore an archive into the isolated restore directory:

``` bash
./scripts/restore.sh backups/<backup-file>.tar.gz
```

## Project Information

-   **Project:** Springer Capital Assignment #3
-   **Title:** Vaultwarden --- Run a Self-Hosted Password Manager on
    Nomad
-   **Environment:** Ubuntu WSL2, Docker Desktop, HashiCorp Nomad,
    Consul, and Nginx
-   **Repository:**
    [vaultwarden-nomad-deployment](https://github.com/tahsinulhoque/vaultwarden-nomad-deployment)

------------------------------------------------------------------------

*This project is under development. The remaining acceptance criteria
must be verified before final submission.*
