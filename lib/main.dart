import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:fiuuassistant/features/emergency_mode/presentation/screens/emergency_mode_screen.dart';
import 'package:fiuuassistant/screen/navigation_shell_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show kDebugMode, kIsWeb;
import 'package:flutter_foreground_task/flutter_foreground_task.dart';
import 'package:flutter_native_splash/flutter_native_splash.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:fiuuassistant/features/admin/presentation/widgets/web_auth_gate.dart';
import 'package:fiuuassistant/features/admin/presentation/pages/admin_dashboard.dart';
import 'package:fiuuassistant/features/admin_users/presentation/pages/reset_password_screen.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'firebase_options.dart';
import 'package:fiuuassistant/features/emergency_mode/services/emergency_service.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:fiuuassistant/services/sync_service.dart';
import 'package:fiuuassistant/services/auth_profile_bootstrap_gate.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:fiuuassistant/features/emergency_mode/services/emergency_alert_service.dart';
import 'package:fiuuassistant/features/emergency_mode/services/audio_service.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  debugPrint('🚀 Iniciando Fiuu Assistant...');
  // Forzar inicialización temprana de SharedPreferences
  // Esto es crítico para evitar errores "No instance with no name has been registered"
  try {
    await SharedPreferences.getInstance();
    debugPrint('✅ SharedPreferences inicializado con éxito');
    // Forzar que se mantenga la instancia
    // Esto previene problemas de inicialización tardía
    await dotenv.load(fileName: "env");
    debugPrint('========== ENV DIAGNOSTIC ==========');

    debugPrint('Initialized: ${dotenv.isInitialized}');

    debugPrint('Available variables: ${dotenv.env.keys.toList()}');

    debugPrint(
      'FIREBASE_WEB_API_KEY exists: '
      '${dotenv.isEveryDefined(['FIREBASE_WEB_API_KEY'])}',
    );

    debugPrint('===================================');
    debugPrint('✅ Variables de entorno cargadas con éxito');
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
    debugPrint('✅ Variables de entorno cargadas con éxito');
    //await _configureFirebaseEmulators();
  } catch (error, stackTrace) {
    debugPrint('⚠️ Error inicializando SharedPreferences: $error');
    debugPrintStack(stackTrace: stackTrace);
    runApp(StartupErrorScreen(error: error));
    return;
  }
  // Inicializar servicios SOLO para móvil (Android/iOS) - no compatible con web
  if (!kIsWeb) {
    await _initializeMobileServices();
  } else {
    debugPrint('Ejecutando Fiuu Assistant en Web');
  }
  runApp(const MainApp());

  WidgetsBinding.instance.addPostFrameCallback((_) {
    unawaited(_syncInitialData());
  });
}

Future<void> _configureFirebaseEmulators() async {
  if (!kDebugMode) return;
  const host = "localhost";
  FirebaseAuth.instance.useAuthEmulator(host, 9099);
  FirebaseFirestore.instance.useFirestoreEmulator(host, 8080);
  FirebaseFunctions.instanceFor(
    region: 'us-central1',
  ).useFunctionsEmulator(host, 5001);
  debugPrint("Firebase contectado a los emuladores locales");
}

Future<void> _initializeMobileServices() async {
  try {
    FlutterForegroundTask.initCommunicationPort();
    debugPrint('✅ Comunicación del servicio inicializada');
  } catch (error, stackTrace) {
    debugPrint('⚠️ Error inicializando comunicación del servicio: $error');
    debugPrintStack(stackTrace: stackTrace);
  }
  try {
    await AudioService.initialize();
  } catch (error, stackTrace) {
    debugPrint('❌ Error inicializando AudioService: $error');
    debugPrintStack(stackTrace: stackTrace);
  }
  try {
    FlutterForegroundTask.init(
      androidNotificationOptions: AndroidNotificationOptions(
        channelId: 'emergency_service_channel',
        channelName: 'Fiuu Assistant Emergency',
        channelDescription: 'Background service for emergency shake detection',
        channelImportance: NotificationChannelImportance.LOW,
        priority: NotificationPriority.LOW,
      ),
      iosNotificationOptions: const IOSNotificationOptions(
        showNotification: true,
        playSound: false,
      ),
      foregroundTaskOptions: ForegroundTaskOptions(
        eventAction: ForegroundTaskEventAction.nothing(),
        allowWakeLock: true,
        allowWifiLock: true,
        allowAutoRestart: true,
        stopWithTask: false,
        autoRunOnBoot: false,
        autoRunOnMyPackageReplaced: false,
      ),
    );
    FirebaseFirestore.instance.settings = const Settings(
      persistenceEnabled: true,
      cacheSizeBytes: Settings.CACHE_SIZE_UNLIMITED,
    );
  } catch (error, stackTrace) {
    debugPrint('❌ Error inicializando FlutterForegroundTask: $error');
    debugPrintStack(stackTrace: stackTrace);
  }
  try {
    FirebaseFirestore.instance.settings = const Settings(
      persistenceEnabled: true,
      cacheSizeBytes: Settings.CACHE_SIZE_UNLIMITED,
    );
    debugPrint('✅ Firestore configurado con éxito');
  } catch (error, stackTrace) {
    debugPrint('❌ Error configurando Firestore: $error');
    debugPrintStack(stackTrace: stackTrace);
  }
}

