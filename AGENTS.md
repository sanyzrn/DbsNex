# Working on Nex

Follow the shared repository guidance in [CLAUDE.md](CLAUDE.md). Before adding
or changing any screen, read the [design language](docs/16-design-language.md).

Use `NexPageRoute` for new pages, including modules and their subpages. The
route keeps the system's bottom Home gesture from scrolling Nex. Root screens
that do not use the route must reuse `NexBottomGestureShield`, as the timeline
does. Never hard-code a dead area or hide the content in the gesture inset.

For photos, reuse [the module kit's photo path](docs/18-module-kit.md#what-the-api-gives).
For menus, start with [the existing menu rules](docs/16-design-language.md#menus).
