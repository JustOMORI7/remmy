import '../../data/models/enums.dart';
import '../core/settings/app_settings.dart';
import '../core/theme/remmy_colors.dart';
import 'app_localizations.dart';

/// Localized display labels for enum values (the enums themselves keep
/// English labels as fallbacks for non-UI contexts).

String themeLabel(AppLocalizations l, RemmyThemeId id) => switch (id) {
      RemmyThemeId.ember => l.themeEmber,
      RemmyThemeId.midnight => l.themeMidnight,
      RemmyThemeId.amoled => l.themeAmoled,
      RemmyThemeId.forest => l.themeForest,
      RemmyThemeId.rose => l.themeRose,
      RemmyThemeId.paper => l.themePaper,
      RemmyThemeId.materialLight => l.themeMaterialLight,
      RemmyThemeId.materialDark => l.themeMaterialDark,
      RemmyThemeId.dynamicSystem => l.themeDynamicSystem,
    };

String themeDescription(AppLocalizations l, RemmyThemeId id) => switch (id) {
      RemmyThemeId.ember => l.themeEmberDesc,
      RemmyThemeId.midnight => l.themeMidnightDesc,
      RemmyThemeId.amoled => l.themeAmoledDesc,
      RemmyThemeId.forest => l.themeForestDesc,
      RemmyThemeId.rose => l.themeRoseDesc,
      RemmyThemeId.paper => l.themePaperDesc,
      RemmyThemeId.materialLight => l.themeMaterialLightDesc,
      RemmyThemeId.materialDark => l.themeMaterialDarkDesc,
      RemmyThemeId.dynamicSystem => l.themeDynamicSystemDesc,
    };

String accentLabel(AppLocalizations l, RemmyAccent accent) => switch (accent) {
      RemmyAccent.themeDefault => l.accentThemeDefault,
      RemmyAccent.orange => l.accentOrange,
      RemmyAccent.blue => l.accentBlue,
      RemmyAccent.green => l.accentGreen,
      RemmyAccent.violet => l.accentViolet,
      RemmyAccent.pink => l.accentPink,
      RemmyAccent.amber => l.accentAmber,
      RemmyAccent.teal => l.accentTeal,
      RemmyAccent.red => l.accentRed,
    };

String listingTypeLabel(AppLocalizations l, PostListingType t) => switch (t) {
      PostListingType.all => l.listingAll,
      PostListingType.local => l.listingLocal,
      PostListingType.subscribed => l.listingSubscribed,
    };

String postSortLabel(AppLocalizations l, PostSortType t) => switch (t) {
      PostSortType.active => l.sortActive,
      PostSortType.hot => l.sortHot,
      PostSortType.newest => l.sortNew,
      PostSortType.old => l.sortOld,
      PostSortType.scaled => l.sortScaled,
      PostSortType.controversial => l.sortControversial,
      PostSortType.topDay => l.sortTopDay,
      PostSortType.topWeek => l.sortTopWeek,
      PostSortType.topMonth => l.sortTopMonth,
      PostSortType.topYear => l.sortTopYear,
      PostSortType.topAll => l.sortTopAll,
      PostSortType.mostComments => l.sortMostComments,
      PostSortType.newComments => l.sortNewComments,
    };

String commentSortLabel(AppLocalizations l, CommentSortType t) => switch (t) {
      CommentSortType.hot => l.commentSortBest,
      CommentSortType.top => l.sortTop,
      CommentSortType.newest => l.sortNew,
      CommentSortType.old => l.sortOld,
      CommentSortType.controversial => l.sortControversial,
    };

String searchTypeLabel(AppLocalizations l, SearchType t) => switch (t) {
      SearchType.all => l.searchAll,
      SearchType.posts => l.searchPosts,
      SearchType.comments => l.searchComments,
      SearchType.communities => l.searchCommunities,
      SearchType.users => l.searchUsers,
    };

String nsfwModeLabel(AppLocalizations l, NsfwMode m) => switch (m) {
      NsfwMode.hide => l.nsfwHideLabel,
      NsfwMode.blur => l.nsfwBlurLabel,
      NsfwMode.show => l.nsfwShowLabel,
    };

String nsfwModeDescription(AppLocalizations l, NsfwMode m) => switch (m) {
      NsfwMode.hide => l.nsfwHideDesc,
      NsfwMode.blur => l.nsfwBlurDesc,
      NsfwMode.show => l.nsfwShowDesc,
    };

String feedImageModeLabel(AppLocalizations l, FeedImageMode m) => switch (m) {
      FeedImageMode.always => l.feedAlwaysLabel,
      FeedImageMode.wifiOnly => l.feedWifiLabel,
      FeedImageMode.dataSaver => l.feedDataSaverLabel,
      FeedImageMode.never => l.feedNeverLabel,
    };

String feedImageModeDescription(AppLocalizations l, FeedImageMode m) =>
    switch (m) {
      FeedImageMode.always => l.feedAlwaysDesc,
      FeedImageMode.wifiOnly => l.feedWifiDesc,
      FeedImageMode.dataSaver => l.feedDataSaverDesc,
      FeedImageMode.never => l.feedNeverDesc,
    };

String imageHeightLabel(AppLocalizations l, PostImageHeight m) => switch (m) {
      PostImageHeight.cropped => l.imgCroppedLabel,
      PostImageHeight.natural => l.imgNaturalLabel,
    };

String imageHeightDescription(AppLocalizations l, PostImageHeight m) =>
    switch (m) {
      PostImageHeight.cropped => l.imgCroppedDesc,
      PostImageHeight.natural => l.imgNaturalDesc,
    };

String swipeActionLabel(AppLocalizations l, SwipeAction a) => switch (a) {
      SwipeAction.none => l.swipeNone,
      SwipeAction.upvote => l.swipeUpvote,
      SwipeAction.downvote => l.swipeDownvote,
      SwipeAction.save => l.swipeSave,
      SwipeAction.reply => l.swipeReply,
    };

/// Localizes the (English) validation messages produced by InstanceUrl.
String localizeInstanceError(AppLocalizations l, String message) =>
    switch (message) {
      'Enter an instance address.' => l.urlErrEmpty,
      'Instance addresses cannot contain spaces.' => l.urlErrSpaces,
      'Enter a valid instance address.' => l.urlErrInvalid,
      'Only HTTPS instances are supported to keep your connection secure.' =>
        l.urlErrHttpsOnly,
      'Instance addresses cannot include credentials.' => l.urlErrCredentials,
      'Enter only the instance address, without a path or query.' =>
        l.urlErrPathQuery,
      'Enter only the instance address, without a path.' => l.urlErrPath,
      'Enter a valid instance domain name.' => l.urlErrDomain,
      _ => message,
    };

/// Localizes the built-in recommended-instance descriptions.
String localizeInstanceDescription(AppLocalizations l, String description) =>
    switch (description) {
      'General-purpose, large and well federated' =>
        l.recommendationLargeFederated,
      'General-purpose community' => l.recommendationGeneralCommunity,
      'General-purpose instance' => l.recommendationGeneralInstance,
      'Software development and technology' => l.recommendationSoftware,
      _ => description,
    };

String postLayoutLabel(AppLocalizations l, PostLayoutMode m) => switch (m) {
      PostLayoutMode.wide => l.layoutWide,
      PostLayoutMode.cards => l.layoutCards,
    };

String postLayoutDescription(AppLocalizations l, PostLayoutMode m) =>
    switch (m) {
      PostLayoutMode.wide => l.layoutWideDesc,
      PostLayoutMode.cards => l.layoutCardsDesc,
    };
