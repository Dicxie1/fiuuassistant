enum NotificationOpenSource {
  remoteBackground('remote_background'),
  remoteTerminated('remote_terminated'),
  localNotification('local_notification');

  const NotificationOpenSource(this.value);
  final String value;
}
