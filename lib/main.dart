import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'dart:ui' as ui;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:audio_service/audio_service.dart' as audio_svc;
import 'app.dart';
import 'core/network/api_client.dart';
import 'core/storage/local_storage.dart';
import 'core/utils/notification_service.dart';
import 'core/utils/audio_handler.dart';
import 'core/services/locale_provider.dart';
import 'core/services/error_reporting_service.dart';
import 'core/constants/app_colors.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  FlutterError.onError = (details) {
    FlutterError.presentError(details);
    ErrorReportingService.instance.recordError(
      details.exception,
      details.stack,
      reason: details.summary.toString(),
    );
  };

  ui.PlatformDispatcher.instance.onError = (error, stack) {
    ErrorReportingService.instance.recordError(error, stack, fatal: true);
    return true;
  };

  ErrorWidget.builder = (details) {
    ErrorReportingService.instance.recordError(
      details.exception,
      details.stack,
      reason: 'Flutter ErrorWidget',
    );
    return Material(
      color: AppColors.navy,
      child: Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text(
            'عذراً، حدث خطأ غير متوقع',
            style: TextStyle(color: AppColors.error, fontSize: 16),
            textAlign: TextAlign.center,
          ),
        ),
      ),
    );
  };

  // Initialize fast local services before first frame
  try {
    ApiClient().init();
  } catch (e, stack) {
    debugPrint('ApiClient.init failed: $e');
    ErrorReportingService.instance
        .recordError(e, stack, reason: 'ApiClient.init failed');
  }

  try {
    if (!Platform.isAndroid && !Platform.isIOS) {
      final dir =
          Directory('${Platform.environment['HOME'] ?? '.'}/.ibrahim_app');
      if (!dir.existsSync()) dir.createSync(recursive: true);
      await LocalStorage.init(path: dir.path)
          .timeout(const Duration(seconds: 5));
    } else {
      await LocalStorage.init().timeout(const Duration(seconds: 5));
    }
  } catch (e, stack) {
    debugPrint('LocalStorage.init failed: $e');
    ErrorReportingService.instance
        .recordError(e, stack, reason: 'LocalStorage.init failed');
  }

  try {
    await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp])
        .timeout(const Duration(seconds: 2));
  } catch (e) {
    debugPrint('setPreferredOrientations failed: $e');
  }

  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.light,
  ));

  final container = ProviderContainer();
  try {
    await container
        .read(localeProvider.notifier)
        .load()
        .timeout(const Duration(seconds: 3));
  } catch (e, stack) {
    debugPrint('localeProvider.load failed: $e');
    ErrorReportingService.instance
        .recordError(e, stack, reason: 'localeProvider.load failed');
  }

  // معالج إشعار الوسائط قبل أول إطار حتى لا يبدأ أي تشغيل بدونه
  // (سباق كان يجعل أول تشغيل بلا تحكم في الإشعارات/شاشة القفل).
  if (Platform.isAndroid || Platform.isIOS) {
    try {
      await audio_svc.AudioService.init(
        builder: () => QuranAudioHandler(),
        config: const audio_svc.AudioServiceConfig(
          androidNotificationChannelId: 'com.ibrahim.islamic.ibrahim.audio',
          androidNotificationChannelName: 'مشغل القرآن',
          androidNotificationChannelDescription:
              'التحكم في تشغيل القرآن الكريم من شاشة القفل والإشعارات',
          // أثناء التشغيل لا يُمسح الإشعار؛ عند الإيقاف المؤقت تتوقف
          // الخدمة الأمامية فيصبح قابلًا للمسح مثل Spotify.
          androidNotificationOngoing: true,
          androidStopForegroundOnPause: true,
          androidNotificationClickStartsActivity: true,
          androidNotificationIcon: 'mipmap/launcher_icon',
          androidShowNotificationBadge: false,
          preloadArtwork: true,
        ),
      ).timeout(const Duration(seconds: 5));
    } catch (e, stack) {
      ErrorReportingService.instance
          .recordError(e, stack, reason: 'AudioService.init failed');
    }
  }

  runApp(
    UncontrolledProviderScope(
      container: container,
      child: const IbrahimApp(),
    ),
  );

  // Heavy network services deferred to after first frame
  WidgetsBinding.instance.addPostFrameCallback((_) async {
    await _initNetworkServices();
  });
}

Future<void> _initNetworkServices() async {
  if (Platform.isAndroid || Platform.isIOS) {
    try {
      await Firebase.initializeApp();
      ErrorReportingService.instance.init();
    } catch (e, stack) {
      ErrorReportingService.instance
          .recordError(e, stack, reason: 'Firebase.initializeApp failed');
    }
  }

  if (Platform.isAndroid || Platform.isIOS) {
    try {
      await NotificationService().init();
      NotificationService().scheduleAll();
    } catch (e, stack) {
      ErrorReportingService.instance
          .recordError(e, stack, reason: 'NotificationService.init failed');
    }
  }
}
