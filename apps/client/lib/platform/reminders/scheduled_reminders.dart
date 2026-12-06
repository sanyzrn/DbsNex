part of '../reminders.dart';

typedef _CommitmentAlarm = ({
  tz.TZDateTime when,
  String? title,
  String payload,
  bool secret,
  NexChannelText language,
  AndroidScheduleMode mode,
});

/// The daily nudge, recurring items, «Cycle», scheduled notes' arrival, and
/// keeping every reminder in step with the library. Split out of
/// NexReminders (REL-10).
extension NexScheduledReminders on NexReminders {
  /// Schedules — or reschedules — the daily nudge.
  ///
  /// [body] is baked in at schedule time, and that is the whole design
  /// constraint rather than a shortcut. A local notification fires while the
  /// app is not running, so nothing can ask a model for a fresh sentence at
  /// the moment it appears. The text is therefore whatever was true the last
  /// time Nex was open, refreshed on every launch, and the repeat carries the
  /// last one forward if the app is not opened for days. A slightly stale line
  /// beats no notification, and beats a notification that promises a summary
  /// and shows a spinner.
  Future<void> scheduleDaily({
    required int hour,
    required int minute,
    required String title,
    required String body,
  }) async {
    if (!NexReminders.supported) return;
    lastError = null;
    // One clean pair of words for both the collapsed line and its expanded
    // copy: a body that only repeats the title is dropped rather than drawn
    // twice, and blank edges go with it.
    final words = nexNotificationWords(title, body);
    await initialise();
    // Re-armed in place: a cancel would also take today's nudge off the
    // screen if it is still showing (2.1.9).

    final now = tz.TZDateTime.now(tz.local);
    var when = tz.TZDateTime(
      tz.local,
      now.year,
      now.month,
      now.day,
      hour,
      minute,
    );
    // Today's slot has passed, so the next one is tomorrow's. Firing
    // immediately would mean a "good morning" at four in the afternoon
    // whenever someone changes the time.
    if (!when.isAfter(now)) when = when.add(const Duration(days: 1));

    try {
      await _plugin.zonedSchedule(
        id: NexReminders._dailyId,
        title: nexNotificationText(words.title),
        body: nexNotificationText(words.body),
        scheduledDate: when,
        notificationDetails: NotificationDetails(
          android: AndroidNotificationDetails(
            NexReminders._dailyChannelId,
            NexReminders._text.daily,
            channelDescription: NexReminders._text.dailyAbout,
            importance: Importance.defaultImportance,
            priority: Priority.defaultPriority,
            // The recap this carries is now as long as there was something
            // to say — up to a short paragraph on a busy week. With no style
            // set, Android shows one line of it and offers no way to reach
            // the rest, so the mornings with the most in them would be the
            // ones the notification said least about.
            styleInformation: nexNotificationStyle(words.body),
          ),
          iOS: const DarwinNotificationDetails(),
        ),
        // Repeats at the same clock time every day, which is what keeps this
        // arriving when the app is not opened for a week.
        //
        // Exact, not inexact. This used to argue that nobody sets a morning
        // nudge to the minute, so an inexact alarm was cheap and good enough —
        // and it is the same argument, on the same phone, that was already
        // proven wrong for note reminders: Android defers an inexact alarm
        // under Doze, sometimes by hours, and on the battery-managed ROMs this
        // app actually runs on, sometimes not at all. A nudge that arrives at
        // an unpredictable hour or never is not a cheaper nudge; it is a
        // broken one. `exactAllowWhileIdle` rather than `alarmClock`: equally
        // exempt from Doze, and it does not put a standing alarm icon in the
        // status bar, which a daily greeting has not earned.
        //
        // Note reminders used `alarmClock` and have since come here for the
        // same reason — see [_scheduleMode], which is now what this would
        // resolve to anyway. Left spelled out rather than swapped for that
        // getter: this one has never depended on the reminder policy, and
        // making it do so is how the two drift into each other.
        androidScheduleMode: _exactAlarms
            ? AndroidScheduleMode.exactAllowWhileIdle
            : AndroidScheduleMode.inexactAllowWhileIdle,
        matchDateTimeComponents: DateTimeComponents.time,
      );
      lastError = await _verify(NexReminders._dailyId);
    } catch (error) {
      lastError = '$error';
    }
  }

