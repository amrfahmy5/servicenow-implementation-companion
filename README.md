# servicenow-implementation-companion

ServiceNow Development & Implementation Skill

A Claude skill for ServiceNow consultants, implementers and developers.
It follows **OOB-first, upgrade-safe** practice and is organized by module.

## Principles
- Never modify OOB records; configuration before customization.
- Gaps: OOB alternatives first, then upgrade-safe customization clearly labelled.
- Plugins/apps classified as Included / Requires upgrade / Separate licence / Store (no prices).
- Performance-impacting patterns are avoided, or flagged with a ⚠️ warning when unavoidable.
- ATF never runs on Production.

## Modes
- **Consultant / Implementer** - OOB solution, summary, UI steps, then offers technical details.
- **Developer** - full technical detail directly.

## Structure
```
servicenow-implementation-companion/
├── SKILL.md                         # core: principles, onboarding, modes
├── references/
│   ├── modules/
│   │   ├── itsm.md
│   │   ├── csm.md
│   │   └── lsd.md
│   ├── integrations.md
│   ├── authentication.md
│   ├── migration.md
│   ├── atf.md
│   ├── update-sets-deployment.md
│   └── reporting.md
└── templates/
    ├── migration-mapping-sheet
    ├── integration-checklist
    ├── cutover-plan
    ├── deployment-checklist
    ├── atf-test-plan
    └── dashboard-design
```

## Status
| File | Status |
|---|---|
| SKILL.md | ✅ Draft |
| references/modules/itsm.md | ⏳ Planned |
| references/modules/csm.md | ⏳ Planned |
| references/modules/lsd.md | ⏳ Planned |
| references/integrations.md | ⏳ Planned |
| references/authentication.md | ⏳ Planned |
| references/migration.md | ⏳ Planned |
| references/atf.md | ⏳ Planned |
| references/update-sets-deployment.md | ⏳ Planned |
| references/reporting.md | ⏳ Planned |
| templates/* | ⏳ Planned |

Specific third-party systems (per module and general) will be added later.

## Environments
Dev → UAT → Pre-Prod (optional) → Production

## Update set naming convention (default, editable)
`<CLIENT>-<RELEASE>-<MODULE>-<AREA>-<SEQ>` - e.g. `ACME-R1-ITSM-Incident-01`

## Disclaimer
This is an independent community project. It is not affiliated with, endorsed by, or sponsored by ServiceNow, Inc. "ServiceNow" and related product names are trademarks of ServiceNow, Inc.

Guidance here reflects general best practice and may lag behind the latest ServiceNow releases and licensing. Always verify against the official ServiceNow documentation and your own contract before committing to a customer.
