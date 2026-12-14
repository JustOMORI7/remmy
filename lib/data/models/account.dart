import 'dart:math';

import '../../core/utils/json.dart';

/// SharedPreferences keys for the account list. The background polling
/// isolate reads the same keys, so they live outside PreferencesStore.
const kAccountsKey = 'accounts.v1';
const kActiveAccountKey = 'accounts.activeId';

/// One signed-in Lemmy account. Metadata only — the session token lives in
/// secure storage under [tokenKeyForAccount].
class Account {
  const Account({
    required this.id,
    required this.instanceUrl,
    required this.username,
    this.avatarUrl,
  });

  /// Stable id. The migrated first account keeps [defaultAccountId] so its
  /// token stays under the legacy secure-storage key.
  final String id;
  final String instanceUrl;
  final String username;
  final String? avatarUrl;

  static const String defaultAccountId = 'default';

  /// Secure-storage key holding this account's JWT.
  static String tokenKeyForAccount(String accountId) =>
      accountId == defaultAccountId
          ? 'lemmy_session_jwt'
          : 'account.$accountId.jwt';

  String get tokenKey => tokenKeyForAccount(id);

  /// `name@instance-host` label for switchers.
  String get label {
    final host = Uri.tryParse(instanceUrl)?.host ?? instanceUrl;
    return username.isEmpty ? host : '$username@$host';
  }

  Account copyWith(
      {String? username, String? avatarUrl, bool clearAvatar = false}) {
    return Account(
      id: id,
      instanceUrl: instanceUrl,
      username: username ?? this.username,
      avatarUrl: clearAvatar ? null : (avatarUrl ?? this.avatarUrl),
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'instanceUrl': instanceUrl,
        'username': username,
        if (avatarUrl != null) 'avatarUrl': avatarUrl,
      };

  factory Account.fromJson(JsonMap json) {
    return Account(
      id: jsonStringOr(json['id'], ''),
      instanceUrl: jsonStringOr(json['instanceUrl'], ''),
      username: jsonStringOr(json['username'], ''),
      avatarUrl: _nonEmpty(jsonString(json['avatarUrl'])),
    );
  }

  static String? _nonEmpty(String? value) {
    final t = value?.trim();
    return t == null || t.isEmpty ? null : t;
  }

  /// Generates an id for a newly added account.
  static String newAccountId() {
    final stamp = DateTime.now().microsecondsSinceEpoch;
    final rand = Random().nextInt(1 << 32).toRadixString(16);
    return 'a$stamp$rand';
  }
}
