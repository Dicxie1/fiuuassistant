import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/entities/notification_message.dart';
import '../providers/notification_providers.dart';

class NotificationNavigationReady extends ConsumerStatefulWidget {
  const NotificationNavigationReady({
    required this.onNotificationOpened,
    required this.child,
    super.key,
  });

  final void Function(NotificationMessage message) onNotificationOpened;
  final Widget child;

  @override
  ConsumerState<NotificationNavigationReady> createState() =>
      _NotificationNavigationReadyState();
}

class _NotificationNavigationReadyState
    extends ConsumerState<NotificationNavigationReady> {
  late final _controller = ref.read(notificationReceptionControllerProvider);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _registerNavigationHandler();
    });
  }

  @override
  void didUpdateWidget(covariant NotificationNavigationReady oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.onNotificationOpened != widget.onNotificationOpened) {
      _registerNavigationHandler();
    }
  }

  void _registerNavigationHandler() {
    _controller.setNavigationHandler(widget.onNotificationOpened);
  }

  @override
  void dispose() {
    _controller.clearNavigationHandler();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