  Future<void> cancelDaily() async {
    if (!NexReminders.supported) return;
    try {
      await NexDailyNudgeNative.cancel();
    } catch (error) {
      onDiagnostic?.call('reminder.cancel failed: ${error.runtimeType}');
    }
    await initialise();
    try {
      await _plugin.cancel(id: NexReminders._dailyId);
    } catch (error) {
      onDiagnostic?.call('reminder.cancel failed: ${error.runtimeType}');
    }
  }

  /// A standing obligation's own alarm, at the moment it next falls due.
  ///
  /// A **one-shot**, re-armed whenever the commitment moves. The OS can only
  /// repeat on a clock face (`time`) or a weekday (`dayOfWeekAndTime`), and
  /// neither describes "every eight hours" or "every month" — so rather than
  /// use a repeat that fits two of the five cadences and silently misfits the
  /// rest, each occurrence is scheduled on its own and the next one is set
  /// when this one is met, when the app launches, or when the commitment is
  /// edited.
  ///
  /// The cost of that is honest and worth stating: if the app is never opened
  /// and the notification never tapped, only the next occurrence fires. For a
  /// yearly renewal that is irrelevant; for water every two hours it means
  /// the chain needs the app to be opened sometimes, which it will be,
  /// because tapping the notification opens it.
  Future<void> scheduleCommitment(NexCommitment commitment) =>
      _scheduleCommitment(commitment);

  Future<void> _scheduleCommitment(
    NexCommitment commitment, {
    Map<int, String?>? pendingById,
  }) async {
    if (!NexReminders.supported) return;
    lastError = null;
    await initialise();
    final id = NexReminders.commitmentIdFor(commitment.id);
    // Re-armed in place, never cancelled first: the cancel also took the
    // occurrence that had just rung off the screen (2.1.9). Only an alarm
    // that should no longer ring is taken back.
    final at = commitment.dueAt;
    // Already past: the moment was missed while the app was not running, and
    // firing now would be a surprise hours late. It still shows as overdue on
    // the screen and in the brief, which is the honest place for it.
    if (!commitment.notify ||
        commitment.paused ||
        !at.isAfter(DateTime.now())) {
      _armedCommitments.remove(id);
      if (pendingById == null || pendingById.containsKey(id)) {
        await _withdraw(id);
      }
      return;
    }
    final alarm = (
      when: NexReminders.scheduledDateFor(at.toUtc()),
      title: nexNotificationText(
        nexNotificationWords(
          NexReminders._clamp(commitment.title, 60),
          null,
        ).title,
      ),
      payload: '${NexReminderActions.commitmentPrefix}${commitment.id}',
      secret: hideOnLockScreen?.call() ?? false,
      language: NexReminders._text,
      mode: _scheduleMode,
    );
    if (pendingById?[id] == alarm.payload && _armedCommitments[id] == alarm) {
      return;
    }
    _armedCommitments.remove(id);
    try {
      await _plugin.zonedSchedule(
        id: id,
        title: alarm.title,
        scheduledDate: alarm.when,
        notificationDetails: NexReminderActions.commitmentDetails(
          secret: alarm.secret,
        ),
        androidScheduleMode: alarm.mode,
        // Prefixed (2.3.1), so a tap opens the Recurring page and a Done is
        // never mistaken for a note's.
        payload: alarm.payload,
      );
      _armedCommitments[id] = alarm;
      onDiagnostic?.call(
        'commitment ${commitment.id} -> ${at.toIso8601String()} '
        '(${tz.local.name})',
      );
    } catch (error) {
      lastError = error.toString();
    }
  }

