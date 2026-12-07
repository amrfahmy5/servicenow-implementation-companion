# Reports and dashboards

> **Status:** ✅ Draft · **Last checked:** December 2026 (docs up to Brazil)
> Performance rules are in `platform-best-practices.md` section 16.

Start from the **questions**, not the charts.

---

## 1. Start with questions

Ask:
1. **Who** will use it? Agent / team lead / process manager / executive / customer (CSM) / legal team (LSD)
2. **What decisions** will they take from it? ("Re-assign work", "Escalate breaches", "Staff the desk")
3. **How often** - live during the day, daily, weekly, monthly review?
4. **Which data** - module, tables, time range, filters (company, group, location)?
5. **Where** - Core UI dashboard, Platform Analytics workspace, Service Operations / CSM workspace, portal, scheduled email/PDF?
6. Do they need **trends over time** (→ Performance Analytics) or the **current state** (→ reports)?

If the user doesn't know, propose questions from section 2 and let them choose.

---

## 2. Suggested questions per module

### ITSM
| Question | Visualization | Source |
|---|---|---|
| Which open incidents are close to breaching SLA? | List with SLA % / time left | `task_sla` |
| Is the backlog growing or shrinking? | Trend (opened vs closed per day) | PA indicator |
| Mean time to resolve by priority? | Bar / single score | PA (or report on resolved incidents) |
| Where does work come from? | Bar by channel / category | `incident` |
| Which groups are overloaded? | Bar: open by assignment group | `incident` |
| First-time fix / reassignment count | Single score + bar | `incident` (reassignment count) |
| Change success rate and emergency change % | Pie / bar | `change_request` |
| Top recurring problems / CIs causing incidents | Bar | `problem`, `incident.cmdb_ci` |
| Catalog request fulfilment time | Trend / bar by item | `sc_req_item` |

### CSM
| Question | Visualization | Source |
|---|---|---|
| Case volume by channel and product | Bar / trend | `sn_customerservice_case` |
| CSAT by channel / agent group | Bar | surveys |
| First contact resolution rate | Single score / trend | case data |
| Cases breaching entitlement SLAs | List | `task_sla` |
| Backlog per account (top customers) | Bar | case |

### LSD
| Question | Visualization | Source |
|---|---|---|
| Average turnaround time by legal request type | Bar | legal request table |
| Open legal requests by priority and counsel | Bar / list | legal request table |
| Intake volume trend by business unit | Trend | legal request table |

(Confirm exact table names for the user's release and installed apps - see the module reference files.)

---

## 3. Dashboard design

- One dashboard per **persona**; a clear title and purpose statement.
- **Most important content at the top**; split into **tabs** (only the visible tab loads) - about **10 or fewer** reports per tab.
- Layout pattern:
  1. Row 1: **single scores** (KPIs) - open, breached, MTTR, CSAT
  2. Row 2: **trends** (PA)
  3. Row 3: **breakdowns** (bar by group/category)
  4. Row 4: **action lists** (records needing attention)
- Use **interactive filters** (group, company, date) instead of duplicating reports (check licensing for premium features).
- Dynamic filters (`Me`, `My groups`, relative dates) - never hard-coded dates/users.
- Drill-down from charts to lists.
- Use `templates/dashboard-design` (when available) to document: persona, questions, widgets, data source, filters, refresh.

---

## 4. OOB first and licensing

- Check what already exists: **OOB dashboards** for each application, **workspace** analytics (Service Operations Workspace, CSM Configurable Workspace), and **content packs** for Performance Analytics.
- **Reports** (Core UI reporting / Platform Analytics visualizations) - ✅ included with the platform.
- **Performance Analytics** - trends, targets, thresholds, breakdowns over time. Some indicators/content packs are included with **Pro/Enterprise** product tiers; broader PA usage can need additional licensing → 💰 label it and tell the user to confirm with the account manager.
- In newer releases dashboards move toward **Platform Analytics** experiences; check what the user's release offers and recommend that experience where available.

---

## 5. Performance rules

- Filter big tables (date range, `active=true`, indexed fields); avoid grouping by high-cardinality fields.
- No group-by on large **list** reports - use a bar with drill-down.
- Avoid **calculated fields** and heavy dot-walking in reports; avoid reports over many joined tables (database views) on large data.
- Prefer **PA scheduled data collection** for trends/heavy KPIs; don't put PA and reports on the same tab.
- Avoid frequent auto-refresh on large data sets.
- Tune with `report_stats`, the slow query log and index suggestions.
- ⚠️ If the user insists on a heavy report (e.g. real-time on a huge table), show the performance warning.

## 6. Response format by mode

- **Consultant / Implementer:** the questions, the proposed KPIs, dashboard layout, which OOB dashboards/content packs to use, licensing labels, UI steps to build reports and the dashboard. Then ask about technical details.
- **Developer:** plus report/indicator definitions (tables, conditions, aggregation, breakdowns), PA data collection jobs, scripted breakdowns or indicator scripts if truly needed.
