import 'package:flutter/foundation.dart';

import '../../data/models/enums.dart';
import '../theme/remmy_colors.dart';

/// How sensitive (NSFW) content is presented.
enum NsfwMode {
  hide('Hide', 'Never show sensitive posts or communities'),
  blur('Blur', 'Show sensitive posts behind a tap-to-reveal blur'),
  show('Show', 'Show sensitive posts normally');

  const NsfwMode(this.label, this.description);

  final String label;
  final String description;
}

/// When feed images are downloaded.
enum FeedImageMode {
  always('Always', 'Load images on any connection'),
  wifiOnly('Wi-Fi only', 'Load images only while on Wi-Fi'),
  dataSaver('Data saver', 'Load small thumbnails only to save data'),
  never('Never', 'Never load feed images automatically');

  const FeedImageMode(this.label, this.description);

  final String label;
  final String description;
}

/// Actions that can be bound to a horizontal swipe on a post card.
enum SwipeAction {
  none('None'),
  upvote('Upvote'),
  downvote('Downvote'),
  save('Save'),
  reply('Comments');

  const SwipeAction(this.label);

  final String label;
}

/// How posts are presented in feeds: full-width rows or individual cards.
enum PostLayoutMode {
  wide('Wide', 'Posts span the full width, edge to edge'),
  cards('Cards', 'Each post in its own rounded card');

  const PostLayoutMode(this.label, this.description);

  final String label;
  final String description;
}

/// How post images are sized in feeds.
enum PostImageHeight {
  cropped('Cropped', 'Uniform height — images are center-cropped'),
  natural('Natural', 'Exact image height — nothing is cropped');

  const PostImageHeight(this.label, this.description);

  final String label;
  final String description;
}

@immutable
class AppSettings {
  const AppSettings({
    this.themeId = RemmyThemeId.ember,
    this.accent = RemmyAccent.themeDefault,
    this.fontScale = 1.0,
    this.compactCards = false,
    this.nsfwMode = NsfwMode.hide,
    this.blurMedia = false,
    this.feedImageMode = FeedImageMode.always,
    this.imageHeightMode = PostImageHeight.cropped,
    this.inlineMarkdownImages = false,
    this.defaultListing = PostListingType.all,
    this.defaultPostSort = PostSortType.hot,
    this.defaultCommentSort = CommentSortType.hot,
    this.rememberTab = true,
    this.haptics = true,
    this.swipeEnabled = true,
    this.postSwipeRight = SwipeAction.upvote,
    this.postSwipeRightHeavy = SwipeAction.downvote,
    this.postSwipeLeft = SwipeAction.save,
    this.postSwipeLeftHeavy = SwipeAction.reply,
    this.swipeLightPercent = 25,
    this.swipeHeavyPercent = 50,
    this.notificationsEnabled = false,
    this.pollMinutes = 15,
    this.notifyReplies = true,
    this.notifyMentions = true,
    this.notifyMessages = true,
    this.downloadFolder = 'remmy',
    this.localeCode = '',
    this.videoAutoplay = false,
    this.postLayout = PostLayoutMode.wide,
    this.autoCheckUpdates = true,
    this.cardRadius = 16.0,
    this.cardSpacing = 5.0,
    this.showAvatars = true,
    this.showBodyPreview = true,
    this.showNavLabels = true,
    this.showShareButton = true,
    this.liveNotificationsEnabled = false,
    this.liveNotificationIntervalSeconds = 60,
  });

  final RemmyThemeId themeId;
  final RemmyAccent accent;
  final double fontScale;
  final bool compactCards;
  final NsfwMode nsfwMode;
  final bool blurMedia;
  final FeedImageMode feedImageMode;
  final PostImageHeight imageHeightMode;
  final bool inlineMarkdownImages;
  final PostListingType defaultListing;
  final PostSortType defaultPostSort;
  final CommentSortType defaultCommentSort;
  final bool rememberTab;
  final bool haptics;
  final bool swipeEnabled;
  final SwipeAction postSwipeRight;
  final SwipeAction postSwipeRightHeavy;
  final SwipeAction postSwipeLeft;
  final SwipeAction postSwipeLeftHeavy;
  final int swipeLightPercent;
  final int swipeHeavyPercent;
  final bool notificationsEnabled;
  final int pollMinutes;
  final bool notifyReplies;
  final bool notifyMentions;
  final bool notifyMessages;
  final String downloadFolder;
  final String localeCode;
  final bool videoAutoplay;
  final PostLayoutMode postLayout;
  final bool autoCheckUpdates;
  final double cardRadius;
  final double cardSpacing;
  final bool showAvatars;
  final bool showBodyPreview;
  final bool showNavLabels;
  final bool showShareButton;
  final bool liveNotificationsEnabled;
  final int liveNotificationIntervalSeconds;