  Future<void> cancelCommitment(String commitmentId) async {
    if (!NexReminders.supported) return;
    await initialise();
    final id = NexReminders.commitmentIdFor(commitmentId);
    _armedCommitments.remove(id);
    try {
      await _plugin.cancel(id: id);
    } catch (error) {
      onDiagnostic?.call('reminder.cancel failed: ${error.runtimeType}');
    }
  }

  /// One cycle alarm at [at], or every day at [at]'s time when [daily].
  ///
  /// The words are whatever the caller hands in, and the caller hands in
  /// words that say nothing about a cycle: a lock screen is read by
  /// whoever is holding the phone.
  Future<void> scheduleCycle(
    String key, {
    required DateTime at,
    required String title,
    required String body,
    bool daily = false,
  }) async {
    if (!NexReminders.supported) return;
    lastError = null;
    await initialise();
    var when = tz.TZDateTime.from(at, tz.local);
    final now = tz.TZDateTime.now(tz.local);
    if (daily) {
      while (!when.isAfter(now)) {
        when = when.add(const Duration(days: 1));
      }
    } else if (!when.isAfter(now)) {
      // Past: the alarm, if one is left, goes; the notification it showed
      // stays until it is tapped or dismissed (2.1.9).
      await _withdraw(NexReminders.cycleIdFor(key));
      return;
    }
    final words = nexNotificationWords(title, body);
    try {
      await _plugin.zonedSchedule(
        id: NexReminders.cycleIdFor(key),
        title: nexNotificationText(words.title),
        body: nexNotificationText(words.body),
        scheduledDate: when,
        notificationDetails: NotificationDetails(
          android: AndroidNotificationDetails(
            NexReminders._channelId,
            NexReminders._text.reminders,
            // The body is real text: without a big-text style the expanded
            // shade showed one truncated line of it and no way to the rest.
            styleInformation: nexNotificationStyle(words.body),
            channelDescription: NexReminders._text.remindersAbout,
            importance: Importance.high,
            priority: Priority.high,
            // Under the app lock a Cycle reminder hides from the lock screen
            // the way a note's does: its words give nothing away, but a
            // daily one is itself a pattern someone could notice.
            visibility: hideOnLockScreen?.call() ?? false
                ? NotificationVisibility.secret
                : NotificationVisibility.private,
          ),
          iOS: const DarwinNotificationDetails(),
        ),
        androidScheduleMode: _scheduleMode,
        matchDateTimeComponents: daily ? DateTimeComponents.time : null,
        payload: NexModuleTarget(
          'cycle',
          kind: key,
          day:
              '${when.year.toString().padLeft(4, '0')}-${when.month.toString().padLeft(2, '0')}-${when.day.toString().padLeft(2, '0')}',
        ).payload,
      );
    } catch (error) {
      lastError = error.toString();
    }
  }

  /// Takes back cycle alarm [key] if it has not rung yet — what a re-arm
  /// that no longer wants it calls, so a reminder already showing stays.
  Future<void> withdrawCycle(String key) async {
    if (!NexReminders.supported) return;
    await initialise();
    await _withdraw(NexReminders.cycleIdFor(key));
  }

  /// Cancels the cycle alarm [key], or every one of them.
  Future<void> cancelCycle([String? key]) async {
    if (!NexReminders.supported) return;
    await initialise();
    for (final k in key == null ? NexReminders.cycleKeys : [key]) {
      try {
        await _plugin.cancel(id: NexReminders.cycleIdFor(k));
      } catch (error) {
        onDiagnostic?.call('reminder.cancel failed: ${error.runtimeType}');
      }
    }
  }

