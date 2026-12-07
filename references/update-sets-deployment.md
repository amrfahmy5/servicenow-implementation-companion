# Update sets and deployment

> **Status:** ✅ Draft · **Last checked:** December 2026 (docs up to Brazil)
> Update set do/don't rules are in `platform-best-practices.md` section 12.

Environment path: **Dev → UAT → Pre-Prod (optional) → Production**. Ask once whether Pre-Prod exists.

---

## 1. Splitting update sets

Split by **functional area**, keep the count reasonable (about 6-10 per release), and keep each one small-to-medium (split above ~1,000 updates):

| MODULE | AREA examples | Content |
|---|---|---|
| `FND` | `Core` | Foundation: system properties, roles, base configuration |
| `ITSM` | `Incident`, `Change`, `Catalog`, `Knowledge` | One per process |
| `CSM` | `Case`, `Portal` | One per process |
| `LSD` | `Intake` | One per process |
| `INT` | `<system>` e.g. `SAP` | One per integration |
| `AUTH` | `SSO`, `LDAP` | Login configuration |
| `UI` | `Portal`, `Workspace` | UI configuration |
| `RPT` | `Dashboards` | Reports and dashboards |
| `ATF` | `Suites` | Tests and suites |

Rules: one update set = one area; **scoped app changes go in an update set of that scope** (an update set can't hold updates from different scopes - use a parent to group them); fixes go in a **new** update set, not a reopened one.

---

## 2. Naming convention (default - user can change it)

```
<CLIENT>-<RELEASE>-<MODULE>-<AREA>-<SEQ>[-<short description>]
```
Examples:
- `ACME-R1-FND-Core-01`
- `ACME-R1-ITSM-Incident-01`
- `ACME-R1-ITSM-Incident-02-assignment-fix`
- `ACME-R1-INT-SAP-01`
- Parent: `ACME-R1-RELEASE`

If the project uses story/defect numbers, add them: `ACME-R1-ITSM-Incident-03-STRY0012345`.

Once the user confirms or changes the convention at the start of a project, **use it consistently** in every answer.

Description field: what's in it, story numbers, dependencies, manual steps required.

---

## 3. Parent update sets (Update Set Batching)

```
ACME-R1-RELEASE                 (parent / batch base - empty itself)
├── ACME-R1-FND-Core-01
├── ACME-R1-ITSM-Incident-01
├── ACME-R1-ITSM-Change-01
├── ACME-R1-INT-SAP-01
└── ACME-R1-RPT-01
```
- Set each child's **Parent** field to the release update set (in the **source** instance, before moving).
- In the target, **retrieve, preview and commit the parent** - the batch is processed together; a child can't be previewed or committed on its own while it's in a batch.
- To drop an item at the last minute, clear that child's Parent field before moving.
- Batching is generally preferred over merging (it can be "un-merged"); if you merge, use **Merge Update Sets**, never manual edits.

---

## 4. What update sets don't carry (plan these separately)

Update sets capture configuration/customization, **not data**. Keep a **manual steps list** for:
- Users, groups, group memberships, locations, companies (data)
- Assignment data, some reference records, scheduled job activation
- Plugin activations (activate in the target **before** committing dependent update sets)
- Store app installs (install via the Store / app repository first)
- Data records needed by configuration (e.g. some choice/lookup data)

Ways to move data: XML export/import (list → Export → XML; preserves sys_ids), Import Sets, or *Add to update set* only where appropriate.

---

## 5. Deployment options - try automation first

| Option | When | Notes |
|---|---|---|
| **Remote Update Sources** | Moving update sets between instances | Target instance **retrieves** completed update sets from the source over the network - no XML files. OOB |
| **Application Repository** | Scoped applications | Publish from Dev, install a **version** on targets; supports rollback. Not available on PDIs. An app should use **either** App Repo **or** update sets for deployment, not switch between them |
| **Pipelines and Deployments (App Engine Management Center)** | Governed app deployments with approvals | Powered by the CICD spoke: publish, install, run ATF and Instance Scan |
| **CICD API / spoke** | External DevOps tools (Azure DevOps, GitHub Actions, GitLab, Jenkins) | Publish/install apps, batch installs, run ATF suites, rollback - check licensing for DevOps products |
| **Manual XML** | No connectivity between instances | Export update set XML → import in target → preview → commit |

---

## 6. Manual / standard deployment steps

1. **Before:** same release on source and target; plugins/Store apps installed in target; manual pre-steps done; deployment window agreed (Production: outside business hours); backup/rollback plan.
2. Set all children **Complete**; run an **Instance Scan point scan** on the update set(s) if available.
3. In target: *System Update Sets → Update Sources* → **Retrieve Completed Update Sets** (or import XML).
4. Open the parent → **Preview Update Set Batch**.
5. **Resolve every preview problem** - never commit with unresolved problems:

| Problem | Typical action |
|---|---|
| "Found a local update that is newer than this one" | Compare; usually **skip** (target has a newer change) unless you know the incoming one must win |
| "Could not find a record in … for column … referenced in this update" | Missing dependency - find which update set/data holds it, move it first, or accept if the reference will come later in the same batch |
| "Cannot commit … in a different application scope" | Wrong scope - fix in the source |
| Update to a deleted/missing record | Usually skip; investigate why |

6. **Commit** the parent.
7. Run the **manual post-steps** list (data, scheduled jobs, properties).
8. **Run the ATF Master Suite** (not on Production) - on Production do a manual **smoke test** instead.
9. Communicate completion; record what was deployed.
10. On Production, set the committed update sets to **Ignore** so they aren't re-applied after a clone.

Use `templates/deployment-checklist` (when available) for every deployment.

**Rollback:** back out an update set (works for most configuration changes but not for data changes or deletions) - test the back-out in a lower environment first; for complex releases, plan a fix-forward instead.

---

## 7. Emergency fixes

- Build the fix in Dev in a new update set, move it quickly through UAT (even with a reduced test), then Production.
- Never fix directly in Production; if it ever happens, capture the change back into Dev immediately so environments don't drift.

## 8. Response format by mode

- **Consultant / Implementer:** update set plan for the release, names, parent structure, deployment option recommendation, step-by-step deployment and checklist, manual steps list. Then ask about technical details.
- **Developer:** plus scope handling, preview-error resolution details, CI/CD API calls / pipeline configuration, scripts for moving data.
