/// Word by Word's home: the review panel (what is due now, what is new
/// today, and the honest «nothing to review»), the search and filters,
/// and the person's words. One primary action: adding a word.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:nex_client/modules/module_api.dart';

import 'words_batch_sheet.dart';
import 'words_card_page.dart';
import 'words_card_row.dart';
import 'words_daily_cap.dart';
import 'words_deck_picker.dart';
import 'words_decks.dart';
import 'words_goal.dart';
import 'words_models.dart';
import 'words_practice.dart';
import 'words_progress_sheet.dart';
import 'words_reminder.dart';
import 'words_review_page.dart';
import 'words_scheduler.dart';
import 'words_store.dart';
import 'words_strings.dart';
import 'words_visuals.dart';
part 'words_home_logic.dart';
part 'words_home_filters.dart';

enum _StatusFilter { all, newWords, due, learned, paused }

class WordsScreen extends StatefulWidget {
  const WordsScreen({super.key, required this.store});

  final NexModuleStore store;

  @override
  State<WordsScreen> createState() => _WordsScreenState();
}

class _WordsScreenState extends State<WordsScreen>
    with WidgetsBindingObserver, _WordsHomeLogic {
  @override
  Widget build(BuildContext context) {
    final strings = wordsStrings;
    final theme = Theme.of(context);
    final visible = _visible;
    final due = _dueCount;
    final fresh = _newToday;
    final query = _query.trim();
    final searching = query.isNotEmpty;

    return Scaffold(
      appBar: NexAppBar(
        title: Text(strings(context, 'title')),
        actions: [
          IconButton(
            key: const ValueKey('words-progress'),
            tooltip: strings(context, 'progressTitle'),
            onPressed: _loading || _failed ? null : _openProgress,
            icon: const Icon(Icons.insights_outlined),
          ),
          IconButton(
            key: const ValueKey('words-copy-list'),
            tooltip: strings(context, 'copyListTip'),
            onPressed: visible.isEmpty ? null : () => unawaited(_copyList()),
            icon: const Icon(Icons.copy_all_outlined),
          ),
          IconButton(
            key: const ValueKey('words-batch'),
            tooltip: strings(context, 'batchEntryTip'),
            onPressed: () => unawaited(
              showWordsBatchSheet(context, _repository, onDone: _reload),
            ),
            icon: const Icon(Icons.content_paste_outlined),
          ),
        ],
      ),
      // One primary action per page: with nothing yet it is the button in
      // the empty state, not a second one floating beside it.
      floatingActionButton: _loading || _failed || _cards.isEmpty
          ? null
          : FloatingActionButton.extended(
              // No hero: a page's button never flies into another's (2.8.2).
              heroTag: null,
              key: const ValueKey('words-add'),
              onPressed: () => _openNewWord(),
              label: Text(strings(context, 'addWord')),
              icon: const Icon(Icons.add),
            ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _failed
          ? NexEmptyState(
              icon: Icons.cloud_off_outlined,
              message: strings(context, 'loadError'),
              action: TextButton(
                onPressed: () => unawaited(_reload()),
                child: Text(strings(context, 'retry')),
              ),
            )
          : RefreshIndicator(
              onRefresh: _reload,
              child: NexScrollFrame(
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.symmetric(
                    horizontal: NexSpacing.md,
                  ),
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  children: [
                    const SizedBox(height: NexSpacing.md),
                    // Keep the search field at the same list index so the
                    // keyboard stays connected when the panel comes and goes.
                    if (_cards.isNotEmpty) ...[
                      TweenAnimationBuilder<double>(
                        tween: Tween(end: searching ? 0.0 : 1.0),
                        duration: NexMotion.of(context, NexMotion.standard),
                        curve: NexMotion.moveCurve,
                        child: Padding(
                          padding: const EdgeInsets.only(bottom: NexSpacing.md),
                          child: _reviewPanel(context, due, fresh),
                        ),
                        builder: (_, extent, panel) {
                          if (extent == 0) return const SizedBox.shrink();
                          return IgnorePointer(
                            ignoring: searching,
                            child: ExcludeSemantics(
                              excluding: searching,
                              child: ClipRect(
                                child: Align(
                                  alignment: Alignment.bottomCenter,
                                  heightFactor: extent,
                                  child: Opacity(opacity: extent, child: panel),
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                      _searchAndFilters(context, theme),
                    ],
                    if (_cards.isEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: NexSpacing.xl),
                        child: NexEmptyState(
                          icon: Icons.translate_outlined,
                          message: strings(context, 'emptyWords'),
                          // The empty state carries its own first action, not
                          // only the floating button below the fold.
                          action: FilledButton.tonalIcon(
                            key: const ValueKey('words-empty-add'),
                            onPressed: () => _openNewWord(),
                            icon: const Icon(Icons.add),
                            label: Text(strings(context, 'addWord')),
                            // Material caps buttons at 40dp tall — a label a
                            // 2× text scale cannot fit into; let it grow with
                            // the words instead of clipping them.
                            style: const ButtonStyle(
                              maximumSize: WidgetStatePropertyAll<Size?>(
                                Size(double.infinity, double.infinity),
                              ),
                            ),
                          ),
                        ),
                      )
                    else ...[
                      if (searching && visible.isNotEmpty)
                        Padding(
                          padding: const EdgeInsetsDirectional.only(
                            start: NexSpacing.xs,
                            bottom: NexSpacing.xs,
                          ),
                          child: Text(
                            strings(context, 'searchResultsCount', {
                              'count': visible.length,
                            }),
                            key: const ValueKey('words-search-count'),
                            style: theme.textTheme.labelMedium?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                      for (final card in visible)
                        Padding(
                          padding: const EdgeInsetsDirectional.only(
                            bottom: NexSpacing.sm,
                          ),
                          child: WordsCardRow(
                            card: card,
                            todayIso: _todayIso,
                            deckName: wordsDeckName(_decks, card.deckId) ?? '',
                            onTap: () => _openCard(card),
                          ),
                        ),
                      if (visible.isEmpty) _noMatches(context, query),
                    ],
                    // Clear of the floating button and the phone's own
                    // bottom bar: the last word must not sit under either.
                    SizedBox(
                      height: NexSpacing.xl * 3 + nexBottomInset(context),
                    ),
                  ],
                ),
              ),
            ),
    );
  }

  /// Opens a new word, ready to type. When the search found nothing, the
  /// searched word comes along, so finding a gap and filling it is one tap.
  void _openNewWord({String? initialWord}) {
    unawaited(
      Navigator.of(context).push(
        NexPageRoute<void>(
          builder: (_) =>
              WordsCardPage(store: widget.store, initialWord: initialWord),
        ),
      ),
    );
  }

  void _openCard(WordCard card) {
    unawaited(
      Navigator.of(context).push(
        NexPageRoute<void>(
          builder: (_) => WordsCardPage(store: widget.store, card: card),
        ),
      ),
    );
  }

  /// What to do when a search or filter leaves nothing: show the hidden
  /// matches, clear it, or add the word that is not in the collection yet.
  Widget _noMatches(BuildContext context, String query) {
    final strings = wordsStrings;
    final hidden = _hiddenMatches;
    final hiddenByFilter = hidden.isNotEmpty;
    return Padding(
      padding: const EdgeInsets.only(top: NexSpacing.lg),
      child: NexEmptyState(
        icon: hiddenByFilter
            ? Icons.filter_alt_off_outlined
            : Icons.search_off_outlined,
        message: hiddenByFilter
            ? strings(context, 'hiddenByFilters', {'count': hidden.length})
            : strings(context, 'noMatches'),
        action: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (hiddenByFilter) ...[
              // The word is already saved; the filter only hides it. Keep
              // the search text and let the result through.
              FilledButton.tonalIcon(
                key: const ValueKey('words-no-match-show'),
                onPressed: _revealHiddenMatches,
                icon: const Icon(Icons.visibility_outlined),
                label: Text(
                  strings(context, 'showHiddenResults'),
                  textAlign: TextAlign.center,
                ),
                style: const ButtonStyle(
                  maximumSize: WidgetStatePropertyAll<Size?>(
                    Size(double.infinity, double.infinity),
                  ),
                ),
              ),
              const SizedBox(height: NexSpacing.xs),
            ] else if (query.isNotEmpty) ...[
              FilledButton.tonalIcon(
                key: const ValueKey('words-no-match-add'),
                onPressed: () => _openNewWord(initialWord: query),
                icon: const Icon(Icons.add),
                label: Text(
                  strings(context, 'addSearchedWord', {'word': query}),
                  textAlign: TextAlign.center,
                ),
                style: const ButtonStyle(
                  maximumSize: WidgetStatePropertyAll<Size?>(
                    Size(double.infinity, double.infinity),
                  ),
                ),
              ),
              const SizedBox(height: NexSpacing.xs),
            ],
            TextButton(
              key: const ValueKey('words-no-match-clear'),
              onPressed: _clearFilters,
              child: Text(strings(context, 'clearFilters')),
            ),
          ],
        ),
      ),
    );
  }

  Widget _reviewPanel(BuildContext context, int due, int fresh) {
    final strings = wordsStrings;
    final theme = Theme.of(context);
    final waiting = due + fresh;
    final deckId = _deckFilter;
    final deckName = _deckReviewName(context);
    const white = Colors.white;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        WordsDeckCard(
          key: const ValueKey('words-hero'),
          cards: _cards,
          goal: _goal,
          reviewedToday: _reviewedToday,
          headline: nexDigits(
            waiting > 0
                ? strings(context, 'heroWaiting', {'count': waiting})
                : strings(context, 'heroDone'),
            persian: NexModuleStrings.persian(context),
          ),
          caption:
              '${strings(context, 'dueNowCount', {'count': due})} · '
              '${strings(context, 'newTodayCount', {'count': fresh})}',
          action: waiting > 0
              ? FilledButton.icon(
                  key: const ValueKey('words-start-review'),
                  style: FilledButton.styleFrom(
                    backgroundColor: white,
                    foregroundColor: wordsDeckFrom,
                  ),
                  // A deck chosen on the home page is the deck the
                  // session draws from: the words of one book, course or
                  // trip, with the person's own daily allowance.
                  onPressed: () => unawaited(
                    Navigator.of(context).push(
                      NexPageRoute<void>(
                        builder: (_) => WordsReviewPage(
                          store: widget.store,
                          deckId: deckId,
                          deckName: deckName,
                        ),
                      ),
                    ),
                  ),
                  icon: const Icon(Icons.play_arrow_rounded),
                  // Says what the session will cover: every waiting word, or
                  // the deck the chips narrowed to.
                  label: Text(
                    strings(
                      context,
                      _deckFilter == null || _deckFilter!.isEmpty
                          ? 'startReview'
                          : 'startReviewDeck',
                    ),
                  ),
                )
              : Text(
                  strings(context, 'nothingToReview'),
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: white.withValues(alpha: 0.9),
                  ),
                ),
          settings: Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton.icon(
              key: const ValueKey('words-review-settings'),
              style: TextButton.styleFrom(foregroundColor: white),
              onPressed: () => setState(() => _settingsOpen = !_settingsOpen),
              icon: Icon(
                _settingsOpen ? Icons.expand_less : Icons.tune_outlined,
              ),
              label: Text(strings(context, 'reviewSettings')),
            ),
          ),
        ),
        if (_settingsOpen) ...[
          const SizedBox(height: NexSpacing.sm),
          NexPanel(
            child: Column(
              children: [
                WordsDailyCapRow(settings: _settings, repository: _repository),
                WordsDailyCapRow(
                  settings: _settings,
                  repository: _repository,
                  session: true,
                ),
                WordsGoalRow(settings: _settings, repository: _repository),
                const Divider(),
                WordsReminderRow(store: widget.store),
              ],
            ),
          ),
        ],
      ],
    );
  }
}
