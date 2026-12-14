# Notebooks

Notebooks is the single user-facing entry point for the six notebook families.
The catalogue is composed from the existing family definitions. During the
pilot, users can browse all 36 templates and create independent Tailoring or
Five-minute Journal notebooks.

`NotebookBookStore` scopes records and reminders by book ID. The older routes
and record namespaces are retained. Standard backup/restore also includes
the new notebooks and their photos.

Run `flutter test test/modules/notebooks/notebooks_phase2_test.dart` from
`apps/client` for the catalogue, creation flow, deletion and isolation checks.