  /// The notification for a scheduled note arriving (see [ScheduledNote]).
  ///
  /// Its payload is the note's id, which the note keeps when it arrives, so
  /// a tap opens it like any reminder's — once [NexServices.releaseDueNotes]
  /// has put it on the timeline, which the tap handler does first.
  Future<void> scheduleArrival(ScheduledNote note) async {
    if (!NexReminders.supported) return;
    lastError = null;
    await initialise();
    if (!note.releaseAt.isAfter(DateTime.now().toUtc())) {
      await _withdraw(NexReminders.arrivalIdFor(note.id));
      return;
    }
    final words = NexMarkdownText.preview(note.content).trim();
    final title = words.isEmpty
        ? 'Nex'
        : NexReminders._clamp(words.split('\n').first, 60);
    // The rest of the note under its first line, not the whole note again.
    final shown = nexNotificationWords(
      title,
      NexReminders.bodyBeyond(title, words),
    );
    try {
      await _plugin.zonedSchedule(
        id: NexReminders.arrivalIdFor(note.id),
        title: nexNotificationText(shown.title),
        body: nexNotificationText(shown.body),
        scheduledDate: NexReminders.scheduledDateFor(note.releaseAt),
        notificationDetails: NotificationDetails(
          android: AndroidNotificationDetails(
            NexReminders._channelId,
            NexReminders._text.reminders,
            channelDescription: NexReminders._text.remindersAbout,
            importance: Importance.high,
            priority: Priority.high,
            styleInformation: nexNotificationStyle(shown.body),
            visibility: hideOnLockScreen?.call() ?? false
                ? NotificationVisibility.secret
                : null,
          ),
          iOS: const DarwinNotificationDetails(),
        ),
        androidScheduleMode: _scheduleMode,
        payload: note.id,
      );
      onDiagnostic?.call(
        'scheduled ${note.id} -> ${note.releaseAt.toIso8601String()} '
        '(${tz.local.name})',
      );
    } catch (error) {
      lastError = error.toString();
    }
  }

  Future<void> cancelArrival(String noteId) async {
    if (!NexReminders.supported) return;
    await initialise();
    try {
      await _plugin.cancel(id: NexReminders.arrivalIdFor(noteId));
    } catch (error) {
      onDiagnostic?.call('reminder.cancel failed: ${error.runtimeType}');
    }
  }

  /// Takes back an arrival alarm that has not rung yet and leaves a
  /// notification that already rang where it is, in the shade — the policy
  /// every other release path has followed since 2.1.9. [cancelArrival] is
  /// the hard cancel, for when the note itself is thrown away.
  Future<void> cancelArrivalAlarm(String noteId) async {
    if (!NexReminders.supported) return;
    await initialise();
    await _withdraw(NexReminders.arrivalIdFor(noteId));
  }

  Future<void> cancel(String noteId) async {
    if (!NexReminders.supported) return;
    await initialise();
    try {
      await _plugin.cancel(id: NexReminders._idFor(noteId));
      await _plugin.cancel(id: NexReminders.snoozeIdFor(noteId));
    } catch (error) {
      onDiagnostic?.call('reminder.cancel failed: ${error.runtimeType}');
    }
    await NexReminderActions.forgetArmed(NexReminders._idFor(noteId));
    await NexReminderActions.forget(noteId);
  }

  /// Takes back an alarm that has not gone off yet and leaves a reminder that
  /// already rang where it is, in the shade — for a reminder whose time has
  /// simply passed (2.1.9; the app used to clear it on open with [cancel],
  /// which took the notification away before anyone had seen it).
  Future<void> withdraw(String noteId) async {
    if (!NexReminders.supported) return;
    await initialise();
    await _withdraw(NexReminders._idFor(noteId));
    await NexReminderActions.forgetArmed(NexReminders._idFor(noteId));
  }

  /// The recurring items a **Done** was pressed for, and when, read once.
  Future<List<(String, DateTime)>> takeMet() => NexReminderActions.takeMet();

