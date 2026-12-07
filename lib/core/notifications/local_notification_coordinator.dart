import 'dart:developer' as developer;

import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform, kIsWeb;
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

typedef LocalNotificationTapHandler =
    void Function(NotificationResponse response);

/// Owns the app-wide local notification plugin initialization and tap callback.
/// Feature handlers are selected by payload so they cannot overwrite each
/// other's plugin callback.
class LocalNotificationCoordinator {
  LocalNotificationCoordinator._({FlutterLocalNotificationsPlugin? plugin})
    : plugin = plugin ?? FlutterLocalNotificationsPlugin();

  static final LocalNotificationCoordinator instance =
      LocalNotificationCoordinator._();

  static const String emergencyPayload = 'emergency';

  final FlutterLocalNotificationsPlugin plugin;
  Future<bool>? _initialization;
  LocalNotificationTapHandler? _emergencyTapHandler;
  LocalNotificationTapHandler? _notificationTapHandler;
  final List<NotificationResponse> _pendingResponses = <NotificationResponse>[];

  void registerEmergencyTapHandler(LocalNotificationTapHandler handler) {
    _emergencyTapHandler = handler;
    _dispatchPendingResponses();
  }

  void registerNotificationTapHandler(LocalNotificationTapHandler handler) {
    _notificationTapHandler = handler;
    _dispatchPendingResponses();
  }

  void unregisterNotificationTapHandler() {
    _notificationTapHandler = null;
  }

  Future<bool> initialize() async {
    final existingInitialization = _initialization;
    if (existingInitialization != null) return existingInitialization;

    final initialization = _initializePlugin();
    _initialization = initialization;
    try {
      return await initialization;
    } catch (_) {
      if (identical(_initialization, initialization)) _initialization = null;
      rethrow;
    }
  }

  Future<void> requestEmergencySoundPermission() async {
    if (kIsWeb) return;

    if (defaultTargetPlatform == TargetPlatform.iOS) {
      await plugin
          .resolvePlatformSpecificImplementation<
            IOSFlutterLocalNotificationsPlugin
          >()
          ?.requestPermissions(sound: true, alert: false, badge: false);
    } else if (defaultTargetPlatform == TargetPlatform.macOS) {
      await plugin
          .resolvePlatformSpecificImplementation<
            MacOSFlutterLocalNotificationsPlugin
          >()
          ?.requestPermissions(sound: true, alert: false, badge: false);
    }
  }

  Future<void> createAndroidChannel(AndroidNotificationChannel channel) async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;

    final androidPlugin = plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    await androidPlugin?.createNotificationChannel(channel);
  }

  Future<bool> _initializePlugin() async {
    final settings = _initializationSettings();
    if (settings == null) return false;

    final initialized = await plugin.initialize(
      settings: settings,
      onDidReceiveNotificationResponse: _handleNotificationResponse,
    );
    if (initialized == false) return false;

    final launchDetails = await plugin.getNotificationAppLaunchDetails();
    final response = launchDetails?.notificationResponse;
    if (launchDetails?.didNotificationLaunchApp == true && response != null) {
      _dispatchResponse(response);
    }

    return true;
  }

  InitializationSettings? _initializationSettings() {
    if (kIsWeb) {
      return const InitializationSettings(web: WebInitializationSettings());
    }

    return switch (defaultTargetPlatform) {
      TargetPlatform.android => const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      ),
      TargetPlatform.iOS => const InitializationSettings(
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
          requestCriticalPermission: false,
        ),
      ),
      TargetPlatform.macOS => const InitializationSettings(
        macOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
          requestCriticalPermission: false,
        ),
      ),
      TargetPlatform.linux => const InitializationSettings(
        linux: LinuxInitializationSettings(
          defaultActionName: 'Open notification',
        ),
      ),
      _ => null,
    };
  }

  void _handleNotificationResponse(NotificationResponse response) {
    _dispatchResponse(response);
  }

  void _dispatchResponse(NotificationResponse response) {
    final handler = response.payload == emergencyPayload
        ? _emergencyTapHandler
        : _notificationTapHandler;

    if (handler == null) {
      if (_pendingResponses.length == 10) _pendingResponses.removeAt(0);
      _pendingResponses.add(response);
      return;
    }

    _invokeHandler(handler, response);
  }

  void _dispatchPendingResponses() {
    if (_pendingResponses.isEmpty) return;

    final pending = List<NotificationResponse>.of(_pendingResponses);
    _pendingResponses.clear();
    for (final response in pending) {
      final handler = response.payload == emergencyPayload
          ? _emergencyTapHandler
          : _notificationTapHandler;
      if (handler == null) {
        _pendingResponses.add(response);
      } else {
        _invokeHandler(handler, response);
      }
    }
  }

  void _invokeHandler(
    LocalNotificationTapHandler handler,
    NotificationResponse response,
  ) {
    try {
      handler(response);
    } catch (error, stackTrace) {
      developer.log(
        'No se pudo procesar el toque de una notificación local.',
        name: 'LocalNotificationCoordinator',
        error: error,
        stackTrace: stackTrace,
      );
    }
  }
}
