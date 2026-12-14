import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../../data/models/account.dart';

/// Non-sensitive application preferences. Authentication tokens never belong
/// in SharedPreferences.
class PreferencesStore {
  static const _instanceKey = 'instance_url';
  static const _onboardingKey = 'onboarding_complete';

  Future<String?> readInstanceUrl() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_instanceKey);
  }

  Future<void> writeInstanceUrl(String url) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_instanceKey, url);
  }

  Future<bool> readOnboardingComplete() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_onboardingKey) ?? false;
  }

  Future<void> writeOnboardingComplete(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_onboardingKey, value);
  }

  Future<void> clearInstance() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_instanceKey);
    await prefs.remove(_onboardingKey);
  }

  /// Account metadata (no tokens) plus the active account id.
  Future<({List<Account> accounts, String? activeId})> readAccounts() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(kAccountsKey);
    final accounts = <Account>[];
    if (raw != null && raw.isNotEmpty) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is List) {
          for (final item in decoded) {
            if (item is Map<String, dynamic>) {
              final account = Account.fromJson(item);
              if (account.id.isNotEmpty && account.instanceUrl.isNotEmpty) {
                accounts.add(account);
              }
            }
          }
        }
      } on Object {
        // Corrupt storage: start empty; the legacy instance still applies.
      }
    }
    final activeId = prefs.getString(kActiveAccountKey);
    return (
      accounts: accounts,
      activeId: accounts.any((a) => a.id == activeId) ? activeId : null,
    );
  }

  Future<void> writeAccounts(
    List<Account> accounts, {
    required String? activeId,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      kAccountsKey,
      jsonEncode(accounts.map((a) => a.toJson()).toList()),
    );
    if (activeId == null) {
      await prefs.remove(kActiveAccountKey);
    } else {
      await prefs.setString(kActiveAccountKey, activeId);
    }
  }
}
