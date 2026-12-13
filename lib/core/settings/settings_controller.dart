import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../data/models/enums.dart';
import '../theme/app_theme.dart';
import '../theme/remmy_colors.dart';
import 'app_settings.dart';

/// Persisted, app-wide user preferences.
///
/// A single instance is created before `runApp` so the chosen theme is applied
/// on the very first frame. Widgets read it through `provider`; the theme is a
/// [ThemeExtension], so changing a palette rebuilds everything that uses it.
class SettingsController extends ChangeNotifier {
  SettingsController({SharedPreferences? preferences}) : _prefs = preferences;

  static const _keyTheme = 'settings.theme';
  static const _keyAccent = 'settings.accent';
  static const _keyFontScale = 'settings.fontScale';
  static const _keyCompact = 'settings.compactCards';
  static const _keyNsfw = 'settings.nsfwMode';
  static const _keyBlurMedia = 'settings.blurMedia';
  static const _keyFeedImages = 'settings.feedImageMode';
  static const _keyImageHeight = 'settings.imageHeightMode';
  static const _keyInlineImages = 'settings.inlineMarkdownImages';
  static const _keyListing = 'settings.defaultListing';
  static const _keyPostSort = 'settings.defaultPostSort';
  static const _keyCommentSort = 'settings.defaultCommentSort';
  static const _keyRememberTab = 'settings.rememberTab';
  static const _keyHaptics = 'settings.haptics';
  static const _keyLastTab = 'settings.lastTab';
  static const _keySwipeEnabled = 'settings.swipeEnabled';
  static const _keyPostSwipeRight = 'settings.postSwipeRight';
  static const _keyPostSwipeLeft = 'settings.postSwipeLeft';
  static const _keyPostSwipeRightHeavy = 'settings.postSwipeRightHeavy';
  static const _keyPostSwipeLeftHeavy = 'settings.postSwipeLeftHeavy';
  static const _keySwipeLight = 'settings.swipeLightPercent';
  static const _keySwipeHeavy = 'settings.swipeHeavyPercent';
  static const _keyNotificationsEnabled = 'settings.notificationsEnabled';
  static const _keyPollMinutes = 'settings.pollMinutes';
  static const _keyNotifyReplies = 'settings.notifyReplies';
  static const _keyNotifyMentions = 'settings.notifyMentions';
  static const _keyNotifyMessages = 'settings.notifyMessages';
  static const _keyDownloadFolder = 'settings.downloadFolder';
  static const _keyLocale = 'settings.localeCode';
  static const _keyVideoAutoplay = 'settings.videoAutoplay';
  static const _keyPostLayout = 'settings.postLayout';
  static const _keyAutoCheckUpdates = 'settings.autoCheckUpdates';
  static const _keyCardRadius = 'settings.cardRadius';
  static const _keyCardSpacing = 'settings.cardSpacing';
  static const _keyShowAvatars = 'settings.showAvatars';
  static const _keyShowBodyPreview = 'settings.showBodyPreview';
  static const _keyShowNavLabels = 'settings.showNavLabels';
  static const _keyShowShareButton = 'settings.showShareButton';
  static const _keyLiveNotificationsEnabled =
      'settings.liveNotificationsEnabled';
  static const _keyLiveNotificationIntervalSeconds =
      'settings.liveNotificationIntervalSeconds';

  SharedPreferences? _prefs;
  AppSettings _settings = const AppSettings();
  ColorScheme? _dynamicLight;
  ColorScheme? _dynamicDark;

  bool get hasDynamicColor => _dynamicLight != null || _dynamicDark != null;

  void setDynamicSchemes(ColorScheme? light, ColorScheme? dark) {
    _dynamicLight = light;
    _dynamicDark = dark;
  }

  Color _seedFor(Brightness brightness) {
    final override = _settings.accent.color;
    if (override != null) return override;
    return brightness == Brightness.light
        ? const Color(0xFF6750A4)
        : const Color(0xFFD0BCFF);
  }

