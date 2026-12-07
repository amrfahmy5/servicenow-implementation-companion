# Integrations (general)

> **Status:** ✅ Draft · **Last checked:** December 2026 (docs up to Brazil)
> Module-specific integrations live in `modules/*.md`. Platform rules (performance, security) are in `platform-best-practices.md` section 10.

Use this file whenever the user needs to connect ServiceNow with another system - real-time, batch, inbound or outbound. For one-off or bulk data loads, use `migration.md`; for login/user sync, use `authentication.md`.

---

## 1. Approach order (OOB first)

Always evaluate in this order and say which rung you chose:

| # | Option | When | Licensing note |
|---|---|---|---|
| 1 | **IntegrationHub spoke** (ServiceNow-built, from the Store) | A spoke exists for the target system | Spoke entitlement comes from an Integration Hub subscription or from a product subscription that includes that spoke; spoke usage consumes Integration Hub transactions → 💰 confirm with the account manager |
| 2 | **Service Graph Connector** | Bringing CI/asset data into the CMDB | Usually tied to ITOM/CMDB subscriptions |
| 3 | **Store app** (ServiceNow or third-party) | A certified integration exists | 🏪 free or paid |
| 4 | **Table API / Import Set API** (inbound) | The other system can call standard REST and the data maps to existing tables | ✅ platform |
| 5 | **REST/SOAP Message + Flow / script** (outbound) | No spoke; simple outbound call | Outbound calls may count toward Integration Hub transactions - check the contract |
| 6 | **Scripted REST API** (inbound) | A custom contract is truly needed | ✅ platform - but it's custom code |

Rules:
- Prefer **native Table/Import Set APIs over Scripted REST** when they cover the need.
- For CMDB data, always go through the **IRE** (never direct inserts).
- Never quote prices; classify as Included / Requires upgrade / Separate licence / Store.

---

## 2. Requirements gathering (ask these first)

| Topic | Question |
|---|---|
| Purpose | What business process does the integration support? What happens if it's down? |
| Direction | Inbound, outbound, or bi-directional? |
| Timing | Real-time (event-driven) or batch? If batch: frequency and time window |
| Trigger | What starts it? (record created/updated, state change, schedule, external event) |
| Volume | Records per day / peak per minute; payload size; attachments? |
| Data ownership | Which system is the source of truth for each field? Who wins on conflict? |
| Matching key | Which unique ID links records on both sides? (use `correlation_id` / `correlation_display` on task tables where possible) |
| Errors | Retry policy, error notification (who, how), manual reprocessing path |
| Security | Data classification, PII, encryption, allowed networks, audit needs |
| Environments | Does the other system have Dev/Test/Prod that pair with ServiceNow Dev/UAT/Pre-Prod/Prod? |
| Ownership | Who supports the integration after go-live on each side? |

Output for consultants: fill `templates/integration-checklist` (when available) and a one-page design: systems, direction, trigger, mapping summary, error handling, owners.

---

## 3. What to request from the other party (checklist)

- [ ] **Endpoint URLs** for every environment (Dev / Test / Prod)
- [ ] **Authentication method** and credentials per environment:
  - OAuth 2.0: client ID, client secret, token URL, scopes, grant type
  - Basic auth: service account (never a personal account)
  - API key: header name and key
  - Mutual TLS: their CA/certificate chain; what certificate they expect from ServiceNow
- [ ] **API documentation** (OpenAPI/Swagger), with sample **requests and responses** (success and error)
- [ ] **Error codes** and their meaning; **rate limits** / throttling rules; timeouts
- [ ] **Their source IP addresses** (for ServiceNow IP access control, if inbound)
- [ ] The **unique identifier** for matching records (correlation ID)
- [ ] **Field definitions**: types, lengths, mandatory fields, allowed values (for choice mapping)
- [ ] Date/time format and **timezone**; character encoding (UTF-8 for Arabic text)
- [ ] Network path: direct internet, VPN, or on-premise (→ MID Server needed?)
- [ ] **Technical contact** for testing, and a test window

## 4. What the ServiceNow side provides

- [ ] **Integration user** per integration - dedicated, non-interactive ("Web service access only"), **minimum roles**, never `admin`
- [ ] ServiceNow endpoint(s) and API docs (Table API paths, Scripted REST spec)
- [ ] OAuth application registry entry (if ServiceNow is the OAuth provider)
- [ ] ServiceNow **instance IP ranges** for the other side's firewall allow-list (get the current list from ServiceNow support / Now Support KB - don't hard-code from memory)
- [ ] **MID Server** if the target is on-premise or behind a firewall
- [ ] Credentials stored in **Connection & Credential Aliases** / credential records - never in scripts

---

## 5. Connectivity and troubleshooting

Work through these in order; stop when you find the fault.

