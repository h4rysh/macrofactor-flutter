import 'dart:async';
import 'dart:developer' as developer;
import 'dart:io';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sique/data/local/app_database.dart';
import 'package:sique/data/services/crashlytics_telemetry.dart';
import 'package:sique/domain/constants/app_metadata.dart';
import 'package:sique/presentation/providers/app_providers.dart';
import 'package:sique/presentation/screens/onboarding/onboarding_coordinator.dart';
import 'package:sique/presentation/theme/app_theme.dart';
import 'package:sique/presentation/widgets/sique_lottie.dart';
import 'package:sique/presentation/widgets/sique_sheet_depth_host.dart';
import 'package:sique/presentation/widgets/sique_theme_wipe.dart';

void _configureGlobalErrorBoundaries({bool enableCrashlytics = false}) {
  FlutterError.onError = (FlutterErrorDetails details) {
    developer.log(
      'Unhandled Flutter framework error',
      name: 'FlutterError',
      error: details.exception,
      stackTrace: details.stack,
    );
    if (enableCrashlytics && !kDebugMode && Firebase.apps.isNotEmpty) {
      unawaited(FirebaseCrashlytics.instance.recordFlutterFatalError(details));
    }
    if (kDebugMode) {
      FlutterError.presentError(details);
    }
  };

  PlatformDispatcher.instance.onError = (Object error, StackTrace stack) {
    developer.log(
      'Unhandled platform/async error',
      name: 'PlatformDispatcher',
      error: error,
      stackTrace: stack,
    );
    if (enableCrashlytics && !kDebugMode && Firebase.apps.isNotEmpty) {
      unawaited(
        FirebaseCrashlytics.instance.recordError(error, stack, fatal: true),
      );
    }
    return true;
  };

  ErrorWidget.builder = (FlutterErrorDetails details) {
    final isLight =
        WidgetsBinding.instance.platformDispatcher.platformBrightness ==
        Brightness.light;
    final sc = isLight ? SiqueColors.light : SiqueColors.dark;
    return Directionality(
      textDirection: TextDirection.ltr,
      child: Material(
        color: sc.background,
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: sc.cardSurface,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: sc.cardBorder),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.info_outline_rounded,
                    color: sc.textSecondary,
                    size: 28,
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'Something went wrong displaying this section.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: sc.textPrimary,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  };
}

Future<void> _sweepStaleExportTempFiles() async {
  try {
    final tempDir = await getTemporaryDirectory();
    final exportDir = Directory(p.join(tempDir.path, 'sique_exports'));
    if (await exportDir.exists()) {
      await exportDir.delete(recursive: true);
    }
  } catch (e, st) {
    developer.log(
      'Stale export sweep skipped',
      name: 'Startup',
      error: e,
      stackTrace: st,
    );
  }
}

Future<AppDatabase?> _openDatabase(void Function(Object error)? onError) async {
  try {
    return await AppDatabase.open();
  } catch (e, st) {
    onError?.call(e);
    developer.log(
      'AppDatabase.open failed during application startup; surfacing error UI',
      name: 'Startup',
      error: e,
      stackTrace: st,
    );
    return null;
  }
}

final class _SiqueProviderObserver extends ProviderObserver {
  const _SiqueProviderObserver();

  @override
  void providerDidFail(
    ProviderObserverContext context,
    Object error,
    StackTrace stackTrace,
  ) {
    final providerName =
        context.provider.name ?? context.provider.runtimeType.toString();
    developer.log(
      'Provider $providerName failed',
      name: 'ProviderObserver',
      error: error,
      stackTrace: stackTrace,
    );
    if (!kDebugMode && Firebase.apps.isNotEmpty) {
      FirebaseCrashlytics.instance.recordError(
        error,
        stackTrace,
        reason: 'providerDidFail:$providerName',
        fatal: false,
      );
    }
  }
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  _configureGlobalErrorBoundaries();
  unawaited(_sweepStaleExportTempFiles());

  Future<void> initializeFirebase() async {
    try {
      await Firebase.initializeApp();
      if (Firebase.apps.isNotEmpty) {
        await FirebaseCrashlytics.instance.setCrashlyticsCollectionEnabled(
          !kDebugMode,
        );
        if (!kDebugMode) {
          _configureGlobalErrorBoundaries(enableCrashlytics: true);
          await CrashlyticsTelemetry.setContextKeys(
            appVersion: AppMetadata.version,
          );
        }
      }
    } catch (e, st) {
      developer.log(
        'Firebase.initializeApp skipped or failed; continuing with local fallback',
        name: 'Startup',
        error: e,
        stackTrace: st,
      );
    }
  }

  // Android 15 & modern mobile edge-to-edge system UI configuration
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
      statusBarBrightness: Brightness.dark,
      systemNavigationBarColor: Colors.transparent,
      systemNavigationBarIconBrightness: Brightness.light,
      systemNavigationBarDividerColor: Colors.transparent,
      systemNavigationBarContrastEnforced: false,
      systemStatusBarContrastEnforced: false,
    ),
  );

  Object? startupError;

  // Startup try/catch guard for AppDatabase.open() run concurrently with Firebase init (PERF-03)
  final startupResults = await Future.wait<Object?>([
    initializeFirebase(),
    _openDatabase((e) => startupError = e),
  ]);
  final db = startupResults[1] as AppDatabase?;

  // Safe error UI fallback when database fails fatally
  if (db == null) {
    if (startupError != null) {
      CrashlyticsTelemetry.recordNonFatal(
        startupError!,
        StackTrace.current,
        reason: 'startup_database_open_failed',
        keys: const {'storage_mode': 'unavailable'},
      );
    }
    runApp(
      DatabaseErrorFallbackApp(
        error: startupError,
        onRetry: () async {
          Object? retryError;
          final retryDb = await _openDatabase((e) => retryError = e);
          if (retryDb != null) {
            runApp(
              ProviderScope(
                observers: const [_SiqueProviderObserver()],
                overrides: [databaseProvider.overrideWithValue(retryDb)],
                child: SiqueApp(isVolatileStorage: retryDb.isInMemory),
              ),
            );
            return true;
          }
          developer.log(
            'Database retry failed',
            name: 'Startup',
            error: retryError,
          );
          return false;
        },
      ),
    );
    return;
  }

  unawaited(
    CrashlyticsTelemetry.setContextKeys(
      appVersion: AppMetadata.version,
      storageMode: db.isInMemory ? 'volatile_memory' : 'sqlite_disk',
    ),
  );
  if (db.isInMemory) {
    CrashlyticsTelemetry.logBreadcrumb('startup:volatile_storage_fallback');
  }
  runApp(
    ProviderScope(
      observers: const [_SiqueProviderObserver()],
      overrides: [databaseProvider.overrideWithValue(db)],
      child: SiqueApp(isVolatileStorage: db.isInMemory),
    ),
  );
}