  /// Resolves the active palette for a given platform brightness, covering
  /// the built-in palettes, seed-generated Material schemes, and system
  /// dynamic color.
  RemmyColors colorsFor(Brightness platformBrightness) {
    final id = _settings.themeId;
    switch (id) {
      case RemmyThemeId.materialLight:
        return RemmyColors.fromSeed(
          _seedFor(Brightness.light),
          Brightness.light,
          id,
        );
      case RemmyThemeId.materialDark:
        return RemmyColors.fromSeed(
          _seedFor(Brightness.dark),
          Brightness.dark,
          id,
        );
      case RemmyThemeId.dynamicSystem:
        final scheme = platformBrightness == Brightness.light
            ? (_dynamicLight ?? _dynamicDark)
            : (_dynamicDark ?? _dynamicLight);
        if (scheme != null) return RemmyColors.fromColorScheme(scheme, id);
        return RemmyColors.fromSeed(
          _seedFor(platformBrightness),
          platformBrightness,
          id,
        );
      default:
        return colors;
    }
  }

  Brightness effectiveBrightness(Brightness platformBrightness) {
    return switch (_settings.themeId) {
      RemmyThemeId.paper || RemmyThemeId.materialLight => Brightness.light,
      RemmyThemeId.dynamicSystem => platformBrightness,
      _ => Brightness.dark,
    };
  }

  ThemeData themeFor(Brightness platformBrightness) =>
      AppTheme.build(colorsFor(platformBrightness));

  /// Preview palette for the theme picker (no side effects).
  RemmyColors previewColors(RemmyThemeId id) {
    switch (id) {
      case RemmyThemeId.materialLight:
        return RemmyColors.fromSeed(
          _settings.accent.color ?? const Color(0xFF6750A4),
          Brightness.light,
          id,
        );
      case RemmyThemeId.materialDark:
        return RemmyColors.fromSeed(
          _settings.accent.color ?? const Color(0xFFD0BCFF),
          Brightness.dark,
          id,
        );
      case RemmyThemeId.dynamicSystem:
        final scheme = _dynamicDark ?? _dynamicLight;
        if (scheme != null) return RemmyColors.fromColorScheme(scheme, id);
        return RemmyColors.fromSeed(
          _settings.accent.color ?? const Color(0xFF6750A4),
          Brightness.light,
          id,
        );
      default:
        return RemmyColors.resolve(id, _settings.accent);
    }
  }

  bool _loaded = false;

  AppSettings get settings => _settings;
  bool get loaded => _loaded;

  RemmyThemeId get themeId => _settings.themeId;
  RemmyAccent get accent => _settings.accent;
  double get fontScale => _settings.fontScale;
  bool get compactCards => _settings.compactCards;
  NsfwMode get nsfwMode => _settings.nsfwMode;
  bool get blurMedia => _settings.blurMedia;
  FeedImageMode get feedImageMode => _settings.feedImageMode;
  PostImageHeight get imageHeightMode => _settings.imageHeightMode;
  bool get isDataSaver => _settings.feedImageMode == FeedImageMode.dataSaver;
  bool get inlineMarkdownImages => _settings.inlineMarkdownImages;
  PostListingType get defaultListing => _settings.defaultListing;
  PostSortType get defaultPostSort => _settings.defaultPostSort;
  CommentSortType get defaultCommentSort => _settings.defaultCommentSort;
  bool get rememberTab => _settings.rememberTab;
  bool get haptics => _settings.haptics;
  bool get swipeEnabled => _settings.swipeEnabled;
  SwipeAction get postSwipeRight => _settings.postSwipeRight;
  SwipeAction get postSwipeRightHeavy => _settings.postSwipeRightHeavy;
  SwipeAction get postSwipeLeft => _settings.postSwipeLeft;
  SwipeAction get postSwipeLeftHeavy => _settings.postSwipeLeftHeavy;
  int get swipeLightPercent => _settings.swipeLightPercent;
  int get swipeHeavyPercent => _settings.swipeHeavyPercent;
  double get swipeLightFactor => _settings.swipeLightPercent / 100;
  double get swipeHeavyFactor => _settings.swipeHeavyPercent / 100;
  bool get notificationsEnabled => _settings.notificationsEnabled;
  int get pollMinutes => _settings.pollMinutes;
  bool get notifyReplies => _settings.notifyReplies;
  bool get notifyMentions => _settings.notifyMentions;
  bool get notifyMessages => _settings.notifyMessages;
  String get downloadFolder => _settings.downloadFolder;
  String get localeCode => _settings.localeCode;
  bool get videoAutoplay => _settings.videoAutoplay;
  PostLayoutMode get postLayout => _settings.postLayout;
  bool get autoCheckUpdates => _settings.autoCheckUpdates;
  double get cardRadius => _settings.cardRadius;
  double get cardSpacing => _settings.cardSpacing;
  bool get showAvatars => _settings.showAvatars;
  bool get showBodyPreview => _settings.showBodyPreview;
  bool get showNavLabels => _settings.showNavLabels;
  bool get showShareButton => _settings.showShareButton;
  bool get liveNotificationsEnabled => _settings.liveNotificationsEnabled;
  int get liveNotificationIntervalSeconds =>
      _settings.liveNotificationIntervalSeconds;

