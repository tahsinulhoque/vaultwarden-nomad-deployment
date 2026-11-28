# Vaultwarden Security and Secret Management

## 1. Overview

This document describes the security measures implemented for the Vaultwarden deployment on HashiCorp Nomad.

The objective is to protect administrative credentials, restrict unauthorized access, and secure application data.

## 2. Admin Token Management

Vaultwarden uses an Admin Token to authenticate users accessing the administrative interface.

Admin Panel:

```text
https://vaultwarden.local/admin
```

### Token Generation

A random token was generated using OpenSSL:

```bash
openssl rand -base64 48
```

### Secret Storage

The token is stored locally in:

```text
secrets/admin-token.vars
```

The token is passed to Nomad through a variable:

```hcl
variable "admin_token" {
  type = string
}
```

The job uses the variable through the `ADMIN_TOKEN` environment variable.

The raw token is not hardcoded in the Nomad job source.

### File Permissions

The secret file is protected using:

```bash
chmod 600 secrets/admin-token.vars
```

This restricts access to the file owner.

### Deployment

The variable file is supplied during deployment:

```bash
nomad job run \
  -var-file=secrets/admin-token.vars \
  nomad/vaultwarden.nomad
```

**Security limitation:** The current deployment uses a local Nomad variable file. It is not a dedicated secrets manager. Nomad job specifications and state may retain sensitive variable values. Production deployments should use an appropriate secret-management system and secure Nomad server state.

Vaultwarden also reported that the current plain-text Admin Token configuration is insecure. A production deployment should use an Argon2id PHC hash as recommended by Vaultwarden.

Reference: https://github.com/dani-garcia/vaultwarden/wiki/Enabling-admin-page

## 3. Git Secret Protection

Sensitive files must never be committed to the Git repository.

The following entries should be present in `.gitignore`:

```gitignore
secrets/
backups/
```

Before pushing changes, inspect Git status:

```bash
git status
```

Do not stage or commit:

- Admin Token variable files.
- Passwords or private credentials.
- Password-manager database backups.
- Private keys.

## 4. Registration Security

Open registration and invitations are disabled through Nomad environment variables:

```hcl
env {
  SIGNUPS_ALLOWED     = "false"
  INVITATIONS_ALLOWED = "false"
}
```

The API configuration was verified:

```bash
curl -k -s https://vaultwarden.local/api/config
```

Observed result:

```json
{
  "disableUserRegistration": true
}
```

This confirms server-side registration restriction.

## 5. HTTPS Protection

Nginx is configured as a reverse proxy.

The local application domain is:

```text
https://vaultwarden.local
```

HTTP requests are redirected to HTTPS.

A self-signed SSL certificate is used for local testing.

This certificate is not automatically trusted by browsers and should not be considered a production certificate.

## 6. Persistent Data Protection

Vaultwarden application data is stored in:

```text
/opt/vaultwarden/data
```

The directory is mounted through a Nomad host volume.

The application database and other required files are included in the backup process.

Backup archives contain sensitive password-manager data and must be protected from unauthorized access.

## 7. Security Recommendations

For production deployment:

- Use a dedicated secret-management solution.
- Use an Argon2id Admin Token hash.
- Protect Nomad server state and access.
- Restrict administrative access.
- Use a trusted TLS certificate.
- Keep backups encrypted.
- Restrict access to backup files.
- Regularly test backup restoration.
- Never commit credentials or private keys to Git.

## 8. Implementation Status

| Security Control | Status |
|---|---|
| Admin Token generated | Completed |
| Token stored outside job source | Completed |
| Local secret file permissions | Completed |
| Admin authentication verified | Completed |
| Open registration disabled | Completed |
| Server-side registration verified | Completed |
| HTTPS configured | Completed |
| Dedicated secrets manager | Not implemented |
| Argon2id Admin Token hash | Pending |
| Backup encryption | Pending |

---

*Prepared for Springer Capital Assignment #3 — Vaultwarden on HashiCorp Nomad.*