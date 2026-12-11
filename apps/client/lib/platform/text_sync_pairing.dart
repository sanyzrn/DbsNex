import 'package:flutter/foundation.dart';

bool get nexTextSyncBetaAvailable =>
    !kIsWeb &&
    !kReleaseMode &&
    const bool.fromEnvironment('NEX_TEXT_SYNC_BETA') &&
    defaultTargetPlatform == TargetPlatform.android;