  /// Null means "follow the system language".
  Locale? get locale =>
      _settings.localeCode.isEmpty ? null : Locale(_settings.localeCode);
  bool get isLight => colors.isLight;

  bool get isMaterialTheme => switch (_settings.themeId) {
        RemmyThemeId.materialLight ||
        RemmyThemeId.materialDark ||
        RemmyThemeId.dynamicSystem =>
          true,
        _ => false,
      };

  RemmyColors get colors =>
      RemmyColors.resolve(_settings.themeId, _settings.accent);

  ThemeData get theme => AppTheme.build(colors);

  TextScaler get textScaler => TextScaler.linear(_settings.fontScale);

  Future<void> load() async {
    _prefs ??= await SharedPreferences.getInstance();
    final prefs = _prefs!;
    _settings = AppSettings(
      themeId: _enumByName(
        RemmyThemeId.values,
        prefs.getString(_keyTheme),
        RemmyThemeId.ember,
      ),
      accent: _enumByName(
        RemmyAccent.values,
        prefs.getString(_keyAccent),
        RemmyAccent.themeDefault,
      ),
      fontScale: (prefs.getDouble(_keyFontScale) ?? 1.0).clamp(0.85, 1.35),
      compactCards: prefs.getBool(_keyCompact) ?? false,
      nsfwMode: _enumByName(
        NsfwMode.values,
        prefs.getString(_keyNsfw),
        NsfwMode.hide,
      ),
      blurMedia: prefs.getBool(_keyBlurMedia) ?? false,
      feedImageMode: _enumByName(
        FeedImageMode.values,
        prefs.getString(_keyFeedImages),
        FeedImageMode.always,
      ),
      imageHeightMode: _enumByName(
        PostImageHeight.values,
        prefs.getString(_keyImageHeight),
        PostImageHeight.cropped,
      ),
      inlineMarkdownImages: prefs.getBool(_keyInlineImages) ?? false,
      defaultListing: _enumByName(
        PostListingType.values,
        prefs.getString(_keyListing),
        PostListingType.all,
      ),
      defaultPostSort: _enumByName(
        PostSortType.values,
        prefs.getString(_keyPostSort),
        PostSortType.hot,
      ),
      defaultCommentSort: _enumByName(
        CommentSortType.values,
        prefs.getString(_keyCommentSort),
        CommentSortType.hot,
      ),
      rememberTab: prefs.getBool(_keyRememberTab) ?? true,
      haptics: prefs.getBool(_keyHaptics) ?? true,
      swipeEnabled: prefs.getBool(_keySwipeEnabled) ?? true,
      postSwipeRight: _enumByName(
        SwipeAction.values,
        prefs.getString(_keyPostSwipeRight),
        SwipeAction.upvote,
      ),
      postSwipeLeft: _enumByName(
        SwipeAction.values,
        prefs.getString(_keyPostSwipeLeft),
        SwipeAction.save,
      ),
      postSwipeRightHeavy: _enumByName(
        SwipeAction.values,
        prefs.getString(_keyPostSwipeRightHeavy),
        SwipeAction.downvote,
      ),
      postSwipeLeftHeavy: _enumByName(
        SwipeAction.values,
        prefs.getString(_keyPostSwipeLeftHeavy),
        SwipeAction.reply,
      ),
      swipeLightPercent: (prefs.getInt(_keySwipeLight) ?? 25).clamp(10, 40),
      swipeHeavyPercent: (prefs.getInt(_keySwipeHeavy) ?? 50).clamp(35, 80),
      notificationsEnabled: prefs.getBool(_keyNotificationsEnabled) ?? false,
      pollMinutes: prefs.getInt(_keyPollMinutes) ?? 15,
      notifyReplies: prefs.getBool(_keyNotifyReplies) ?? true,
      notifyMentions: prefs.getBool(_keyNotifyMentions) ?? true,
      notifyMessages: prefs.getBool(_keyNotifyMessages) ?? true,
      downloadFolder: prefs.getString(_keyDownloadFolder) ?? 'remmy',
      localeCode: prefs.getString(_keyLocale) ?? '',
      videoAutoplay: prefs.getBool(_keyVideoAutoplay) ?? false,
      postLayout: _enumByName(
        PostLayoutMode.values,
        prefs.getString(_keyPostLayout),
        PostLayoutMode.wide,
      ),
      autoCheckUpdates: prefs.getBool(_keyAutoCheckUpdates) ?? true,
      cardRadius: (prefs.getDouble(_keyCardRadius) ?? 16.0).clamp(0.0, 24.0),
      cardSpacing: (prefs.getDouble(_keyCardSpacing) ?? 5.0).clamp(0.0, 14.0),
      showAvatars: prefs.getBool(_keyShowAvatars) ?? true,
      showBodyPreview: prefs.getBool(_keyShowBodyPreview) ?? true,
      showNavLabels: prefs.getBool(_keyShowNavLabels) ?? true,
      showShareButton: prefs.getBool(_keyShowShareButton) ?? true,
      liveNotificationsEnabled:
          prefs.getBool(_keyLiveNotificationsEnabled) ?? false,
      liveNotificationIntervalSeconds:
          (prefs.getInt(_keyLiveNotificationIntervalSeconds) ?? 60)
              .clamp(15, 600),
    );
    _loaded = true;
    notifyListeners();
  }

