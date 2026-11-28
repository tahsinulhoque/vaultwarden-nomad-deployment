# Vaultwarden License and Compliance

## 1. Overview

Vaultwarden is distributed under the GNU Affero General Public License v3.0 (AGPL-3.0).

AGPL-3.0 is a free and open-source software license with strong copyleft requirements. It allows users to use, study, modify, and distribute the software, subject to the license conditions.

Official License: https://github.com/dani-garcia/vaultwarden/blob/main/LICENSE.txt

## 2. License Information

| Item | Details |
|---|---|
| Software | Vaultwarden |
| License | GNU Affero General Public License v3.0 |
| License Identifier | AGPL-3.0 |
| License Type | Free and Open Source Software |
| Copyright Holder | Vaultwarden contributors |
| Official Repository | https://github.com/dani-garcia/vaultwarden |

## 3. Main Permissions

AGPL-3.0 permits:

- Private use.
- Commercial use.
- Modification of the source code.
- Redistribution of original or modified versions.
- Distribution of copies under the license conditions.

The license does not require payment for using the software.

## 4. Main Obligations

Users and organizations must observe the applicable AGPL-3.0 conditions.

Important requirements include:

### 4.1 License and Copyright Notices

Copyright and license notices must be preserved when distributing covered copies or modified versions.

### 4.2 Source Code Availability

When distributing a modified version, the applicable Corresponding Source must be provided under the license conditions.

### 4.3 Network Use Requirement — Section 13

If an organization modifies Vaultwarden and operates that modified version as a network service, users interacting with it remotely must be prominently offered access to the Corresponding Source of that modified version, at no charge.

This is an important difference between AGPL-3.0 and ordinary GPL network-service scenarios.

### 4.4 Same License Requirement

Covered modified versions distributed under AGPL-3.0 must comply with the license's copyleft conditions.

## 5. Implications for Internal Organizational Use

An organization can generally run an unmodified Vaultwarden instance internally for its employees or authorized users without automatically having to publish its source code merely because it is accessed over an internal network.

However, important distinctions apply:

- Simply running an unmodified copy internally is generally permitted.
- Modifying Vaultwarden and providing that modified version over a network triggers the source-offer requirement in AGPL-3.0 Section 13 for remote users.
- Distributing modified copies triggers the applicable source-code and licensing obligations.
- Separate proprietary software is not automatically covered merely because it communicates with Vaultwarden; whether components form a derivative or combined work depends on the facts.

Organizations should review their particular implementation and obtain legal advice where necessary.

## 6. Application to This Project

This project deploys Vaultwarden using its official Docker image:

```text
vaultwarden/server:latest
```

The application is deployed internally in a local testing environment using:

- Docker
- HashiCorp Nomad
- Nginx
- SQLite
- Ubuntu WSL2

The deployment is intended for technical evaluation and internal testing.

No modifications to Vaultwarden's application source code have been made as part of this deployment.

The project contains separate infrastructure configuration, Nomad job definitions, Nginx configuration, backup scripts, and documentation.

These project-specific deployment files should retain their own applicable licensing and ownership notices.

## 7. Compliance Considerations

For an organization deploying Vaultwarden:

- Preserve the original AGPL-3.0 license and copyright notices.
- Keep track of any source-code modifications.
- Provide Corresponding Source when required by the license.
- Review network-access requirements when operating modified versions.
- Review third-party dependencies and their respective licenses.
- Maintain appropriate license documentation.

## 8. Conclusion

Vaultwarden's AGPL-3.0 license permits internal organizational use, including commercial environments, subject to its conditions.

The most important consideration is that modifying Vaultwarden and offering the modified version as a network service creates a requirement to offer the Corresponding Source to remote users under Section 13.

The current project uses the official Vaultwarden image without application source modifications, for local internal testing.

## 9. References

1. Vaultwarden Official Repository and License: https://github.com/dani-garcia/vaultwarden
2. GNU Affero General Public License v3.0: https://www.gnu.org/licenses/agpl-3.0.en.html
3. AGPL-3.0 Section 13 — Remote Network Interaction: https://github.com/dani-garcia/vaultwarden/blob/main/LICENSE.txt

---

*Prepared for Springer Capital Assignment #3 — Vaultwarden on HashiCorp Nomad.*