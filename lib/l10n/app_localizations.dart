import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show GlobalMaterialLocalizations;
import 'package:intl/intl.dart' as intl;

import 'app_localizations_de.dart';
import 'app_localizations_en.dart';
import 'app_localizations_fr.dart';
import 'app_localizations_ja.dart';
import 'app_localizations_tr.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
      : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegates.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
    delegate,
    ...GlobalMaterialLocalizations.delegates,
  ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('de'),
    Locale('en'),
    Locale('fr'),
    Locale('ja'),
    Locale('tr')
  ];

  /// No description provided for @cancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancel;

  /// No description provided for @close.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get close;

  /// No description provided for @save.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get save;

  /// No description provided for @signIn.
  ///
  /// In en, this message translates to:
  /// **'Sign in'**
  String get signIn;

  /// No description provided for @signOut.
  ///
  /// In en, this message translates to:
  /// **'Sign out'**
  String get signOut;

  /// No description provided for @signedOut.
  ///
  /// In en, this message translates to:
  /// **'Signed out'**
  String get signedOut;

  /// No description provided for @switchText.
  ///
  /// In en, this message translates to:
  /// **'Switch'**
  String get switchText;

  /// No description provided for @resetText.
  ///
  /// In en, this message translates to:
  /// **'Reset'**
  String get resetText;

  /// No description provided for @deleteText.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get deleteText;

  /// No description provided for @notNow.
  ///
  /// In en, this message translates to:
  /// **'Not now'**
  String get notNow;

  /// No description provided for @tryAgain.
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get tryAgain;

  /// No description provided for @home.
  ///
  /// In en, this message translates to:
  /// **'Home'**
  String get home;

  /// No description provided for @discover.
  ///
  /// In en, this message translates to:
  /// **'Discover'**
  String get discover;

  /// No description provided for @create.
  ///
  /// In en, this message translates to:
  /// **'Create'**
  String get create;

  /// No description provided for @createPost.
  ///
  /// In en, this message translates to:
  /// **'Create post'**
  String get createPost;

  /// No description provided for @chat.
  ///
  /// In en, this message translates to:
  /// **'Chat'**
  String get chat;

  /// No description provided for @inbox.
  ///
  /// In en, this message translates to:
  /// **'Inbox'**
  String get inbox;

  /// No description provided for @savedPosts.
  ///
  /// In en, this message translates to:
  /// **'Saved posts'**
  String get savedPosts;

  /// No description provided for @profile.
  ///
  /// In en, this message translates to:
  /// **'Profile'**
  String get profile;

  /// No description provided for @settings.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settings;

  /// No description provided for @browseCommunities.
  ///
  /// In en, this message translates to:
  /// **'Browse communities'**
  String get browseCommunities;

  /// No description provided for @search.
  ///
  /// In en, this message translates to:
  /// **'Search'**
  String get search;

  /// No description provided for @back.
  ///
  /// In en, this message translates to:
  /// **'Back'**
  String get back;

  /// No description provided for @menu.
  ///
  /// In en, this message translates to:
  /// **'Menu'**
  String get menu;

  /// No description provided for @browsingAnonymously.
  ///
  /// In en, this message translates to:
  /// **'Browsing anonymously'**
  String get browsingAnonymously;

  /// No description provided for @tapToSignIn.
  ///
  /// In en, this message translates to:
  /// **'Tap to sign in'**
  String get tapToSignIn;

  /// No description provided for @removeTokenSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Remove this account from this device'**
  String get removeTokenSubtitle;

  /// No description provided for @instance.
  ///
  /// In en, this message translates to:
  /// **'Instance'**
  String get instance;

  /// No description provided for @noInstance.
  ///
  /// In en, this message translates to:
  /// **'No instance'**
  String get noInstance;

  /// No description provided for @noInstanceConnected.
  ///
  /// In en, this message translates to:
  /// **'No instance connected'**
  String get noInstanceConnected;

  /// No description provided for @notConnected.
  ///
  /// In en, this message translates to:
  /// **'Not connected'**
  String get notConnected;

  /// No description provided for @switchInstance.
  ///
  /// In en, this message translates to:
  /// **'Switch instance'**
  String get switchInstance;

  /// No description provided for @changingInstanceClears.
  ///
  /// In en, this message translates to:
  /// **'Changing instance clears your current session'**
  String get changingInstanceClears;

  /// No description provided for @instanceAddress.
  ///
  /// In en, this message translates to:
  /// **'Instance address'**
  String get instanceAddress;

  /// No description provided for @openInstanceWebsite.
  ///
  /// In en, this message translates to:
  /// **'Open instance website'**
  String get openInstanceWebsite;

  /// No description provided for @couldNotOpenSite.
  ///
  /// In en, this message translates to:
  /// **'Could not open the instance website.'**
  String get couldNotOpenSite;

  /// No description provided for @account.
  ///
  /// In en, this message translates to:
  /// **'Account'**
  String get account;

  /// No description provided for @preferences.
  ///
  /// In en, this message translates to:
  /// **'Preferences'**
  String get preferences;

  /// No description provided for @appearance.
  ///
  /// In en, this message translates to:
  /// **'Appearance'**
  String get appearance;

  /// No description provided for @feedAndContent.
  ///
  /// In en, this message translates to:
  /// **'Feed & content'**
  String get feedAndContent;

  /// No description provided for @gestures.
  ///
  /// In en, this message translates to:
  /// **'Gestures'**
  String get gestures;

  /// No description provided for @notifications.
  ///
  /// In en, this message translates to:
  /// **'Notifications'**
  String get notifications;

  /// No description provided for @dataAndPrivacy.
  ///
  /// In en, this message translates to:
  /// **'Data & privacy'**
  String get dataAndPrivacy;

  /// No description provided for @about.
  ///
  /// In en, this message translates to:
  /// **'About'**
  String get about;

  /// No description provided for @theme.
  ///
  /// In en, this message translates to:
  /// **'Theme'**
  String get theme;

  /// No description provided for @chooseTheme.
  ///
  /// In en, this message translates to:
  /// **'Choose a theme'**
  String get chooseTheme;

  /// No description provided for @remmyThemes.
  ///
  /// In en, this message translates to:
  /// **'Remmy themes'**
  String get remmyThemes;

  /// No description provided for @material3.
  ///
  /// In en, this message translates to:
  /// **'Material 3'**
  String get material3;

  /// No description provided for @accentColor.
  ///
  /// In en, this message translates to:
  /// **'Accent color'**
  String get accentColor;

  /// No description provided for @usesThemeAccent.
  ///
  /// In en, this message translates to:
  /// **'Uses the theme accent'**
  String get usesThemeAccent;

  /// No description provided for @textSize.
  ///
  /// In en, this message translates to:
  /// **'Text size'**
  String get textSize;

  /// No description provided for @compactCards.
  ///
  /// In en, this message translates to:
  /// **'Compact cards'**
  String get compactCards;

  /// No description provided for @compactCardsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Show shorter previews in feeds'**
  String get compactCardsSubtitle;

  /// No description provided for @rememberTab.
  ///
  /// In en, this message translates to:
  /// **'Remember last tab'**
  String get rememberTab;

  /// No description provided for @rememberTabSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Reopen the tab you used last'**
  String get rememberTabSubtitle;

  /// No description provided for @haptics.
  ///
  /// In en, this message translates to:
  /// **'Haptic feedback'**
  String get haptics;

  /// No description provided for @hapticsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Vibrate briefly on vote and save'**
  String get hapticsSubtitle;

  /// No description provided for @language.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get language;

  /// No description provided for @feedDefaultsListing.
  ///
  /// In en, this message translates to:
  /// **'Default listing'**
  String get feedDefaultsListing;

  /// No description provided for @defaultListingSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Feed shown when Home opens'**
  String get defaultListingSubtitle;

  /// No description provided for @postSorting.
  ///
  /// In en, this message translates to:
  /// **'Post sorting'**
  String get postSorting;

  /// No description provided for @defaultSortFeeds.
  ///
  /// In en, this message translates to:
  /// **'Default sort for feeds'**
  String get defaultSortFeeds;

  /// No description provided for @commentSorting.
  ///
  /// In en, this message translates to:
  /// **'Comment sorting'**
  String get commentSorting;

  /// No description provided for @defaultSortDiscussions.
  ///
  /// In en, this message translates to:
  /// **'Default sort for discussions'**
  String get defaultSortDiscussions;

  /// No description provided for @sensitiveContent.
  ///
  /// In en, this message translates to:
  /// **'Sensitive content'**
  String get sensitiveContent;

  /// No description provided for @blurImages.
  ///
  /// In en, this message translates to:
  /// **'Blur images'**
  String get blurImages;

  /// No description provided for @blurImagesSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Blur post media until you tap it'**
  String get blurImagesSubtitle;

  /// No description provided for @loadFeedImages.
  ///
  /// In en, this message translates to:
  /// **'Load feed images'**
  String get loadFeedImages;

  /// No description provided for @postImageHeight.
  ///
  /// In en, this message translates to:
  /// **'Post image height'**
  String get postImageHeight;

  /// No description provided for @inlineMarkdownImages.
  ///
  /// In en, this message translates to:
  /// **'Inline markdown images'**
  String get inlineMarkdownImages;

  /// No description provided for @inlineMarkdownImagesSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Load images written in post and comment text'**
  String get inlineMarkdownImagesSubtitle;

  /// No description provided for @swipeActions.
  ///
  /// In en, this message translates to:
  /// **'Swipe actions'**
  String get swipeActions;

  /// No description provided for @swipeActionsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Swipe posts and comments for quick actions'**
  String get swipeActionsSubtitle;

  /// No description provided for @swipeRightPosts.
  ///
  /// In en, this message translates to:
  /// **'Swipe right on posts'**
  String get swipeRightPosts;

  /// No description provided for @swipeRightSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Action when swiping a post right'**
  String get swipeRightSubtitle;

  /// No description provided for @swipeLeftPosts.
  ///
  /// In en, this message translates to:
  /// **'Swipe left on posts'**
  String get swipeLeftPosts;

  /// No description provided for @swipeLeftSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Action when swiping a post left'**
  String get swipeLeftSubtitle;

  /// No description provided for @longSwipeRight.
  ///
  /// In en, this message translates to:
  /// **'Long swipe right'**
  String get longSwipeRight;

  /// No description provided for @longSwipeRightPosts.
  ///
  /// In en, this message translates to:
  /// **'Long swipe right on posts'**
  String get longSwipeRightPosts;

  /// No description provided for @longSwipeRightSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Action past the heavy threshold, swiping right'**
  String get longSwipeRightSubtitle;

  /// No description provided for @longSwipeLeft.
  ///
  /// In en, this message translates to:
  /// **'Long swipe left'**
  String get longSwipeLeft;

  /// No description provided for @longSwipeLeftPosts.
  ///
  /// In en, this message translates to:
  /// **'Long swipe left on posts'**
  String get longSwipeLeftPosts;

  /// No description provided for @longSwipeLeftSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Action past the heavy threshold, swiping left'**
  String get longSwipeLeftSubtitle;

  /// No description provided for @lightSwipeDistance.
  ///
  /// In en, this message translates to:
  /// **'Light swipe distance'**
  String get lightSwipeDistance;

  /// No description provided for @heavySwipeDistance.
  ///
  /// In en, this message translates to:
  /// **'Heavy swipe distance'**
  String get heavySwipeDistance;

  /// No description provided for @backgroundCheckInterval.
  ///
  /// In en, this message translates to:
  /// **'Background check interval'**
  String get backgroundCheckInterval;

  /// No description provided for @backgroundCheckSubtitle.
  ///
  /// In en, this message translates to:
  /// **'How often remmy checks for new activity'**
  String get backgroundCheckSubtitle;

  /// No description provided for @notifReplies.
  ///
  /// In en, this message translates to:
  /// **'Replies'**
  String get notifReplies;

  /// No description provided for @notifRepliesSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Someone replied to your comment'**
  String get notifRepliesSubtitle;

  /// No description provided for @notifMentions.
  ///
  /// In en, this message translates to:
  /// **'Mentions'**
  String get notifMentions;

  /// No description provided for @notifMentionsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Someone mentioned you'**
  String get notifMentionsSubtitle;

  /// No description provided for @notifMessages.
  ///
  /// In en, this message translates to:
  /// **'Private messages'**
  String get notifMessages;

  /// No description provided for @notifMessagesSubtitle.
  ///
  /// In en, this message translates to:
  /// **'New chat messages'**
  String get notifMessagesSubtitle;

  /// No description provided for @testNotification.
  ///
  /// In en, this message translates to:
  /// **'Send test notification'**
  String get testNotification;

  /// No description provided for @testNotificationSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Verify notifications are working'**
  String get testNotificationSubtitle;

  /// No description provided for @downloadFolder.
  ///
  /// In en, this message translates to:
  /// **'Download folder'**
  String get downloadFolder;

  /// No description provided for @folderName.
  ///
  /// In en, this message translates to:
  /// **'Folder name'**
  String get folderName;

  /// No description provided for @clearCachedData.
  ///
  /// In en, this message translates to:
  /// **'Clear cached data'**
  String get clearCachedData;

  /// No description provided for @clearCachedDataSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Community lists plus downloaded images'**
  String get clearCachedDataSubtitle;

  /// No description provided for @cachedDataCleared.
  ///
  /// In en, this message translates to:
  /// **'Cached data cleared'**
  String get cachedDataCleared;

  /// No description provided for @resetSettings.
  ///
  /// In en, this message translates to:
  /// **'Reset settings'**
  String get resetSettings;

  /// No description provided for @resetSettingsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Restore every appearance and content default'**
  String get resetSettingsSubtitle;

  /// No description provided for @resetQuestion.
  ///
  /// In en, this message translates to:
  /// **'Reset settings?'**
  String get resetQuestion;

  /// No description provided for @settingsReset.
  ///
  /// In en, this message translates to:
  /// **'Settings reset'**
  String get settingsReset;

  /// No description provided for @sessionStorage.
  ///
  /// In en, this message translates to:
  /// **'Session storage'**
  String get sessionStorage;

  /// No description provided for @sessionStorageSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Android Keystore-backed secure storage; passwords are never saved'**
  String get sessionStorageSubtitle;

  /// No description provided for @tracking.
  ///
  /// In en, this message translates to:
  /// **'Tracking'**
  String get tracking;

  /// No description provided for @trackingSubtitle.
  ///
  /// In en, this message translates to:
  /// **'No analytics, telemetry or ad SDKs'**
  String get trackingSubtitle;

  /// No description provided for @nativeClientAndroid.
  ///
  /// In en, this message translates to:
  /// **'A native Lemmy client for Android'**
  String get nativeClientAndroid;

  /// No description provided for @apiText.
  ///
  /// In en, this message translates to:
  /// **'API'**
  String get apiText;

  /// No description provided for @lemmyApiSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Lemmy v3 REST API'**
  String get lemmyApiSubtitle;

  /// No description provided for @favorites.
  ///
  /// In en, this message translates to:
  /// **'Favorites'**
  String get favorites;

  /// No description provided for @joinedCommunities.
  ///
  /// In en, this message translates to:
  /// **'Joined communities'**
  String get joinedCommunities;

  /// No description provided for @yourCommunities.
  ///
  /// In en, this message translates to:
  /// **'Your communities'**
  String get yourCommunities;

  /// No description provided for @searchYourCommunities.
  ///
  /// In en, this message translates to:
  /// **'Search your communities'**
  String get searchYourCommunities;

  /// No description provided for @clearSearch.
  ///
  /// In en, this message translates to:
  /// **'Clear search'**
  String get clearSearch;

  /// No description provided for @showLess.
  ///
  /// In en, this message translates to:
  /// **'Show less'**
  String get showLess;

  /// No description provided for @addFavorite.
  ///
  /// In en, this message translates to:
  /// **'Add to favorites'**
  String get addFavorite;

  /// No description provided for @removeFavorite.
  ///
  /// In en, this message translates to:
  /// **'Remove from favorites'**
  String get removeFavorite;

  /// No description provided for @joinToSeeHere.
  ///
  /// In en, this message translates to:
  /// **'Join communities to see them here.'**
  String get joinToSeeHere;

  /// No description provided for @signInToSeeCommunities.
  ///
  /// In en, this message translates to:
  /// **'Sign in to see the communities you follow.'**
  String get signInToSeeCommunities;

  /// No description provided for @openProfile.
  ///
  /// In en, this message translates to:
  /// **'Open your profile'**
  String get openProfile;

  /// No description provided for @openProfileSettings.
  ///
  /// In en, this message translates to:
  /// **'Open profile and settings'**
  String get openProfileSettings;

  /// No description provided for @noInternet.
  ///
  /// In en, this message translates to:
  /// **'No internet connection'**
  String get noInternet;

  /// No description provided for @sessionExpired.
  ///
  /// In en, this message translates to:
  /// **'Session expired'**
  String get sessionExpired;

  /// No description provided for @notNowDlg.
  ///
  /// In en, this message translates to:
  /// **'Not now'**
  String get notNowDlg;

  /// No description provided for @notificationsMasterSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Notify about replies, mentions and messages'**
  String get notificationsMasterSubtitle;

  /// No description provided for @onlyWhileOpen.
  ///
  /// In en, this message translates to:
  /// **'Only check while the app is open'**
  String get onlyWhileOpen;

  /// No description provided for @androidMin15.
  ///
  /// In en, this message translates to:
  /// **'Android minimum is 15 minutes'**
  String get androidMin15;

  /// No description provided for @everyMinutes.
  ///
  /// In en, this message translates to:
  /// **'Every {minutes} min'**
  String everyMinutes(int minutes);

  /// No description provided for @off.
  ///
  /// In en, this message translates to:
  /// **'Off'**
  String get off;

  /// No description provided for @signOutQuestion.
  ///
  /// In en, this message translates to:
  /// **'Sign out?'**
  String get signOutQuestion;

  /// No description provided for @signOutBody.
  ///
  /// In en, this message translates to:
  /// **'This account will be removed from this device, along with its session token. Other accounts stay signed in.'**
  String get signOutBody;

  /// No description provided for @sessionExpiredBody.
  ///
  /// In en, this message translates to:
  /// **'The instance no longer accepts your saved session. Sign in again to keep voting, commenting and messaging.'**
  String get sessionExpiredBody;

  /// No description provided for @switchInstanceBody.
  ///
  /// In en, this message translates to:
  /// **'Changing instance signs you out and removes the active account from this device. Other accounts are kept.'**
  String get switchInstanceBody;

  /// No description provided for @switchInstanceClearsBody.
  ///
  /// In en, this message translates to:
  /// **'Changing instance clears your current session'**
  String get switchInstanceClearsBody;

  /// No description provided for @resetBody.
  ///
  /// In en, this message translates to:
  /// **'Theme, text size, feed defaults and content preferences will be restored to their defaults. Your account and instance are kept.'**
  String get resetBody;

  /// No description provided for @privacyBody.
  ///
  /// In en, this message translates to:
  /// **'Your session token is stored with flutter_secure_storage, backed by the Android Keystore. Your password is used once to sign in and is never written to disk. The app has no analytics, telemetry or ad SDKs, and never loads images embedded in markdown automatically.\n\nNetwork requests go only to the HTTPS instance you selected.'**
  String get privacyBody;

  /// No description provided for @aboutBody.
  ///
  /// In en, this message translates to:
  /// **'remmy is a native Android client for Lemmy, the federated link aggregator and discussion platform.\n\nBuilt with Flutter and the Lemmy v3 API. It supports browsing, searching, voting, commenting, posting, following communities, saved posts, private messages and an inbox for replies and mentions.\n\nSensitive content is hidden by default; you can choose to blur or show it in Settings. No tracking or telemetry.'**
  String get aboutBody;

  /// No description provided for @downloadFolderBody.
  ///
  /// In en, this message translates to:
  /// **'Media downloads save to the public gallery in this folder: Pictures/<folder> for images and Movies/<folder> for videos, where your gallery apps can find them.'**
  String get downloadFolderBody;

  /// No description provided for @footerNote.
  ///
  /// In en, this message translates to:
  /// **'remmy is an independent client. Content comes from the Lemmy instance you choose. Instance rules and moderation apply.'**
  String get footerNote;

  /// No description provided for @seeAllCommunities.
  ///
  /// In en, this message translates to:
  /// **'See all {count} communities'**
  String seeAllCommunities(int count);

  /// No description provided for @systemLanguage.
  ///
  /// In en, this message translates to:
  /// **'System default'**
  String get systemLanguage;

  /// No description provided for @errNetwork.
  ///
  /// In en, this message translates to:
  /// **'A network error occurred. Check your connection and try again.'**
  String get errNetwork;

  /// No description provided for @errTimeout.
  ///
  /// In en, this message translates to:
  /// **'The instance took too long to respond. Check your connection and try again.'**
  String get errTimeout;

  /// No description provided for @errConnection.
  ///
  /// In en, this message translates to:
  /// **'The connection to the instance failed. Try again.'**
  String get errConnection;

  /// No description provided for @errSessionExpired.
  ///
  /// In en, this message translates to:
  /// **'Your session has expired. Please sign in again.'**
  String get errSessionExpired;

  /// No description provided for @errForbidden.
  ///
  /// In en, this message translates to:
  /// **'This instance did not allow that action.'**
  String get errForbidden;

  /// No description provided for @errEndpointNotSupported.
  ///
  /// In en, this message translates to:
  /// **'The instance does not expose this Lemmy API endpoint. It may be running an unsupported version.'**
  String get errEndpointNotSupported;

  /// No description provided for @errRateLimited.
  ///
  /// In en, this message translates to:
  /// **'The instance is rate limiting requests. Wait a moment and try again.'**
  String get errRateLimited;

  /// No description provided for @errServer.
  ///
  /// In en, this message translates to:
  /// **'The Lemmy instance had a server error. Try again later.'**
  String get errServer;

  /// No description provided for @errGeneric.
  ///
  /// In en, this message translates to:
  /// **'Something went wrong. Please try again.'**
  String get errGeneric;

  /// No description provided for @errNoInstance.
  ///
  /// In en, this message translates to:
  /// **'No Lemmy instance is configured yet.'**
  String get errNoInstance;

  /// No description provided for @errSecureConnection.
  ///
  /// In en, this message translates to:
  /// **'A secure connection to the instance could not be established.'**
  String get errSecureConnection;

  /// No description provided for @errRejected.
  ///
  /// In en, this message translates to:
  /// **'The instance rejected the request.'**
  String get errRejected;

  /// No description provided for @timeJustNow.
  ///
  /// In en, this message translates to:
  /// **'just now'**
  String get timeJustNow;

  /// No description provided for @timeMinutesAgo.
  ///
  /// In en, this message translates to:
  /// **'{count} min ago'**
  String timeMinutesAgo(int count);

  /// No description provided for @timeHoursAgo.
  ///
  /// In en, this message translates to:
  /// **'{count}h ago'**
  String timeHoursAgo(int count);

  /// No description provided for @timeDaysAgo.
  ///
  /// In en, this message translates to:
  /// **'{count}d ago'**
  String timeDaysAgo(int count);

  /// No description provided for @timeMonthsAgo.
  ///
  /// In en, this message translates to:
  /// **'{count}mo ago'**
  String timeMonthsAgo(int count);

  /// No description provided for @timeYearsAgo.
  ///
  /// In en, this message translates to:
  /// **'{count}y ago'**
  String timeYearsAgo(int count);

  /// No description provided for @postedBy.
  ///
  /// In en, this message translates to:
  /// **'posted by'**
  String get postedBy;

  /// No description provided for @joinedAgo.
  ///
  /// In en, this message translates to:
  /// **'Joined {when}'**
  String joinedAgo(String when);

  /// No description provided for @themeEmber.
  ///
  /// In en, this message translates to:
  /// **'Ember'**
  String get themeEmber;

  /// No description provided for @themeEmberDesc.
  ///
  /// In en, this message translates to:
  /// **'Warm dark, tuned to the original design'**
  String get themeEmberDesc;

  /// No description provided for @themeMidnight.
  ///
  /// In en, this message translates to:
  /// **'Midnight'**
  String get themeMidnight;

  /// No description provided for @themeMidnightDesc.
  ///
  /// In en, this message translates to:
  /// **'Deep blue dark theme'**
  String get themeMidnightDesc;

  /// No description provided for @themeAmoled.
  ///
  /// In en, this message translates to:
  /// **'AMOLED'**
  String get themeAmoled;

  /// No description provided for @themeAmoledDesc.
  ///
  /// In en, this message translates to:
  /// **'True black for OLED panels'**
  String get themeAmoledDesc;

  /// No description provided for @themeForest.
  ///
  /// In en, this message translates to:
  /// **'Forest'**
  String get themeForest;

  /// No description provided for @themeForestDesc.
  ///
  /// In en, this message translates to:
  /// **'Muted green dark theme'**
  String get themeForestDesc;

  /// No description provided for @themeRose.
  ///
  /// In en, this message translates to:
  /// **'Rosé'**
  String get themeRose;

  /// No description provided for @themeRoseDesc.
  ///
  /// In en, this message translates to:
  /// **'Soft pink dark theme'**
  String get themeRoseDesc;

  /// No description provided for @themePaper.
  ///
  /// In en, this message translates to:
  /// **'Paper'**
  String get themePaper;

  /// No description provided for @themePaperDesc.
  ///
  /// In en, this message translates to:
  /// **'Warm light theme'**
  String get themePaperDesc;

  /// No description provided for @themeMaterialLight.
  ///
  /// In en, this message translates to:
  /// **'Material Light'**
  String get themeMaterialLight;

  /// No description provided for @themeMaterialLightDesc.
  ///
  /// In en, this message translates to:
  /// **'Material 3 light scheme from your accent'**
  String get themeMaterialLightDesc;

  /// No description provided for @themeMaterialDark.
  ///
  /// In en, this message translates to:
  /// **'Material Dark'**
  String get themeMaterialDark;

  /// No description provided for @themeMaterialDarkDesc.
  ///
  /// In en, this message translates to:
  /// **'Material 3 dark scheme from your accent'**
  String get themeMaterialDarkDesc;

  /// No description provided for @themeDynamicSystem.
  ///
  /// In en, this message translates to:
  /// **'Material You'**
  String get themeDynamicSystem;

  /// No description provided for @themeDynamicSystemDesc.
  ///
  /// In en, this message translates to:
  /// **'Colors from your wallpaper (Android 12+)'**
  String get themeDynamicSystemDesc;

  /// No description provided for @accentThemeDefault.
  ///
  /// In en, this message translates to:
  /// **'Theme'**
  String get accentThemeDefault;

  /// No description provided for @accentOrange.
  ///
  /// In en, this message translates to:
  /// **'Orange'**
  String get accentOrange;

  /// No description provided for @accentBlue.
  ///
  /// In en, this message translates to:
  /// **'Blue'**
  String get accentBlue;

  /// No description provided for @accentGreen.
  ///
  /// In en, this message translates to:
  /// **'Green'**
  String get accentGreen;

  /// No description provided for @accentViolet.
  ///
  /// In en, this message translates to:
  /// **'Violet'**
  String get accentViolet;

  /// No description provided for @accentPink.
  ///
  /// In en, this message translates to:
  /// **'Pink'**
  String get accentPink;

  /// No description provided for @accentAmber.
  ///
  /// In en, this message translates to:
  /// **'Amber'**
  String get accentAmber;

  /// No description provided for @accentTeal.
  ///
  /// In en, this message translates to:
  /// **'Teal'**
  String get accentTeal;

  /// No description provided for @accentRed.
  ///
  /// In en, this message translates to:
  /// **'Red'**
  String get accentRed;

  /// No description provided for @listingAll.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get listingAll;

  /// No description provided for @listingLocal.
  ///
  /// In en, this message translates to:
  /// **'Local'**
  String get listingLocal;

  /// No description provided for @listingSubscribed.
  ///
  /// In en, this message translates to:
  /// **'Subscribed'**
  String get listingSubscribed;

  /// No description provided for @sortActive.
  ///
  /// In en, this message translates to:
  /// **'Active'**
  String get sortActive;

  /// No description provided for @sortHot.
  ///
  /// In en, this message translates to:
  /// **'Hot'**
  String get sortHot;

  /// No description provided for @sortNew.
  ///
  /// In en, this message translates to:
  /// **'New'**
  String get sortNew;

  /// No description provided for @sortTopDay.
  ///
  /// In en, this message translates to:
  /// **'Top today'**
  String get sortTopDay;

  /// No description provided for @sortTopWeek.
  ///
  /// In en, this message translates to:
  /// **'Top this week'**
  String get sortTopWeek;

  /// No description provided for @sortTopMonth.
  ///
  /// In en, this message translates to:
  /// **'Top this month'**
  String get sortTopMonth;

  /// No description provided for @sortTopYear.
  ///
  /// In en, this message translates to:
  /// **'Top this year'**
  String get sortTopYear;

  /// No description provided for @sortTopAll.
  ///
  /// In en, this message translates to:
  /// **'Top all time'**
  String get sortTopAll;

  /// No description provided for @sortMostComments.
  ///
  /// In en, this message translates to:
  /// **'Most comments'**
  String get sortMostComments;

  /// No description provided for @sortNewComments.
  ///
  /// In en, this message translates to:
  /// **'New comments'**
  String get sortNewComments;

  /// No description provided for @commentSortBest.
  ///
  /// In en, this message translates to:
  /// **'Best'**
  String get commentSortBest;

  /// No description provided for @sortTop.
  ///
  /// In en, this message translates to:
  /// **'Top'**
  String get sortTop;

  /// No description provided for @sortOld.
  ///
  /// In en, this message translates to:
  /// **'Old'**
  String get sortOld;

  /// No description provided for @sortControversial.
  ///
  /// In en, this message translates to:
  /// **'Controversial'**
  String get sortControversial;

  /// No description provided for @searchAll.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get searchAll;

  /// No description provided for @searchPosts.
  ///
  /// In en, this message translates to:
  /// **'Posts'**
  String get searchPosts;

  /// No description provided for @searchComments.
  ///
  /// In en, this message translates to:
  /// **'Comments'**
  String get searchComments;

  /// No description provided for @searchCommunities.
  ///
  /// In en, this message translates to:
  /// **'Communities'**
  String get searchCommunities;

  /// No description provided for @searchUsers.
  ///
  /// In en, this message translates to:
  /// **'Users'**
  String get searchUsers;

  /// No description provided for @nsfwHideLabel.
  ///
  /// In en, this message translates to:
  /// **'Hide'**
  String get nsfwHideLabel;

  /// No description provided for @nsfwHideDesc.
  ///
  /// In en, this message translates to:
  /// **'Never show sensitive posts or communities'**
  String get nsfwHideDesc;

  /// No description provided for @nsfwBlurLabel.
  ///
  /// In en, this message translates to:
  /// **'Blur'**
  String get nsfwBlurLabel;

  /// No description provided for @nsfwBlurDesc.
  ///
  /// In en, this message translates to:
  /// **'Show sensitive posts behind a tap-to-reveal blur'**
  String get nsfwBlurDesc;

  /// No description provided for @nsfwShowLabel.
  ///
  /// In en, this message translates to:
  /// **'Show'**
  String get nsfwShowLabel;

  /// No description provided for @nsfwShowDesc.
  ///
  /// In en, this message translates to:
  /// **'Show sensitive posts normally'**
  String get nsfwShowDesc;

  /// No description provided for @feedAlwaysLabel.
  ///
  /// In en, this message translates to:
  /// **'Always'**
  String get feedAlwaysLabel;

  /// No description provided for @feedAlwaysDesc.
  ///
  /// In en, this message translates to:
  /// **'Load images on any connection'**
  String get feedAlwaysDesc;

  /// No description provided for @feedWifiLabel.
  ///
  /// In en, this message translates to:
  /// **'Wi-Fi only'**
  String get feedWifiLabel;

  /// No description provided for @feedWifiDesc.
  ///
  /// In en, this message translates to:
  /// **'Load images only while on Wi-Fi'**
  String get feedWifiDesc;

  /// No description provided for @feedDataSaverLabel.
  ///
  /// In en, this message translates to:
  /// **'Data saver'**
  String get feedDataSaverLabel;

  /// No description provided for @feedDataSaverDesc.
  ///
  /// In en, this message translates to:
  /// **'Load small thumbnails only to save data'**
  String get feedDataSaverDesc;

  /// No description provided for @feedNeverLabel.
  ///
  /// In en, this message translates to:
  /// **'Never'**
  String get feedNeverLabel;

  /// No description provided for @feedNeverDesc.
  ///
  /// In en, this message translates to:
  /// **'Never load feed images automatically'**
  String get feedNeverDesc;

  /// No description provided for @imgCroppedLabel.
  ///
  /// In en, this message translates to:
  /// **'Cropped'**
  String get imgCroppedLabel;

  /// No description provided for @imgCroppedDesc.
  ///
  /// In en, this message translates to:
  /// **'Uniform height — images are center-cropped'**
  String get imgCroppedDesc;

  /// No description provided for @imgNaturalLabel.
  ///
  /// In en, this message translates to:
  /// **'Natural'**
  String get imgNaturalLabel;

  /// No description provided for @imgNaturalDesc.
  ///
  /// In en, this message translates to:
  /// **'Exact image height — nothing is cropped'**
  String get imgNaturalDesc;

  /// No description provided for @swipeNone.
  ///
  /// In en, this message translates to:
  /// **'None'**
  String get swipeNone;

  /// No description provided for @swipeUpvote.
  ///
  /// In en, this message translates to:
  /// **'Upvote'**
  String get swipeUpvote;

  /// No description provided for @swipeDownvote.
  ///
  /// In en, this message translates to:
  /// **'Downvote'**
  String get swipeDownvote;

  /// No description provided for @swipeSave.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get swipeSave;

  /// No description provided for @swipeReply.
  ///
  /// In en, this message translates to:
  /// **'Comments'**
  String get swipeReply;

  /// No description provided for @feedChooseFeed.
  ///
  /// In en, this message translates to:
  /// **'Choose feed'**
  String get feedChooseFeed;

  /// No description provided for @nothingHereYet.
  ///
  /// In en, this message translates to:
  /// **'Nothing here yet'**
  String get nothingHereYet;

  /// No description provided for @noPostsReturned.
  ///
  /// In en, this message translates to:
  /// **'No posts were returned. Try another listing or refresh.'**
  String get noPostsReturned;

  /// No description provided for @onlySensitiveReturned.
  ///
  /// In en, this message translates to:
  /// **'Only sensitive posts were returned, and they are currently hidden. Change this in Settings → Content.'**
  String get onlySensitiveReturned;

  /// No description provided for @subscribePrompt.
  ///
  /// In en, this message translates to:
  /// **'Subscribe to communities from Discover to build your feed.'**
  String get subscribePrompt;

  /// No description provided for @loadingFeed.
  ///
  /// In en, this message translates to:
  /// **'Loading your feed…'**
  String get loadingFeed;

  /// No description provided for @commentsHeader.
  ///
  /// In en, this message translates to:
  /// **'Comments'**
  String get commentsHeader;

  /// No description provided for @commentAction.
  ///
  /// In en, this message translates to:
  /// **'Comment'**
  String get commentAction;

  /// No description provided for @sortComments.
  ///
  /// In en, this message translates to:
  /// **'Sort comments'**
  String get sortComments;

  /// No description provided for @jumpToComments.
  ///
  /// In en, this message translates to:
  /// **'Jump to comments'**
  String get jumpToComments;

  /// No description provided for @loadMoreComments.
  ///
  /// In en, this message translates to:
  /// **'Load more comments'**
  String get loadMoreComments;

  /// No description provided for @noCommentsYet.
  ///
  /// In en, this message translates to:
  /// **'No comments yet'**
  String get noCommentsYet;

  /// No description provided for @startConversation.
  ///
  /// In en, this message translates to:
  /// **'Start the conversation below.'**
  String get startConversation;

  /// No description provided for @addCommentHint.
  ///
  /// In en, this message translates to:
  /// **'Add a comment…'**
  String get addCommentHint;

  /// No description provided for @writeReplyHint.
  ///
  /// In en, this message translates to:
  /// **'Write a reply…'**
  String get writeReplyHint;

  /// No description provided for @replyingTo.
  ///
  /// In en, this message translates to:
  /// **'Replying to @{name}'**
  String replyingTo(String name);

  /// No description provided for @editingComment.
  ///
  /// In en, this message translates to:
  /// **'Editing your comment'**
  String get editingComment;

  /// No description provided for @signInToJoin.
  ///
  /// In en, this message translates to:
  /// **'Sign in to join the conversation.'**
  String get signInToJoin;

  /// No description provided for @postSavedMsg.
  ///
  /// In en, this message translates to:
  /// **'Post saved'**
  String get postSavedMsg;

  /// No description provided for @postUnsavedMsg.
  ///
  /// In en, this message translates to:
  /// **'Post removed from saved'**
  String get postUnsavedMsg;

  /// No description provided for @linkCopied.
  ///
  /// In en, this message translates to:
  /// **'Link copied'**
  String get linkCopied;

  /// No description provided for @copyLink.
  ///
  /// In en, this message translates to:
  /// **'Copy link'**
  String get copyLink;

  /// No description provided for @openLink.
  ///
  /// In en, this message translates to:
  /// **'Open link'**
  String get openLink;

  /// No description provided for @savePostMenu.
  ///
  /// In en, this message translates to:
  /// **'Save post'**
  String get savePostMenu;

  /// No description provided for @unsavePostMenu.
  ///
  /// In en, this message translates to:
  /// **'Unsave post'**
  String get unsavePostMenu;

  /// No description provided for @editPost.
  ///
  /// In en, this message translates to:
  /// **'Edit post'**
  String get editPost;

  /// No description provided for @deletePost.
  ///
  /// In en, this message translates to:
  /// **'Delete post'**
  String get deletePost;

  /// No description provided for @deletePostQuestion.
  ///
  /// In en, this message translates to:
  /// **'Delete this post?'**
  String get deletePostQuestion;

  /// No description provided for @deletePostBody.
  ///
  /// In en, this message translates to:
  /// **'Your post will be permanently deleted. This cannot be undone.'**
  String get deletePostBody;

  /// No description provided for @deleteCommentQuestion.
  ///
  /// In en, this message translates to:
  /// **'Delete this comment?'**
  String get deleteCommentQuestion;

  /// No description provided for @deleteCommentBody.
  ///
  /// In en, this message translates to:
  /// **'Your comment will be permanently deleted. This cannot be undone.'**
  String get deleteCommentBody;

  /// No description provided for @removedByModerator.
  ///
  /// In en, this message translates to:
  /// **'Removed by a moderator'**
  String get removedByModerator;

  /// No description provided for @postRemovedBanner.
  ///
  /// In en, this message translates to:
  /// **'This post was removed by a moderator.'**
  String get postRemovedBanner;

  /// No description provided for @postDeletedBanner.
  ///
  /// In en, this message translates to:
  /// **'This post was deleted by its author.'**
  String get postDeletedBanner;

  /// No description provided for @deletedLabel.
  ///
  /// In en, this message translates to:
  /// **'[deleted]'**
  String get deletedLabel;

  /// No description provided for @removedLabel.
  ///
  /// In en, this message translates to:
  /// **'[removed by a moderator]'**
  String get removedLabel;

  /// No description provided for @editAction.
  ///
  /// In en, this message translates to:
  /// **'Edit'**
  String get editAction;

  /// No description provided for @deleteAction.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get deleteAction;

  /// No description provided for @replyAction.
  ///
  /// In en, this message translates to:
  /// **'Reply'**
  String get replyAction;

  /// No description provided for @savedAction.
  ///
  /// In en, this message translates to:
  /// **'Saved'**
  String get savedAction;

  /// No description provided for @saveAction.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get saveAction;

  /// No description provided for @collapseComment.
  ///
  /// In en, this message translates to:
  /// **'Collapse comment'**
  String get collapseComment;

  /// No description provided for @expandComment.
  ///
  /// In en, this message translates to:
  /// **'Expand comment'**
  String get expandComment;

  /// No description provided for @commentHiddenTap.
  ///
  /// In en, this message translates to:
  /// **'Comment hidden · tap to expand'**
  String get commentHiddenTap;

  /// No description provided for @repliesHiddenTap.
  ///
  /// In en, this message translates to:
  /// **'{count} replies hidden · tap to expand'**
  String repliesHiddenTap(int count);

  /// No description provided for @postTitle.
  ///
  /// In en, this message translates to:
  /// **'Post'**
  String get postTitle;

  /// No description provided for @postOptions.
  ///
  /// In en, this message translates to:
  /// **'Post options'**
  String get postOptions;

  /// No description provided for @refreshAction.
  ///
  /// In en, this message translates to:
  /// **'Refresh'**
  String get refreshAction;

  /// No description provided for @imageUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Image unavailable'**
  String get imageUnavailable;

  /// No description provided for @imageNotLoaded.
  ///
  /// In en, this message translates to:
  /// **'Image not loaded'**
  String get imageNotLoaded;

  /// No description provided for @tapToLoad.
  ///
  /// In en, this message translates to:
  /// **'Tap to load'**
  String get tapToLoad;

  /// No description provided for @postImageSemantic.
  ///
  /// In en, this message translates to:
  /// **'Post image'**
  String get postImageSemantic;

  /// No description provided for @tapToReveal.
  ///
  /// In en, this message translates to:
  /// **'Tap to reveal'**
  String get tapToReveal;

  /// No description provided for @sensitivePost.
  ///
  /// In en, this message translates to:
  /// **'Sensitive post'**
  String get sensitivePost;

  /// No description provided for @sensitiveMedia.
  ///
  /// In en, this message translates to:
  /// **'Sensitive media'**
  String get sensitiveMedia;

  /// No description provided for @sensitiveContentLabel.
  ///
  /// In en, this message translates to:
  /// **'Sensitive content'**
  String get sensitiveContentLabel;

  /// No description provided for @playAction.
  ///
  /// In en, this message translates to:
  /// **'Play'**
  String get playAction;

  /// No description provided for @pauseAction.
  ///
  /// In en, this message translates to:
  /// **'Pause'**
  String get pauseAction;

  /// No description provided for @muteAction.
  ///
  /// In en, this message translates to:
  /// **'Mute'**
  String get muteAction;

  /// No description provided for @unmuteAction.
  ///
  /// In en, this message translates to:
  /// **'Unmute'**
  String get unmuteAction;

  /// No description provided for @fullscreenAction.
  ///
  /// In en, this message translates to:
  /// **'Fullscreen'**
  String get fullscreenAction;

  /// No description provided for @videoUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Video unavailable'**
  String get videoUnavailable;

  /// No description provided for @autoplayVideos.
  ///
  /// In en, this message translates to:
  /// **'Autoplay videos'**
  String get autoplayVideos;

  /// No description provided for @autoplayVideosSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Start videos automatically when opening a post'**
  String get autoplayVideosSubtitle;

  /// No description provided for @downloadImageAction.
  ///
  /// In en, this message translates to:
  /// **'Download image'**
  String get downloadImageAction;

  /// No description provided for @copyImageLink.
  ///
  /// In en, this message translates to:
  /// **'Copy image link'**
  String get copyImageLink;

  /// No description provided for @imageLinkCopied.
  ///
  /// In en, this message translates to:
  /// **'Image link copied'**
  String get imageLinkCopied;

  /// No description provided for @downloadFailed.
  ///
  /// In en, this message translates to:
  /// **'Download failed. Check your connection.'**
  String get downloadFailed;

  /// No description provided for @savedToGallery.
  ///
  /// In en, this message translates to:
  /// **'Saved to your gallery'**
  String get savedToGallery;

  /// No description provided for @savedToPath.
  ///
  /// In en, this message translates to:
  /// **'Saved to {path}'**
  String savedToPath(String path);

  /// No description provided for @imageTitle.
  ///
  /// In en, this message translates to:
  /// **'Image'**
  String get imageTitle;

  /// No description provided for @couldNotOpenLink.
  ///
  /// In en, this message translates to:
  /// **'Could not open the link.'**
  String get couldNotOpenLink;

  /// No description provided for @linkTypeUnsupported.
  ///
  /// In en, this message translates to:
  /// **'This link type is not supported.'**
  String get linkTypeUnsupported;

  /// No description provided for @imageOnHost.
  ///
  /// In en, this message translates to:
  /// **'Image on {host}'**
  String imageOnHost(String host);

  /// No description provided for @imageAlt.
  ///
  /// In en, this message translates to:
  /// **'Image: {alt}'**
  String imageAlt(String alt);

  /// No description provided for @retryAction.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get retryAction;

  /// No description provided for @loadingComments.
  ///
  /// In en, this message translates to:
  /// **'Loading comments…'**
  String get loadingComments;

  /// No description provided for @loadingPost.
  ///
  /// In en, this message translates to:
  /// **'Loading post…'**
  String get loadingPost;

  /// No description provided for @postNotAvailable.
  ///
  /// In en, this message translates to:
  /// **'This post is not available.'**
  String get postNotAvailable;

  /// No description provided for @postHiddenTitle.
  ///
  /// In en, this message translates to:
  /// **'Post hidden'**
  String get postHiddenTitle;

  /// No description provided for @postHiddenSensitive.
  ///
  /// In en, this message translates to:
  /// **'This is sensitive content. You can change how it is shown in Settings → Content.'**
  String get postHiddenSensitive;

  /// No description provided for @postLocked.
  ///
  /// In en, this message translates to:
  /// **'This post is locked.'**
  String get postLocked;

  /// No description provided for @signInToCommentShare.
  ///
  /// In en, this message translates to:
  /// **'Sign in to join the conversation.'**
  String get signInToCommentShare;

  /// No description provided for @communityHiddenTitle.
  ///
  /// In en, this message translates to:
  /// **'Community hidden'**
  String get communityHiddenTitle;

  /// No description provided for @communityHiddenSensitive.
  ///
  /// In en, this message translates to:
  /// **'This is a sensitive community. Change how sensitive content is shown in Settings → Content.'**
  String get communityHiddenSensitive;

  /// No description provided for @communityUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Community unavailable'**
  String get communityUnavailable;

  /// No description provided for @loadingCommunity.
  ///
  /// In en, this message translates to:
  /// **'Loading community…'**
  String get loadingCommunity;

  /// No description provided for @loadingPosts.
  ///
  /// In en, this message translates to:
  /// **'Loading posts…'**
  String get loadingPosts;

  /// No description provided for @noPostsYet.
  ///
  /// In en, this message translates to:
  /// **'No posts yet'**
  String get noPostsYet;

  /// No description provided for @noVisiblePostsCommunity.
  ///
  /// In en, this message translates to:
  /// **'This community has no visible posts right now.'**
  String get noVisiblePostsCommunity;

  /// No description provided for @searchInCommunity.
  ///
  /// In en, this message translates to:
  /// **'Search in this community'**
  String get searchInCommunity;

  /// No description provided for @searchCommunityHint.
  ///
  /// In en, this message translates to:
  /// **'Search communities…'**
  String searchCommunityHint(String name);

  /// No description provided for @searchThisCommunity.
  ///
  /// In en, this message translates to:
  /// **'Search this community'**
  String get searchThisCommunity;

  /// No description provided for @resultsCommunityOnly.
  ///
  /// In en, this message translates to:
  /// **'Results are limited to this community only.'**
  String get resultsCommunityOnly;

  /// No description provided for @noMatches.
  ///
  /// In en, this message translates to:
  /// **'No matches'**
  String get noMatches;

  /// No description provided for @tryDifferentPhrase.
  ///
  /// In en, this message translates to:
  /// **'Try a different phrase.'**
  String get tryDifferentPhrase;

  /// No description provided for @searchingLabel.
  ///
  /// In en, this message translates to:
  /// **'Searching…'**
  String get searchingLabel;

  /// No description provided for @popularCommunities.
  ///
  /// In en, this message translates to:
  /// **'Popular communities'**
  String get popularCommunities;

  /// No description provided for @popularCommunitiesSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Browse what this instance is talking about'**
  String get popularCommunitiesSubtitle;

  /// No description provided for @noCommunitiesFound.
  ///
  /// In en, this message translates to:
  /// **'No communities'**
  String get noCommunitiesFound;

  /// No description provided for @noVisibleCommunities.
  ///
  /// In en, this message translates to:
  /// **'This instance did not return any visible communities.'**
  String get noVisibleCommunities;

  /// No description provided for @endOfResults.
  ///
  /// In en, this message translates to:
  /// **'End of results'**
  String get endOfResults;

  /// No description provided for @tryDifferentSearch.
  ///
  /// In en, this message translates to:
  /// **'Try a different phrase or search type.'**
  String get tryDifferentSearch;

  /// No description provided for @searchPostsCommunitiesPeople.
  ///
  /// In en, this message translates to:
  /// **'Search posts, communities and people'**
  String get searchPostsCommunitiesPeople;

  /// No description provided for @loadingCommunities.
  ///
  /// In en, this message translates to:
  /// **'Loading communities…'**
  String get loadingCommunities;

  /// No description provided for @createPostTitle.
  ///
  /// In en, this message translates to:
  /// **'Create post'**
  String get createPostTitle;

  /// No description provided for @publishPost.
  ///
  /// In en, this message translates to:
  /// **'Publish post'**
  String get publishPost;

  /// No description provided for @postPublishedTitle.
  ///
  /// In en, this message translates to:
  /// **'Post published'**
  String get postPublishedTitle;

  /// No description provided for @postPublishedBody.
  ///
  /// In en, this message translates to:
  /// **'Your post is live in c/{name}.'**
  String postPublishedBody(String name);

  /// No description provided for @viewPostAction.
  ///
  /// In en, this message translates to:
  /// **'View post'**
  String get viewPostAction;

  /// No description provided for @doneAction.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get doneAction;

  /// No description provided for @chooseCommunityFirst.
  ///
  /// In en, this message translates to:
  /// **'Choose a community first.'**
  String get chooseCommunityFirst;

  /// No description provided for @chooseCommunity.
  ///
  /// In en, this message translates to:
  /// **'Choose a community'**
  String get chooseCommunity;

  /// No description provided for @searchCommunitiesHint.
  ///
  /// In en, this message translates to:
  /// **'Search communities'**
  String get searchCommunitiesHint;

  /// No description provided for @giveTitle.
  ///
  /// In en, this message translates to:
  /// **'Give your post a title.'**
  String get giveTitle;

  /// No description provided for @titleTooShort.
  ///
  /// In en, this message translates to:
  /// **'The title is too short.'**
  String get titleTooShort;

  /// No description provided for @validHttpLink.
  ///
  /// In en, this message translates to:
  /// **'Enter a complete http or https link.'**
  String get validHttpLink;

  /// No description provided for @httpsLinkSecure.
  ///
  /// In en, this message translates to:
  /// **'Use an HTTPS link for a secure connection.'**
  String get httpsLinkSecure;

  /// No description provided for @wherePostGo.
  ///
  /// In en, this message translates to:
  /// **'Where should this post go?'**
  String get wherePostGo;

  /// No description provided for @whatSharing.
  ///
  /// In en, this message translates to:
  /// **'What are you sharing?'**
  String get whatSharing;

  /// No description provided for @markdownSupported.
  ///
  /// In en, this message translates to:
  /// **'Markdown is supported.'**
  String get markdownSupported;

  /// No description provided for @urlOptionalLabel.
  ///
  /// In en, this message translates to:
  /// **'URL (optional)'**
  String get urlOptionalLabel;

  /// No description provided for @titleLabel.
  ///
  /// In en, this message translates to:
  /// **'Title'**
  String get titleLabel;

  /// No description provided for @bodyMarkdownOptional.
  ///
  /// In en, this message translates to:
  /// **'Body (Markdown, optional)'**
  String get bodyMarkdownOptional;

  /// No description provided for @whatPostAbout.
  ///
  /// In en, this message translates to:
  /// **'What is this post about?'**
  String get whatPostAbout;

  /// No description provided for @communityCannotChange.
  ///
  /// In en, this message translates to:
  /// **'Community cannot be changed'**
  String get communityCannotChange;

  /// No description provided for @markAsNsfw.
  ///
  /// In en, this message translates to:
  /// **'Mark as NSFW'**
  String get markAsNsfw;

  /// No description provided for @sensitiveContentSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Sensitive content'**
  String get sensitiveContentSubtitle;

  /// No description provided for @aTitleRequired.
  ///
  /// In en, this message translates to:
  /// **'A title is required.'**
  String get aTitleRequired;

  /// No description provided for @editPostTitle.
  ///
  /// In en, this message translates to:
  /// **'Edit post'**
  String get editPostTitle;

  /// No description provided for @loginWelcomeBack.
  ///
  /// In en, this message translates to:
  /// **'Welcome back'**
  String get loginWelcomeBack;

  /// No description provided for @loginUsernameLabel.
  ///
  /// In en, this message translates to:
  /// **'Username or email'**
  String get loginUsernameLabel;

  /// No description provided for @loginPasswordLabel.
  ///
  /// In en, this message translates to:
  /// **'Password'**
  String get loginPasswordLabel;

  /// No description provided for @loginEnterUsername.
  ///
  /// In en, this message translates to:
  /// **'Enter your username or email.'**
  String get loginEnterUsername;

  /// No description provided for @loginEnterPassword.
  ///
  /// In en, this message translates to:
  /// **'Enter your password.'**
  String get loginEnterPassword;

  /// No description provided for @showPassword.
  ///
  /// In en, this message translates to:
  /// **'Show password'**
  String get showPassword;

  /// No description provided for @hidePassword.
  ///
  /// In en, this message translates to:
  /// **'Hide password'**
  String get hidePassword;

  /// No description provided for @twoFactorCode.
  ///
  /// In en, this message translates to:
  /// **'Two-factor code'**
  String get twoFactorCode;

  /// No description provided for @useTwoFactor.
  ///
  /// In en, this message translates to:
  /// **'Use two-factor code'**
  String get useTwoFactor;

  /// No description provided for @hideTwoFactor.
  ///
  /// In en, this message translates to:
  /// **'Hide two-factor code'**
  String get hideTwoFactor;

  /// No description provided for @loginTokenNote.
  ///
  /// In en, this message translates to:
  /// **'Your session token is stored in Android secure storage. Passwords are never saved.'**
  String get loginTokenNote;

  /// No description provided for @authSheetTitle.
  ///
  /// In en, this message translates to:
  /// **'Sign in to {action}'**
  String authSheetTitle(String action);

  /// No description provided for @authSheetBody.
  ///
  /// In en, this message translates to:
  /// **'You can keep browsing {host} anonymously, but this action needs an account.'**
  String authSheetBody(String host);

  /// No description provided for @onboardingChooseInstance.
  ///
  /// In en, this message translates to:
  /// **'Choose your instance'**
  String get onboardingChooseInstance;

  /// No description provided for @onboardingTagline.
  ///
  /// In en, this message translates to:
  /// **'A native Lemmy client for Android'**
  String get onboardingTagline;

  /// No description provided for @onboardingFederated.
  ///
  /// In en, this message translates to:
  /// **'Lemmy is federated. Any instance can follow communities across the network.'**
  String get onboardingFederated;

  /// No description provided for @onboardingPopular.
  ///
  /// In en, this message translates to:
  /// **'Popular instances'**
  String get onboardingPopular;

  /// No description provided for @onboardingAddress.
  ///
  /// In en, this message translates to:
  /// **'Instance address'**
  String get onboardingAddress;

  /// No description provided for @onboardingConnect.
  ///
  /// In en, this message translates to:
  /// **'Connect'**
  String get onboardingConnect;

  /// No description provided for @onboardingCurrent.
  ///
  /// In en, this message translates to:
  /// **'Current instance'**
  String get onboardingCurrent;

  /// No description provided for @onboardingUseDifferent.
  ///
  /// In en, this message translates to:
  /// **'Use a different instance'**
  String get onboardingUseDifferent;

  /// No description provided for @onboardingHttpsOnly.
  ///
  /// In en, this message translates to:
  /// **'HTTPS only. No analytics or telemetry.'**
  String get onboardingHttpsOnly;

  /// No description provided for @browseAnonymously.
  ///
  /// In en, this message translates to:
  /// **'Browse anonymously'**
  String get browseAnonymously;

  /// No description provided for @recommendationLargeFederated.
  ///
  /// In en, this message translates to:
  /// **'General-purpose, large and well federated'**
  String get recommendationLargeFederated;

  /// No description provided for @recommendationGeneralCommunity.
  ///
  /// In en, this message translates to:
  /// **'General-purpose community'**
  String get recommendationGeneralCommunity;

  /// No description provided for @recommendationGeneralInstance.
  ///
  /// In en, this message translates to:
  /// **'General-purpose instance'**
  String get recommendationGeneralInstance;

  /// No description provided for @recommendationSoftware.
  ///
  /// In en, this message translates to:
  /// **'Software development and technology'**
  String get recommendationSoftware;

  /// No description provided for @urlErrEmpty.
  ///
  /// In en, this message translates to:
  /// **'Enter an instance address.'**
  String get urlErrEmpty;

  /// No description provided for @urlErrSpaces.
  ///
  /// In en, this message translates to:
  /// **'Instance addresses cannot contain spaces.'**
  String get urlErrSpaces;

  /// No description provided for @urlErrInvalid.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid instance address.'**
  String get urlErrInvalid;

  /// No description provided for @urlErrHttpsOnly.
  ///
  /// In en, this message translates to:
  /// **'Only HTTPS instances are supported to keep your connection secure.'**
  String get urlErrHttpsOnly;

  /// No description provided for @urlErrCredentials.
  ///
  /// In en, this message translates to:
  /// **'Instance addresses cannot include credentials.'**
  String get urlErrCredentials;

  /// No description provided for @urlErrPathQuery.
  ///
  /// In en, this message translates to:
  /// **'Enter only the instance address, without a path or query.'**
  String get urlErrPathQuery;

  /// No description provided for @urlErrPath.
  ///
  /// In en, this message translates to:
  /// **'Enter only the instance address, without a path.'**
  String get urlErrPath;

  /// No description provided for @urlErrDomain.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid instance domain name.'**
  String get urlErrDomain;

  /// No description provided for @chatFindSomeone.
  ///
  /// In en, this message translates to:
  /// **'Find someone'**
  String get chatFindSomeone;

  /// No description provided for @chatFindToMessage.
  ///
  /// In en, this message translates to:
  /// **'Find someone to message'**
  String get chatFindToMessage;

  /// No description provided for @chatEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'No messages yet'**
  String get chatEmptyTitle;

  /// No description provided for @chatEmptyBody.
  ///
  /// In en, this message translates to:
  /// **'Private messages with other Lemmy accounts will appear here.'**
  String get chatEmptyBody;

  /// No description provided for @chatSignInBody.
  ///
  /// In en, this message translates to:
  /// **'Sign in to read and send private messages.'**
  String get chatSignInBody;

  /// No description provided for @conversationRefresh.
  ///
  /// In en, this message translates to:
  /// **'Refresh'**
  String get conversationRefresh;

  /// No description provided for @noMessagesYet.
  ///
  /// In en, this message translates to:
  /// **'No messages yet'**
  String get noMessagesYet;

  /// No description provided for @inboxNoReplies.
  ///
  /// In en, this message translates to:
  /// **'No replies yet'**
  String get inboxNoReplies;

  /// No description provided for @inboxNoMentions.
  ///
  /// In en, this message translates to:
  /// **'No mentions yet'**
  String get inboxNoMentions;

  /// No description provided for @inboxEmptyBody.
  ///
  /// In en, this message translates to:
  /// **'When someone responds to you, it will show up here.'**
  String get inboxEmptyBody;

  /// No description provided for @inboxDeletedMsg.
  ///
  /// In en, this message translates to:
  /// **'Notification deleted'**
  String get inboxDeletedMsg;

  /// No description provided for @inboxDeletedMany.
  ///
  /// In en, this message translates to:
  /// **'{count} notifications deleted'**
  String inboxDeletedMany(int count);

  /// No description provided for @inboxDeleteQuestionOne.
  ///
  /// In en, this message translates to:
  /// **'Delete this notification?'**
  String get inboxDeleteQuestionOne;

  /// No description provided for @inboxDeleteQuestionMany.
  ///
  /// In en, this message translates to:
  /// **'Delete {count} notifications?'**
  String inboxDeleteQuestionMany(int count);

  /// No description provided for @inboxDeleteBody.
  ///
  /// In en, this message translates to:
  /// **'They will be removed from this device and marked as read. Lemmy does not offer server-side notification deletion.'**
  String get inboxDeleteBody;

  /// No description provided for @inboxCancelSelection.
  ///
  /// In en, this message translates to:
  /// **'Cancel selection'**
  String get inboxCancelSelection;

  /// No description provided for @inboxDeleteSelected.
  ///
  /// In en, this message translates to:
  /// **'Delete selected'**
  String get inboxDeleteSelected;

  /// No description provided for @inboxSelectedCount.
  ///
  /// In en, this message translates to:
  /// **'{count} selected'**
  String inboxSelectedCount(int count);

  /// No description provided for @inboxMarkAllRead.
  ///
  /// In en, this message translates to:
  /// **'Mark all read'**
  String get inboxMarkAllRead;

  /// No description provided for @inboxSignInBody.
  ///
  /// In en, this message translates to:
  /// **'Sign in to see replies and mentions.'**
  String get inboxSignInBody;

  /// No description provided for @profileViewPublic.
  ///
  /// In en, this message translates to:
  /// **'View my public profile'**
  String get profileViewPublic;

  /// No description provided for @profileViewPublicSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Your posts and comments as others see them'**
  String get profileViewPublicSubtitle;

  /// No description provided for @profileSavedSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Posts and discussions you kept for later'**
  String get profileSavedSubtitle;

  /// No description provided for @profileInstancePrivacy.
  ///
  /// In en, this message translates to:
  /// **'Instance, account and privacy'**
  String get profileInstancePrivacy;

  /// No description provided for @profileRefresh.
  ///
  /// In en, this message translates to:
  /// **'Refresh profile'**
  String get profileRefresh;

  /// No description provided for @profilePrivacyNote.
  ///
  /// In en, this message translates to:
  /// **'remmy stores only your session token, in Android secure storage. Passwords are never saved, and sensitive content is hidden by default (change it in Settings → Content).'**
  String get profilePrivacyNote;

  /// No description provided for @profileKeepBrowsing.
  ///
  /// In en, this message translates to:
  /// **'You can keep browsing anonymously.'**
  String get profileKeepBrowsing;

  /// No description provided for @savedEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'No saved posts'**
  String get savedEmptyTitle;

  /// No description provided for @savedEmptyBody.
  ///
  /// In en, this message translates to:
  /// **'Tap the bookmark button on a post to keep it here.'**
  String get savedEmptyBody;

  /// No description provided for @savedSignInTitle.
  ///
  /// In en, this message translates to:
  /// **'Sign in to see saved posts'**
  String get savedSignInTitle;

  /// No description provided for @userNoPosts.
  ///
  /// In en, this message translates to:
  /// **'No posts'**
  String get userNoPosts;

  /// No description provided for @userNoPostsBody.
  ///
  /// In en, this message translates to:
  /// **'This account has no visible posts.'**
  String get userNoPostsBody;

  /// No description provided for @userNoComments.
  ///
  /// In en, this message translates to:
  /// **'No comments'**
  String get userNoComments;

  /// No description provided for @userNoCommentsBody.
  ///
  /// In en, this message translates to:
  /// **'This account has no visible comments.'**
  String get userNoCommentsBody;

  /// No description provided for @userSendMessage.
  ///
  /// In en, this message translates to:
  /// **'Send message'**
  String get userSendMessage;

  /// No description provided for @userMessageAction.
  ///
  /// In en, this message translates to:
  /// **'Message'**
  String get userMessageAction;

  /// No description provided for @communitySearchPostsHint.
  ///
  /// In en, this message translates to:
  /// **'Search posts, communities and people'**
  String get communitySearchPostsHint;

  /// No description provided for @joinAction.
  ///
  /// In en, this message translates to:
  /// **'Join'**
  String get joinAction;

  /// No description provided for @joinedAction.
  ///
  /// In en, this message translates to:
  /// **'Joined'**
  String get joinedAction;

  /// No description provided for @leaveAction.
  ///
  /// In en, this message translates to:
  /// **'Leave'**
  String get leaveAction;

  /// No description provided for @pendingAction.
  ///
  /// In en, this message translates to:
  /// **'Pending'**
  String get pendingAction;

  /// No description provided for @favoriteAction.
  ///
  /// In en, this message translates to:
  /// **'Favorite'**
  String get favoriteAction;

  /// No description provided for @unfavoriteAction.
  ///
  /// In en, this message translates to:
  /// **'Unfavorite'**
  String get unfavoriteAction;

  /// No description provided for @searchInCommunityTooltip.
  ///
  /// In en, this message translates to:
  /// **'Search in this community'**
  String get searchInCommunityTooltip;

  /// No description provided for @addFavoriteTooltip.
  ///
  /// In en, this message translates to:
  /// **'Add to favorites'**
  String get addFavoriteTooltip;

  /// No description provided for @removeFavoriteTooltip.
  ///
  /// In en, this message translates to:
  /// **'Remove from favorites'**
  String get removeFavoriteTooltip;

  /// No description provided for @signInToCommunityAction.
  ///
  /// In en, this message translates to:
  /// **'Sign in to search this community.'**
  String get signInToCommunityAction;

  /// No description provided for @watchExternally.
  ///
  /// In en, this message translates to:
  /// **'Watch externally'**
  String get watchExternally;

  /// No description provided for @postMetaMembers.
  ///
  /// In en, this message translates to:
  /// **'members'**
  String get postMetaMembers;

  /// No description provided for @commentCountLabel.
  ///
  /// In en, this message translates to:
  /// **'comments'**
  String get commentCountLabel;

  /// No description provided for @postsCountLabel.
  ///
  /// In en, this message translates to:
  /// **'posts'**
  String get postsCountLabel;

  /// No description provided for @sortButtonLabel.
  ///
  /// In en, this message translates to:
  /// **'Sort: {sort}'**
  String sortButtonLabel(String sort);

  /// No description provided for @errSignInRequired.
  ///
  /// In en, this message translates to:
  /// **'Sign in required'**
  String get errSignInRequired;

  /// No description provided for @errNoToken.
  ///
  /// In en, this message translates to:
  /// **'The instance did not return a session token.'**
  String get errNoToken;

  /// No description provided for @loadingProfile.
  ///
  /// In en, this message translates to:
  /// **'Loading profile…'**
  String get loadingProfile;

  /// No description provided for @loadingInbox.
  ///
  /// In en, this message translates to:
  /// **'Loading your inbox…'**
  String get loadingInbox;

  /// No description provided for @loadingSaved.
  ///
  /// In en, this message translates to:
  /// **'Loading saved posts…'**
  String get loadingSaved;

  /// No description provided for @loadingConversation.
  ///
  /// In en, this message translates to:
  /// **'Loading conversation…'**
  String get loadingConversation;

  /// No description provided for @loadingMessages.
  ///
  /// In en, this message translates to:
  /// **'Loading messages…'**
  String get loadingMessages;

  /// No description provided for @signInPromptProfile.
  ///
  /// In en, this message translates to:
  /// **'Sign in to vote, comment, create posts, follow communities and use the inbox.'**
  String get signInPromptProfile;

  /// No description provided for @signInSendMessages.
  ///
  /// In en, this message translates to:
  /// **'Sign in to send private messages.'**
  String get signInSendMessages;

  /// No description provided for @signInCreatePosts.
  ///
  /// In en, this message translates to:
  /// **'Sign in to create posts and start new discussions.'**
  String get signInCreatePosts;

  /// No description provided for @showMore.
  ///
  /// In en, this message translates to:
  /// **'Show more'**
  String get showMore;

  /// No description provided for @commentOptions.
  ///
  /// In en, this message translates to:
  /// **'Comment options'**
  String get commentOptions;

  /// No description provided for @sortPosts.
  ///
  /// In en, this message translates to:
  /// **'Sort posts'**
  String get sortPosts;

  /// No description provided for @rules.
  ///
  /// In en, this message translates to:
  /// **'Rules'**
  String get rules;

  /// No description provided for @bold.
  ///
  /// In en, this message translates to:
  /// **'Bold'**
  String get bold;

  /// No description provided for @italic.
  ///
  /// In en, this message translates to:
  /// **'Italic'**
  String get italic;

  /// No description provided for @code.
  ///
  /// In en, this message translates to:
  /// **'Code'**
  String get code;

  /// No description provided for @strikethrough.
  ///
  /// In en, this message translates to:
  /// **'Strikethrough'**
  String get strikethrough;

  /// No description provided for @linkAction.
  ///
  /// In en, this message translates to:
  /// **'Link'**
  String get linkAction;

  /// No description provided for @imageAction.
  ///
  /// In en, this message translates to:
  /// **'Image'**
  String get imageAction;

  /// No description provided for @addImage.
  ///
  /// In en, this message translates to:
  /// **'Add image'**
  String get addImage;

  /// No description provided for @removeImage.
  ///
  /// In en, this message translates to:
  /// **'Remove image'**
  String get removeImage;

  /// No description provided for @gallerySource.
  ///
  /// In en, this message translates to:
  /// **'Gallery'**
  String get gallerySource;

  /// No description provided for @cameraSource.
  ///
  /// In en, this message translates to:
  /// **'Camera'**
  String get cameraSource;

  /// No description provided for @linkTextLabel.
  ///
  /// In en, this message translates to:
  /// **'Link text'**
  String get linkTextLabel;

  /// No description provided for @linkUrlLabel.
  ///
  /// In en, this message translates to:
  /// **'URL'**
  String get linkUrlLabel;

  /// No description provided for @insertLink.
  ///
  /// In en, this message translates to:
  /// **'Insert link'**
  String get insertLink;

  /// No description provided for @imageAltHint.
  ///
  /// In en, this message translates to:
  /// **'Alt text (optional)'**
  String get imageAltHint;

  /// No description provided for @linkOptional.
  ///
  /// In en, this message translates to:
  /// **'Link (optional)'**
  String get linkOptional;

  /// No description provided for @bodyOptional.
  ///
  /// In en, this message translates to:
  /// **'Body (optional)'**
  String get bodyOptional;

  /// No description provided for @uploadingImage.
  ///
  /// In en, this message translates to:
  /// **'Uploading image…'**
  String get uploadingImage;

  /// No description provided for @postLayout.
  ///
  /// In en, this message translates to:
  /// **'Post layout'**
  String get postLayout;

  /// No description provided for @layoutWide.
  ///
  /// In en, this message translates to:
  /// **'Wide'**
  String get layoutWide;

  /// No description provided for @layoutWideDesc.
  ///
  /// In en, this message translates to:
  /// **'Posts span the full width, edge to edge'**
  String get layoutWideDesc;

  /// No description provided for @layoutCards.
  ///
  /// In en, this message translates to:
  /// **'Cards'**
  String get layoutCards;

  /// No description provided for @layoutCardsDesc.
  ///
  /// In en, this message translates to:
  /// **'Each post in its own rounded card'**
  String get layoutCardsDesc;

  /// No description provided for @showMoreReplies.
  ///
  /// In en, this message translates to:
  /// **'Show {count} more replies'**
  String showMoreReplies(int count);

  /// No description provided for @viewThread.
  ///
  /// In en, this message translates to:
  /// **'View thread'**
  String get viewThread;

  /// No description provided for @threadTitle.
  ///
  /// In en, this message translates to:
  /// **'Thread'**
  String get threadTitle;

  /// No description provided for @showingDeeperReplies.
  ///
  /// In en, this message translates to:
  /// **'Showing deeper replies · tap to go back'**
  String get showingDeeperReplies;

  /// No description provided for @viewProfilePhoto.
  ///
  /// In en, this message translates to:
  /// **'View profile photo'**
  String get viewProfilePhoto;

  /// No description provided for @checkForUpdates.
  ///
  /// In en, this message translates to:
  /// **'Check for updates'**
  String get checkForUpdates;

  /// No description provided for @checkUpdatesAuto.
  ///
  /// In en, this message translates to:
  /// **'Check automatically'**
  String get checkUpdatesAuto;

  /// No description provided for @checkUpdatesAutoSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Check for a new version once a day at startup'**
  String get checkUpdatesAutoSubtitle;

  /// No description provided for @youAreUpToDate.
  ///
  /// In en, this message translates to:
  /// **'You\'re up to date'**
  String get youAreUpToDate;

  /// No description provided for @updateAvailableTitle.
  ///
  /// In en, this message translates to:
  /// **'Version {version} available'**
  String updateAvailableTitle(String version);

  /// No description provided for @updateAvailableBody.
  ///
  /// In en, this message translates to:
  /// **'A new version of remmy is available. Tap Download to get it from GitHub.'**
  String get updateAvailableBody;

  /// No description provided for @downloadAction.
  ///
  /// In en, this message translates to:
  /// **'Download'**
  String get downloadAction;

  /// No description provided for @laterAction.
  ///
  /// In en, this message translates to:
  /// **'Later'**
  String get laterAction;

  /// No description provided for @checkingForUpdates.
  ///
  /// In en, this message translates to:
  /// **'Checking for updates…'**
  String get checkingForUpdates;

  /// No description provided for @accounts.
  ///
  /// In en, this message translates to:
  /// **'Accounts'**
  String get accounts;

  /// No description provided for @addAccount.
  ///
  /// In en, this message translates to:
  /// **'Add account'**
  String get addAccount;

  /// No description provided for @removeAccount.
  ///
  /// In en, this message translates to:
  /// **'Remove account'**
  String get removeAccount;

  /// No description provided for @removeAccountQuestion.
  ///
  /// In en, this message translates to:
  /// **'Remove account?'**
  String get removeAccountQuestion;

  /// No description provided for @removeAccountBody.
  ///
  /// In en, this message translates to:
  /// **'Remove {account}? Its session token will be deleted from this device. This cannot be undone.'**
  String removeAccountBody(String account);

  /// No description provided for @activeAccount.
  ///
  /// In en, this message translates to:
  /// **'Active'**
  String get activeAccount;

  /// No description provided for @editProfile.
  ///
  /// In en, this message translates to:
  /// **'Edit profile'**
  String get editProfile;

  /// No description provided for @displayName.
  ///
  /// In en, this message translates to:
  /// **'Display name'**
  String get displayName;

  /// No description provided for @bioLabel.
  ///
  /// In en, this message translates to:
  /// **'Bio'**
  String get bioLabel;

  /// No description provided for @matrixId.
  ///
  /// In en, this message translates to:
  /// **'Matrix ID'**
  String get matrixId;

  /// No description provided for @banner.
  ///
  /// In en, this message translates to:
  /// **'Banner'**
  String get banner;

  /// No description provided for @changeAvatar.
  ///
  /// In en, this message translates to:
  /// **'Change photo'**
  String get changeAvatar;

  /// No description provided for @changeBanner.
  ///
  /// In en, this message translates to:
  /// **'Change banner'**
  String get changeBanner;

  /// No description provided for @profileSaved.
  ///
  /// In en, this message translates to:
  /// **'Profile saved'**
  String get profileSaved;

  /// No description provided for @saveChanges.
  ///
  /// In en, this message translates to:
  /// **'Save changes'**
  String get saveChanges;

  /// No description provided for @instanceForAccount.
  ///
  /// In en, this message translates to:
  /// **'Sign in with an account on any instance'**
  String get instanceForAccount;

  /// No description provided for @signInToInstance.
  ///
  /// In en, this message translates to:
  /// **'Sign in to {instance}'**
  String signInToInstance(String instance);

  /// No description provided for @signInWithAccountOn.
  ///
  /// In en, this message translates to:
  /// **'Sign in with your account on {host}.'**
  String signInWithAccountOn(String host);

  /// No description provided for @signedInAs.
  ///
  /// In en, this message translates to:
  /// **'Signed in as {name}'**
  String signedInAs(String name);

  /// No description provided for @systemDefault.
  ///
  /// In en, this message translates to:
  /// **'System'**
  String get systemDefault;

  /// No description provided for @connectedToSignIn.
  ///
  /// In en, this message translates to:
  /// **'Connected to {host}. Sign in to use your account.'**
  String connectedToSignIn(String host);

  /// No description provided for @defaultPostSorting.
  ///
  /// In en, this message translates to:
  /// **'Default post sorting'**
  String get defaultPostSorting;

  /// No description provided for @defaultCommentSorting.
  ///
  /// In en, this message translates to:
  /// **'Default comment sorting'**
  String get defaultCommentSorting;

  /// No description provided for @privacy.
  ///
  /// In en, this message translates to:
  /// **'Privacy'**
  String get privacy;

  /// No description provided for @privacyTokenBody.
  ///
  /// In en, this message translates to:
  /// **'Your session token is stored with flutter_secure_storage, backed by the Android Keystore. Your password is used once to sign in and is never written to disk. The app has no analytics, telemetry or ad SDKs, and never loads images embedded in markdown automatically.'**
  String get privacyTokenBody;

  /// No description provided for @privacyNetworkBody.
  ///
  /// In en, this message translates to:
  /// **'Network requests go only to the HTTPS instance you selected.'**
  String get privacyNetworkBody;

  /// No description provided for @builtWithBody.
  ///
  /// In en, this message translates to:
  /// **'Built with Flutter and the Lemmy v3 API. It supports browsing, searching, voting, commenting, posting, following communities, saved posts, private messages and an inbox for replies and mentions.'**
  String get builtWithBody;

  /// No description provided for @sensitiveDefaultBody.
  ///
  /// In en, this message translates to:
  /// **'Sensitive content is hidden by default; you can choose to blur or show it in Settings. No tracking or telemetry.'**
  String get sensitiveDefaultBody;

  /// No description provided for @cardRoundness.
  ///
  /// In en, this message translates to:
  /// **'Card roundness'**
  String get cardRoundness;

  /// No description provided for @cardSpacing.
  ///
  /// In en, this message translates to:
  /// **'Card spacing'**
  String get cardSpacing;

  /// No description provided for @communityAvatarsInFeed.
  ///
  /// In en, this message translates to:
  /// **'Community avatars in feed'**
  String get communityAvatarsInFeed;

  /// No description provided for @showCommunityIconsOnCards.
  ///
  /// In en, this message translates to:
  /// **'Show community icons on post cards'**
  String get showCommunityIconsOnCards;

  /// No description provided for @textPreviewsInFeed.
  ///
  /// In en, this message translates to:
  /// **'Text previews in feed'**
  String get textPreviewsInFeed;

  /// No description provided for @showBodyExcerpts.
  ///
  /// In en, this message translates to:
  /// **'Show body excerpts below post titles'**
  String get showBodyExcerpts;

  /// No description provided for @shareButtonOnCards.
  ///
  /// In en, this message translates to:
  /// **'Share button on cards'**
  String get shareButtonOnCards;

  /// No description provided for @showQuickCopyButton.
  ///
  /// In en, this message translates to:
  /// **'Show quick link-copy button in post footer'**
  String get showQuickCopyButton;

  /// No description provided for @navBarLabels.
  ///
  /// In en, this message translates to:
  /// **'Navigation bar labels'**
  String get navBarLabels;

  /// No description provided for @showNavBarLabels.
  ///
  /// In en, this message translates to:
  /// **'Show text labels under bottom bar icons'**
  String get showNavBarLabels;

  /// No description provided for @instantBackgroundNotifications.
  ///
  /// In en, this message translates to:
  /// **'Instant background notifications'**
  String get instantBackgroundNotifications;

  /// No description provided for @instantBackgroundNotificationsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Keep checking while app is closed (shows quiet status bar icon)'**
  String get instantBackgroundNotificationsSubtitle;

  /// No description provided for @instantCheckInterval.
  ///
  /// In en, this message translates to:
  /// **'Instant check interval'**
  String get instantCheckInterval;

  /// No description provided for @instantCheckIntervalSubtitle.
  ///
  /// In en, this message translates to:
  /// **'How often to check for new replies and messages'**
  String get instantCheckIntervalSubtitle;

  /// No description provided for @everyInterval.
  ///
  /// In en, this message translates to:
  /// **'Every {interval}'**
  String everyInterval(String interval);

  /// No description provided for @fastestUpdates.
  ///
  /// In en, this message translates to:
  /// **'Fastest updates, uses slightly more battery'**
  String get fastestUpdates;

  /// No description provided for @balancedBattery.
  ///
  /// In en, this message translates to:
  /// **'Balanced battery and speed'**
  String get balancedBattery;

  /// No description provided for @notificationPermissionDenied.
  ///
  /// In en, this message translates to:
  /// **'Notification permission denied. Enable notifications in system settings.'**
  String get notificationPermissionDenied;

  /// No description provided for @testNotificationBody.
  ///
  /// In en, this message translates to:
  /// **'Test notification — everything is working.'**
  String get testNotificationBody;

  /// No description provided for @notificationsChannelName.
  ///
  /// In en, this message translates to:
  /// **'remmy notifications'**
  String get notificationsChannelName;

  /// No description provided for @pollRepliesTitle.
  ///
  /// In en, this message translates to:
  /// **'New replies'**
  String get pollRepliesTitle;

  /// No description provided for @pollRepliesBodyOne.
  ///
  /// In en, this message translates to:
  /// **'Someone replied to your comment'**
  String get pollRepliesBodyOne;

  /// No description provided for @pollRepliesBodyMany.
  ///
  /// In en, this message translates to:
  /// **'You have {count} new replies'**
  String pollRepliesBodyMany(String count);

  /// No description provided for @pollMentionsTitle.
  ///
  /// In en, this message translates to:
  /// **'New mentions'**
  String get pollMentionsTitle;

  /// No description provided for @pollMentionsBodyOne.
  ///
  /// In en, this message translates to:
  /// **'You were mentioned in a comment'**
  String get pollMentionsBodyOne;

  /// No description provided for @pollMentionsBodyMany.
  ///
  /// In en, this message translates to:
  /// **'You have {count} new mentions'**
  String pollMentionsBodyMany(String count);

  /// No description provided for @pollMessagesTitle.
  ///
  /// In en, this message translates to:
  /// **'New private messages'**
  String get pollMessagesTitle;

  /// No description provided for @pollMessagesBodyOne.
  ///
  /// In en, this message translates to:
  /// **'You have a new private message'**
  String get pollMessagesBodyOne;

  /// No description provided for @pollMessagesBodyMany.
  ///
  /// In en, this message translates to:
  /// **'You have {count} new private messages'**
  String pollMessagesBodyMany(String count);

  /// No description provided for @copyAction.
  ///
  /// In en, this message translates to:
  /// **'Copy'**
  String get copyAction;

  /// No description provided for @undoAction.
  ///
  /// In en, this message translates to:
  /// **'Undo'**
  String get undoAction;

  /// No description provided for @reportAction.
  ///
  /// In en, this message translates to:
  /// **'Report'**
  String get reportAction;

  /// No description provided for @reportPost.
  ///
  /// In en, this message translates to:
  /// **'Report post'**
  String get reportPost;

  /// No description provided for @reportComment.
  ///
  /// In en, this message translates to:
  /// **'Report comment'**
  String get reportComment;

  /// No description provided for @reportReasonHint.
  ///
  /// In en, this message translates to:
  /// **'Describe the reason for reporting…'**
  String get reportReasonHint;

  /// No description provided for @hidePostAction.
  ///
  /// In en, this message translates to:
  /// **'Hide post'**
  String get hidePostAction;

  /// No description provided for @unhidePostAction.
  ///
  /// In en, this message translates to:
  /// **'Unhide post'**
  String get unhidePostAction;

  /// No description provided for @postReported.
  ///
  /// In en, this message translates to:
  /// **'Post reported.'**
  String get postReported;

  /// No description provided for @commentReported.
  ///
  /// In en, this message translates to:
  /// **'Comment reported.'**
  String get commentReported;

  /// No description provided for @postHiddenMsg.
  ///
  /// In en, this message translates to:
  /// **'Post hidden.'**
  String get postHiddenMsg;

  /// No description provided for @postUnhiddenMsg.
  ///
  /// In en, this message translates to:
  /// **'Post unhidden.'**
  String get postUnhiddenMsg;

  /// No description provided for @nextThread.
  ///
  /// In en, this message translates to:
  /// **'Next thread'**
  String get nextThread;

  /// No description provided for @alsoPostedIn.
  ///
  /// In en, this message translates to:
  /// **'Also posted in'**
  String get alsoPostedIn;

  /// No description provided for @blockUser.
  ///
  /// In en, this message translates to:
  /// **'Block user'**
  String get blockUser;

  /// No description provided for @blockUserQuestion.
  ///
  /// In en, this message translates to:
  /// **'Block u/{name}?'**
  String blockUserQuestion(String name);

  /// No description provided for @blockUserBody.
  ///
  /// In en, this message translates to:
  /// **'Posts and comments from this user will be hidden from your feeds.'**
  String get blockUserBody;

  /// No description provided for @blockedUser.
  ///
  /// In en, this message translates to:
  /// **'Blocked u/{name}'**
  String blockedUser(String name);

  /// No description provided for @blockCommunity.
  ///
  /// In en, this message translates to:
  /// **'Block community'**
  String get blockCommunity;

  /// No description provided for @unblockCommunity.
  ///
  /// In en, this message translates to:
  /// **'Unblock community'**
  String get unblockCommunity;

  /// No description provided for @blockedCommunity.
  ///
  /// In en, this message translates to:
  /// **'Blocked c/{name}'**
  String blockedCommunity(String name);

  /// No description provided for @unblockedCommunity.
  ///
  /// In en, this message translates to:
  /// **'Unblocked c/{name}'**
  String unblockedCommunity(String name);

  /// No description provided for @postsWithCount.
  ///
  /// In en, this message translates to:
  /// **'Posts ({count})'**
  String postsWithCount(String count);

  /// No description provided for @commentsWithCount.
  ///
  /// In en, this message translates to:
  /// **'Comments ({count})'**
  String commentsWithCount(String count);

  /// No description provided for @onPost.
  ///
  /// In en, this message translates to:
  /// **'On: {name}'**
  String onPost(String name);

  /// No description provided for @peopleSection.
  ///
  /// In en, this message translates to:
  /// **'People'**
  String get peopleSection;

  /// No description provided for @inCommunity.
  ///
  /// In en, this message translates to:
  /// **'in c/{name}'**
  String inCommunity(String name);

  /// No description provided for @privateMessagesOn.
  ///
  /// In en, this message translates to:
  /// **'Private messages on {host}'**
  String privateMessagesOn(String host);

  /// No description provided for @inboxOn.
  ///
  /// In en, this message translates to:
  /// **'Your inbox on {host}'**
  String inboxOn(String host);

  /// No description provided for @writePrivateMessage.
  ///
  /// In en, this message translates to:
  /// **'Write a private message…'**
  String get writePrivateMessage;

  /// No description provided for @deletePrivateMessageQuestion.
  ///
  /// In en, this message translates to:
  /// **'Delete this private message?'**
  String get deletePrivateMessageQuestion;

  /// No description provided for @inboxDeleteNote.
  ///
  /// In en, this message translates to:
  /// **'Lemmy does not offer server-side notification deletion. Selected items will be removed from this device and marked as read.'**
  String get inboxDeleteNote;

  /// No description provided for @markSensitive.
  ///
  /// In en, this message translates to:
  /// **'Mark this post as sensitive / 18+'**
  String get markSensitive;

  /// No description provided for @nsfwLabel.
  ///
  /// In en, this message translates to:
  /// **'NSFW'**
  String get nsfwLabel;

  /// No description provided for @postMarkedSafeNote.
  ///
  /// In en, this message translates to:
  /// **'Posts created here are always marked safe. You can adjust how sensitive content is shown in Settings.'**
  String get postMarkedSafeNote;

  /// No description provided for @shareSomethingWith.
  ///
  /// In en, this message translates to:
  /// **'Share something with {host}'**
  String shareSomethingWith(String host);

  /// No description provided for @postLiveIn.
  ///
  /// In en, this message translates to:
  /// **'Your post is live in c/{name}.'**
  String postLiveIn(String name);

  /// No description provided for @tryAnotherSearch.
  ///
  /// In en, this message translates to:
  /// **'Try another search term.'**
  String get tryAnotherSearch;

  /// No description provided for @voteCommentFollowOn.
  ///
  /// In en, this message translates to:
  /// **'Vote, comment and follow on {host}'**
  String voteCommentFollowOn(String host);

  /// No description provided for @adminBadge.
  ///
  /// In en, this message translates to:
  /// **'ADMIN'**
  String get adminBadge;

  /// No description provided for @botBadge.
  ///
  /// In en, this message translates to:
  /// **'BOT'**
  String get botBadge;

  /// No description provided for @pendingBadge.
  ///
  /// In en, this message translates to:
  /// **'PENDING'**
  String get pendingBadge;

  /// No description provided for @videoBadge.
  ///
  /// In en, this message translates to:
  /// **'VIDEO'**
  String get videoBadge;

  /// No description provided for @membersWithCount.
  ///
  /// In en, this message translates to:
  /// **'{count} members'**
  String membersWithCount(String count);

  /// No description provided for @noCommunitiesMatch.
  ///
  /// In en, this message translates to:
  /// **'No communities match \"{query}\".'**
  String noCommunitiesMatch(String query);

  /// No description provided for @usersCount.
  ///
  /// In en, this message translates to:
  /// **'{count} users'**
  String usersCount(String count);

  /// No description provided for @communitiesCount.
  ///
  /// In en, this message translates to:
  /// **'{count} communities'**
  String communitiesCount(String count);

  /// No description provided for @savedDiscussionsNote.
  ///
  /// In en, this message translates to:
  /// **'Saved discussions are linked to your account on {host}.'**
  String savedDiscussionsNote(String host);

  /// No description provided for @avatarOf.
  ///
  /// In en, this message translates to:
  /// **'Avatar of {name}'**
  String avatarOf(String name);

  /// No description provided for @communityOf.
  ///
  /// In en, this message translates to:
  /// **'Community {name}'**
  String communityOf(String name);

  /// No description provided for @imageOn.
  ///
  /// In en, this message translates to:
  /// **'Image on {host}'**
  String imageOn(String host);

  /// No description provided for @sortScaled.
  ///
  /// In en, this message translates to:
  /// **'Scaled'**
  String get sortScaled;

  /// No description provided for @instanceDescLemmyWorld.
  ///
  /// In en, this message translates to:
  /// **'General-purpose, large and well federated'**
  String get instanceDescLemmyWorld;

  /// No description provided for @instanceDescLemmyZip.
  ///
  /// In en, this message translates to:
  /// **'General-purpose community'**
  String get instanceDescLemmyZip;

  /// No description provided for @instanceDescProgrammingDev.
  ///
  /// In en, this message translates to:
  /// **'Software development and technology'**
  String get instanceDescProgrammingDev;

  /// No description provided for @instanceDescShItJustWorks.
  ///
  /// In en, this message translates to:
  /// **'General-purpose instance'**
  String get instanceDescShItJustWorks;

  /// No description provided for @errConnectFirst.
  ///
  /// In en, this message translates to:
  /// **'Connect to an instance first.'**
  String get errConnectFirst;

  /// No description provided for @errSessionNotAccepted.
  ///
  /// In en, this message translates to:
  /// **'The instance did not accept the new session. Try signing in again.'**
  String get errSessionNotAccepted;

  /// No description provided for @aboutBodyIntro.
  ///
  /// In en, this message translates to:
  /// **'remmy is a native Android client for Lemmy, the federated link aggregator and discussion platform.'**
  String get aboutBodyIntro;

  /// No description provided for @minutesShort.
  ///
  /// In en, this message translates to:
  /// **'{count} min'**
  String minutesShort(String count);

  /// No description provided for @minutesLong.
  ///
  /// In en, this message translates to:
  /// **'{count} minutes'**
  String minutesLong(String count);

  /// No description provided for @percentText.
  ///
  /// In en, this message translates to:
  /// **'{pct}% text'**
  String percentText(String pct);

  /// No description provided for @sixDigitCode.
  ///
  /// In en, this message translates to:
  /// **'6-digit code'**
  String get sixDigitCode;

  /// No description provided for @viewProfile.
  ///
  /// In en, this message translates to:
  /// **'View profile'**
  String get viewProfile;

  /// No description provided for @downloadFailedCode.
  ///
  /// In en, this message translates to:
  /// **'Download failed ({code})'**
  String downloadFailedCode(String code);

  /// No description provided for @deleteNotificationsCount.
  ///
  /// In en, this message translates to:
  /// **'Delete {count} notifications?'**
  String deleteNotificationsCount(String count);

  /// No description provided for @sendFirstMessage.
  ///
  /// In en, this message translates to:
  /// **'Send @{name} the first message.'**
  String sendFirstMessage(String name);

  /// No description provided for @youLabel.
  ///
  /// In en, this message translates to:
  /// **'You'**
  String get youLabel;

  /// No description provided for @usersLabel.
  ///
  /// In en, this message translates to:
  /// **'users'**
  String get usersLabel;

  /// No description provided for @communitiesLabel.
  ///
  /// In en, this message translates to:
  /// **'communities'**
  String get communitiesLabel;

  /// No description provided for @postedByLine.
  ///
  /// In en, this message translates to:
  /// **'posted by u/{name} · {when}'**
  String postedByLine(String name, String when);

  /// No description provided for @activeUsersLabel.
  ///
  /// In en, this message translates to:
  /// **'active'**
  String get activeUsersLabel;

  /// No description provided for @copyTitle.
  ///
  /// In en, this message translates to:
  /// **'Copy title'**
  String get copyTitle;

  /// No description provided for @copyBody.
  ///
  /// In en, this message translates to:
  /// **'Copy body'**
  String get copyBody;

  /// No description provided for @copyCommentBody.
  ///
  /// In en, this message translates to:
  /// **'Copy comment'**
  String get copyCommentBody;

  /// No description provided for @titleCopied.
  ///
  /// In en, this message translates to:
  /// **'Title copied'**
  String get titleCopied;

  /// No description provided for @bodyCopied.
  ///
  /// In en, this message translates to:
  /// **'Body copied'**
  String get bodyCopied;

  /// No description provided for @commentCopied.
  ///
  /// In en, this message translates to:
  /// **'Comment copied'**
  String get commentCopied;

  /// No description provided for @blacklistCommunity.
  ///
  /// In en, this message translates to:
  /// **'Blacklist community'**
  String get blacklistCommunity;

  /// No description provided for @removeFromBlacklist.
  ///
  /// In en, this message translates to:
  /// **'Remove from blacklist'**
  String get removeFromBlacklist;

  /// No description provided for @blacklistedCommunities.
  ///
  /// In en, this message translates to:
  /// **'Blacklisted communities'**
  String get blacklistedCommunities;

  /// No description provided for @blacklistedCommunitiesSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Communities hidden from your feeds'**
  String get blacklistedCommunitiesSubtitle;

  /// No description provided for @blacklistEmpty.
  ///
  /// In en, this message translates to:
  /// **'No blacklisted communities.'**
  String get blacklistEmpty;

  /// No description provided for @blacklistedMsg.
  ///
  /// In en, this message translates to:
  /// **'Blacklisted c/{name}'**
  String blacklistedMsg(String name);

  /// No description provided for @removedFromBlacklistMsg.
  ///
  /// In en, this message translates to:
  /// **'Removed c/{name} from blacklist'**
  String removedFromBlacklistMsg(String name);

  /// No description provided for @blacklistNote.
  ///
  /// In en, this message translates to:
  /// **'Posts from these communities won\'t appear in Home, All or Local feeds.'**
  String get blacklistNote;

  /// No description provided for @couldNotBlockCommunity.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t blacklist the community. Try again.'**
  String get couldNotBlockCommunity;

  /// No description provided for @filters.
  ///
  /// In en, this message translates to:
  /// **'Filters'**
  String get filters;

  /// No description provided for @filtersSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Communities, people, keywords and patterns hidden from feeds'**
  String get filtersSubtitle;

  /// No description provided for @addFilter.
  ///
  /// In en, this message translates to:
  /// **'Add filter'**
  String get addFilter;

  /// No description provided for @filterTypeCommunity.
  ///
  /// In en, this message translates to:
  /// **'Community'**
  String get filterTypeCommunity;

  /// No description provided for @filterTypePerson.
  ///
  /// In en, this message translates to:
  /// **'Person'**
  String get filterTypePerson;

  /// No description provided for @filterTypeKeyword.
  ///
  /// In en, this message translates to:
  /// **'Keyword'**
  String get filterTypeKeyword;

  /// No description provided for @filterTypeRegex.
  ///
  /// In en, this message translates to:
  /// **'Regular expression'**
  String get filterTypeRegex;

  /// No description provided for @filterTargetPosts.
  ///
  /// In en, this message translates to:
  /// **'Posts'**
  String get filterTargetPosts;

  /// No description provided for @filterTargetComments.
  ///
  /// In en, this message translates to:
  /// **'Comments'**
  String get filterTargetComments;

  /// No description provided for @filterTargetBoth.
  ///
  /// In en, this message translates to:
  /// **'Posts & comments'**
  String get filterTargetBoth;

  /// No description provided for @filterAppliesTo.
  ///
  /// In en, this message translates to:
  /// **'Applies to'**
  String get filterAppliesTo;

  /// No description provided for @filterKeywordHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. crypto giveaway'**
  String get filterKeywordHint;

  /// No description provided for @filterRegexHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. ^\\[removed\\].*spam\$'**
  String get filterRegexHint;

  /// No description provided for @filterRegexInvalid.
  ///
  /// In en, this message translates to:
  /// **'Invalid regular expression.'**
  String get filterRegexInvalid;

  /// No description provided for @filterPatternTooLong.
  ///
  /// In en, this message translates to:
  /// **'Pattern is too long (max 500 characters).'**
  String get filterPatternTooLong;

  /// No description provided for @filterPatternEmpty.
  ///
  /// In en, this message translates to:
  /// **'Enter a keyword or pattern.'**
  String get filterPatternEmpty;

  /// No description provided for @filtersEmptyCommunities.
  ///
  /// In en, this message translates to:
  /// **'No communities filtered.'**
  String get filtersEmptyCommunities;

  /// No description provided for @filtersEmptyPeople.
  ///
  /// In en, this message translates to:
  /// **'No people filtered.'**
  String get filtersEmptyPeople;

  /// No description provided for @filtersEmptyPosts.
  ///
  /// In en, this message translates to:
  /// **'No post filters.'**
  String get filtersEmptyPosts;

  /// No description provided for @filtersEmptyComments.
  ///
  /// In en, this message translates to:
  /// **'No comment filters.'**
  String get filtersEmptyComments;

  /// No description provided for @filterAdded.
  ///
  /// In en, this message translates to:
  /// **'Filter added'**
  String get filterAdded;

  /// No description provided for @filterRemoved.
  ///
  /// In en, this message translates to:
  /// **'Filter removed'**
  String get filterRemoved;

  /// No description provided for @searchPersonHint.
  ///
  /// In en, this message translates to:
  /// **'Search people…'**
  String get searchPersonHint;

  /// No description provided for @hidePostsByUser.
  ///
  /// In en, this message translates to:
  /// **'Hide posts and comments by this user'**
  String get hidePostsByUser;

  /// No description provided for @hidePostsByUserSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Everything by u/{name} will be hidden from feeds'**
  String hidePostsByUserSubtitle(String name);
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['de', 'en', 'fr', 'ja', 'tr'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'de':
      return AppLocalizationsDe();
    case 'en':
      return AppLocalizationsEn();
    case 'fr':
      return AppLocalizationsFr();
    case 'ja':
      return AppLocalizationsJa();
    case 'tr':
      return AppLocalizationsTr();
  }

  throw FlutterError(
      'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
      'an issue with the localizations generation tool. Please file an issue '
      'on GitHub with a reproducible sample app and the gen-l10n configuration '
      'that was used.');
}
