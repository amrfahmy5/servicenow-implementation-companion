# Automated Test Framework (ATF)

> **Status:** ✅ Draft · **Last checked:** December 2026 (docs up to Brazil)
> ATF design rules are also summarized in `platform-best-practices.md` section 15.

Goal: the user can run **one Master Suite** after any change and know whether the whole system still works - safely, never on Production.

---

## 1. What exists OOB (tell the user first)

| Feature | Notes |
|---|---|
| **Quick Start Tests** | Ready-made tests/suites shipped with many applications (e.g. Change Management needs its ATF tests plugin, `com.snc.change_management.atf`). Activate the related ATF plugin, **copy** the quick start test and adapt it to your data - don't edit the original |
| **Test steps** | Forms (open, set values, submit, validate), server (record insert/query/validate, run server script), Service Catalog (order item, set variables), Flows/Workflow Studio, REST (inbound REST calls), Service Portal, impersonation/create user, custom UI |
| **Test suites** | Ordered groups of tests and child suites; can be **scheduled** |
| **Parameterized tests** | One test, many data sets |
| **Client Test Runner** | Browser tab that runs UI steps (desktop browsers only) |
| **ATF properties** | `sn_atf.runner.enabled` (run tests - **off by default**), `sn_atf.schedule.enabled` (scheduled suites) |
| **Store apps** | ATF Test Generator, Cloud Runner (check availability/licensing on the Store) |
| **CI/CD** | Pipelines / CICD API can run ATF suites automatically after deployments |

---

## 2. Suite structure

```
[MASTER] <Client> Regression Suite          ← run this one after every change
├── [SUITE] Platform smoke (login, portal, notifications basics)
├── [SUITE] ITSM
│   ├── Incident: create → assign → resolve → close
│   ├── Incident: major incident path
│   ├── Problem: create from incident → RCA → resolve
│   ├── Change: normal (request → assess → approve → implement → close)
│   ├── Change: standard from template
│   ├── Request: order catalog item → approve → fulfil → close
│   └── Knowledge: create → review → publish
├── [SUITE] CSM
│   ├── Case: portal creation by contact → assign → resolve → close
│   └── Case: entitlement / SLA check
├── [SUITE] LSD
│   └── Legal request: submit → triage → assign → complete
├── [SUITE] Integrations (inbound REST tests, mocked outbound)
└── [SUITE] Security (role-based access checks with created users)
```

Naming standard: `<APP>: <functionality>` - e.g. `ITSM: Incident resolve and close`, suites `[SUITE] ITSM`, master `[MASTER] ACME Regression`.

Order inside a suite: fast **server-side** tests first, UI tests after. Design tests to be **independent** so they can run in parallel.

---

## 3. How Claude designs tests

1. Read the requirement, user story or the flow that was built.
2. Produce a **test plan** (`templates/atf-test-plan` when available): scenario · preconditions · steps · expected result · role/user · data · type (UI/server/REST).
3. Cover: happy path, negative cases (missing mandatory, wrong role), each approval branch, each state transition, notifications/events triggered, SLA start/stop where relevant.
4. Convert each scenario into ATF steps:
   - **Consultant / Implementer:** step-by-step to build it in the UI (*Automated Test Framework → Tests → New → Add Test Step → …*), which step type, which field values, which assertion.
   - **Developer:** additionally, server script steps (`Run Server Side Script` with assertions), reusable custom step configs, parameterized data sets.
5. Always start with **Create a User** steps (with the needed roles/groups) and create the test's own data.
6. Group into the right suite and add to the Master Suite.

Test data rules (from ServiceNow's design considerations):
- Create new data in the test; don't use, modify or delete existing records; don't impersonate real users; don't disable Business Rules/properties in tests.
- Avoid system tables and tables extending `sys_metadata`.
- Set the domain explicitly in domain-separated instances.

---

## 4. Production safety (mandatory)

- ⛔ **Never run ATF on Production.** Test execution (`sn_atf.runner.enabled`) is disabled by default to prevent accidental runs on production - keep it that way. Allowed: **Dev, UAT, Pre-Prod**.
- If the environment is unclear, **treat it as Production and ask**.
- ATF rolls back the data it creates, but **side effects outside the instance are not rolled back**: emails sent, outbound integration calls, events consumed by other systems. Before running:
  - Disable or redirect outbound **email** on that instance
  - Point integrations to test endpoints or **mock** them
- **After a clone** (Pre-Prod is often cloned from Production): confirm endpoints, credentials and email are not production before any run; enable `sn_atf.runner.enabled` on the target (ServiceNow suggests a clone data preserver for the ATF properties so they survive clones).
- Run large suites outside business hours on shared instances.

---

## 5. When to run

| Moment | What |
|---|---|
| After each change in Dev | Related module suite |
| Before promoting update sets | Master Suite on Dev |
| After committing to UAT / Pre-Prod | Master Suite |
| After an upgrade / patch (non-prod first) | Master Suite + review failures with skipped records |
| Scheduled | Nightly or weekly Master Suite on UAT (`sn_atf.schedule.enabled`) |
| CI/CD pipeline | Automatically after app install in the test instance |

Failure handling: open the test result → failing step → screenshot/log → decide: real defect, test data issue, or expected change (update the test in a new update set).

## 6. Response format by mode

- **Consultant / Implementer:** what exists OOB, suite design, test plan, UI steps to build tests, safety checklist, how to run the Master Suite. Then ask about technical details.
- **Developer:** plus server-side script steps, custom step configurations, parameterized data, CI/CD hook-up.
