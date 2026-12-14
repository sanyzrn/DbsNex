# Notebooks

Notebooks is the single user-facing entry point for all six notebook families and all 36 templates.
The catalogue is composed from the existing family definitions, and users can create as many independent notebooks as they need from any of the 36 templates.

`NotebookBookStore` scopes records and reminders by book ID, tracks pinned state, and powers Today’s Desk (today, overdue, and upcoming), cross-notebook entry search, and notification deep-linking directly into the source entry. The older routes and record namespaces are retained for existing data, and standard backup/restore includes the new notebooks and their photos.

Run `flutter test test/modules/notebooks` from `apps/client` for catalogue, creation, isolation, Today’s Desk, and all-template checks.