  /// The notes a **Done** was pressed for in the shade while the app was not
  /// looking, read once.
  Future<List<String>> takeAcknowledged() async {
    if (!NexReminders.supported) return const [];
    return NexReminderActions.takeAcknowledged();
  }

  /// The notes whose reminder is on screen in the notification shade now.
  Future<Set<String>> shownNoteIds() async {
    if (!NexReminders.supported || !Platform.isAndroid) return const {};
    await initialise();
    try {
      final shown =
          await _plugin
              .resolvePlatformSpecificImplementation<
                AndroidFlutterLocalNotificationsPlugin
              >()
              ?.getActiveNotifications() ??
          const <ActiveNotification>[];
      return {
        for (final notification in shown)
          if (notification.payload case final id?
              when id.isNotEmpty && !id.startsWith('nex:'))
            id,
      };
    } catch (_) {
      return const {};
    }
  }

  /// Takes a note's reminder out of the shade once it has been seen in the
  /// app, and puts back the alarm a cancel also takes (a repeating one's
  /// next time). [note] is null when the note no longer has a time.
  Future<void> dismissShown(String noteId, Note? note) async {
    if (!NexReminders.supported) return;
    await initialise();
    try {
      await _plugin.cancel(id: NexReminders._idFor(noteId));
      // The snooze is deliberately untouched: an "In an hour" the person
      // asked for moments ago is a standing request, not a leftover. It
      // used to be cancelled here, so opening the note quietly undid it.
    } catch (error) {
      onDiagnostic?.call('reminder.cancel failed: ${error.runtimeType}');
    }
    if (note != null && note.dueAt != null) await schedule(note);
  }

