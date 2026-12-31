import 'package:flutter/foundation.dart';

@visibleForTesting
bool? debugTextSyncBetaAvailable;

// Experimental device sync is paused in the shipping app. Tests can still
// exercise the retained pairing and sync implementation.
bool get nexTextSyncBetaAvailable => debugTextSyncBetaAvailable ?? false;

// Read an existing Android binding even while sync is paused. Local deletion
// protection and restore cleanup must not forget a previously paired library.
bool get nexTextSyncStorageAvailable =>
    debugTextSyncBetaAvailable == true ||
    (!kIsWeb && defaultTargetPlatform == TargetPlatform.android);
