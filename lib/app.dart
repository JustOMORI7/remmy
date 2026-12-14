import 'package:cupertino_ui/cupertino_ui.dart'
    show GlobalCupertinoLocalizations;
import 'package:dynamic_color/dynamic_color.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'core/api/api_client.dart';
import 'core/notifications/notification_controller.dart';
import 'core/updates/update_checker.dart';
import 'l10n/app_localizations.dart';
import 'core/settings/settings_controller.dart';
import 'core/storage/preferences_store.dart';
import 'core/storage/secure_token_store.dart';
import 'core/theme/app_colors.dart';
import 'data/repositories/lemmy_repository.dart';
import 'features/communities/communities_controller.dart';
import 'features/onboarding/instance_setup_screen.dart';
import 'features/shell/app_shell.dart';
import 'features/shell/connectivity_controller.dart';
import 'features/shell/remmy_app_bar.dart';
import 'features/shell/session_controller.dart';

class RemmyApp extends StatelessWidget {
  const RemmyApp({
    super.key,
    required this.settings,
    this.httpClient,
    this.tokenStore,
  });

  final SettingsController settings;
  final http.Client? httpClient;
  final SecureTokenStore? tokenStore;

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider<SettingsController>.value(value: settings),
        Provider<ApiClient>(
          create: (_) => ApiClient(httpClient: httpClient),
          dispose: (_, client) => client.close(),
        ),
        Provider<LemmyRepository>(
          create: (context) => LemmyRepository(context.read<ApiClient>()),
        ),
        Provider<PreferencesStore>(create: (_) => PreferencesStore()),
        Provider<SecureTokenStore>(
          create: (_) => tokenStore ?? const SecureTokenStore(),
        ),
        ChangeNotifierProvider<SessionController>(
          create: (context) {
            final controller = SessionController(
              repository: context.read<LemmyRepository>(),
              apiClient: context.read<ApiClient>(),
              preferences: context.read<PreferencesStore>(),
              tokenStore: context.read<SecureTokenStore>(),
            );
            controller.bootstrap();
            return controller;
          },
        ),
        ChangeNotifierProvider<CommunitiesController>(
          create: (context) => CommunitiesController(
            repository: context.read<LemmyRepository>(),
            session: context.read<SessionController>(),
          ),
        ),
        ChangeNotifierProvider<ConnectivityController>(
          create: (_) => ConnectivityController(),
        ),
        Provider<UpdateChecker>(
          create: (_) => UpdateChecker(),
          dispose: (_, checker) => checker.close(),
        ),
        ChangeNotifierProvider<NotificationController>(
          create: (context) {
            final controller = NotificationController(
              settings: settings,
              session: context.read<SessionController>(),
            );
            controller.init();
            return controller;
          },
        ),
      ],
      child: ListenableBuilder(
        listenable: settings,
        builder: (context, _) {
          return DynamicColorBuilder(
            builder: (lightDynamic, darkDynamic) {
              settings.setDynamicSchemes(lightDynamic, darkDynamic);
              final platformBrightness =
                  MediaQuery.platformBrightnessOf(context);
              final effective =
                  settings.effectiveBrightness(platformBrightness);
              final isLight = effective == Brightness.light;
              final theme = settings.themeFor(platformBrightness);
              return MaterialApp(
                title: 'remmy',
                locale: settings.locale,
                localizationsDelegates: const [
                  AppLocalizations.delegate,
                  GlobalMaterialLocalizations.delegate,
                  GlobalCupertinoLocalizations.delegate,
                  GlobalWidgetsLocalizations.delegate,
                ],
                supportedLocales: AppLocalizations.supportedLocales,
                debugShowCheckedModeBanner: false,
                theme: theme,
                darkTheme: theme,
                themeMode: isLight ? ThemeMode.light : ThemeMode.dark,
                builder: (context, child) {
                  final media = MediaQuery.of(context);
                  final overlay = (isLight
                          ? SystemUiOverlayStyle.dark
                          : SystemUiOverlayStyle.light)
                      .copyWith(
                    statusBarColor: Colors.transparent,
                    systemNavigationBarColor: theme.scaffoldBackgroundColor,
                    systemNavigationBarIconBrightness:
                        isLight ? Brightness.dark : Brightness.light,
                  );
                  return AnnotatedRegion<SystemUiOverlayStyle>(
                    value: overlay,
                    child: MediaQuery(
                      data: media.copyWith(textScaler: settings.textScaler),
                      // Smoothly lerp colors when the user switches themes.
                      child: AnimatedTheme(
                        data: theme,
                        duration: const Duration(milliseconds: 250),
                        curve: Curves.easeInOut,
                        child: child ?? const SizedBox.shrink(),
                      ),
                    ),
                  );
                },
                home: const _RootGate(),
              );
            },
          );
        },
      ),
    );
  }
}

class _RootGate extends StatelessWidget {
  const _RootGate();

  @override
  Widget build(BuildContext context) {
    final session = context.watch<SessionController>();
    if (session.isInitializing) {
      return const _SplashScreen();
    }
    if (!session.onboardingComplete || session.instanceUrl == null) {
      return const InstanceSetupScreen();
    }
    return AppShell(
      key: ValueKey(
        '${session.activeAccountId ?? 'anon'}@${session.instanceUrl ?? ''}',
      ),
    );
  }
}

class _SplashScreen extends StatelessWidget {
  const _SplashScreen();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.colors.background,
      body: SafeArea(
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const RemmyWordmark(fontSize: 34),
              const SizedBox(height: 26),
              SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(
                  strokeWidth: 2.2,
                  color: context.colors.accent,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
