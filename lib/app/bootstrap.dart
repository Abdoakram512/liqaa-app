import 'package:firebase_core/firebase_core.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../firebase_options.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:rive/rive.dart' as rive;
import '../core/config/app_config.dart';
import 'dependency_injection/service_locator.dart';

Future<void> initDependencies() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Initialize App Configuration (synchronous, needed by networking)
  AppConfig.initialize();

  // These start-up steps are independent of each other, so they run
  // concurrently: cold start waits for the slowest one, not for their sum.
  await Future.wait<void>([
    EasyLocalization.ensureInitialized(),
    _initRiveRuntime(),
    _initFirebase(),
    SystemChrome.setPreferredOrientations([
      DeviceOrientation.portraitUp,
      DeviceOrientation.portraitDown,
    ]),
  ]);

  // Setup Dependency Injection (reads Firebase readiness, so it runs after)
  await setupServiceLocator();

  // Set system UI overlay style
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.dark,
      statusBarBrightness: Brightness.light,
      systemNavigationBarColor: Colors.white,
      systemNavigationBarIconBrightness: Brightness.dark,
    ),
  );
}

/// Initializes the RiveNative C++ runtime and renderer.
Future<void> _initRiveRuntime() async {
  try {
    await rive.RiveNative.init();
  } catch (e) {
    debugPrint('[Bootstrap] RiveNative initialization warning: $e');
  }
}

/// Explicit official options; unsupported platforms remain signed out.
Future<void> _initFirebase() async {
  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
    FirebaseFirestore.instance.settings = const Settings(
      persistenceEnabled: false,
    );
  } catch (_) {
    debugPrint('[Bootstrap] Firebase unavailable; authentication is disabled.');
  }
}
