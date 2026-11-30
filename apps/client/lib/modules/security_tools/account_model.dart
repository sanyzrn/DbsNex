import 'package:nex_client/modules/module_api.dart';

/// The checks an account offers, in the order they are asked.
///
/// `phone` covers the recovery number itself: in Iran a stolen phone number
/// is a stolen key — SMS one-time codes sign into banks and services, and a
/// SIM moved to another person's name receives them instead. Older records
/// simply have no answer for it yet, which reads as `unknown`.
const securityChecks = ['unique', 'mfa', 'recovery', 'sessions', 'phone'];
const checkStates = ['unknown', 'todo', 'done', 'unavailable'];

class SecurityAccount {
  SecurityAccount(this.id, this.raw);
  factory SecurityAccount.fromRecord(ModuleRecord r) =>
      SecurityAccount(r.id, r.body);
  final String id;
  final Map<String, Object?> raw;
  String get label => raw['label'] is String ? raw['label'] as String : '';
  String state(String key) {
    final checks = raw['checks'];
    final value = checks is Map ? checks[key] : null;
    return checkStates.contains(value) ? value as String : 'unknown';
  }

  bool get valid =>
      raw['v'] == 1 && label.trim().isNotEmpty && label.length <= 60;
  int get done => securityChecks.where((k) => state(k) == 'done').length;

  /// The checks this account can still act on: a service that does not offer
  /// a check is never "not done" by it, so it leaves the count.
  int get reviewable =>
      securityChecks.where((k) => state(k) != 'unavailable').length;
  String? get next => securityChecks
      .where((k) => ['unknown', 'todo'].contains(state(k)))
      .firstOrNull;
}
