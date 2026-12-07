# Data migration

> **Status:** ✅ Draft · **Last checked:** December 2026 (docs up to Brazil)
> Import Set and CMDB rules are in `platform-best-practices.md` section 11. Connectivity troubleshooting is in `integrations.md`.

Use this file when moving data from a legacy system (or another ServiceNow instance) into ServiceNow.

---

## 1. Discovery of the source system

Ask:
1. **System and version** (e.g. Remedy, Jira SM, ManageEngine, Ivanti, custom DB, another ServiceNow).
2. **Access method**: direct DB (→ JDBC via MID Server), API, or file export (CSV/Excel/XML)?
3. **Volumes** per entity (users, groups, CIs, tickets, comments, attachments) and total size of attachments.
4. **Scope** - what really needs to move?
   - Reference data (users, groups, locations, companies, CIs, categories)
   - **Open** records, **closed** records, or both? How many years?
   - Journal history (comments/work notes), field history, approvals, attachments
5. **Why** migrate history - compliance, reporting, agent reference?
6. Data quality: duplicates, inactive users, free-text values that should be references.
7. Timeline: big-bang or phased? Freeze window? Parallel run?

**Consultant advice to give:**
- Don't migrate everything by default. Options: leave the old system **read-only** for reference, export history to an **archive**, or migrate only recent/closed summaries.
- **Avoid migrating in-flight records into running processes.** Preferred: let agents finish open tickets in the legacy tool before cutover, or migrate open records in a neutral baseline state with history in work notes, marked "Migrated from <system>". Don't try to attach them to new flows/SLAs mid-life.
- Migrated history adds volume - plan archiving to protect performance.

---

## 2. Approach (OOB first)

| Data | Recommended tool |
|---|---|
| Users, groups, reference data, tickets | **Data Source → Import Set (staging table) → Transform Map** |
| CIs / CMDB | **IntegrationHub ETL** or IRE-enabled import (never raw inserts) - see CMDB rules |
| ServiceNow → ServiceNow | XML export/import for small sets (preserves sys_ids); otherwise Import Sets / Instance Data Replication / partner tools; never update sets for data |
| Attachments | Attachment API (`/api/now/attachment`) or scripted load after parent records exist |

Rules:
- Always load into a **staging table** first and review before transforming.
- One transform map per target table; clear naming: `MIG - <Source> - <Target table>`.
- Use **coalesce** on a unique, indexed key (e.g. legacy number stored in `correlation_id` or the user's `user_name`/`email`) so re-runs update instead of duplicating.
- Batch loads of about **100,000 rows**; run large loads **off-hours**.

---

## 3. Field mapping

Use `templates/migration-mapping-sheet` (when available). Tabs: **Scope · Field Mapping · Choice Mapping · Reference Mapping · Load Order · Reconciliation · Issues Log**.

Field Mapping columns: Source table · Source field · Sample value · Target table · Target field · Type · Transformation · Default · Required · Coalesce · Notes · Status.

How to fill it with the user:
1. Ask for the source **schema** or an export with **sample data** (a few hundred rows is enough).
2. For each source field, propose the OOB target field (use OOB fields first; check the module reference for key tables).
3. Flag: fields with no OOB target, choice values needing mapping, references needing lookup, fields needing transformation, mandatory target fields with no source.
4. The user reviews and confirms; keep an Issues Log of open decisions.

| Case | Handling |
|---|---|
| Direct field | Field map |
| Choice values differ | **Choice Mapping** tab + field map script or a lookup table; decide a default for unknown values |
| Reference (user, group, CI, company) | Map on a unique key (email / user_name / name + company); load referenced data **first**; log unmatched values |
| Several source fields → one target | Field map script concatenation |
| No OOB target field | Put in **work notes / description** or a single "legacy data" note - **don't add a custom field** unless the business truly needs to report on it (that's customization; label it) |
| Legacy ID | Store in `correlation_id` (and `correlation_display` = source system) on task-based tables; use it as coalesce key |
| Original created/updated dates & users | Requires script with `autoSysFields(false)` in a transform script - ⚠️ not preferred; justify it and test carefully |
| Journal history (comments/work notes) | Either: (a) concatenate history into one work note "Migrated history" (simple, recommended), or (b) script into `sys_journal_field` (and history tables) with original author/date - complex, test thoroughly, label as customization |
| Attachments | Load after parent records; link by the new sys_id via the correlation ID; check size limits and allowed file types |
| States | Map to OOB states; closed records keep close code/notes; don't trigger reopen logic |

---

## 4. Load order

1. Reference data: **companies, locations, departments**
2. **Users** → **groups** → **group memberships** → roles (to groups)
3. **CIs** (through IRE) and relationships
4. Categories / services / catalog references
5. **Main records** (incident, case, legal request...) - parents before children (problem → incident links after both exist)
6. **Journal history**
7. **Attachments**
8. Relationships and post-load fixes

---

## 5. Indirect connections

If the data can't be pulled directly, **draw the flow** (see `integrations.md` section 6): export → transfer (SFTP/shared folder) → MID Server → Data Source → Import Set → Transform → target. For each hop: owner, credentials, ports, paths, schedule, and how to verify.

File agreement with the source team: format, **UTF-8 encoding** (critical for Arabic text), delimiter and quoting, header row, **date format and timezone**, file naming, one file per entity, and row counts in a control file.

---

## 6. Data cleansing (before loading)

- Remove duplicates (users by email, companies by name).
- Inactive/leaver users: load as inactive or map to a placeholder "Legacy user".
- Normalize free text to choice/reference values.
- Trim whitespace, fix encodings, validate dates.
- Agree on rules for missing mandatory data (default value vs reject).

---

## 7. Execution, reconciliation and validation

- **During load:** on the transform map, decide on **Run business rules** - turning it off avoids notifications, SLA starts and flows firing on historic data but also skips auditing/normalization; turn off notifications and integrations for migration loads in any case. This is a transform-map setting, not a change to OOB records.
- **Trial loads** on Dev/UAT (at least two full rehearsals); time each load to plan the cutover window.
- **Reconciliation** (tab in the sheet): source count vs loaded vs errored vs skipped per entity; explain every difference.
- **Sample checks** with business users (e.g. 20 records per entity, including edge cases).
- Validate reports/dashboards on migrated data.
- ⚠️ Big loads affect performance - run them off-hours and in batches.

---

## 8. Cutover, delta and rollback

- **Cutover plan** (`templates/cutover-plan` when available): timeline, owners, freeze of the legacy system, final full/delta load, validation, go/no-go criteria, communication.
- **Delta migration**: load only records changed since the last rehearsal (use a "modified since" filter at source) - coalesce prevents duplicates.
- **Rollback plan**: how to undo (delete by import set / by correlation ID filter, restore from backup / clone), and the decision point for rollback.
- After go-live: legacy system read-only; archive policy for migrated history.

## 9. Response format by mode

- **Consultant / Implementer:** scope recommendation, approach, mapping sheet (filled as far as possible), load order, flow diagram, cleansing rules, cutover/rollback plan. Then ask about technical details.
- **Developer:** plus Data Source/Transform Map configuration, transform scripts (onBefore/field map/onAfter), coalesce strategy, journal/attachment scripts, reconciliation queries.
