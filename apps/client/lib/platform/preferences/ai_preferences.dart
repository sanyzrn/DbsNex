part of '../nex_preferences.dart';

/// The assistant and the AI provider: which provider, how it answers, what it
/// may see.
mixin _AiPreferences on _PreferencesStore {
  /// Whether the terms for a downloadable model have been shown and agreed to.
  ///
  /// Keyed per model, not a single flag: accepting Gemma's terms says nothing
  /// about a different model under a different licence, and the app is
  /// expected to offer more than one eventually.
  ///
  /// Recorded because the licence requires the terms reach every recipient
  /// before distribution, and a record of that is what makes it verifiable
  /// rather than assumed — see 09-ai.md.
  bool acceptedModelLicense(String modelId) =>
      _prefs.getBool('ai.model.license.$modelId') ?? false;

  Future<void> acceptModelLicense(String modelId) async {
    await _prefs.setBool('ai.model.license.$modelId', true);
    _notifyNow();
  }

  bool get cloudAiOptIn => _prefs.getBool('ai.cloud_opt_in') ?? false;

  AiCapabilities get aiCapabilities => AiCapabilities(
    transcription: _prefs.getBool('ai.transcription') ?? true,
    ocr: _prefs.getBool('ai.ocr') ?? true,
    tagSuggestions: _prefs.getBool('ai.tags') ?? true,
    semanticSearch: _prefs.getBool('ai.semantic') ?? true,
    summarization: _prefs.getBool('ai.summary') ?? true,
    relatedNotes: _prefs.getBool('ai.related') ?? true,
  );

  /// Personal-assistant tier (09-ai.md — Free vs. Paid Boundary, ADR-030).
  /// No payment processor exists yet, so this defaults to `free` and nothing
  /// in the app currently offers a way to change it — it exists so the
  /// gating hook (`GatedToolExecutor`) has somewhere real to read from.
  AiEntitlement get aiEntitlement => AiEntitlement.values.firstWhere(
    (e) => e.name == _prefs.getString('ai.entitlement'),
    orElse: () => AiEntitlement.free,
  );

  Future<void> setCloudAiOptIn(bool value) =>
      _setBool('ai.cloud_opt_in', value);

  Future<void> setAiEntitlement(AiEntitlement value) async {
    await _prefs.setString('ai.entitlement', value.name);
    _notifyNow();
  }

  Future<void> setAiCapabilities(AiCapabilities value) async {
    // SharedPreferences updates its cache synchronously. Start all changed
    // writes before yielding, so the next tap sees the whole selection.
    final values = {
      'ai.transcription': value.transcription,
      'ai.ocr': value.ocr,
      'ai.tags': value.tagSuggestions,
      'ai.semantic': value.semanticSearch,
      'ai.summary': value.summarization,
      'ai.related': value.relatedNotes,
    };
    await Future.wait([
      for (final entry in values.entries)
        if (_prefs.getBool(entry.key) != entry.value)
          _prefs.setBool(entry.key, entry.value),
    ]);
    _notifyNow();
  }

  /* ------------------------------------------------------------ AI provider */

  /// The master switch for everything in the intelligence layer.
  ///
  /// Off until the user turns it on and accepts what that means. The product
  /// promise is that Nex works fully offline; the intelligence layer is the one
  /// part that can send a note somewhere else, so it does not start enabled and
  /// the individual capability switches do nothing while this is off.
  bool get aiEnabled => _prefs.getBool('ai.enabled') ?? false;

  Future<void> setAiEnabled(bool value) async {
    await _prefs.setBool('ai.enabled', value);
    _notifyNow();
  }

  /// The capabilities actually in force: all off while the master switch is.
  /// Where the on-device search model is, once it has been installed and
  /// shown to run; null while it is not. See `NexServices.activeSearchModel`
  /// for why the file is checked as well.
  String? get searchModelPath => _prefs.getString('ai.searchModel.path');

  Future<void> setSearchModelPath(String? path) async {
    if (path == null) {
      await _prefs.remove('ai.searchModel.path');
    } else {
      await _prefs.setString('ai.searchModel.path', path);
    }
    _notifyNow();
  }

  AiCapabilities get effectiveAiCapabilities => aiEnabled
      ? aiCapabilities.copyWith(
          relatedNotes: nexRelatedNotesAvailable && aiCapabilities.relatedNotes,
        )
      : AiCapabilities.allOff;

  // The key/baseUrl/model are namespaced per provider rather than kept in one
  // shared slot: a single slot meant switching from, say, Claude to OpenAI
  // left Claude's key sitting in the OpenAI field, since there was only ever
  // one to overwrite. Each provider now keeps its own, so switching back to
  // one configured earlier restores what was saved for it.
  //
  // Only the key lives in secure storage — see [_secureApiKeys]. baseUrl and
  // model are not credentials, and keeping them in plain `_prefs` is what
  // lets every other getter here stay a synchronous read against one store.
  AiProviderConfig get aiProvider =>
      configFor(AiProviderWire.fromWire(_prefs.getString('ai.provider')));

  static const _providerSettingKeys = [
    'baseUrl',
    'model',
    'transcriptionModel',
    'embeddingModelId',
    'transcriptionUrl',
    'embeddingUrl',
    'images',
    'audio',
    'embeddings',
    'video',
    'checkedAt',
    'checkedFor',
  ];

  /// What is stored for [provider] specifically, whether or not it is the
  /// active one — how the provider screen fills its fields in when the user
  /// is only looking at (not yet saving) a different provider.
  AiProviderConfig configFor(AiProvider provider) {
    final wire = provider.wireName;
    return AiProviderConfig.fromMap({
      'provider': wire,
      'apiKey': _secureApiKeys[wire] ?? '',
      for (final name in _providerSettingKeys)
        name: _prefs.getString('ai.$name.$wire') ?? '',
    });
  }

  /// Which language the model answers in — independent of [locale].
  ///
  /// Not folded into [AiProviderConfig]: that is per-provider storage, and
  /// this is one global choice. Putting it there would have meant writing the
  /// same value under every provider's namespace and picking a winner when
  /// they disagreed.
  AiOutputLanguage get aiOutputLanguage =>
      AiOutputLanguage.fromWire(_prefs.getString('ai.outputLanguage'));

  String? get translationTarget => _prefs.getString('ai.translationTarget');

  Future<void> setTranslationTarget(String code) async {
    await _prefs.setString('ai.translationTarget', code);
  }

  Future<void> setAiOutputLanguage(AiOutputLanguage value) async {
    await _prefs.setString('ai.outputLanguage', value.wireName);
    // Output language is part of the brief fingerprint. Keep its readable
    // cache and success time until a permitted automatic or manual refresh.
    // The greeting independently follows the interface language.
    _notifyNow();
  }

  Future<void> setAiProvider(AiProviderConfig config) async {
    final wireName = config.provider.wireName;
    final key = 'ai.key.$wireName';
    final settings = Map<String, String>.of(config.toMap())
      ..remove('provider')
      ..remove('apiKey');
    final previous = {
      for (final name in [
        'ai.provider',
        key,
        for (final name in settings.keys) 'ai.$name.$wireName',
      ])
        name: _prefs.getString(name),
    };
    final changeKey =
        config.provider != AiProvider.none &&
        (config.apiKey.isNotEmpty ||
            !secureStorageUnavailable ||
            _secureApiKeys.containsKey(wireName));
    // Read before replacing: if an existing key is unreadable, never overwrite
    // the only copy while preparing a configuration we cannot roll back.
    final oldKey = changeKey ? await _secureStorage.read(key: key) : null;
    Future<void> put(String name, String? value) async {
      final saved = value == null
          ? await _prefs.remove(name)
          : await _prefs.setString(name, value);
      if (!saved) throw StateError('Provider settings could not be saved');
    }

    try {
      if (changeKey) {
        if (config.apiKey.isEmpty) {
          await _secureStorage.delete(key: key);
        } else {
          await _secureStorage.write(key: key, value: config.apiKey);
          if (await _secureStorage.read(key: key) != config.apiKey) {
            throw StateError('Provider credential could not be verified');
          }
        }
      }
      await put(key, null);
      for (final entry in settings.entries) {
        await put('ai.${entry.key}.$wireName', entry.value);
      }
      // Activate last, after the credential and configuration have succeeded.
      await put('ai.provider', wireName);
    } catch (_) {
      try {
        if (changeKey) {
          if (oldKey == null) {
            await _secureStorage.delete(key: key);
          } else {
            await _secureStorage.write(key: key, value: oldKey);
          }
        }
        for (final entry in previous.entries) {
          await put(entry.key, entry.value);
        }
      } catch (_) {
        secureStorageUnavailable = true;
      }
      rethrow;
    }
    if (changeKey) {
      if (config.apiKey.isEmpty) {
        _secureApiKeys.remove(wireName);
      } else {
        _secureApiKeys[wireName] = config.apiKey;
      }
    }
    _notifyNow();
  }

  /// Stores what a capability check found for [config]'s provider (2.1.8),
  /// and nothing else.
  ///
  /// Not [setAiProvider]: a check can land after the person has moved on to
  /// another provider, and that would make this one active again behind
  /// their back. This writes the six keys the check owns and leaves the key,
  /// the fields and the active provider alone.
  Future<void> setAiCapabilityCheck(AiProviderConfig config) async {
    final wireName = config.provider.wireName;
    final map = config.toMap();
    for (final name in const [
      'images',
      'audio',
      'embeddings',
      'video',
      'checkedAt',
      'checkedFor',
    ]) {
      await _prefs.setString('ai.$name.$wireName', map[name]!);
    }
    _notifyNow();
  }

  /* ------------------------------------------------------------- Assistant */

  /// Saved assistant conversations.
  ///
  /// Reached through here rather than constructed alongside this because it
  /// is backed by the same preference store and needs nothing else — hanging
  /// it off the object that already owns that store is one dependency to
  /// thread through the widget tree instead of two. It is still its own
  /// [ChangeNotifier]: the conversation list rebuilds when a thread is saved
  /// or deleted, and nothing else in the app should rebuild for that.
  late final ChatHistory chatHistory = ChatHistory(_prefs);

  /// How far the assistant may wander from the plainest answer.
  AiCreativity get aiCreativity =>
      AiCreativity.fromWire(_prefs.getString('ai.creativity'));

  Future<void> setAiCreativity(AiCreativity value) async {
    await _prefs.setString('ai.creativity', value.wireName);
    _notifyNow();
  }

  /// How long its answers are allowed to be.
  AiAnswerLength get aiAnswerLength =>
      AiAnswerLength.fromWire(_prefs.getString('ai.answerLength'));

  Future<void> setAiAnswerLength(AiAnswerLength value) async {
    await _prefs.setString('ai.answerLength', value.wireName);
    _notifyNow();
  }

  /// How the assistant should sound — one of five presets, or the user's own
  /// sentence.
  ///
  /// Tone used to have two controls: these presets, and a free-text
  /// instruction in a section of its own. That is two answers to one
  /// question — pick "Formal", write "be witty and sarcastic", and nothing
  /// says which the assistant follows. `custom` folds the second into the
  /// first: it is the preset you write yourself.
  ///
  /// Which leaves the people who wrote an instruction before there was a
  /// preset for it. Their style key was never written — they never touched
  /// the presets — so it is derived rather than migrated: an untouched style
  /// with an instruction behind it *is* a custom style, and reading it that
  /// way keeps their sentence working without writing anything to their
  /// preferences on their behalf.
  AiResponseStyle get aiResponseStyle {
    final stored = _prefs.getString('ai.responseStyle');
    if (stored == null && aiInstruction.trim().isNotEmpty) {
      return AiResponseStyle.custom;
    }
    return AiResponseStyle.fromWire(stored);
  }

  Future<void> setAiResponseStyle(AiResponseStyle value) async {
    await _prefs.setString('ai.responseStyle', value.wireName);
    _notifyNow();
  }

  String get aiUserName => _prefs.getString('ai.userName') ?? '';

  Future<void> setAiUserName(String value) async {
    await _setBoundedText(
      'ai.userName',
      value,
      NexPreferences.aiUserNameMaxLength,
      typing: true,
    );
  }

  String get aiUserIntroduction =>
      _prefs.getString('ai.userIntroduction') ?? '';

  /// Manual memory only. The existing introduction stays in its original key
  /// even while either switch is off; reading a missing choice never writes it.
  bool get aiMemoryEnabled => _prefs.getBool('ai.memory.enabled') ?? false;
  Future<void> setAiMemoryEnabled(bool value) =>
      _setBool('ai.memory.enabled', value);

  bool get aiMemoryConsentSeen =>
      _prefs.getBool('ai.memory.consentSeen') ?? false;
  Future<void> setAiMemoryConsentSeen() =>
      _setBool('ai.memory.consentSeen', true);

  String get effectiveAiMemory =>
      aiEnabled && aiMemoryEnabled ? aiUserIntroduction : '';

  Future<void> setAiUserIntroduction(String value) async {
    await _setBoundedText(
      'ai.userIntroduction',
      value,
      NexPreferences.aiUserIntroductionMaxLength,
      typing: true,
    );
  }

  /// Whether the assistant stays inside the user's notes and this app.
  ///
  /// Defaults to true, and the default is the point: this is a notes app's
  /// assistant, and the first time someone opens it they should find
  /// something that knows their notes rather than a general chatbot that
  /// happens to live here.
  bool get aiNotesOnly => _prefs.getBool('ai.notesOnly') ?? true;

  Future<void> setAiNotesOnly(bool value) async {
    await _prefs.setBool('ai.notesOnly', value);
    _notifyNow();
  }

  /// Whether the assistant is told what the tools on this phone have
  /// coming up (2.8.5) — each one's headline and its dates of the next two
  /// weeks; money and health tools only as a count. Off until turned on:
  /// it goes to the AI provider with every question.
  bool get aiUseTools => _prefs.getBool('ai.useTools') ?? false;

  Future<void> setAiUseTools(bool value) async {
    await _prefs.setBool('ai.useTools', value);
    _notifyNow();
  }

  /// Whether what was said to the assistant is put in the box to check
  /// rather than sent. Off by default: speaking a request is how it is done
  /// by voice, and any change it leads to still waits on a card.
  bool get aiVoiceReview => _prefs.getBool('ai.voiceReview') ?? false;

  Future<void> setAiVoiceReview(bool value) async {
    await _prefs.setBool('ai.voiceReview', value);
    _notifyNow();
  }

  String get aiInstruction => _prefs.getString('ai.instruction') ?? '';

  Future<void> setAiInstruction(String value) async {
    final trimmed = value.trim();
    if (trimmed.isEmpty) {
      await _prefs.remove('ai.instruction');
    } else {
      await _prefs.setString(
        'ai.instruction',
        trimmed.length <= NexPreferences.aiInstructionMaxLength
            ? trimmed
            : trimmed.substring(0, NexPreferences.aiInstructionMaxLength),
      );
    }
    _notifyTypingSettled();
  }

  /// Whether the smart summary and the greeting may use as many tokens as
  /// the provider allows, instead of the few hundred they are normally held
  /// to. Off by default: the summary refreshes many times a day, and a cap is
  /// what keeps that cheap. It exists for "thinking" models, which spend
  /// their budget reasoning before they write and come back empty under it.
  bool get aiSummaryUnlimited =>
      _prefs.getBool('brief.unlimited_tokens') ?? false;

  Future<void> setAiSummaryUnlimited(bool value) async {
    await _prefs.setBool('brief.unlimited_tokens', value);
    _notifyNow();
  }

  /// How many recent notes are sent with each question.
  ///
  /// A privacy setting before it is a quality one. Every one of these leaves
  /// the device and reaches whichever provider is configured, so the amount
  /// is the user's to choose — and zero is a real choice, not a broken one:
  /// the assistant still answers about the app itself.
  int get aiNotesContextCount {
    final stored = _prefs.getInt('ai.notesContext') ?? 20;
    return NexPreferences.aiNotesContextChoices.contains(stored) ? stored : 20;
  }

  Future<void> setAiNotesContextCount(int value) async {
    await _prefs.setInt('ai.notesContext', value);
    _notifyNow();
  }
}
