import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:workmanager/workmanager.dart';

import '../../data/models/account.dart';
import 'notification_keys.dart';
import 'notification_service.dart';

/// Background entry point registered with WorkManager. Must be top-level and
/// annotated so it survives tree-shaking in release builds.
@pragma('vm:entry-point')
void notificationCallbackDispatcher() {
  Workmanager().executeTask((task, inputData) async {
    WidgetsFlutterBinding.ensureInitialized();
    try {
      await pollUnreadNow();
      return true;
    } on Object {
      return false;
    }
  });
}

/// Fetches the unread counters and posts a local notification for each
/// category that increased since the last poll.
///
/// The first successful poll only seeds the baseline (no notifications), so
/// enabling notifications does not replay the existing backlog. Returns true
/// when the work should be considered done.
Future<bool> pollUnreadNow() async {
  final prefs = await SharedPreferences.getInstance();
  try {
    await prefs.reload();
  } on Object {
    // Some test/in-memory stores do not require reload.
  }
  if (prefs.getBool(kNotificationsEnabledKey) != true) return true;

  // Resolve the active account (multi-account); fall back to the legacy
  // single-account keys when no account list is stored yet.
  String? instance;
  String tokenKey = kSessionTokenKey;
  String? activeAccountId;
  final rawAccounts = prefs.getString(kAccountsKey);
  if (rawAccounts != null && rawAccounts.isNotEmpty) {
    try {
      final decoded = jsonDecode(rawAccounts);
      if (decoded is List) {
        activeAccountId = prefs.getString(kActiveAccountKey);
        for (final item in decoded) {
          if (item is Map<String, dynamic>) {
            final account = Account.fromJson(item);
            if (account.id == activeAccountId &&
                account.instanceUrl.isNotEmpty) {
              instance = account.instanceUrl;
              tokenKey = account.tokenKey;
            }
          }
        }
      }
    } on Object {
      // fall through to legacy keys
    }
  }
  instance ??= prefs.getString(kInstanceUrlKey);
  if (instance == null || instance.isEmpty) return true;
  if (activeAccountId == null) return true;

  String? token;
  try {
    token = await const FlutterSecureStorage().read(key: tokenKey);
  } on Object {
    return true;
  }
  if (token == null || token.isEmpty) return true;

  final uri = Uri.parse('$instance/api/v3/user/unread_count');
  http.Response response;
  try {
    response = await http.get(
      uri,
      headers: <String, String>{
        'Accept': 'application/json',
        'Authorization': 'Bearer $token',
        'Cookie': 'jwt=$token',
      },
    ).timeout(const Duration(seconds: 20));
  } on Object {
    return false;
  }
  if (response.statusCode != 200) return true;

  Map<String, dynamic> counts;
  try {
    final decoded = jsonDecode(response.body);
    if (decoded is! Map<String, dynamic>) return true;
    counts = decoded;
  } on Object {
    return true;
  }

  int read(String key) {
    final value = counts[key];
    return value is num ? value.toInt() : 0;
  }

  final current = <String, int>{
    'replies': read('replies'),
    'mentions': read('mentions'),
    'privateMessages': read('private_messages'),
  };

  Map<String, dynamic>? previous;
  final baselineKey = '$kLastCountsKey.$activeAccountId';
  final rawPrevious =
      prefs.getString(baselineKey) ?? prefs.getString(kLastCountsKey);
  if (rawPrevious != null && rawPrevious.isNotEmpty) {
    try {
      final decoded = jsonDecode(rawPrevious);
      if (decoded is Map<String, dynamic>) previous = decoded;
    } on Object {
      previous = null;
    }
  }

  final service = NotificationService.instance;
  await service.init();

  if (previous != null) {
    int diff(String key) {
      final before = previous![key];
      final beforeInt = before is num ? before.toInt() : 0;
      return current[key]! - beforeInt;
    }

    final replies = diff('replies');
    if (replies > 0 && (prefs.getBool(kNotifyRepliesKey) ?? true)) {
      await service.show(
        id: 1001,
        title: 'New replies',
        body: replies == 1
            ? 'Someone replied to your comment'
            : 'You have $replies new replies',
        payload: 'inbox',
      );
    }
    final mentions = diff('mentions');
    if (mentions > 0 && (prefs.getBool(kNotifyMentionsKey) ?? true)) {
      await service.show(
        id: 1002,
        title: 'New mentions',
        body: mentions == 1
            ? 'You were mentioned in a comment'
            : 'You have $mentions new mentions',
        payload: 'inbox',
      );
    }
    final messages = diff('privateMessages');
    if (messages > 0 && (prefs.getBool(kNotifyMessagesKey) ?? true)) {
      await service.show(
        id: 1003,
        title: 'New private messages',
        body: messages == 1
            ? 'You have a new private message'
            : 'You have $messages new private messages',
        payload: 'chat',
      );
    }
  }

  await prefs.setString(baselineKey, jsonEncode(current));
  return true;
}
