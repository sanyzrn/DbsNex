final _moduleId = RegExp(r'^[a-z][a-z0-9_]*$');
final _legacyPhoto = RegExp(r'^module-[0-9]+\.[a-z0-9]{1,10}$');

/// Returns the flat filename issued by the module photo picker. Other
/// basenames and URLs are ordinary text references.
String? ownedModulePhotoName(String module, String reference) {
  if (!_moduleId.hasMatch(module)) return null;
  final name = reference.trim();
  final owned = RegExp(
    '^module-$module-'
    r'[0-9a-f]{8}(?:-[0-9a-f]{4}){3}-[0-9a-f]{12}\.[a-z0-9]{1,10}$',
  );
  return owned.hasMatch(name) || _legacyPhoto.hasMatch(name) ? name : null;
}