  int readLastTab() {
    if (!_settings.rememberTab) return 0;
    final value = _prefs?.getInt(_keyLastTab) ?? 0;
    return value < 0 || value > 4 ? 0 : value;
  }

  Future<void> writeLastTab(int index) async {
    if (!_settings.rememberTab) return;
    await _prefs?.setInt(_keyLastTab, index);
  }

  Future<void> setTheme(RemmyThemeId value) =>
      _update(_settings.copyWith(themeId: value), _keyTheme, value.name);

  Future<void> setAccent(RemmyAccent value) =>
      _update(_settings.copyWith(accent: value), _keyAccent, value.name);

  Future<void> setFontScale(double value) => _update(
        _settings.copyWith(fontScale: value.clamp(0.85, 1.35)),
        _keyFontScale,
        value.clamp(0.85, 1.35),
      );

  Future<void> setCompactCards(bool value) =>
      _update(_settings.copyWith(compactCards: value), _keyCompact, value);

  Future<void> setNsfwMode(NsfwMode value) =>
      _update(_settings.copyWith(nsfwMode: value), _keyNsfw, value.name);

  Future<void> setBlurMedia(bool value) =>
      _update(_settings.copyWith(blurMedia: value), _keyBlurMedia, value);

  Future<void> setImageHeightMode(PostImageHeight value) => _update(
        _settings.copyWith(imageHeightMode: value),
        _keyImageHeight,
        value.name,
      );

  Future<void> setFeedImageMode(FeedImageMode value) => _update(
        _settings.copyWith(feedImageMode: value),
        _keyFeedImages,
        value.name,
      );

  Future<void> setInlineMarkdownImages(bool value) => _update(
        _settings.copyWith(inlineMarkdownImages: value),
        _keyInlineImages,
        value,
      );

  Future<void> setDefaultListing(PostListingType value) => _update(
      _settings.copyWith(defaultListing: value), _keyListing, value.name);

