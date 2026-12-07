# servicenow-implementation-companion

ServiceNow Development & Implementation Skill

A Claude skill for ServiceNow consultants, implementers and developers.
It follows **OOB-first, upgrade-safe** practice and is organized by module.

## Principles
- OOB records are not touched by default; if one must change, the skill asks first: new record or modify in place. Configuration before customization.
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
├── SKILL.md                          # core: principles, onboarding, modes
├── README.md
├── LICENSE
├── VERSION                           # current version (e.g. 0.1.0)
├── CHANGELOG.md                      # what changed in each version
├── start-work.cmd                    # Windows: start a new branch from main
├── sync.cmd                          # Windows: add + commit + pull + push the current branch
├── release.cmd                       # Windows: bump version, merge into main, tag, build zip
├── scripts/
│   └── release.ps1                   # logic used by release.cmd
├── references/
│   ├── platform-best-practices.md    # platform-wide best practices
│   ├── modules/
│   │   ├── itsm.md                   # IT Service Management
│   │   ├── csm.md                    # Customer Service Management
│   │   └── lsd.md                    # Legal Service Delivery
│   ├── integrations.md
│   ├── authentication.md
│   ├── migration.md
│   ├── atf.md
│   ├── update-sets-deployment.md
│   └── reporting.md
└── templates/
    └── README.md                     # list of planned deliverable templates
```

## Status
| File | Status |
|---|---|
| SKILL.md | ✅ Draft |
| references/platform-best-practices.md | ✅ Draft |
| references/modules/itsm.md | 🚧 Structure only |
| references/modules/csm.md | 🚧 Structure only |
| references/modules/lsd.md | 🚧 Structure only |
| references/integrations.md | ✅ Draft |
| references/authentication.md | ✅ Draft |
| references/migration.md | ✅ Draft |
| references/atf.md | ✅ Draft |
| references/update-sets-deployment.md | ✅ Draft |
| references/reporting.md | ✅ Draft |
| templates/* | 🚧 Planned |

Specific third-party systems (per module and general) will be added later.

## Versioning and workflow (maintainers)

Versions follow Semantic Versioning: **MAJOR** (behaviour change) · **MINOR** (new reference/feature) · **PATCH** (fixes). The current version is in `VERSION`, in the `SKILL.md` header and in `CHANGELOG.md`.

1. **Start work** - double-click `start-work.cmd`, enter a name (e.g. `itsm-module`) → creates `feature/itsm-module` from the latest `main`.
2. **Work and save** - edit files, double-click `sync.cmd` as often as you like (pushes the branch, `main` is untouched).
3. **Release** - when done, double-click `release.cmd` on the branch → choose patch/minor/major → it updates `VERSION`, `SKILL.md` and `CHANGELOG.md` (from the branch's commit messages), merges into `main`, creates tag `vX.Y.Z`, pushes, and builds `servicenow-implementation-companion-vX.Y.Z.zip` on the Desktop.
4. **Publish** - on GitHub create a Release from the new tag and attach the zip; upload the same zip to claude.ai to update the skill.

Write clear commit messages - they become the changelog.

## Environments
Dev → UAT → Pre-Prod (optional) → Production

## Update set naming convention (default, editable)
`<CLIENT>-<RELEASE>-<MODULE>-<AREA>-<SEQ>` - e.g. `ACME-R1-ITSM-Incident-01`

## Disclaimer
This is an independent community project. It is not affiliated with, endorsed by, or sponsored by ServiceNow, Inc. "ServiceNow" and related product names are trademarks of ServiceNow, Inc.

Guidance here reflects general best practice and may lag behind the latest ServiceNow releases and licensing. Always verify against the official ServiceNow documentation and your own contract before committing to a customer.
