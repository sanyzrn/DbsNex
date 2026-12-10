# Sessions & learning

Courses, practice, appointments and follow-up work.

Add under Modules and open from Tools. Pages are stored in the module's local record store and are included in Nex backups. Archived pages can be restored from the notebook.

Course progress ("Session 4 of 12", remaining count and streak) is read from each record's `programSessions` and attendance through the notebook kit's shared course helpers. `schedule.dart` holds the calendar-style view every notebook of this module opens on; the next-session flow copies the record's own craft through the template's `repeatVisitFields`.
