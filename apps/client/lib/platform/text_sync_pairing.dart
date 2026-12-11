import 'package:flutter/foundation.dart';

@visibleForTesting
bool? debugTextSyncBetaAvailable;

bool get nexTextSyncBetaAvailable =>
    debugTextSyncBetaAvailable ??
    (!kIsWeb &&
        !kReleaseMode &&
        const bool.fromEnvironment('NEX_TEXT_SYNC_BETA') &&
        defaultTargetPlatform == TargetPlatform.android);
