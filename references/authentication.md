# Authentication and login

> **Status:** ✅ Draft · **Last checked:** December 2026 (docs up to Brazil)
> Security hardening items are in `platform-best-practices.md` section 5.

Use this file for login (SSO, LDAP, MFA, local accounts), user/group provisioning and integration authentication.

---

## 1. OOB options

| Option | What it does | Notes |
|---|---|---|
| **Local login** | Username/password stored in ServiceNow | Keep for break-glass admin and some service accounts only |
| **Multi-Provider SSO (SAML 2.0 / OIDC)** | Login through one or more Identity Providers (Entra ID/Azure AD, ADFS, Okta, Ping...) | Plugin *Integration - Multiple Provider Single Sign-On*; recommended with **MFA at the IdP** |
| **LDAP** | Imports users/groups from LDAP/AD; can also do LDAP password authentication | Instance **reads only** from LDAP, never writes |
| **LDAP via MID Server** | Imports users/groups without exposing LDAP to the internet | **Password authentication over a MID Server is not supported** - LDAP password login needs a direct instance→LDAP connection (LDAPS / VPN). Combine MID-based import with SSO for login |
| **MFA** | Multi-factor for local logins | For SSO users, enforce MFA at the IdP |
| **OAuth 2.0** | Token-based auth for integrations and APIs | ServiceNow can be OAuth provider or client |
| **Mutual TLS** | Certificate-based auth for integrations | Strongest option for system-to-system |

Typical enterprise pattern: **SSO (SAML/OIDC) for login** + **user provisioning from the directory** (LDAP import, IdP provisioning, or JIT/auto-import at SSO login) + **local break-glass admin**.

---

## 2. Discovery questions

1. Who is the **Identity Provider**? (Entra ID/Azure AD, ADFS, Okta, Ping, other) - SAML or OIDC?
2. How are **users created and updated** in ServiceNow?
   - LDAP import (scheduled refresh / listener)
   - IdP-side provisioning to ServiceNow
   - Auto-import (JIT) at first SSO login
3. Where do **groups and roles** come from - directory groups synced, or managed in ServiceNow? (Recommendation: sync **groups** from the directory if needed, assign **roles to groups** in ServiceNow.)
4. Which **user attribute** links IdP and ServiceNow (NameID)? email or user_name? Is it unique and stable?
5. Are there **external users** (CSM customers/consumers, LSD requesters, portal users)? Same IdP, separate IdP, or local accounts?
6. Is **MFA** enforced at the IdP? Any trusted-network rules?
7. Multiple domains/forests or multiple IdPs?
8. What happens to **leavers** - deactivate in ServiceNow how and when?
9. Which accounts must stay **local** (break-glass admin, integration users)?

---

## 3. What to request from the IdP / directory team

**SSO (SAML):**
- [ ] IdP **metadata XML** (or: Entity ID/Issuer, SSO URL, Logout URL, signing certificate)
- [ ] The **NameID / claim** that identifies the user (e.g. email or UPN) and its format
- [ ] Extra claims if needed (department, groups...)
- [ ] Certificate expiry dates and rotation process
- [ ] Test users for each environment

**SSO (OIDC):** client ID, client secret, discovery/well-known URL, scopes, claim for user identity.

**LDAP:**
- [ ] LDAP server host/IP and port (389 LDAP / **636 LDAPS**)
- [ ] **Read-only** bind account (service account)
- [ ] **Base DN** / OUs for users and groups; filters for which users to import
- [ ] LDAPS **certificate** (public part) if using LDAPS
- [ ] Attribute mapping: which LDAP attributes → which user fields (e.g. `sAMAccountName` → `user_name`, `mail` → `email`, `manager`, `department`)
- [ ] Network path: direct (LDAPS/VPN) or via MID Server
- [ ] LDAP server page size (for paging alignment)

## 4. What ServiceNow provides

- **SP metadata** from the Multi-Provider SSO IdP record (Entity ID and Assertion Consumer Service URL) - always take the exact values from the generated metadata of that environment, not from memory; each instance (Dev/UAT/Prod) has its own
- Logout/redirect URLs
- Instance IP ranges (if the LDAP firewall needs them; get the current list from ServiceNow)
- Test plan and test users per environment

---

## 5. Configuration steps (UI)

**SAML SSO:**
1. Activate *Integration - Multiple Provider Single Sign-On* (if not active).
2. *Multi-Provider SSO → Identity Providers → New → SAML*; import the IdP metadata (URL or XML).
3. Set the user field to match the NameID (e.g. email / user_name).
4. Enable **debug logging** for multi-provider SSO while testing.
5. **Test Connection** from the IdP record before activating.
6. Activate the IdP and enable multiple provider SSO in *Multi-Provider SSO → Administration → Properties*.
7. Configure auto-import / provisioning if users should be created at login.
8. Turn debug logging **off** after go-live.

**LDAP:**
1. *System LDAP → Create New Server* (or define the server for MID).
2. Set connection URL (`ldaps://...:636` for LDAPS), bind user, base DN.
3. Define **OU definitions** for users and groups with filters.
4. Review the **transform maps** for LDAP users/groups (adjust field maps by adding, not by editing OOB scripts heavily).
5. Test connection, run a test load in Dev, check the import set results.
6. Schedule the **LDAP refresh** in **off-peak hours** (nightly is typical); consider the LDAP listener for near real-time changes.

---

## 6. Troubleshooting

| Problem | Check |
|---|---|
| SSO login fails | SSO debug logs (enable debug on the IdP record / `glide.authenticate.multisso.debug`); browser SAML tracer to inspect the SAML response; NameID value matches an existing user field; IdP certificate not expired; clock skew; correct ACS/Entity ID |
| "User not found" after SSO | User not provisioned; NameID attribute mismatch; auto-import off |
| Locked out of the instance | Use the **side door**: `https://<instance>.service-now.com/side_door.do` with a **local** account (see section 7) |
| LDAP import empty/partial | OU filter; bind account rights; paging (MID property `glide.ldap.maxresults` ≤ LDAP server page size); `LDAPProbeError` in ECC queue for MID-based imports |
| LDAP connection errors | Port/firewall; LDAPS certificate; the LDAP Connection Test scheduled job and LDAP server form show connection errors |
| User photos not imported (MID) | Add the binary attribute (e.g. `jpegphoto`) to MID property `glide.ldap.binaryattributes` |

---

## 7. Safety rules (always)

- ⚠️ **Before enabling SSO**, confirm a **local admin** can still log in through `side_door.do` (test it in that environment). Keep at least one break-glass local admin with a strong password and MFA.
- Don't set `glide.authentication.external.disable_local_login` to `true` until the break-glass path is tested.
- For SSO-only users, ServiceNow recommends giving imported users **random local passwords** so they can't log in locally.
- Integration users: "Web service access only", minimal roles, never personal accounts, never `admin`.
- Monitor **certificate expiry** (IdP signing certs, LDAPS certs) - ServiceNow can notify admins before SAML certificates expire.
- After **cloning**: SSO/LDAP configuration from Production can break or point to the wrong IdP - preserve the target's SSO/LDAP config with clone preservers.
- Test every auth change in Dev/UAT with real test users before Production; change in Production in a planned window with the IdP team available.

## 8. Response format by mode

- **Consultant / Implementer:** recommended pattern, discovery answers, checklists for both sides, UI configuration steps, test plan, break-glass reminder. Then ask about technical details.
- **Developer:** plus property-level configuration, transform map scripts for LDAP/provisioning, OAuth profile setup, troubleshooting at log level.
