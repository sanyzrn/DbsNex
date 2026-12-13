import 'dart:async';

import 'package:flutter/material.dart';
import 'package:nex_core/nex_core.dart';
import 'package:nex_ui/nex_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../l10n/app_localizations.dart';
import '../../platform/display_date.dart';
import '../../platform/feed_reader.dart';
import '../../platform/nex_preferences.dart';
import '../../platform/nex_services.dart';
import '../../widgets/nex_banner.dart';
import '../../widgets/nex_dialog.dart';
import 'related_archive.dart';

Future<String?> nexAskFeedUrl(BuildContext context, {required String initial}) {
  final l10n = AppLocalizations.of(context);
  final form = GlobalKey<FormState>();
  var address = initial;
  return nexShowDialog<String>(
    context: context,
    builder: (dialogContext) {
      void submit() {
        if (form.currentState?.validate() == true) {
          Navigator.pop(dialogContext, nexFeedSourceAddress(address.trim()));
        }
      }

      return NexAlertDialog(
        title: Text(l10n.followingAdd),
        content: NexDialogBody(
          child: Form(
            key: form,
            child: TextFormField(
              key: const ValueKey('following-feed-url'),
              initialValue: initial,
              autofocus: true,
              textDirection: TextDirection.ltr,
              textInputAction: TextInputAction.done,
              keyboardType: TextInputType.url,
              autocorrect: false,
              decoration: InputDecoration(
                labelText: l10n.followingUrl,
                hintText: 'https://example.org/feed.xml',
                hintTextDirection: TextDirection.ltr,
              ),
              onChanged: (value) => address = value,
              onFieldSubmitted: (_) => submit(),
              validator: (value) =>
                  nexFeedSourceAddress(value?.trim() ?? '') == null
                  ? l10n.followingInvalidUrl
                  : null,
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text(l10n.cancel),
          ),
          FilledButton(onPressed: submit, child: Text(l10n.followingAdd)),
        ],
      );
    },
  );
}

/// The source's text-only excerpt, with an explicit path to the saved reader.
class FollowingStory extends StatefulWidget {
  const FollowingStory({
    super.key,
    required this.item,
    required this.sourceTitle,
    required this.services,
    required this.preferences,
  });

  final NexFeedItem item;
  final String sourceTitle;
  final NexServices services;
  final NexPreferences preferences;

  @override
  State<FollowingStory> createState() => _FollowingStoryState();
}

class _FollowingStoryState extends State<FollowingStory> {
  bool _saving = false;
  String? _savedId;
  StreamSubscription<List<Note>>? _library;

  @override
  void initState() {
    super.initState();
    _library = widget.services.libraryRefreshes.listen(
      (_) => unawaited(_syncSavedState()),
    );
    unawaited(_syncSavedState());
  }

  @override
  void dispose() {
    unawaited(_library?.cancel());
    super.dispose();
  }

  Future<void> _syncSavedState() async {
    try {
      final matches = await widget.services.worker.savedLinkIds([
        widget.item.url,
      ]);
      final id = matches[widget.item.url];
      if (mounted && id != _savedId) setState(() => _savedId = id);
    } catch (_) {
      // Ignore while the library is closing.
    }
  }

  Future<void> _saveOrOpen() async {
    if (_saving) return;
    final id = _savedId;
    if (id != null) {
      await _open(id);
      return;
    }
    setState(() => _saving = true);
    try {
      final result = await widget.services.saveFeedItem(widget.item);
      if (!mounted) return;
      setState(() => _savedId = result.id);
      if (!result.created) {
        await _open(result.id);
      } else {
        nexShowBanner(
          context,
          message: AppLocalizations.of(context).followingSaved,
        );
      }
    } catch (_) {
      if (mounted) {
        nexShowBanner(
          context,
          message: AppLocalizations.of(context).captureFailed,
          kind: NexBannerKind.failed,
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _open(String id) async {
    await nexOpenArchiveNote(
      context,
      services: widget.services,
      preferences: widget.preferences,
      id: id,
      expectedUrl: widget.item.url,
    );
    if (mounted) await _syncSavedState();
  }

  Future<void> _openInBrowser() async {
    final uri = Uri.tryParse(widget.item.url);
    final opened =
        uri != null &&
        await launchUrl(
          uri,
          mode: LaunchMode.externalApplication,
        ).catchError((Object _) => false);
    if (!opened && mounted) {
      nexShowBanner(context, message: AppLocalizations.of(context).cannotOpen);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final item = widget.item;
    final published = item.publishedAt;
    final host = urlHost(item.url);
    final metaParts = <String>[
      ?host,
      if (published != null)
        nexReadableDate(
          published,
          solar: widget.preferences.solarCalendar,
          persian: l10n.localeName == 'fa',
        ),
    ];
    return Scaffold(
      appBar: NexAppBar(
        title: Text(
          widget.sourceTitle,
          textDirection: nexDominantDirectionOf(widget.sourceTitle),
        ),
      ),
      body: ListView(
        padding: EdgeInsetsDirectional.fromSTEB(
          NexSpacing.md,
          NexSpacing.md,
          NexSpacing.md,
          NexSpacing.md + nexBottomInset(context),
        ),
        children: [
          Semantics(
            headingLevel: 1,
            child: Text(
              item.title,
              textDirection: nexDominantDirectionOf(item.title),
              style: theme.textTheme.headlineSmall,
            ),
          ),
          if (metaParts.isNotEmpty) ...[
            const SizedBox(height: NexSpacing.sm),
            Text(
              metaParts.join(' · '),
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
          if (item.excerpt.isNotEmpty) ...[
            const SizedBox(height: NexSpacing.md),
            Text(
              item.excerpt,
              textDirection: nexDominantDirectionOf(item.excerpt),
              style: theme.textTheme.bodyLarge,
            ),
          ],
          const SizedBox(height: NexSpacing.lg),
          Wrap(
            spacing: NexSpacing.sm,
            runSpacing: NexSpacing.sm,
            children: [
              FilledButton.icon(
                onPressed: _saving ? null : () => unawaited(_saveOrOpen()),
                icon: Icon(
                  _savedId == null
                      ? Icons.bookmark_add_outlined
                      : Icons.menu_book_outlined,
                ),
                label: Text(
                  _savedId == null
                      ? l10n.followingSave
                      : l10n.followingOpenSaved,
                ),
              ),
              OutlinedButton.icon(
                onPressed: () => unawaited(_openInBrowser()),
                icon: const Icon(Icons.open_in_new),
                label: Text(l10n.readerOpenInBrowser),
              ),
            ],
          ),
          NexRelatedArchive(
            services: widget.services,
            preferences: widget.preferences,
            title: item.title,
            excerpt: item.excerpt,
            url: item.url,
            excludeId: _savedId,
          ),
        ],
      ),
    );
  }
}
