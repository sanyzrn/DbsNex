part of '../nex_services.dart';

extension NexFolderServices on NexServices {
  Future<bool> loadOutsidePage() async {
    final state = _refreshState;
    final start = state.folders.outside.length;
    if (start < state.homeLimit) return false;
    state.homeLimit += 50;
    await refreshTimeline();
    return state.folders.outside.length > start;
  }

  void trimOutsidePage() {
    if (_refreshState.homeLimit <= NexServices.timelineBaseWindow + 100) return;
    _refreshState.homeLimit = NexServices.timelineBaseWindow;
    unawaited(refreshTimeline());
  }

  FolderIndex get homeFolders => _refreshState.folders;
  Future<void> _readFolders() async {
    final state = _refreshState;
    final generation = ++state.folderGeneration;
    try {
      final index = await worker.folderIndex(homeLimit: state.homeLimit);
      if (generation == state.folderGeneration &&
          !state.folders.matches(index)) {
        state.folders = index;
      }
    } catch (error) {
      // A damaged index must never make the notes themselves inaccessible.
      if (generation == state.folderGeneration) {
        state.folders = FolderIndex.empty;
      }
      unawaited(NexCrashLog.handled('folders.load', error));
    }
  }

  Future<FolderChange?> changeFolder(FolderChange change) async {
    final result = await worker.changeFolder(change);
    if (result != null && result.deleted.isNotEmpty) {
      await _inReminderLane(() async {
        for (final id in result.deleted.keys) {
          try {
            if (result.arrivals.containsKey(id)) {
              if (change.action == FolderAction.undo) {
                final releaseAt = DateTime.parse(result.arrivals[id]!);
                if (releaseAt.isAfter(DateTime.now())) {
                  final note = await worker.getById(id);
                  if (note != null) {
                    await reminders.scheduleArrival(
                      ScheduledNote(
                        id: id,
                        content: note.content ?? '',
                        releaseAt: releaseAt,
                        writtenAt: note.createdAt,
                      ),
                    );
                  }
                }
              } else {
                await reminders.cancelArrival(id);
              }
            } else if (change.action != FolderAction.undo) {
              await reminders.cancel(id);
            } else {
              final note = await worker.getById(id);
              if (note?.dueAt != null) await reminders.schedule(note!);
            }
          } catch (error) {
            unawaited(NexCrashLog.handled('folders.alarm', error));
          }
        }
      });
      if (result.arrivals.isNotEmpty) await _armScheduledTimer();
      if (!_planController.isClosed) _planController.add(null);
    }
    try {
      await refreshTimeline();
    } catch (error) {
      // Preserve the receipt even when reloading the library fails.
      unawaited(NexCrashLog.handled('folders.refresh', error));
    }
    return result;
  }
}