  Future<void> setDefaultPostSort(PostSortType value) => _update(
        _settings.copyWith(defaultPostSort: value),
        _keyPostSort,
        value.name,
      );

  Future<void> setDefaultCommentSort(CommentSortType value) => _update(
        _settings.copyWith(defaultCommentSort: value),
        _keyCommentSort,
        value.name,
      );

  Future<void> setRememberTab(bool value) =>
      _update(_settings.copyWith(rememberTab: value), _keyRememberTab, value);

  Future<void> setHaptics(bool value) =>
      _update(_settings.copyWith(haptics: value), _keyHaptics, value);

  Future<void> setSwipeEnabled(bool value) => _update(
        _settings.copyWith(swipeEnabled: value),
        _keySwipeEnabled,
        value,
      );

  Future<void> setPostSwipeRight(SwipeAction value) => _update(
        _settings.copyWith(postSwipeRight: value),
        _keyPostSwipeRight,
        value.name,
      );

  Future<void> setPostSwipeRightHeavy(SwipeAction value) => _update(
        _settings.copyWith(postSwipeRightHeavy: value),
        _keyPostSwipeRightHeavy,
        value.name,
      );

  Future<void> setPostSwipeLeftHeavy(SwipeAction value) => _update(
        _settings.copyWith(postSwipeLeftHeavy: value),
        _keyPostSwipeLeftHeavy,
        value.name,
      );

  Future<void> setSwipeLightPercent(int value) {
    final clamped = value.clamp(10, 40);
    final heavy = _settings.swipeHeavyPercent <= clamped + 5
        ? clamped + 15
        : _settings.swipeHeavyPercent;
    return _update(
      _settings.copyWith(swipeLightPercent: clamped, swipeHeavyPercent: heavy),
      _keySwipeLight,
      clamped,
    );
  }

  Future<void> setSwipeHeavyPercent(int value) {
    final clamped = value.clamp(35, 80);
    final light = _settings.swipeLightPercent >= clamped - 5
        ? clamped - 15
        : _settings.swipeLightPercent;
    return _update(
      _settings.copyWith(swipeLightPercent: light, swipeHeavyPercent: clamped),
      _keySwipeHeavy,
      clamped,
    );
  }

  Future<void> setPostSwipeLeft(SwipeAction value) => _update(
        _settings.copyWith(postSwipeLeft: value),
        _keyPostSwipeLeft,
        value.name,
      );

  Future<void> setNotificationsEnabled(bool value) => _update(
        _settings.copyWith(notificationsEnabled: value),
        _keyNotificationsEnabled,
        value,
      );

  Future<void> setPollMinutes(int value) => _update(
        _settings.copyWith(pollMinutes: value),
        _keyPollMinutes,
        value,
      );

  Future<void> setLiveNotificationsEnabled(bool value) => _update(
        _settings.copyWith(liveNotificationsEnabled: value),
        _keyLiveNotificationsEnabled,
        value,
      );

  Future<void> setLiveNotificationIntervalSeconds(int value) {
    final clamped = value.clamp(15, 600);
    return _update(
      _settings.copyWith(liveNotificationIntervalSeconds: clamped),
      _keyLiveNotificationIntervalSeconds,
      clamped,
    );
  }

  Future<void> setNotifyReplies(bool value) => _update(
        _settings.copyWith(notifyReplies: value),
        _keyNotifyReplies,
        value,
      );

  Future<void> setNotifyMentions(bool value) => _update(
        _settings.copyWith(notifyMentions: value),
        _keyNotifyMentions,
        value,
      );

  Future<void> setNotifyMessages(bool value) => _update(
        _settings.copyWith(notifyMessages: value),
        _keyNotifyMessages,
        value,
      );

  static String sanitizeDownloadFolder(String value) {
    final cleaned =
        value.trim().replaceAll(RegExp(r'[^A-Za-z0-9 _-]'), '').trim();
    if (cleaned.isEmpty) return 'remmy';
    return cleaned.length > 32 ? cleaned.substring(0, 32) : cleaned;
  }

  Future<void> setAutoCheckUpdates(bool value) => _update(
        _settings.copyWith(autoCheckUpdates: value),
        _keyAutoCheckUpdates,
        value,
      );

