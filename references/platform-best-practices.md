# ServiceNow Platform Best Practices

Platform-wide technical best practices that apply to every module. Module-specific practices live in `references/modules/*.md`.

- **Compiled from:** ServiceNow product documentation (Yokohama → Brazil releases), ServiceNow Developer / Technical Best Practices, ServiceNow Technical Support Performance team articles, Security Center / Security Posture guidance, and ServiceNow Community expert articles. Full source list at the end.
- **Last checked:** December 2026 (latest release at that time: **Brazil**).
- Everything here is paraphrased guidance, not a copy of the docs. When a rule depends on release details, verify on docs.servicenow.com.

How to use this file:
- Apply these rules silently in every answer; mention a rule explicitly only when it changes the recommendation or the user is about to break it.
- When the user's request conflicts with a rule here, say so, explain the risk, and offer the compliant alternative (see `SKILL.md` sections 4, 6 and 7).

---

## 1. Configuration vs customization

**Definitions (ServiceNow's own):**
- **Configuration** - tailoring with the platform's built-in tools without changing baseline code or flows (properties, choice lists, assignment rules, form/list layouts, UI policies, notifications, SLAs...).
- **Customization** - changing baseline flows or code, or adding scripts, custom tables, integrations, custom widgets/portals or workflow changes. Customizations create records in the Customer Updates table (`sys_update_xml`), are **skipped** during upgrades, raise technical debt, and issues caused by custom code are not supported by ServiceNow Support.
- **Personalization** - user-level look and feel; no upgrade or support impact.

**Rules:**
1. Maximize configuration before customizing.
2. Build genuinely new functionality as a **scoped application**, not as edits to existing products.
3. **Add before edit** - add a new field or record instead of changing an existing one's type or behaviour.
4. Don't reuse OOB names for custom objects.
5. If an OOB object truly must change, ServiceNow's guidance is to **update it in place rather than copy it** (exceptions: Service Portal widgets and items designed for reuse, which you clone). A modified OOB record shows up in the upgrade's skipped list for review; a hidden copy silently stops receiving fixes. **Skill rule:** always ask the user first - new record or modify in place (see `SKILL.md` section 4).
6. Document every customization with its business justification; before an upgrade, review whether it can be reverted to OOB. Keep the original OOB version (export XML / note the sys_id) so it can be restored.
7. Consider an **Enhancement Request** to ServiceNow instead of customizing.
8. Limit fields added to forms - more fields means slower form loads.
9. Cover customizations with ATF tests and re-verify them after every upgrade.
10. Run Instance Scan / HealthScan regularly to find unnecessary customizations (section 18).

---

## 2. General coding standards

- Write readable code: meaningful names, comments explaining *why*, whitespace, small functions.
- **Descriptive, unique variable names** - never the generic `gr`; generic names collide with other scripts in the same execution context and make errors hard to trace.
- **No hard-coded values** - sys_ids, instance URLs, group names, emails go in **system properties** (or `sys_ui_message` for text). Hard-coded sys_ids differ between instances and are flagged by Instance Scan/HealthScan.
- **Check values before using them** - a `null`/`undefined` field name or value in a query can return the whole table or match empty rows. Consider the `glide.invalid_query.returns_no_rows` property and the GlideQuery API, which fails fast on invalid queries.
- **Logging:** use `gs.info()` / `gs.warn()` / `gs.error()` / `gs.debug()` (scoped-safe); avoid heavy `gs.log()` use. Remove debug statements, `gs.addInfoMessage()` used for debugging and `alert()` before marking an update set Complete.
- Put reusable server logic in **Script Includes**, never duplicated across Business Rules, UI Actions, flows and REST resources.
- Never use `gs.sleep()` outside testing - it blocks a worker thread. Schedule future work with `gs.eventQueueScheduled()`, a scheduled job, or a flow "Wait for a duration".
- Use condition builders and no-code options before script fields.

---

## 3. Server-side scripting

### 3.1 Business Rules
| When | Use for |
|---|---|
| **before** | Setting/validating fields on the current record before save; can abort the operation. Changes save automatically - no `update()` needed. |
| **after** | Updating *related* records, firing events/notifications after the DB operation. |
| **async** | Long-running work, bulk updates, integrations - anything the user doesn't need to see immediately. Prefer async over after when possible. |
| **display** | Sending server data to the client via `g_scratchpad`. Keep it light - it runs on every form load. |

Rules:
- Keep each rule small and single-purpose.
- **Always set a Condition** (filter or condition script) so the rule runs only when needed - also makes debugging easier.
- **Never `current.update()`** in a Business Rule - it causes an extra DB operation, duplicate notifications and recursion.
- Don't modify OOB Business Rules - add a new one with an appropriate Order.
- Use Script Includes instead of **global** Business Rules for shared logic.
- Avoid client-callable Business Rules (use a client-callable Script Include + GlideAjax).
- Limit the records processed by queries inside the rule.

### 3.2 Before Query Business Rules
They run on almost every list, form, report and background query - often thousands of times per minute.
- Use them only as a **last resort**; prefer roles, ACLs or Domain Separation for data segregation.
- Keep the number of distinct query shapes small; centralize query building in a Script Include.
- Make sure supporting **indexes** exist - new conditions change execution plans.
- Avoid OR conditions and CONTAINS filters on GlideList fields (e.g. `watch_list`).
- Store the segregation field directly on the table (one value per record) instead of joining through several tables.
- Cache rarely-changing data (e.g. a user's region) instead of re-querying it.
- Remember they also fire for queries made by other scripts - guard against unintended runs and recursion.

### 3.3 GlideRecord / GlideAggregate performance
1. Query on **indexed** fields where possible (`sys_id`, `number`, `active`...).
2. **Limit results** - `setLimit()` on large tables; `setLimit(1)` for existence checks.
3. Count with **GlideAggregate**, never `getRowCount()` on large tables. Call `setGroup(false)`/`setOrder(false)` when grouping/sorting isn't needed. For heavy or frequent aggregation, use pre-aggregated data (Performance Analytics).
4. Use `get(fieldName, value)` - not the one-argument `get(value)`, which can trigger several unintended queries. Validate both arguments.
5. Don't store GlideElement objects in arrays - store `getValue()` strings.
6. Avoid unnecessary dot-walks: use `getValue('ref_field')` for a reference's sys_id; prefetch needed dot-walked fields with `addExtraField()`.
7. Keep arrays/objects small and dereference large ones - the JVM has limited memory.
8. Avoid huge or nested loops and deep recursion; add size/depth limits and cycle detection.
9. Never query inside a loop over another query's results if a single query (or `addJoinQuery`) can do it.
10. Don't spawn many heavy concurrent operations at once (broad record watchers, auto-loading UI queries).
11. Use asynchronous methods when the transaction doesn't need the result (async Business Rules, `RESTMessageV2.executeAsync()` - and don't pair `executeAsync()` with `waitForResponse()`, which makes it synchronous again).
12. Use **GlideRecordSecure** when code acts on behalf of a user and must respect ACLs (Scripted REST resources, client-callable Script Includes).

---

## 4. Client-side scripting

### 4.1 Choose the right tool
| Need | Recommended | Avoid |
|---|---|---|
| Mandatory / read-only / visible | **UI Policy** (no code, has Order, runs after client scripts) | Client Script |
| Rule that must hold for imports, APIs, list edits too | **Data Policy** ("Use as UI Policy on client" for both) | UI Policy only |
| Data known before the form loads | **Display Business Rule + `g_scratchpad`** | onLoad GlideAjax / GlideRecord |
| Data needed after a user action | **Asynchronous GlideAjax** (`getXML` / `getXMLAnswer`) | `getXMLWait()`, client GlideRecord |
| One field from a referenced record | `g_form.getReference()` **with a callback**, or GlideAjax | `getReference()` without callback |
| Validate input before submit | Client Script (plus server-side validation) | Server-only validation |

### 4.2 Client Script rules
- Wrap code in functions to avoid variable collisions.
- Client Scripts have no Condition field, so exit early: return when `isLoading` (unless needed on load), when `newValue` is empty, or when `newValue == oldValue`.
- Check data already on the form before calling the server.
- Pass the display value as the 3rd argument of `g_form.setValue()` on reference fields to avoid an extra synchronous server call.
- No DOM manipulation - use the GlideForm (`g_form`) API; DOM structure changes between releases.
- No **global** Client Scripts (table = Global) - they load on every page; attach to a base table (e.g. `task`, `cmdb_ci`) instead.
- Set the Order field when scripts can conflict.
- Let the form finish loading before changing record values.
- Client Scripts and UI Policies apply to forms only (except `onCellEdit`). Protect list editing with ACLs/Business Rules, Data Policies, an `onCellEdit` script, or by disabling list edit.
- Client-side rules are **UX, not security** - always enforce important rules server-side.

---

## 5. Security

### 5.1 Access Controls (ACLs)
- Plan the access model before building: roles, groups, which tables/fields are sensitive.
- **Least privilege**; assign roles to **groups**, then add users to groups - not roles directly to users.
- ACL evaluation cost: **roles (fastest) → conditions → scripts (slowest)**. Shield scripts behind roles and conditions; keep scripts simple, with no heavy queries or loops. ACLs are evaluated per record, so a slow script on a list or report multiplies fast.
- Prefer role / condition / reference-based ACLs; use scripts only for logic that can't be expressed otherwise (e.g. ownership).
- Debug with ACL debugging and validate with **Access Analyzer**.
- Don't modify OOB ACLs - add new ones.

### 5.2 Secure coding
- Use **GlideRecordSecure** (or `canRead()/canWrite()/canCreate()/canDelete()`) in code exposed to users or APIs.
- Enable `glide.script.secure.ajaxgliderecord` (ACL checks on GlideAjax record access) - note it is **non-revertible**; test first.
- Escape output to prevent XSS (Jelly/UI pages, widgets); never inject user input into `innerHTML`.
- Never store credentials in scripts - use Connection & Credential Aliases / credential records.
- Follow ServiceNow's Secure Coding Guide.

### 5.3 Instance hardening checklist (Security Posture / Security Center)
Most important items for implementations:
- Run the **Security Center hardening** tool; keep the compliance score near 100% (ServiceNow's minimum target is 83%) without breaking functionality.
- Install/activate the **High Security** plugin (test outside production first).
- Change default passwords on built-in demo accounts; disable blank-password logins; enforce strong password policy for local accounts.
- Use **SAML SSO with MFA**; remove the "Remember me" option.
- Restrict access by **IP address** where possible; require TLS 1.2+.
- Restrict attachment types/sizes by role; block unauthenticated image access.
- Hide SQL error messages from browsers.
- Enable **auditing** on sensitive tables; monitor login failures and security events; forward logs to a SIEM; archive logs beyond default rotation if required.
- Control email: SPF, system address filters for accepted sender domains, controlled auto user creation from email.
- Use **mutual TLS (certificate-based auth)** for integrations where the provider supports it.
- Consider the ServiceNow **Access Control** plugin (default-deny for ServiceNow personnel access).
- Apply patches promptly; appoint a security contact; review the Shared Responsibility Model.
- Encrypt sensitive data (Key Management Framework, column-level encryption where licensed).

---

## 6. Flows (Workflow Studio / Flow Designer)

- Build flows inside a **scoped application** and deploy through the application repository where possible.
- Deactivate existing automations (Business Rules, workflows) before replacing them with flows - avoid duplicate logic.
- Keep flows short and modular; **≤ 25 actions** per flow (system max 50) - move logic into **subflows**. Actions = single-purpose steps; subflows = reusable composite logic.
- Prefer **record triggers** with conditions over wait conditions; give flows on the same table distinct trigger conditions. Record triggers don't fire for imports or update set commits.
- Use Service Catalog triggers for catalog items; scheduled triggers for timed runs.
- Wait conditions: only on fields of the current record (no dot-walks, no catalog variables); cancel flows whose waits can never be met.
- Loops: keep For Each / Do Until ≤ 1000 iterations; batch large data sets; don't raise `sn_flow_designer.max_iterations`. Set **max records** on Look Up Records.
- No `gs.sleep()` - use "Wait for a duration".
- Use data pills, not scripted inputs; keep inline scripts for small non-reusable logic; call Script Includes for shared code; use built-in actions and transform functions instead of re-implementing them in script.
- Error handling: put recovery steps in the Error Handler section; use subflows to centralize corrective actions; keep error conditions few and ordered from specific to general.
- Use **flow roles** for data access rather than running everything as System User.
- Run flows in the background by default; reserve high priority for short critical flows; keep flow reporting **off** in production.
- With a MID Server, minimize switching between instance and MID steps.
- Prefer the **Send notification** action (with a "Triggered" notification) over the legacy Send email action.
- Test flows and subflows on non-production with representative data before activating.
- Give flows, subflows and actions unique, descriptive names.

---

## 7. Service Catalog

- Reuse variables through **variable sets**; put shared catalog UI policies / client scripts on the set so they're written once.
- Reference variable sets by their **internal name** in scripts.
- Multi-row variable sets (MRVS): item-level UI policies/client scripts don't apply to MRVS variables - define them inside the MRVS; `onSubmit` catalog client scripts aren't supported in an MRVS; some variable types aren't supported.
- Prefer catalog UI policies over catalog client scripts for visibility/mandatory/read-only.
- Fulfil with Flow Designer (catalog triggers), not legacy workflows, for new items.
- In scripts, read variables with `current.variables.<name>` (and `<set>.<name>` for sets).

---

## 8. Notifications

- Send only what users need; avoid notifying the person who made the change.
- Use **event-based** triggering for complex conditions or when triggered from flows/workflows - also easier to debug.
- Keep reusable content in **email templates**; create mail scripts under *System Notifications → Email → Notification Email Script* and include them with `${mail_script:name}`.
- When sending to groups, check **Include members** on the group if all members should receive it.
- Don't expose the instance's `@service-now.com` mailbox to users - route through your own company address.
- Leave OOB notifications as delivered where possible; add new notifications rather than rewriting OOB ones.
- Discourage inbound email as a primary ticket-creation channel; prefer portal/catalog.

---

## 9. Service Portal / widgets

- Look for an existing OOB or community widget before building; **clone** OOB widgets rather than editing them.
- Keep data sets small; put data-heavy widgets on separate pages.
- Fetch data with **Scripted REST APIs or `server.get()`** with an action, instead of repeated `server.update()` (which returns the whole widget).
- Use the server script to set up initial state.
- Use a publish/subscribe service for events instead of `$rootScope.$broadcast`.
- Share lightweight UI code with directives / Angular providers.
- Avoid auto-refreshing widgets - they generate continuous requests (even overnight); if unavoidable, use long intervals.
- Design for mobile, wrap strings for translation, use SCSS variables, meet accessibility guidelines.
- Diagnose slowness with widget performance metrics, async widget loading and browser dev tools.

---

## 10. Integrations

### 10.1 Choosing the approach
1. OOB **IntegrationHub spoke** or **Service Graph Connector** (CMDB) first.
2. **Table API / Import Set API** before Scripted REST - prefer the native API when it covers the need.
3. Scripted REST API only for custom contracts or orchestration.

### 10.2 Scripted REST API good practices
- Follow REST conventions (GET read, POST create, PUT/PATCH update, DELETE destroy; meaningful resource paths).
- **Version** the API; create a new version for breaking changes and encourage clients to call a specific version.
- Return informative status codes and bodies; use the built-in error objects (or a custom `ServiceError`).
- Require **authentication and authorization**; use GlideRecordSecure to respect ACLs; use API access policies.
- Validate input; never trust client data.
- Build repeatable tests (Postman, ATF inbound REST steps).

### 10.3 Outbound and runtime
- Use **async** outbound calls (async Business Rules, flows, `executeAsync()`); never block a user transaction on an external system.
- Store endpoints/credentials in Connection & Credential Aliases, not in scripts.
- Prefer certificate-based (mutual TLS) or OAuth authentication; dedicated integration users with minimum roles.
- Log requests/responses at the right level (Outbound HTTP logging) and plan retries and error handling.

### 10.4 MID Server
- One MID Server per purpose (e.g. Discovery vs integrations) where volume justifies it; dedicated hosts for CPU-heavy products.
- Size and place MID Servers close to the systems they reach; follow the documented system requirements; plan for redundancy (MID clusters).

---

## 11. Data import and CMDB

### 11.1 Import Sets & Transform Maps
- **Coalesce on unique, indexed fields** - non-indexed coalesce fields cause slow imports; coalescing on a reference field can create duplicates if the referenced data has duplicates.
- Split large loads into batches of about **100,000 rows**.
- Keep total import set table rows low (ServiceNow cites about 5 million) and keep the Import Set cleanup job active.
- Unchecking **Run business rules** on the transform map speeds up imports but also skips auditing, engines and field normalization - decide deliberately.
- Reference field mapping validates sys_ids (overhead); multiple transform maps on one source create one import row per map.
- Use `onBefore` transform scripts to skip/clean rows early; `onAfter` for related updates. Name data sources and transform maps clearly.
- Review staged data before transforming; test mappings in non-production first.

### 11.2 CMDB
- Write CIs through the **Identification and Reconciliation Engine (IRE)** - Discovery, Service Graph Connectors, IntegrationHub ETL, or the IRE APIs - never raw inserts.
- Keep IRE payloads to **≤ 500 CIs**.
- Keep identification/reconciliation rules close to OOB - heavily modified IRE rules break Discovery.
- Follow CSDM for the data model; populate only the classes and attributes your processes actually use.
- Use stable unique identifiers (serial number, correlation ID) and data source precedence rules.

---

## 12. Update sets

Planning:
- Source and target must be on the **same release**.
- Keep each update set to a small or medium unit of work (split anything above ~1,000 updates).
- Keep base system sys_ids aligned: provision instances properly and refresh non-prod by **cloning from production**.
- Use **one migration path** (Dev → UAT → Pre-Prod → Prod); never move the same set from multiple sources.
- Use clear naming with sequence numbers so sets apply in order (see the naming convention in `update-sets-deployment.md`).
- Commit to Production outside business hours.

Working:
- Confirm the correct update set is selected before every change.
- **Never delete** update sets; never back out the **Default** update set.
- Don't edit the `update_set` field of a customer update; to move a change, switch sets, make a trivial edit, save, revert, save.
- Don't mark a set Complete until ready; don't reopen completed sets - create a new one.
- Use **Merge Update Sets** / Update Set Batching (parent sets), not manual merging.
- Fix UAT findings in a **new** set built in Dev and promote both in order.
- **Always Preview** before Commit and resolve every problem consciously.
- Keep a list of manual steps and data loads that aren't captured by update sets.
- Don't use update sets to install applications - use the application repository or Store.
- Don't keep update sets open across an upgrade.

---

## 13. Upgrades and skipped records

- Fewer OOB modifications = fewer skipped records. Configuration over customization is the main lever.
- After each upgrade, process **Skipped Changes to Review** in Upgrade History: **retain**, **revert to base**, or **merge** - using the diff/merge tool.
- Document each decision on the skipped record for future upgrades.
- Resolve skips in a lower instance and capture the decisions in an update set for Production.
- Re-test everything that was skipped/merged (run the ATF suites).
- Stay within ServiceNow's supported-release window; apply patches promptly.

---

## 14. Cloning

- Use a **clone profile** with explicit **exclusions** (tables copied as structure without data) and **preservers** (target data kept).
- Typical items to preserve on the target: integration endpoints/credentials, MID Server config, SSO/LDAP configuration, email settings, in-progress development (export update sets as XML before the clone).
- Preserve or exclude `sys_user`, roles and group-membership tables **together** - partial handling can lock users out.
- Excluding audit/log data speeds up the clone but the activity stream on records won't match the source.
- Limit cloned task history (e.g. last 90 days) for speed when full history isn't needed.
- Schedule and announce clones; run the post-clone checklist: disable/redirect outbound email, repoint integrations, check scheduled jobs, MID Servers and SSO.
- Mark completed Production update sets as **Ignore** so they aren't reapplied after clone.

---

## 15. Automated Test Framework (ATF)

- **Never run ATF on Production** - test execution is disabled there by default; run on Dev, UAT, Pre-Prod.
- Tests should **create their own data** (users, records); don't use, modify, delete or impersonate existing records/users, and don't disable Business Rules or properties in tests.
- Avoid tables that extend `sys_metadata` and system tables in tests.
- Design tests to run **in parallel**; use mutual exclusion rules only for tests that truly conflict.
- Use **parameterized tests** instead of duplicating tests with different data.
- Use a naming standard such as `<App prefix>: <functionality tested>`; group tests into **suites** (e.g. per module and a master suite).
- Set the domain explicitly in domain-separated instances.
- Prefer server-side steps where possible - faster and not affected by browser throttling.
- Start from ServiceNow's **Quick Start Tests** where they exist; build tests alongside development; re-run suites after every upgrade.
- Custom UI pages need re-retrieved components when tests move between instances.

---

## 16. Reporting and dashboards

- Check OOB content packs, workspaces and dashboards first.
- Design **persona-based** dashboards with a clear purpose; most important content at the top; split into **tabs** (only the visible tab loads) - aim for about 10 or fewer reports per tab.
- Fewer, well-maintained reports; clear names and descriptions; no near-duplicates; don't overshare.
- Use **dynamic/relative** filters (`Me`, `This month`) - never hard-coded dates.
- Filter large tables (date ranges, `active=true` on indexed fields); avoid grouping by high-cardinality fields; avoid group-by on large list reports (use a bar chart with drill-down).
- Avoid **calculated fields** in reports - maintain a real field via Business Rule or use function fields.
- Prefer **Performance Analytics** (scheduled data collection) for trends and heavy KPIs; don't mix PA and reports on the same tab.
- Tune with `report_stats`, the slow query log and index suggestions.

---

## 17. Data management

- Define a **data retention policy** per table with the business and compliance teams.
- Use the **Data Management console**: **archive rules** (move inactive records to archive tables, optionally **destroy rules** later), **table cleaner** for logs/transient data, and audit cleanup policies.
- For email, use the **Email retention** plugin's rules - don't create custom archive rules on the email table.
- Never mass-delete with scripts on huge tables (locks, outages) - use batched, supported jobs off-peak, test on sub-prod, and involve ServiceNow Support for very large clean-ups (e.g. `sys_audit`).
- Watch fast-growing tables (Growth 30 days) and act early.

---

## 18. Instance health tools

| Tool | Use |
|---|---|
| **Instance Scan** | Built-in checks for security, upgradability, manageability, UX and performance. **Full scan** for the instance; **point scan** for a single record, update set or application - run point scans on update sets before promotion. Custom checks can enforce your own standards. |
| **HealthScan / Impact Platform Health** | ServiceNow-run assessment against hundreds of leading-practice definitions in five categories (security, upgradability, performance, manageability, usability). Flags e.g. hard-coded sys_ids, too many Business Rules on a table, excessive `gs.log`. |
| **Security Center** | Hardening score, security scanner, security posture best practices. |
| **Upgrade Center** | Upgrade preview and skipped-records review. |
| **Performance dashboards / slow query log / index suggestions** | Platform performance tuning. |

---

## Sources

Official ServiceNow documentation (docs.servicenow.com / servicenow.com/docs):
- Client script best practices - https://www.servicenow.com/docs/r/api-reference/scripts/client-script-best-practices.html
- Business rules and script includes - https://www.servicenow.com/docs/r/application-development/business-rules-and-script-includes.html
- Get started with update sets (Zurich) - https://www.servicenow.com/docs/r/zurich/application-development/system-update-sets/get-started-update-sets.html
- General guidelines for Workflow Studio flows, subflows and actions (Zurich) - https://www.servicenow.com/docs/r/zurich/build-workflows/workflow-studio/design-considerations-consolidated.html
- Customization vs configuration (Zurich) - https://www.servicenow.com/docs/r/zurich/servicenow-platform/service-catalog/customization-vs-configuration-concepts.html
- Security Posture Console - Best Practices - https://www.servicenow.com/docs/r/GypxAX2jEErwkCxugICKdg/aYFZEq770SEdvOv8nqTSDA
- Require AJAXGlideRecord ACL checking - https://www.servicenow.com/docs/r/zurich/platform-security/instance-security-hardening-settings/sc-enabling-ajaxgliderecord-acl-checking.html
- Scripted REST APIs good practices - https://www.servicenow.com/docs/r/api-reference/rest-api-explorer/scripted-rest-good-practices.html
- ATF design considerations - https://www.servicenow.com/docs/r/yokohama/application-development/automated-test-framework-atf/automated-test-framework-design-considerations.html
- General guidelines for developing widgets (Zurich) - https://www.servicenow.com/docs/r/zurich/platform-user-interface/service-portal/general-guidelines-developing-widgets.html
- Plan before you build - https://www.servicenow.com/docs/r/zurich/application-development/building-applications/plan-before-you-build.html
- Import set key concepts - https://www.servicenow.com/docs/r/integrate-applications/system-import-sets/c_ImportSetsKeyConcepts.html
- CMDB identification best practices - https://www.servicenow.com/docs/r/servicenow-platform/configuration-management-database-cmdb/best-practices-id-reconcile.html
- Process the skipped records list - https://www.servicenow.com/docs/r/platform-administration/upgrade-center/uc-process-skipped-records.html
- Data management overview - https://www.servicenow.com/docs/r/platform-administration/data-management-overview.html
- Notifications (developer guide) - https://www.servicenow.com/docs/r/zurich/application-development/building-applications/notifications.html
- HealthScan - https://www.servicenow.com/docs/r/impact/healthscan.html

ServiceNow Technical Support / Community:
- Performance Best Practices for Server-side Coding - https://www.servicenow.com/community/developer-articles/performance-best-practices-for-server-side-coding-in-servicenow/ta-p/2324426
- Performance Best Practice for Before Query Business Rules - https://www.servicenow.com/community/developer-articles/performance-best-practice-for-before-query-business-rules/ta-p/2303806
- Best Practices: Reporting - https://www.servicenow.com/community/platform-analytics-articles/best-practices-reporting/ta-p/2303649
- Six common performance pitfalls in Service Portal - https://www.servicenow.com/community/now-platform-blog/six-common-performance-pitfalls-in-service-portal-and-how-to/ba-p/2267172
- Flow Designer best practices (Workflow Automation CoE) - https://www.servicenow.com/community/workflow-automation-articles/flow-designer-best-practices-general-workflow-automation-coe/ta-p/2359985
- Best practices for managing skipped updates - https://www.servicenow.com/community/developer-blog/best-practices-to-manage-skipped-updates-effectively-during/ba-p/3421456
- Improve import set performance with coalesce index - https://www.servicenow.com/community/developer-blog/improve-import-set-performance-with-the-coalesce-index-feature/ba-p/2266125
- MID Server best practices - https://www.servicenow.com/community/itom-articles/mid-server-best-practices/ta-p/2326878
- Best practices for using ATF - https://www.servicenow.com/community/developer-blog/best-practices-for-using-atf/ba-p/2274667
