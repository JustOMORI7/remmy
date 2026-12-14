import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:workmanager/workmanager.dart';

import '../settings/settings_controller.dart';
import '../../features/shell/session_controller.dart';
import 'notification_keys.dart';
import 'notification_service.dart';
import 'notification_strings.dart';
import 'polling.dart';

/// Owns the background polling schedule: WorkManager periodic checks, the
/// native live-notification foreground service, and a foreground timer while
/// the app is open. All three simply poll the configured instance's unread
/// counters and raise local notifications.
class NotificationController extends ChangeNotifier {
  NotificationController({
    required SettingsController settings,
    required SessionController session,
  })  : _settings = settings,
        _session = session;

  static const _liveChannel = MethodChannel('remmy/live_notifications');

  final SettingsController _settings;
  final SessionController _session;
  final NotificationService _service = NotificationService.instance;

  bool _initialized = false;
  bool _workmanagerInitialized = false;
  bool? _lastScheduledEnabled;
  int? _lastScheduledMinutes;
  bool? _lastLiveEnabled;
  String? _lastLiveConfigKey;
  Timer? _foregroundTimer;
  AppLifecycleListener? _lifecycle;

  Future<void> init() async {
    if (_initialized) return;
    _initialized = true;
    try {
      await _service.init(
        strings: NotificationStrings.forLocale(_settings.localeCode),
      );
    } on Object {
      // Notifications are optional; never block startup.
    }

    _settings.addListener(_onSettingsChanged);
    _session.addListener(_onSessionChanged);
    _lifecycle = AppLifecycleListener(
      onResume: _onAppResumed,
      onPause: _stopForegroundTimer,
      onHide: _stopForegroundTimer,
    );
    await _syncPolling();
    await _syncLiveService();
    _syncForegroundTimer();
    if (_settings.notificationsEnabled && _session.isAuthenticated) {
      unawaited(pollUnreadNow());
    }
    notifyListeners();
  }

  Future<bool> setNotificationsEnabled(bool value) async {
    var granted = true;
    if (value) {
      granted = await _service.requestPermission();
    }
    await _settings.setNotificationsEnabled(value);
    await _syncPolling();
    _syncForegroundTimer();
    if (value && _session.isAuthenticated) {
      unawaited(pollUnreadNow());
    }
    return granted;
  }

  Future<bool> testNotification() async {
    final granted = await _service.requestPermission();
    if (!granted) return false;
    await _service.test();
    return true;
  }

  Future<void> _syncPolling() async {
    final enabled = _settings.notificationsEnabled &&
        _settings.pollMinutes > 0 &&
        _session.isAuthenticated;
    final minutes = _settings.pollMinutes < 15 ? 15 : _settings.pollMinutes;

    if (_lastScheduledEnabled == enabled &&
        (!enabled || _lastScheduledMinutes == minutes)) {
      return;
    }

    if (!_workmanagerInitialized) {
      try {
        await Workmanager().initialize(
          notificationCallbackDispatcher,
        );
        _workmanagerInitialized = true;
      } on Object {
        return;
      }
    }

    try {
      if (!enabled) {
        await Workmanager().cancelByUniqueName(kPollTaskName);
      } else {
        await Workmanager().registerPeriodicTask(
          kPollTaskName,
          kPollTaskName,
          frequency: Duration(minutes: minutes),
          existingWorkPolicy: ExistingPeriodicWorkPolicy.update,
          constraints: Constraints(networkType: NetworkType.connected),
        );
      }
      _lastScheduledEnabled = enabled;
      _lastScheduledMinutes = minutes;
    } on Object catch (error) {
      debugPrint('WorkManager scheduling failed: $error');
    }
  }

  Future<void> _syncLiveService() async {
    final enabled = _settings.notificationsEnabled &&
        _settings.liveNotificationsEnabled &&
        _session.isAuthenticated;
    if (!enabled) {
      if (_lastLiveEnabled == false) return;
      _lastLiveEnabled = false;
      _lastLiveConfigKey = null;
      try {
        await _liveChannel.invokeMethod<void>('stopService');
      } on Object {
        // Ignore on unsupported platforms / test environments.
      }
      return;
    }

    final instanceUrl = _session.instanceUrl;
    if (instanceUrl == null || instanceUrl.isEmpty) return;
    final token = _session.activeToken;
    if (token == null || token.isEmpty) return;

    final intervalSeconds = _settings.liveNotificationIntervalSeconds;
    final configKey =
        '$instanceUrl|${_session.activeAccountId}|$intervalSeconds|${_settings.notifyReplies}|${_settings.notifyMentions}|${_settings.notifyMessages}';
    if (_lastLiveEnabled == true && _lastLiveConfigKey == configKey) {
      return;
    }

    try {
      await _service.requestPermission();
      await _liveChannel.invokeMethod<void>('startService', {
        'instanceUrl': instanceUrl,
        'token': token,
        'intervalSeconds': intervalSeconds,
        'notifyReplies': _settings.notifyReplies,
        'notifyMentions': _settings.notifyMentions,
        'notifyMessages': _settings.notifyMessages,
      });
      _lastLiveEnabled = true;
      _lastLiveConfigKey = configKey;
    } on Object catch (error) {
      debugPrint('Live notification service failed: $error');
    }
  }

  void _syncForegroundTimer() {
    final active = _settings.notificationsEnabled && _session.isAuthenticated;
    if (!active) {
      _stopForegroundTimer();
      return;
    }
    _foregroundTimer ??= Timer.periodic(const Duration(seconds: 60), (_) {
      unawaited(_pollForeground());
    });
  }

  void _stopForegroundTimer() {
    _foregroundTimer?.cancel();
    _foregroundTimer = null;
  }

  void _onAppResumed() {
    _syncForegroundTimer();
    if (_settings.notificationsEnabled && _session.isAuthenticated) {
      unawaited(_pollForeground());
    }
  }

  Future<void> _pollForeground() async {
    if (!_settings.notificationsEnabled || !_session.isAuthenticated) return;
    await pollUnreadNow();
    await _session.refreshUnreadCounts();
  }

  void _onSettingsChanged() {
    unawaited(_syncPolling());
    unawaited(_syncLiveService());
    _syncForegroundTimer();
    notifyListeners();
  }

  void _onSessionChanged() {
    unawaited(_syncPolling());
    unawaited(_syncLiveService());
    _syncForegroundTimer();
    notifyListeners();
  }

  @override
  void dispose() {
    _stopForegroundTimer();
    _lifecycle?.dispose();
    _settings.removeListener(_onSettingsChanged);
    _session.removeListener(_onSessionChanged);
    super.dispose();
  }
}