  /// Rebuilds every pending alarm from the library — and prunes the ones the
  /// library no longer asks for.
  ///
  /// Run at launch. This is what makes a reminder survive a reinstall, a
  /// restore, or an OS that quietly dropped its alarm list — the note said
  /// when, so the alarm can always be made again.
  ///
  /// The prune is the other half of that sentence. This used to only ever
  /// *add*: every alarm the OS still held that the library could not account
  /// for — one left by a restore that rolled the library back, one orphaned
  /// before the delete path learned to cancel — kept firing, and the boot
  /// receiver re-armed each of them at every reboot. The library is the
  /// record, so anything the record does not ask for goes. Reserved ids (the
  /// daily nudge, the download, the diagnostics) are never touched — none of
  /// them is a note, so none of them is in the library to be asked for.
  ///
  /// [commitments] is not optional in spirit, only in signature. The prune
  /// cancels every pending alarm it cannot account for, so a standing
  /// obligation's alarm is destroyed by the next launch unless this list is
  /// what it is checked against. That is the trap in adding a second kind of
  /// thing that owns an alarm: the sweep has to learn about it in the same
  /// change, or the feature works until the app is restarted.
  Future<void> syncFromLibrary(
    List<Note> upcoming, {
    List<NexCommitment> commitments = const [],
    List<ScheduledNote> scheduled = const [],
    Set<int> moduleReminderIds = const {},
  }) async {
    if (!NexReminders.supported) return;
    if (_ready && commitments.isNotEmpty) await _refreshExactAlarmPermission();
    await initialise();

    final wanted = <int>{
      ...moduleReminderIds,
      for (final note in upcoming) NexReminders._idFor(note.id),
      for (final commitment in commitments)
        if (commitment.notify && !commitment.paused)
          NexReminders.commitmentIdFor(commitment.id),
      for (final note in scheduled) NexReminders.arrivalIdFor(note.id),
    };
    _armedCommitments.removeWhere((id, _) => !wanted.contains(id));
    // The ids the OS is holding right now, from the prune's own queue read —
    // and null when that read failed, because an unreadable queue is not
    // evidence that anything is held. Null means every alarm is said again,
    // exactly as before the skip existed.
    Set<int>? held;
    Map<int, String?>? pendingById;
    try {
      final pending = await _plugin.pendingNotificationRequests();
      held = {for (final request in pending) request.id};
      pendingById = {
        for (final request in pending) request.id: request.payload,
      };
      for (final request in pending) {
        final id = request.id;
        // Reserved ids are never touched — none of them is a note, so none of
        // them is in the library to be asked for.
        if (id < NexReminders.reservedIds ||
            NexReminders._cycleIds.contains(id)) {
          continue;
        }
        // An "In an hour" waiting to ring is asked for by the button that
        // set it, not by the library: the prune used to take it at the next
        // launch (2.3.1).
        if (request.payload case final noteId?
            when noteId.isNotEmpty && id == NexReminders.snoozeIdFor(noteId)) {
          continue;
        }
        if (!wanted.contains(id)) {
          try {
            await _plugin.cancel(id: id);
            pendingById.remove(id);
          } catch (error) {
            onDiagnostic?.call('reminder.cancel failed: ${error.runtimeType}');
          }
        }
      }
    } catch (_) {
      // The queue could not be read: adding still happens below, and the
      // ghosts wait for the next launch rather than failing this one.
      held = null;
      pendingById = null;
    }

    // The notes are armed without a per-alarm queue read — the batch below
    // asks once for all of them — because a full sweep used to make the
    // platform traffic grow with the square of the reminder count: one
    // `pendingNotificationRequests()` — the whole queue, serialised — per
    // note, on every launch and every return to the app.
    //
    // The rebuild itself now skips what the queue already holds *and* the
    // recorded signature says is unchanged (see [NexNoteReminders.schedule]'s
    // `knownArmed`): a sweep where nothing moved costs one queue read and no
    // `zonedSchedule` at all, instead of one per note. The prune above is
    // what keeps that safe — the ids it read are the same ids the skip
    // trusts, so an alarm the OS dropped is re-armed the moment the queue
    // stops naming it, without any separate bookkeeping to go stale.
    final armed = <(String noteId, int alarmId)>[];
    // What the shortcut kept: those are verified by the queue read that named
    // them a moment ago, and asking again about alarms this sweep did not set
    // is the traffic the batch exists to avoid.
    final skipped = <int>{};
    for (final note in upcoming) {
      // A note whose time is past answers false: it was withdrawn, not
      // armed, and is not something to report as missing below.
      if (await schedule(
        note,
        verify: false,
        knownArmed: held,
        skippedArmed: skipped,
      )) {
        final alarmId = NexReminders._idFor(note.id);
        if (!skipped.contains(alarmId)) armed.add((note.id, alarmId));
      }
    }
    await _verifyArmed(armed);
    for (final commitment in commitments) {
      await _scheduleCommitment(commitment, pendingById: pendingById);
    }
    for (final note in scheduled) {
      await scheduleArrival(note);
    }
  }

  /// One queue read for every alarm the sweep just set: which of them the
  /// system kept. A missing one is reported the way the single-note
  /// verification reports it, and the last note's answer is the one left in
  /// [lastError] — the same value a note-by-note pass would have left there.
  Future<void> _verifyArmed(List<(String, int)> armed) async {
    if (armed.isEmpty) return;
    try {
      final pending = await _plugin.pendingNotificationRequests();
      final present = {for (final request in pending) request.id};
      for (final (noteId, alarmId) in armed) {
        if (present.contains(alarmId)) continue;
        const missed = 'the system did not keep the alarm';
        onDiagnostic?.call('reminder $noteId -> $missed');
        // The signature just written for this alarm does not stand: the
        // system was asked and is not holding it, and the next sweep must
        // ask again rather than trust the record.
        await NexReminderActions.forgetArmed(alarmId);
        // Only the last note's answer survives in `lastError`, exactly as
        // the last of the old per-note verifications did.
        if ((noteId, alarmId) == armed.last) lastError = missed;
      }
    } catch (_) {
      // The queue could not be read: not evidence either way, so nothing is
      // reported as missing.
    }
  }
}
