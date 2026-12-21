<p align="center">
  <img src="android/app/src/main/res/mipmap-xxxhdpi/ic_launcher.png" alt="remmy" width="120">
</p>

<h1 align="center">remmy</h1>

<p align="center">
  <strong>A fast, privacy-first native Lemmy client for Android — built with Flutter and the Lemmy v3 HTTP API.</strong><br>
  Zero telemetry, Keystore-backed auth, instant background notifications, real-time private chat, and deep UI customization.<br>
  <a href="#features"><strong>Features</strong></a> ·
  <a href="#notifications"><strong>Notifications</strong></a> ·
  <a href="#privacy--security"><strong>Privacy &amp; Security</strong></a> ·
  <a href="#architecture"><strong>Architecture</strong></a> ·
  <a href="#build--test"><strong>Build &amp; Test</strong></a>
</p>

<p align="center">
  <img src="https://img.shields.io/badge/Flutter-3.x-02569B?logo=flutter&logoColor=white" alt="Flutter">
  <img src="https://img.shields.io/badge/Platform-Android-3DDC84?logo=android&logoColor=white" alt="Android">
  <img src="https://img.shields.io/badge/API-Lemmy%20v3-161614" alt="Lemmy v3 API">
  <img src="https://img.shields.io/badge/Languages-EN%20%7C%20TR%20%7C%20DE%20%7C%20FR%20%7C%20JA-d9532f" alt="Languages">
  <img src="https://img.shields.io/badge/Tests-108%20passing-46B96B" alt="68 tests passing">
  <img src="https://img.shields.io/badge/Telemetry-Zero-161614" alt="Zero telemetry">
</p>

---

## Screenshots

<p float="left">
  <img src="screenshots/1_home_feed.jpg" alt="Home feed" width="31%">
  <img src="screenshots/2_drawer_menu.jpg" alt="Drawer menu" width="31%">
  <img src="screenshots/3_post_comments.jpg" alt="Post comments" width="31%">
</p>

---

## Features

| Area | Capabilities |
|---|---|
| **Feeds & Navigation** | `All` / `Local` / `Subscribed` feeds, `Hot` / `New` / `Old` / `Scaled` / `Controversial` / `Top` sorting, cursor-based infinite scroll, **local subscriptions for anonymous users**, and tab-state preservation across navigation |
| **Posts & Media** | Full-resolution images, embedded & direct MP4 video playback (`video_player`), **pictrs image uploads** (`images[]` + JWT cookie), NSFW badge & content policy (`Hide` / `Blur` / `Show`), auto mark-as-read with dimmed read titles, and Chrome Custom Tabs (`inAppBrowserView`) for external links |
| **Discussions** | Threaded collapsible comments, **cross-post chips** (`Also posted in c/...`), floating **next-thread jump** button, direct comment scroll & highlight from Inbox replies, markdown quote/link composer, and post/comment editing, deletion & reporting |
| **Private Chat** | Auto-polling conversations (4s in chat, 15s in list), **swipe-to-reply** markdown quotes, message edit & delete, and direct profile navigation from chat avatars & headers |
| **Communities & Profiles** | Collapsible community rules, join/favorite/block controls, separate posts & comments pagination on user profiles, and drawer quick-access list |
| **Theming & UI** | 9 themes (Ember, Midnight, AMOLED, Forest, Rosé, Paper, Material Light/Dark, Material You), 8 accents, font scaling (`85%–135%`), compact cards, configurable card radius & spacing, avatar/preview/nav-label/share toggles, and localized UI (`en`, `tr`, `de`, `fr`, `ja`) |

---

## Notifications

Lemmy instances do not send native FCM push messages. `remmy` bridges that gap with three layered modes:

| Mode | Interval | How It Works |
|---|---|---|
| **Instant Background Service** | `15s` / `30s` / `1m` / `2m` / `5m` | Android `dataSync` foreground service (`RemmyLiveNotificationService`) polls `/api/v3/user/unread_count` while the app is closed and posts high-priority alerts for replies, mentions, and DMs |
| **Periodic WorkManager** | `15m` / `30m` / `60m` | Battery-friendly Android background worker (`notificationCallbackDispatcher`) for low-overhead checks |

---

## Privacy & Security

- **Strict HTTPS validation** — Rejects insecure URLs, embedded credentials, and malformed instance hosts.
- **Keystore-backed tokens** — Session JWTs live in Android Keystore via `flutter_secure_storage`; passwords are never persisted.
- **Zero telemetry** — No analytics, crash trackers, or ad SDKs. Tokens and response bodies are never logged.
- **Tracker-safe markdown** — Remote markdown images default to tap-to-open placeholders to block tracking pixels (inline loading is opt-in).
- **Client-side NSFW filtering** — Sensitive posts default to `Hide` across feeds, search, communities, profiles, and inbox.

---

## Architecture

```text
lib/
├── app.dart                         Providers, theming, localization delegates & root gate
├── main.dart                        Entry point & edge-to-edge system UI
├── core/
│   ├── api/                         HTTP transport, pictrs uploads & typed API errors
│   ├── content/                     Sensitive-content policy
│   ├── notifications/               WorkManager polling & live service bridge
│   ├── settings/                    Persisted user preferences (AppSettings / SettingsController)
│   ├── storage/                     Secure token & SharedPreferences stores
│   ├── theme/                       Palettes, ThemeExtension & Material 3 schemes
│   └── utils/                       URL validation, JSON, relative time & haptics
├── data/
│   ├── models/                      Typed Lemmy v3 models
│   └── repositories/                LemmyRepository (single HTTP boundary)
├── features/                        Home, Discover, Post, Chat, Inbox, Community, Profile, Settings
└── widgets/                         PostCard, MarkdownView, VideoPlayerView, Avatars & state views
android/
└── app/src/main/kotlin/com/remmy/app/
    ├── MainActivity.kt              MethodChannels (downloads & live notifications)
    └── RemmyLiveNotificationService.kt  Android dataSync foreground polling service
test/
├── e2e/                             Stateful FakeLemmyServer + 9 end-to-end widget tests
└── *_test.dart                      Unit & widget tests (models, URLs, markdown, settings, locale)
```

---

## Build & Test

```bash
# Run static analysis
flutter analyze --no-pub

# Run unit, widget, and E2E tests (108 tests)
flutter test --no-pub

# Build release APK
flutter build apk --release --no-pub
```

> [!NOTE]
> Release builds read `android/key.properties` when present and fall back to debug signing otherwise.

## License

Copyright © 2026 JustOMORI7 <chomusuke.xd@proton.me>

remmy is free software distributed under the GNU General Public License v3.0 — see [LICENSE](LICENSE) for the full text.