  AppSettings copyWith({
    RemmyThemeId? themeId,
    RemmyAccent? accent,
    double? fontScale,
    bool? compactCards,
    NsfwMode? nsfwMode,
    bool? blurMedia,
    FeedImageMode? feedImageMode,
    PostImageHeight? imageHeightMode,
    bool? inlineMarkdownImages,
    PostListingType? defaultListing,
    PostSortType? defaultPostSort,
    CommentSortType? defaultCommentSort,
    bool? rememberTab,
    bool? haptics,
    bool? swipeEnabled,
    SwipeAction? postSwipeRight,
    SwipeAction? postSwipeRightHeavy,
    SwipeAction? postSwipeLeft,
    SwipeAction? postSwipeLeftHeavy,
    int? swipeLightPercent,
    int? swipeHeavyPercent,
    bool? notificationsEnabled,
    int? pollMinutes,
    bool? notifyReplies,
    bool? notifyMentions,
    bool? notifyMessages,
    String? downloadFolder,
    String? localeCode,
    bool? videoAutoplay,
    PostLayoutMode? postLayout,
    bool? autoCheckUpdates,
    double? cardRadius,
    double? cardSpacing,
    bool? showAvatars,
    bool? showBodyPreview,
    bool? showNavLabels,
    bool? showShareButton,
    bool? liveNotificationsEnabled,
    int? liveNotificationIntervalSeconds,
  }) {
    return AppSettings(
      themeId: themeId ?? this.themeId,
      accent: accent ?? this.accent,
      fontScale: fontScale ?? this.fontScale,
      compactCards: compactCards ?? this.compactCards,
      nsfwMode: nsfwMode ?? this.nsfwMode,
      blurMedia: blurMedia ?? this.blurMedia,
      feedImageMode: feedImageMode ?? this.feedImageMode,
      imageHeightMode: imageHeightMode ?? this.imageHeightMode,
      inlineMarkdownImages: inlineMarkdownImages ?? this.inlineMarkdownImages,
      defaultListing: defaultListing ?? this.defaultListing,
      defaultPostSort: defaultPostSort ?? this.defaultPostSort,
      defaultCommentSort: defaultCommentSort ?? this.defaultCommentSort,
      rememberTab: rememberTab ?? this.rememberTab,
      haptics: haptics ?? this.haptics,
      swipeEnabled: swipeEnabled ?? this.swipeEnabled,
      postSwipeRight: postSwipeRight ?? this.postSwipeRight,
      postSwipeRightHeavy: postSwipeRightHeavy ?? this.postSwipeRightHeavy,
      postSwipeLeft: postSwipeLeft ?? this.postSwipeLeft,
      postSwipeLeftHeavy: postSwipeLeftHeavy ?? this.postSwipeLeftHeavy,
      swipeLightPercent: swipeLightPercent ?? this.swipeLightPercent,
      swipeHeavyPercent: swipeHeavyPercent ?? this.swipeHeavyPercent,
      notificationsEnabled: notificationsEnabled ?? this.notificationsEnabled,
      pollMinutes: pollMinutes ?? this.pollMinutes,
      notifyReplies: notifyReplies ?? this.notifyReplies,
      notifyMentions: notifyMentions ?? this.notifyMentions,
      notifyMessages: notifyMessages ?? this.notifyMessages,
      downloadFolder: downloadFolder ?? this.downloadFolder,
      localeCode: localeCode ?? this.localeCode,
      videoAutoplay: videoAutoplay ?? this.videoAutoplay,
      postLayout: postLayout ?? this.postLayout,
      autoCheckUpdates: autoCheckUpdates ?? this.autoCheckUpdates,
      cardRadius: cardRadius ?? this.cardRadius,
      cardSpacing: cardSpacing ?? this.cardSpacing,
      showAvatars: showAvatars ?? this.showAvatars,
      showBodyPreview: showBodyPreview ?? this.showBodyPreview,
      showNavLabels: showNavLabels ?? this.showNavLabels,
      showShareButton: showShareButton ?? this.showShareButton,
      liveNotificationsEnabled:
          liveNotificationsEnabled ?? this.liveNotificationsEnabled,
      liveNotificationIntervalSeconds: liveNotificationIntervalSeconds ??
          this.liveNotificationIntervalSeconds,
    );
  }
}