/// Safe error UI fallback screen for fatal database opening failures (ISS-8-01).
class DatabaseErrorFallbackApp extends StatefulWidget {
  const DatabaseErrorFallbackApp({super.key, this.error, this.onRetry});

  final Object? error;
  final Future<bool> Function()? onRetry;

  @override
  State<DatabaseErrorFallbackApp> createState() =>
      _DatabaseErrorFallbackAppState();
}

class _DatabaseErrorFallbackAppState extends State<DatabaseErrorFallbackApp> {
  bool _isRetrying = false;

  Future<void> _handleRetry() async {
    if (_isRetrying || widget.onRetry == null) return;
    setState(() => _isRetrying = true);
    final succeeded = await widget.onRetry!();
    if (!succeeded && mounted) {
      setState(() => _isRetrying = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      restorationScopeId: 'sique_error_root',
      title: 'Sique',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      home: Builder(
        builder: (context) => Scaffold(
          backgroundColor: context.sc.background,
          body: SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
              child: Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.warning_amber_rounded,
                      size: 64,
                      color: context.sc.calories,
                    ),
                    const SizedBox(height: 20),
                    Text(
                      'Storage Initialization Error',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                        color: context.sc.textPrimary,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Sique could not open local device storage safely. Your existing data is protected.',
                      style: TextStyle(
                        fontSize: 14,
                        color: context.sc.textSecondary,
                        height: 1.4,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    if (widget.error != null && kDebugMode) ...[
                      const SizedBox(height: 16),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: context.sc.cardSurface,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: context.sc.cardBorder),
                        ),
                        child: Text(
                          widget.error.toString(),
                          style: TextStyle(
                            fontSize: 12,
                            fontFamily: 'monospace',
                            color: context.sc.textMuted,
                          ),
                          maxLines: 4,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                    const SizedBox(height: 28),
                    if (widget.onRetry != null)
                      ElevatedButton.icon(
                        onPressed: _isRetrying ? null : _handleRetry,
                        icon: const Icon(Icons.refresh_rounded, size: 18),
                        label: Text(
                          _isRetrying ? 'Retrying...' : 'Retry Startup',
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: context.sc.buttonBackground,
                          foregroundColor: context.sc.buttonText,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 24,
                            vertical: 12,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Sique Root Application.
class SiqueApp extends ConsumerStatefulWidget {
  const SiqueApp({super.key, this.isVolatileStorage = false});

  final bool isVolatileStorage;

  @override
  ConsumerState<SiqueApp> createState() => _SiqueAppState();
}

class _SiqueAppState extends ConsumerState<SiqueApp> {
  final SiqueSheetDepthController _depthController =
      SiqueSheetDepthController();
  bool _bannerDismissed = false;

  @override
  void initState() {
    super.initState();
    unawaited(SiqueLottie.preloadAll());
    unawaited(ref.read(notificationServiceProvider).initialize());
  }

  @override
  void dispose() {
    _depthController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final themeMode = ref.watch(themeModeProvider);
    ref.listen<ThemeMode>(themeModeProvider, (_, next) {
      unawaited(CrashlyticsTelemetry.setContextKeys(themeMode: next.name));
    });
    // Keep AppSounds.enabled & AppHaptics.enabled synced from SQLite.
    ref.watch(soundEffectsEnabledProvider);
    ref.watch(hapticsEnabledProvider);
    return SiqueThemeWipeHost(
      child: SiqueSheetDepthScope(
        controller: _depthController,
        child: MaterialApp(
          restorationScopeId: 'sique_app_root', // ISS-8-02
          title: 'Sique',
          debugShowCheckedModeBanner: false,
          theme: AppTheme.lightTheme,
          darkTheme: AppTheme.darkTheme,
          themeMode: themeMode,
          localizationsDelegates: const [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          supportedLocales: const [
            Locale('en', 'IN'),
            Locale('en', 'US'),
            Locale('en', 'GB'),
          ],
          builder: (context, child) {
            final isDark = Theme.of(context).brightness == Brightness.dark;
            final overlayStyle = SystemUiOverlayStyle(
              statusBarColor: Colors.transparent,
              statusBarIconBrightness: isDark
                  ? Brightness.light
                  : Brightness.dark,
              statusBarBrightness: isDark ? Brightness.dark : Brightness.light,
              systemNavigationBarColor: Colors.transparent,
              systemNavigationBarIconBrightness: isDark
                  ? Brightness.light
                  : Brightness.dark,
              systemNavigationBarDividerColor: Colors.transparent,
              systemNavigationBarContrastEnforced: false,
            );
            final content = AnnotatedRegion<SystemUiOverlayStyle>(
              value: overlayStyle,
              child: MediaQuery.withClampedTextScaling(
                minScaleFactor: 1.0,
                maxScaleFactor: 2.0,
                child: child!,
              ),
            );
            if (!widget.isVolatileStorage || _bannerDismissed) {
              return content;
            }
            return Column(
              children: [
                Material(
                  color: context.sc.warning,
                  child: SafeArea(
                    bottom: false,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.warning_amber_rounded,
                            size: 16,
                            color: context.sc.background,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Temporary storage active: logs will not persist after closing Sique.',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: context.sc.background,
                              ),
                            ),
                          ),
                          IconButton(
                            tooltip: 'Dismiss storage warning',
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints(
                              minWidth: 48,
                              minHeight: 48,
                            ),
                            icon: Icon(
                              Icons.close_rounded,
                              size: 18,
                              color: context.sc.background,
                            ),
                            onPressed: () =>
                                setState(() => _bannerDismissed = true),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                Expanded(child: content),
              ],
            );
          },
          home: const OnboardingCoordinator(),
        ),
      ),
    );
  }
}
