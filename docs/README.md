# Zero Miles docs

**This folder is the only living documentation for the app.**  
Git root: `Zer0Mi1es/` (branch `main`). Do not keep copies in sibling worktrees or in `D:\Chadukunta\zeromiles\docs\`.

App version: **3.0.0+3**

## Layout

```
docs/
  README.md           ← you are here
  prd/                product requirements (GSD ingest)
  adr/                architecture decisions, locked (GSD ingest)
  specs/              as-built feature contracts (GSD ingest)
  guides/             how it is built
  gsd/                how to run GSD on this repo
  releases/           shipped milestone notes (V2, V3, …)
  archive/v1/         frozen V1 PDF/DOCX — do not ingest
  archive/legacy-guides/  superseded markdown — do not ingest
```

| Read this | When |
|---|---|
| [prd/PRD-zero-miles.md](prd/PRD-zero-miles.md) | What the product is (V1 vs V2 vs later) |
| [adr/](adr/) | Locked technical decisions |
| [specs/](specs/) | Feature contracts + acceptance |
| [guides/architecture.md](guides/architecture.md) | How the app and server are built, checked and released |
| [releases/V2.md](releases/V2.md) | What shipped in V2 |
| [releases/V3.md](releases/V3.md) | What shipped in V3 |
| [../DESIGN.md](../DESIGN.md) and [ADR 0011](adr/0011-side-by-side-home.md) | The side-by-side redesign |
| [ADR 0012](adr/0012-widget-that-does-things.md) and [the widget spec](specs/SPEC-android-widget.md) | The new Android widget |
| [ADR 0013](adr/0013-growing-together.md) | The pet, visits, special dates, hours and starred voice notes |
| [ADR 0014](adr/0014-days-in-a-row.md) | Shared days in a row on the daily cards |
| [ADR 0015](adr/0015-notifications-the-server-decides.md) | Notifications: who may send, what rings and what stays quiet |
| [gsd/GSD.md](gsd/GSD.md) | GSD operator playbook |

Precedence if they disagree: **ADR > SPEC > PRD > guide**.

GSD ingest: `/gsd-ingest-docs` from this git root. It picks up `docs/prd/`, `docs/adr/`, `docs/specs/` only. Skip `archive/` and `gsd/`.