  Future<void> setPostLayout(PostLayoutMode value) => _update(
        _settings.copyWith(postLayout: value),
        _keyPostLayout,
        value.name,
      );

  Future<void> setVideoAutoplay(bool value) => _update(
        _settings.copyWith(videoAutoplay: value),
        _keyVideoAutoplay,
        value,
      );

  Future<void> setCardRadius(double value) {
    final clamped = value.clamp(0.0, 24.0);
    return _update(
      _settings.copyWith(cardRadius: clamped),
      _keyCardRadius,
      clamped,
    );
  }

  Future<void> setCardSpacing(double value) {
    final clamped = value.clamp(0.0, 14.0);
    return _update(
      _settings.copyWith(cardSpacing: clamped),
      _keyCardSpacing,
      clamped,
    );
  }

  Future<void> setShowAvatars(bool value) => _update(
        _settings.copyWith(showAvatars: value),
        _keyShowAvatars,
        value,
      );

  Future<void> setShowBodyPreview(bool value) => _update(
        _settings.copyWith(showBodyPreview: value),
        _keyShowBodyPreview,
        value,
      );

  Future<void> setShowNavLabels(bool value) => _update(
        _settings.copyWith(showNavLabels: value),
        _keyShowNavLabels,
        value,
      );

  Future<void> setShowShareButton(bool value) => _update(
        _settings.copyWith(showShareButton: value),
        _keyShowShareButton,
        value,
      );

  Future<void> setLocaleCode(String value) => _update(
        _settings.copyWith(localeCode: value),
        _keyLocale,
        value,
      );

  Future<void> setDownloadFolder(String value) {
    final folder = sanitizeDownloadFolder(value);
    return _update(
      _settings.copyWith(downloadFolder: folder),
      _keyDownloadFolder,
      folder,
    );
  }

  Future<void> reset() async {
    final prefs = _prefs;
    if (prefs == null) return;
    final keys = <String>[
      _keyTheme,
      _keyAccent,
      _keyFontScale,
      _keyCompact,
      _keyNsfw,
      _keyBlurMedia,
      _keyFeedImages,
      _keyImageHeight,
      _keyInlineImages,
      _keyListing,
      _keyPostSort,
      _keyCommentSort,
      _keyRememberTab,
      _keyHaptics,
      _keyLastTab,
      _keySwipeEnabled,
      _keyPostSwipeRight,
      _keyPostSwipeLeft,
      _keyNotificationsEnabled,
      _keyPollMinutes,
      _keyNotifyReplies,
      _keyNotifyMentions,
      _keyNotifyMessages,
      _keyDownloadFolder,
      _keyLocale,
      _keyVideoAutoplay,
      _keyPostLayout,
      _keyAutoCheckUpdates,
      _keyPostLayout,
      _keyCardRadius,
      _keyCardSpacing,
      _keyShowAvatars,
      _keyShowBodyPreview,
      _keyShowNavLabels,
      _keyShowShareButton,
      _keyPostSwipeRightHeavy,
      _keyPostSwipeLeftHeavy,
      _keySwipeLight,
      _keySwipeHeavy,
    ];
    for (final key in keys) {
      await prefs.remove(key);
    }
    _settings = const AppSettings();
    notifyListeners();
  }

  Future<void> _update(AppSettings next, String key, Object value) async {
    _settings = next;
    notifyListeners();
    final prefs = _prefs;
    if (prefs == null) return;
    if (value is bool) {
      await prefs.setBool(key, value);
    } else if (value is double) {
      await prefs.setDouble(key, value);
    } else if (value is int) {
      await prefs.setInt(key, value);
    } else {
      await prefs.setString(key, '$value');
    }
  }

  static T _enumByName<T extends Enum>(
      List<T> values, String? name, T fallback) {
    if (name == null) return fallback;
    for (final value in values) {
      if (value.name == name) return value;
    }
    return fallback;
  }
}

/// Settings access that never throws when no provider is present (widget
/// tests, isolated previews).
SettingsController? maybeSettings(BuildContext context) {
  try {
    return Provider.of<SettingsController>(context);
  } on Object {
    return null;
  }
}
