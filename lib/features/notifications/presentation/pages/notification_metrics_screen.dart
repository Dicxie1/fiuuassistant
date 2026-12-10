import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/entities/notification_metric_day.dart';
import '../../domain/entities/notification_metrics.dart';
import '../providers/notification_providers.dart';

class NotificationMetricsScreen extends ConsumerStatefulWidget {
  const NotificationMetricsScreen({super.key});

  @override
  ConsumerState<NotificationMetricsScreen> createState() =>
      _NotificationMetricsScreenState();
}

class _NotificationMetricsScreenState
    extends ConsumerState<NotificationMetricsScreen> {
  int _selectedDays = 7;

  @override
  Widget build(BuildContext context) {
    final metricsState = ref.watch(notificationMetricsProvider(_selectedDays));

    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Resumen de notificaciones',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.w600),
                ),
              ),
              DropdownButton<int>(
                value: _selectedDays,
                items: const [
                  DropdownMenuItem(value: 7, child: Text('Últimos 7 días')),
                  DropdownMenuItem(value: 30, child: Text('Últimos 30 días')),
                ],
                onChanged: (days) {
                  if (days == null) return;
                  setState(() => _selectedDays = days);
                },
              ),
              IconButton(
                tooltip: 'Actualizar métricas',
                onPressed: () {
                  ref.invalidate(notificationMetricsProvider(_selectedDays));
                },
                icon: const Icon(Icons.refresh),
              ),
            ],
          ),
          const Align(
            alignment: Alignment.centerLeft,
            child: Text(
              'Los envíos son notificaciones aceptadas por FCM. Las fechas '
              'corresponden al día local registrado para cada usuario. Los '
              'fallos y reintentos muestran el estado actual de cada trabajo.',
              style: TextStyle(color: Colors.black54),
            ),
          ),
          const SizedBox(height: 20),
          Expanded(
            child: metricsState.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (error, _) => _buildError(context, error),
              data: (metrics) => _buildMetrics(context, metrics),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMetrics(BuildContext context, NotificationMetrics metrics) {
    if (metrics.totalSent == 0 &&
        metrics.totalDelivered == 0 &&
        metrics.totalOpened == 0 &&
        metrics.totalFailed == 0 &&
        metrics.totalRetryable == 0 &&
        metrics.totalTimeout == 0) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.notifications_none, size: 52, color: Colors.grey[400]),
            const SizedBox(height: 12),
            const Text(
              'No hay métricas para este periodo',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 6),
            Text('Prueba con otro rango de fechas o vuelve más tarde.'),
          ],
        ),
      );
    }

    final typeEntries = metrics.byType.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 16,
            runSpacing: 16,
            children: [
              _MetricCard(
                title: 'Envíos aceptados por FCM',
                value: metrics.totalSent.toString(),
                icon: Icons.send_outlined,
              ),
              _MetricCard(
                title: 'Entregas confirmadas',
                value: metrics.totalDelivered.toString(),
                icon: Icons.mark_chat_read_outlined,
              ),
              _MetricCard(
                title: 'Tasa de entrega',
                value: '${(metrics.deliveryRate * 100).toStringAsFixed(1)}%',
                icon: Icons.check_circle_outline,
              ),
              _MetricCard(
                title: 'Aperturas únicas',
                value: metrics.totalOpened.toString(),
                icon: Icons.mark_email_read_outlined,
              ),
              _MetricCard(
                title: 'Aperturas / entregas',
                value: '${(metrics.displayRate * 100).toStringAsFixed(1)}%',
                icon: Icons.insights_outlined,
              ),
              _MetricCard(
                title: 'Timeouts de entrega',
                value: metrics.totalTimeout.toString(),
                icon: Icons.timer_off_outlined,
              ),
              _MetricCard(
                title: 'Fallos definitivos',
                value: metrics.totalFailed.toString(),
                icon: Icons.error_outline,
              ),
              _MetricCard(
                title: 'Pendientes de reintento',
                value: metrics.totalRetryable.toString(),
                icon: Icons.refresh_outlined,
              ),
            ],
          ),
          const SizedBox(height: 24),
          Text(
            'Motivos de fallo y reintento',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          _buildReasonBreakdown(
            context,
            title: 'Fallos definitivos',
            reasons: metrics.failedByReason,
            emptyMessage: 'No hay fallos definitivos en este periodo.',
          ),
          _buildReasonBreakdown(
            context,
            title: 'Timeouts de entrega',
            reasons: metrics.timeoutByReason,
            emptyMessage: 'No hay timeouts de entrega en este periodo.',
          ),
          _buildReasonBreakdown(
            context,
            title: 'Pendientes de reintento',
            reasons: metrics.retryableByReason,
            emptyMessage: 'No hay trabajos pendientes de reintento.',
          ),
          const SizedBox(height: 28),
          Text(
            'Envíos por tipo',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          if (typeEntries.isEmpty)
            const Text('No hay desglose por tipo para este periodo.')
          else
            ...typeEntries.map(
              (entry) => ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(_notificationTypeLabel(entry.key)),
                trailing: Text(
                  entry.value.toString(),
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
            ),
          const SizedBox(height: 20),
          Text(
            'Actividad diaria',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          ...metrics.daily.reversed.map(_buildDailyRow),
        ],
      ),
    );
  }

  Widget _buildDailyRow(NotificationMetricDay day) {
    final rate = day.sentCount == 0
        ? 0.0
        : (day.openCount / day.sentCount).clamp(0.0, 1.0).toDouble();

    return Card(
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 8),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              day.localDate,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(child: LinearProgressIndicator(value: rate)),
                const SizedBox(width: 12),
                Text(
                  '${day.deliveredCount} entregadas · ${day.openCount} aperturas / ${day.sentCount} envíos',
                ),
              ],
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 16,
              runSpacing: 4,
              children: [
                _DailyStatusCount(
                  icon: Icons.timer_off_outlined,
                  label: 'Timeouts',
                  count: day.timeoutCount,
                ),
                _DailyStatusCount(
                  icon: Icons.error_outline,
                  label: 'Fallidos',
                  count: day.failedCount,
                ),
                _DailyStatusCount(
                  icon: Icons.refresh_outlined,
                  label: 'Reintentables',
                  count: day.retryableCount,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildReasonBreakdown(
    BuildContext context, {
    required String title,
    required Map<String, int> reasons,
    required String emptyMessage,
  }) {
    final entries = reasons.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Text(title, style: Theme.of(context).textTheme.titleSmall),
        ),
        if (entries.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Text(emptyMessage),
          )
        else
          ...entries.map(
            (entry) => ListTile(
              contentPadding: EdgeInsets.zero,
              dense: true,
              title: Text(_reasonLabel(entry.key)),
              subtitle: Text(entry.key),
              trailing: Text(
                entry.value.toString(),
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildError(BuildContext context, Object error) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.error_outline, size: 48, color: Colors.redAccent),
          const SizedBox(height: 12),
          Text(_errorMessage(error)),
          const SizedBox(height: 8),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: () {
              ref.invalidate(notificationMetricsProvider(_selectedDays));
            },
            icon: const Icon(Icons.refresh),
            label: const Text('Reintentar'),
          ),
        ],
      ),
    );
  }

  String _errorMessage(Object error) {
    if (error is FirebaseFunctionsException) {
      return switch (error.code) {
        'unauthenticated' => 'Inicia sesión para consultar las métricas.',
        'permission-denied' =>
          'Esta sección está disponible solo para administradores activos.',
        'resource-exhausted' =>
          'Hay demasiados registros para ese periodo. Reduce el rango.',
        _ => error.message ?? 'No se pudieron cargar las métricas.',
      };
    }

    return 'No se pudieron cargar las métricas. Intenta de nuevo.';
  }

  String _notificationTypeLabel(String type) => switch (type) {
    'mood_reminder' => 'Recordatorio de estado emocional',
    'mission_reminder' => 'Recordatorio de misión',
    'wellness_recommendation' => 'Recomendación de bienestar',
    _ => type,
  };

  String _reasonLabel(String reason) => switch (reason) {
    'max_attempts_exceeded' => 'Se agotaron los intentos',
    'fcm_temporary_failure' => 'Fallo temporal de FCM',
    'processing_error' => 'Error al procesar el trabajo',
    'local_display_failed' => 'Error al mostrar la notificación en el dispositivo',
    'device_no_ack' => 'Sin confirmación de recepción del dispositivo',
    'no_valid_devices' => 'Sin dispositivos válidos',
    'unknown' => 'Sin código de motivo',
    _ => reason.replaceAll('_', ' '),
  };
}

class _DailyStatusCount extends StatelessWidget {
  const _DailyStatusCount({
    required this.icon,
    required this.label,
    required this.count,
  });

  final IconData icon;
  final String label;
  final int count;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 16),
        const SizedBox(width: 4),
        Text('$label: $count'),
      ],
    );
  }
}

class _MetricCard extends StatelessWidget {
  const _MetricCard({
    required this.title,
    required this.value,
    required this.icon,
  });

  final String title;
  final String value;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 240,
      child: Card(
        elevation: 0,
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, color: Theme.of(context).colorScheme.primary),
              const SizedBox(height: 12),
              Text(title, style: Theme.of(context).textTheme.bodyMedium),
              const SizedBox(height: 4),
              Text(
                value,
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
