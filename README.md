<div align="center">

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/brand/readme_logo_dark.png">
  <img src="docs/brand/readme_logo_light.png" alt="Nex" width="320">
</picture>

### Save it now. Find it when you need it.

A local-first memory app for Android, built for Persian and English.

**[Download for Android](https://github.com/sanyzrn/DbsNex/releases/latest)** · [فارسی](./README.fa.md) · [Website](https://dbsstudio.ir/nex/)

[![Latest release](https://img.shields.io/github/v/release/sanyzrn/DbsNex?label=release&color=0A84FF)](https://github.com/sanyzrn/DbsNex/releases/latest)
[![Android](https://img.shields.io/badge/Android-3DDC84?logo=android&logoColor=white)](https://github.com/sanyzrn/DbsNex/releases/latest)
[![Persian and English](https://img.shields.io/badge/فارسی%20%7C%20English-5865D8)](./README.fa.md)
[![Local-first](https://img.shields.io/badge/Local--first-6E56CF)](./docs/04-architecture.md)
[![Flutter](https://img.shields.io/badge/Flutter-3.47.9-02569B?logo=flutter&logoColor=white)](./.fvmrc)
[![MIT license](https://img.shields.io/badge/License-MIT-6B7280)](./LICENSE)
<br>
[![Release validation · main](https://github.com/sanyzrn/DbsNex/actions/workflows/release.yml/badge.svg?branch=main&event=workflow_dispatch)](https://github.com/sanyzrn/DbsNex/actions/workflows/release.yml?query=branch%3Amain+event%3Aworkflow_dispatch)
[![Nightly stress · main](https://github.com/sanyzrn/DbsNex/actions/workflows/stress.yml/badge.svg?branch=main&event=schedule)](https://github.com/sanyzrn/DbsNex/actions/workflows/stress.yml?query=branch%3Amain+event%3Aschedule)

</div>

<!-- App screenshots go here: Home, Plan, and Modules. Use real builds and sample data. -->

## A look at Nex

- ⚡ **Capture from anywhere.** Save a note, checklist, link, recording, photo or file. Share into Nex from other apps, or start from an Android widget or Quick Settings tile.
- 🔎 **Find what you saved.** Search Persian and English text, filter by tag, type or date, and save a combination as a named view. Browse the timeline as a list or grid, with three reading densities and grouping by time, kind or tag.
- 📚 **Read and discover.** Open saved articles in a reading view and keep text-only copies offline. In Library, open Following to browse RSS and Atom feeds, save an article in one tap, and find related notes from your own archive while reading.
- 🗓️ **See what’s due.** Plan puts the calendar, scheduled notes and recurring items in one place. Set one-time or repeating reminders, with Persian-calendar scheduling where supported.
- 🗂️ **Keep work and life in their own notebooks.** Modules has dedicated notebooks for beauty services, orders and projects, education, home care, journaling and reading. My Installments tracks credit purchases, due dates and recorded payments. Modules are separate from Tools.
- 🎨 **Make Home yours.** Tap your profile photo for Settings and quick layout controls. Use the existing themes, text-size options and reduced-motion support to make Nex comfortable to read and use.
- 🔒 **Keep private things private.** Use the app lock and private tools for passwords, cards and private messages. Export readable notes, or create an encrypted device backup. Save and restore that backup through Google Drive using Android’s file picker; it’s a file backup, not live sync.
- ✨ **Use AI when you choose.** Transcribe, extract text, summarize, translate or ask the assistant about your notes. AI is opt-in. Cloud features use the provider you configure; supported on-device features can work without one.

## Device sync: testing only

Eligible plain-text notes, note deletions and tag updates can sync between paired Android test builds while Nex is open. Pairing uses a one-time code and an HTTPS test server. If both phones edit the same note offline, Nex keeps a conflict copy rather than losing an edit. Media, attachments, notebooks, installments, reminders and the private vault are not synced. Deleting a tag from the tag manager stays local. This is separate from Google Drive backup and is not enabled in public Android builds.

[Test-server and pairing setup](./apps/backend/README.md#android-text-sync-beta)

## Learn more

- **Using Nex:** [English guide](./apps/client/assets/guide/en.md) · [راهنمای فارسی](./apps/client/assets/guide/fa.md) · [Changelog](./CHANGELOG.md) · [لیست تغییرات فارسی](./CHANGELOG.fa.md)
- **Building Nex:** [Setup, local checks and releases](./docs/06-development.md) · [Contributing](./docs/07-contributing.md) · [Architecture](./docs/04-architecture.md) · [Design language](./docs/16-design-language.md)
- **Checks:** [Pull-request CI](https://github.com/sanyzrn/DbsNex/actions/workflows/ci.yml?query=event%3Apull_request). The release badge above reports the full validation run on `main`, not the outcome of an unrelated pull request.
- **License:** [MIT](./LICENSE)
