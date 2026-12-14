import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../../data/models/account.dart';

/// Session tokens are kept in the Android Keystore-backed secure storage.
/// Passwords are never persisted.
///
/// Each account has its own key (`Account.tokenKeyForAccount`); the migrated
/// first account keeps the legacy `lemmy_session_jwt` key so existing
/// installs upgrade in place. The legacy [readToken]/[writeToken]/
/// [clearToken] methods operate on that default account's key.
class SecureTokenStore {
  const SecureTokenStore();

  FlutterSecureStorage get _storage => const FlutterSecureStorage();

  Future<String?> readTokenForAccount(String accountId) =>
      _storage.read(key: Account.tokenKeyForAccount(accountId));

  Future<void> writeTokenForAccount(String accountId, String token) =>
      _storage.write(key: Account.tokenKeyForAccount(accountId), value: token);

  Future<void> clearTokenForAccount(String accountId) =>
      _storage.delete(key: Account.tokenKeyForAccount(accountId));

  Future<String?> readToken() => readTokenForAccount(Account.defaultAccountId);

  Future<void> writeToken(String token) =>
      writeTokenForAccount(Account.defaultAccountId, token);

  Future<void> clearToken() => clearTokenForAccount(Account.defaultAccountId);
}
