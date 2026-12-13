import 'package:flutter/foundation.dart';

@visibleForTesting
bool? debugTextSyncBetaAvailable;

bool get nexTextSyncBetaAvailable =>
    debugTextSyncBetaAvailable ??
    (!kIsWeb && defaultTargetPlatform == TargetPlatform.android);