Future<void> _syncInitialData() async {
  try {
    final user = FirebaseAuth.instance.currentUser;
    if (user != null) {
      debugPrint('🔄 Iniciando sincronización...');
      await SyncService().syncAllUserData();
      debugPrint('✅ Sincronización completada');
    } else {
      debugPrint('ℹ️ No hay usuario autenticado para sincronizar');
    }
  } catch (error, stackTrace) {
    debugPrint('⚠️ Error durante la sincronización: $error');
    debugPrintStack(stackTrace: stackTrace);
  }
}

class MainApp extends StatefulWidget {
  const MainApp({super.key});
  @override
  State<MainApp> createState() => _MainApp();
}

class _MainApp extends State<MainApp> with WidgetsBindingObserver {
  final GlobalKey<NavigatorState> _navigatorKey = GlobalKey<NavigatorState>();
  bool _waitingForSettings = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      // En web no se crea NavigationShellScreen, así que quitamos aquí
      // la pantalla splash después del primer frame de Flutter.
      if (kIsWeb) {
        FlutterNativeSplash.remove();
      }
      unawaited(_initializeEmergencySystem());
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && _waitingForSettings) {
      _waitingForSettings = false;
      unawaited(_initializeEmergencySystem());
    }
  }

  Future<void> _initializeEmergencySystem() async {
    try {
      await _checkPendingEmergency();
      if (kIsWeb) return;
      await EmergencyService.requestEmergencyPermissions();
      final locationReady =
          await EmergencyAlertService.requestBackgroundLocationPermission();
      if (!locationReady) {
        if (!mounted) return;
        final context = _navigatorKey.currentContext;
        if (context == null) return;
        await showDialog<void>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            title: const Text('Permiso de ubicación necesario'),
            content: const Text(
              'Para enviar tu ubicación al contacto de emergencia cuando la '
              'app esté en segundo plano, permite el acceso a la ubicación '
              'en los ajustes de la aplicación.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(),
                child: const Text('Cerrar'),
              ),
              FilledButton(
                onPressed: () async {
                  Navigator.of(dialogContext).pop();
                  _waitingForSettings = true;
                  final opened = await openAppSettings();
                  if (!opened) _waitingForSettings = false;
                },
                child: const Text('Abrir ajustes'),
              ),
            ],
          ),
        );
        return;
      }
      await EmergencyService.startIfEnabled(_navigatorKey);
    } catch (error, stackTrace) {
      debugPrint('Error inicializando emergencias: $error');
      debugPrintStack(stackTrace: stackTrace);
    }
  }

  Future<void> _checkPendingEmergency() async {
    try {
      // Esperar a que SharedPreferences esté listo
      // Usar un timeout para evitar bloqueo infinito
      final prefs = await SharedPreferences.getInstance();
      final bool isEmergency =
          prefs.getBool(EmergencyService.pendingEmergencyKey) ?? false;

      if (!isEmergency) {
        debugPrint('✅ No existen emergencias pendientes');
        return;
      }
      final timestamp = prefs.getInt(
        EmergencyService.pendingEmergencyTimestampKey,
      );
      final bool isRecent =
          timestamp != null &&
          DateTime.now().difference(
                DateTime.fromMillisecondsSinceEpoch(timestamp),
              ) <=
              const Duration(minutes: 2);

      // Limpiar siempre el estado para evitar ciclos.
      await prefs.setBool(EmergencyService.pendingEmergencyKey, false);
      await prefs.remove(EmergencyService.pendingEmergencyTimestampKey);

      if (!isRecent) {
        debugPrint('⚠️ Emergencia antigua descartada');
        return;
      }

      debugPrint('🚨 Recuperando emergencia pendiente');

      await Future.delayed(const Duration(milliseconds: 500));

      if (!mounted) return;

      _navigatorKey.currentState?.pushNamed('/emergency');
    } catch (e) {
      debugPrint('⚠️ Error al verificar emergencia pendiente: $e');
      return;
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    EmergencyService.stop();
    AudioService.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ProviderScope(
      child: MaterialApp(
        navigatorKey: _navigatorKey,
        debugShowCheckedModeBanner: false,
        title: 'Fiuu Assistant',
        initialRoute: '/',
        routes: {
          '/': (context) => MainWrapper(),
          '/emergency': (context) => EmergencyModeScreen(),
        },
      ),
    );
  }
}

class MainWrapper extends StatelessWidget {
  const MainWrapper({super.key});
  @override
  Widget build(BuildContext context) {
    if (kIsWeb && Uri.base.path.endsWith('/reset-password')) {
      return ResetPasswordScreen(
        actionCode: Uri.base.queryParameters['oobCode'],
      );
    }

    return AuthProfileBootstrapGate(
      child: kIsWeb
          ? const WebAuthGate(child: AdminDashboard())
          : const NavigationShellScreen(),
    );
  }
}

class StartupErrorScreen extends StatelessWidget {
  final Object error;
  const StartupErrorScreen({super.key, required this.error});
  @override
  Widget build(BuildContext contetx) {
    return MaterialApp(
      home: Scaffold(
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text(
              'Error al iniciar la aplicación:\n$error',
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.red),
            ),
          ),
        ),
      ),
    );
  }
}
