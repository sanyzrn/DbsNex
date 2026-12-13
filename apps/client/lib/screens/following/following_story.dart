import 'dart:async';

import 'package:flutter/material.dart';
import 'package:nex_ui/nex_ui.dart';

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
      if (!result.created) await _open(result.id);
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
    final found = await nexOpenArchiveNote(
      context,
      services: widget.services,
      preferences: widget.preferences,
      id: id,
      expectedUrl: widget.item.url,
    );
    if (!found && mounted) setState(() => _savedId = null);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final item = widget.item;
    final published = item.publishedAt;
    return Scaffold(
      appBar: NexAppBar(title: Text(widget.sourceTitle)),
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
          if (published != null) ...[
            const SizedBox(height: NexSpacing.sm),
            Text(
              nexReadableDate(
                published,
                solar: widget.preferences.solarCalendar,
                persian: l10n.localeName == 'fa',
              ),
              style: theme.textTheme.bodySmall,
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
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: FilledButton.icon(
              onPressed: _saving ? null : () => unawaited(_saveOrOpen()),
              icon: Icon(
                _savedId == null
                    ? Icons.bookmark_add_outlined
                    : Icons.menu_book_outlined,
              ),
              label: Text(
                _savedId == null ? l10n.followingSave : l10n.followingOpenSaved,
              ),
            ),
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