### 5.1 Outbound (ServiceNow → other system)
1. **Test from the record**: REST Message method → **Test** related link, or the spoke action's **Test** in Workflow Studio.
2. **Outbound HTTP logs** (`sys_outbound_http_log`): check URL, status code, response body, timing.
3. Need more detail? Raise the log level **per REST method** (*Set log level* related link) or in script with `setLogLevel()`. Use the global override (`glide.outbound_http_log.override` + `.level`) **only briefly** while troubleshooting - verbose levels log headers such as Authorization tokens; set it back to `false` / `basic`.
4. Check the Connection & Credential Alias: correct connection for this environment? token expired?

### 5.2 Through a MID Server
1. MID Server status **Up** and **Validated** (*MID Server → Servers*).
2. **ECC Queue** (`ecc_queue`): output record created? input returned? error payload?
3. MID Server **logs** (agent log on the host).
4. From the MID host itself: can it resolve DNS and reach the target host/port? (firewall, proxy)
5. MID Server certificate trust store contains the target's certificate chain (for HTTPS/LDAPS).

### 5.3 Inbound (other system → ServiceNow)
1. Ask the other side to test with **Postman/curl** against the Table API first (e.g. a GET on the target table with `sysparm_limit=1`).
2. Check **inbound REST/transaction logs** for the request.
3. Check the **integration user**: active, correct roles, "Web service access only", password/OAuth token valid.
4. Check **ACLs** on the table/fields and on the Scripted REST resource.
5. Check **IP Address Access Control** (*System Security → IP Address Access Control*) if access is restricted by IP.

### 5.4 Error → likely cause
| Symptom | Likely cause |
|---|---|
| 401 Unauthorized | Wrong credentials, expired token/secret, wrong OAuth profile |
| 403 Forbidden | User lacks role/ACL, IP restriction, API access policy |
| 404 Not Found | Wrong endpoint/path/version, wrong instance |
| 405 / 415 | Wrong HTTP method / content type |
| 429 | Rate limit - add throttling/backoff |
| 5xx | Error on the receiving side - check their logs |
| Timeout / connection refused | Firewall, DNS, proxy, MID Server down, wrong port |
| SSL handshake / PKIX error | Certificate not trusted, expired, or TLS version mismatch |

---

## 6. Indirect connections

When there is no direct API between the systems, identify the pattern and **draw the flow** with every hop, owner and requirement:

| Pattern | Typical flow |
|---|---|
| **File-based** | Source exports file → SFTP / shared folder → MID Server reads file → Data Source → Import Set → Transform Map → target table |
| **Middleware** | Source → MuleSoft / Boomi / BizTalk / Azure Logic Apps → ServiceNow Table/Import Set API (and back) |
| **Staging database** | Source writes to staging DB → MID Server **JDBC** Data Source → Import Set → Transform Map |
| **API gateway** | Other system → API gateway (auth, throttling) → ServiceNow API |

For each hop, list:
- What is needed: credentials, ports, firewall rules, paths, certificates, schedules
- Who owns it
- How to verify it works (section 5 method)
- File conventions (for file-based): format, encoding (UTF-8), delimiter, header row, date format and timezone, file naming, archive/delete after read

Example flow format:
```
[Legacy system] --export CSV 01:00--> [SFTP server] --MID reads 02:00--> [MID Server]
   --HTTPS 443--> [ServiceNow: Data Source → Import Set → Transform Map → incident]
Owners: Legacy team | Infra team | Infra team | ServiceNow team
```

---

## 7. Performance and security rules

- Outbound calls are **asynchronous** (async Business Rule, flow, `executeAsync()`); never call an external system synchronously in a before Business Rule or user transaction. ⚠️ If unavoidable, show the performance warning.
- Batch large volumes through Import Sets instead of record-by-record API calls.
- Design for Integration Hub transaction consumption (avoid chatty polling; prefer events or deltas).
- Dedicated integration user per integration; least privilege; rotate secrets.
- Prefer OAuth or mutual TLS over basic auth.
- Use `GlideRecordSecure` in Scripted REST resources; validate all inputs.
- Version Scripted REST APIs; return meaningful status codes and error bodies.
- Log enough to troubleshoot, never secrets; keep verbose HTTP logging off in production.
- Build **ATF** inbound REST tests for critical APIs.
- After any **clone**, check endpoints/credentials don't point to production systems (see `SKILL.md` section 8).

## 8. Response format by mode

- **Consultant / Implementer:** approach recommendation (rung + licensing label), requirements checklist, list of what to request from each side, high-level flow diagram, UI configuration steps (*Connections & Credentials → Connection & Credential Aliases*, *System Web Services → Outbound → REST Message*, *Workflow Studio*), troubleshooting steps. Then ask whether they want technical details.
- **Developer:** plus REST message/spoke configuration, script (RESTMessageV2 / Scripted REST resource), payload mapping, error handling and retry code, ATF/Postman tests.
