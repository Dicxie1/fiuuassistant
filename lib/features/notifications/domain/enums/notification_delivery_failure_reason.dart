/// Motivos normalizados para fallos de entrega reportados por el cliente.
enum NotificationDeliveryFailureReason {
  localDisplayFailed('local_display_failed');

  const NotificationDeliveryFailureReason(this.value);

  final String value;
}
