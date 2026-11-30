# Prompts

Independent, self-contained prompts for outside agents. Each reusable audit file includes its own repository context, discovery workflow, specialist scope, ground rules and English Markdown report template. It can be assigned to a separate agent without the other files.

## Reusable audits (Android-first)

Default target: latest origin/main. Specify another branch, tag or SHA and optionally a review range in Run configuration. Every audit derives the toolchain, product capabilities and module inventory from the checked-out code, and records the exact commits and version. Historical examples are discovery hints, not scope limits.

Choose delivery: **REPORT** (default, read-only), **PATCH + REPORT** (complete applicable patch and Markdown report), or **PUSH + REPORT** (isolated branch, verified remote commit and report; never merge or publish by default).

The prompts require evidence, severity, confidence, reproduction or source trace, regression tests, a coverage ledger and explicit skipped checks. Each agent owns its specialty but follows cross-domain causes and reports other material findings. A verdict cannot be Ready with unresolved serious defects or missing required coverage. Improvements are separated from confirmed defects.

| File | Role | Finding prefix |
|---|---|---|
| [01-security-privacy.md](01-security-privacy.md) | Security and privacy | `SEC` |
| [02-data-integrity.md](02-data-integrity.md) | Data integrity and reliability | `DATA` |
| [03-ui-ux.md](03-ui-ux.md) | UI and UX | `UX` |
| [04-persian-rtl-accessibility.md](04-persian-rtl-accessibility.md) | Persian, RTL and accessibility | `LOC` |
| [05-performance-stability.md](05-performance-stability.md) | Performance and stability | `PERF` |
| [06-ai-assistant.md](06-ai-assistant.md) | AI assistant quality and safety | `AI` |
| [07-release-readiness.md](07-release-readiness.md) | Store compliance and release | `REL` |
| [08-architecture-code-quality.md](08-architecture-code-quality.md) | Architecture and code quality | `ARCH` |
| [09-functional-qa-integration.md](09-functional-qa-integration.md) | Functional QA and integration | `QA` |
| [10-product-innovation-feature-excellence.md](10-product-innovation-feature-excellence.md) | Product innovation and feature excellence | `PROD` |

## Build tasks (legacy numbering, separate from audit roles)

These existing task-specific files are retained unchanged. Their numeric prefixes are independent of the reusable audit series above; select by full filename.

| File | Task |
|---|---|
| [08-windows-panel-nex.md](08-windows-panel-nex.md) | Take Nex for Windows (`sanyzrn/Nex_windows_test`, 0.10.0) to 0.11.0: onto current upstream packages, reviewable structure, reminders/restore/links/recurring parity, desktop keyboard and two-pane UX, measured performance. Done by an agent with read-only access to both repositories: it cannot push, and returns one zip with the repository snapshot, upstream patches and hand-off notes |
| [09-windows-quality-and-design.md](09-windows-quality-and-design.md) | Take Nex for Windows from 0.11.0 to 0.12.0 as a quality round: reconcile the documents and upstream SHAs, move onto DbsNex 1.93.3, remove the CI package mirror, then a screenshot-driven visual audit and redesign of every screen (en/fa, light/dark, panel/window, text scale), at least five creative improvements, files under 500 lines, measured performance and accessibility. Same read-only, one-zip setup as 08 |
| [11-module-builder.md](11-module-builder.md) | Build one Nex module as a drop-in folder (`lib/modules/<id>/` and `test/modules/<id>/`) against the module kit (`docs/18-module-kit.md`): only the module API, words in both languages, its own storage, its own tests, the gate passing, and a README with guide and changelog lines and any platform requests. The owner adds the idea at the end; the agent hands back one zip that touches nothing else |
| [12-module-upgrade.md](12-module-upgrade.md) | Finish, upgrade or build one module from its brief in [`module-briefs/`](module-briefs/README.md): an audit of the existing code first, the module kept Soon, live modules keeping every saved record, and the work pushed to `agent/module-<id>`. Builds on 11 |
| [10-nex-landing-page.md](10-nex-landing-page.md) | Design and build the public Nex page at DbsStudio.ir/nex/: the site is itself a Nex timeline — a pinned download note, one day of notes (one of them a live capture card), older days answering doubts — short, minimal, Persian-first, static and self-hosted, with most of the craft left to the agent |

Keep these files in step with the code. When a path, a feature or a rule
they name changes, update the prompt in the same pull request.
