enum NotificationPermissionStatus {
  notDetermined,
  denied,
  deniedPermanently,
  provisional,
  authorized;

  bool get canShowNotifications => this == authorized || this == provisional;
}
