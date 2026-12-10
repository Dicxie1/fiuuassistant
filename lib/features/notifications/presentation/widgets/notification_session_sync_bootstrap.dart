import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform, kIsWeb;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/notification_providers.dart';

class NotificationSessionSyncBootstrap extends ConsumerStatefulWidget {
  const NotificationSessionSyncBootstrap({required this.child, super.key});

  final Widget child;

  @override
  ConsumerState<NotificationSessionSyncBootstrap> createState() =>
      _NotificationSessionSyncBootstrapState();
}

class _NotificationSessionSyncBootstrapState
    extends ConsumerState<NotificationSessionSyncBootstrap> {
  @override
  void initState() {
    super.initState();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_supportsFirebaseMessaging) return;

      ref.read(notificationSessionSyncControllerProvider).start();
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

  @override
  Widget build(BuildContext context) {
    // Mantiene vivo el provider mientras la sesión pasó la validación del perfil.
    ref.watch(notificationSessionSyncControllerProvider);
    return widget.child;
  }
}
