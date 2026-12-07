import 'dart:async';

import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform, kIsWeb;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/notification_providers.dart';

class NotificationReceptionBootstrap extends ConsumerStatefulWidget {
  const NotificationReceptionBootstrap({required this.child, super.key});

  final Widget child;

  @override
  ConsumerState<NotificationReceptionBootstrap> createState() =>
      _NotificationReceptionBootstrapState();
}

class _NotificationReceptionBootstrapState
    extends ConsumerState<NotificationReceptionBootstrap> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _supportsFirebaseMessaging) {
        unawaited(_startReception());
      }
    });
  }

  bool get _supportsFirebaseMessaging =>
      kIsWeb ||
      switch (defaultTargetPlatform) {
        TargetPlatform.android ||
        TargetPlatform.iOS ||
        TargetPlatform.macOS => true,
        _ => false,
      };

  Future<void> _startReception() async {
    try {
      await ref.read(notificationReceptionControllerProvider).start();
    } catch (error, stackTrace) {
      debugPrint('No se pudo iniciar la recepción de notificaciones: $error');
      debugPrintStack(stackTrace: stackTrace);
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
