import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/entities/notification_preferences.dart';
import '../../domain/enums/notification_device_sync_result.dart';
import '../../domain/enums/notification_permission_status.dart';
import '../../domain/enums/notification_schedule_mode.dart';
import '../providers/notification_providers.dart';

class NotificationPreferencesScreen extends ConsumerStatefulWidget {
  const NotificationPreferencesScreen({super.key});

  @override
  ConsumerState<NotificationPreferencesScreen> createState() =>
      _NotificationPreferencesScreenState();
}

class _NotificationPreferencesScreenState
    extends ConsumerState<NotificationPreferencesScreen> {
  static const Color _accentColor = Color(0xFF58A6A6);

  NotificationPreferences? _draft;
  bool _isSaving = false;
  bool _isRequestingPermission = false;

  @override
  Widget build(BuildContext context) {
    final preferencesState = ref.watch(notificationPreferencesProvider);
    final permissionState = ref.watch(notificationPermissionStatusProvider);

    return Scaffold(
      backgroundColor: const Color(0xFFF5F7F7),
      appBar: AppBar(
        title: const Text('Preferencias de notificaciones'),
        backgroundColor: _accentColor,
        foregroundColor: Colors.white,
      ),
      body: preferencesState.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => _buildLoadError(),
        data: (savedPreferences) {
          final preferences = _draft ?? savedPreferences;
          final hasChanges = !_samePreferences(savedPreferences, preferences);

          return SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 760),
                child: Column(
                  children: [
                    Expanded(
                      child: ListView(
                        padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                        children: [
                          _buildPermissionCard(permissionState),
                          const SizedBox(height: 12),
                          _buildGeneralSettings(savedPreferences, preferences),
                          const SizedBox(height: 12),
                          _buildScheduleSettings(savedPreferences, preferences),
                          const SizedBox(height: 12),
                          _buildQuietHoursSettings(
                            savedPreferences,
                            preferences,
                          ),
                          const SizedBox(height: 12),
                          _buildDailyLimitSettings(
                            savedPreferences,
                            preferences,
                          ),
                        ],
                      ),
                    ),
                    _buildSaveBar(savedPreferences, preferences, hasChanges),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildLoadError() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.cloud_off_outlined, size: 42),
            const SizedBox(height: 12),
            const Text(
              'No se pudieron cargar las preferencias.',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: () => ref.invalidate(notificationPreferencesProvider),
              icon: const Icon(Icons.refresh),
              label: const Text('Intentar de nuevo'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPermissionCard(
    AsyncValue<NotificationPermissionStatus> permissionState,
  ) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: permissionState.when(
          loading: () => const ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text('Permiso del dispositivo'),
            subtitle: Text('Consultando el permiso…'),
            trailing: SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
          ),
          error: (_, _) => const ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(Icons.info_outline),
            title: Text('Permiso del dispositivo'),
            subtitle: Text('No se pudo consultar el permiso.'),
          ),
          data: (status) => ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(
              status.canShowNotifications
                  ? Icons.notifications_active_outlined
                  : Icons.notifications_off_outlined,
              color: status.canShowNotifications ? _accentColor : null,
            ),
            title: const Text('Permiso del dispositivo'),
            subtitle: Text(_permissionDescription(status)),
          ),
        ),
      ),
    );
  }

  Widget _buildGeneralSettings(
    NotificationPreferences saved,
    NotificationPreferences preferences,
  ) {
    return Card(
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          SwitchListTile.adaptive(
            title: const Text('Permitir notificaciones'),
            subtitle: const Text(
              'Activa o pausa las notificaciones en este dispositivo.',
            ),
            value: preferences.enabled,
            activeTrackColor: _accentColor,
            onChanged: _isSaving || _isRequestingPermission
                ? null
                : (enabled) {
                    if (enabled) {
                      _requestPermissionAndEnable(saved, preferences);
                    } else {
                      _setDraft(saved, preferences.copyWith(enabled: false));
                    }
                  },
          ),
          const Divider(height: 1),
          _buildCategorySwitch(
            saved,
            preferences,
            title: 'Recordatorios de estado de ánimo',
            subtitle: 'Recibe recordatorios para registrar cómo te sientes.',
            value: preferences.moodReminders,
            onChanged: (value) => preferences.copyWith(moodReminders: value),
          ),
          _buildCategorySwitch(
            saved,
            preferences,
            title: 'Recordatorios de misiones',
            subtitle: 'Recuerda completar tus actividades diarias.',
            value: preferences.missionReminders,
            onChanged: (value) => preferences.copyWith(missionReminders: value),
          ),
          _buildCategorySwitch(
            saved,
            preferences,
            title: 'Recomendaciones de bienestar',
            subtitle: 'Recibe sugerencias para apoyar tu bienestar.',
            value: preferences.wellnessRecommendations,
            onChanged: (value) =>
                preferences.copyWith(wellnessRecommendations: value),
          ),
        ],
      ),
    );
  }

  Widget _buildCategorySwitch(
    NotificationPreferences saved,
    NotificationPreferences preferences, {
    required String title,
    required String subtitle,
    required bool value,
    required NotificationPreferences Function(bool value) onChanged,
  }) {
    return SwitchListTile.adaptive(
      title: Text(title),
      subtitle: Text(subtitle),
      value: value,
      activeTrackColor: _accentColor,
      onChanged: !preferences.enabled || _isSaving
          ? null
          : (newValue) => _setDraft(saved, onChanged(newValue)),
    );
  }

  Widget _buildScheduleSettings(
    NotificationPreferences saved,
    NotificationPreferences preferences,
  ) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Horario', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            const Text('Elige cómo quieres recibir tus recordatorios.'),
            const SizedBox(height: 12),
            DropdownButton<NotificationScheduleMode>(
              value: preferences.scheduleMode,
              isExpanded: true,
              items: NotificationScheduleMode.values
                  .map(
                    (mode) => DropdownMenuItem(
                      value: mode,
                      child: Text(_scheduleModeLabel(mode)),
                    ),
                  )
                  .toList(),
              onChanged: !preferences.enabled || _isSaving
                  ? null
                  : (mode) {
                      if (mode != null) {
                        _setDraft(
                          saved,
                          preferences.copyWith(scheduleMode: mode),
                        );
                      }
                    },
            ),
            const Divider(height: 24),
            _buildTimeTile(
              title: 'Horario de la mañana',
              value: preferences.morningTime,
              enabled: preferences.enabled && !_isSaving,
              onSelected: (time) =>
                  _setDraft(saved, preferences.copyWith(morningTime: time)),
            ),
            _buildTimeTile(
              title: 'Horario de la tarde',
              value: preferences.afternoonTime,
              enabled: preferences.enabled && !_isSaving,
              onSelected: (time) =>
                  _setDraft(saved, preferences.copyWith(afternoonTime: time)),
            ),
            const SizedBox(height: 8),
            InputDecorator(
              decoration: const InputDecoration(
                labelText: 'Zona horaria',
                border: OutlineInputBorder(),
              ),
              child: DropdownButtonHideUnderline(
                child: DropdownButton<String>(
                  value: preferences.timezone,
                  isExpanded: true,
                  items: _timeZones(preferences.timezone)
                      .map(
                        (zone) =>
                            DropdownMenuItem(value: zone, child: Text(zone)),
                      )
                      .toList(),
                  onChanged: !preferences.enabled || _isSaving
                      ? null
                      : (zone) {
                          if (zone != null) {
                            _setDraft(
                              saved,
                              preferences.copyWith(timezone: zone),
                            );
                          }
                        },
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildQuietHoursSettings(
    NotificationPreferences saved,
    NotificationPreferences preferences,
  ) {
    return Card(
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          SwitchListTile.adaptive(
            title: const Text('Horas de silencio'),
            subtitle: const Text(
              'Pausa las notificaciones durante el horario que elijas.',
            ),
            value: preferences.quietHoursEnabled,
            activeTrackColor: _accentColor,
            onChanged: !preferences.enabled || _isSaving
                ? null
                : (enabled) => _setDraft(
                    saved,
                    preferences.copyWith(quietHoursEnabled: enabled),
                  ),
          ),
          if (preferences.quietHoursEnabled) ...[
            const Divider(height: 1),
            _buildTimeTile(
              title: 'Desde',
              value: preferences.quietHoursStart,
              enabled: preferences.enabled && !_isSaving,
              onSelected: (time) =>
                  _setDraft(saved, preferences.copyWith(quietHoursStart: time)),
            ),
            _buildTimeTile(
              title: 'Hasta',
              value: preferences.quietHoursEnd,
              enabled: preferences.enabled && !_isSaving,
              onSelected: (time) =>
                  _setDraft(saved, preferences.copyWith(quietHoursEnd: time)),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildDailyLimitSettings(
    NotificationPreferences saved,
    NotificationPreferences preferences,
  ) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Límite diario',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 4),
            Text(
              'Máximo ${preferences.maxNotificationsPerDay} notificaciones al día',
            ),
            Slider(
              value: preferences.maxNotificationsPerDay.clamp(0, 20).toDouble(),
              min: 0,
              max: 20,
              divisions: 20,
              label: '${preferences.maxNotificationsPerDay}',
              activeColor: _accentColor,
              onChanged: !preferences.enabled || _isSaving
                  ? null
                  : (value) => _setDraft(
                      saved,
                      preferences.copyWith(
                        maxNotificationsPerDay: value.round(),
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTimeTile({
    required String title,
    required String value,
    required bool enabled,
    required ValueChanged<String> onSelected,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: ListTile(
        contentPadding: EdgeInsets.zero,
        title: Text(title),
        trailing: TextButton.icon(
          onPressed: enabled ? () => _pickTime(value, onSelected) : null,
          icon: const Icon(Icons.schedule_outlined),
          label: Text(_formatTimeForDisplay(value)),
        ),
      ),
    );
  }

  Widget _buildSaveBar(
    NotificationPreferences saved,
    NotificationPreferences preferences,
    bool hasChanges,
  ) {
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
        child: SizedBox(
          width: double.infinity,
          child: FilledButton.icon(
            onPressed: !hasChanges || _isSaving || _isRequestingPermission
                ? null
                : () => _savePreferences(saved, preferences),
            icon: _isSaving
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : const Icon(Icons.save_outlined),
            label: Text(_isSaving ? 'Guardando…' : 'Guardar preferencias'),
            style: FilledButton.styleFrom(
              backgroundColor: _accentColor,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 14),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _requestPermissionAndEnable(
    NotificationPreferences saved,
    NotificationPreferences preferences,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    final requestPermission = ref.read(requestNotificationPermissionProvider);
    setState(() => _isRequestingPermission = true);

    try {
      final status = await requestPermission.call();
      if (!mounted) return;

      ref.invalidate(notificationPermissionStatusProvider);
      if (!status.canShowNotifications) {
        messenger.showSnackBar(
          SnackBar(content: Text(_permissionDescription(status))),
        );
        return;
      }

      _setDraft(saved, preferences.copyWith(enabled: true));
    } catch (_) {
      if (!mounted) return;
      messenger.showSnackBar(
        const SnackBar(
          content: Text('No se pudo solicitar el permiso de notificaciones.'),
        ),
      );
    } finally {
      if (mounted) setState(() => _isRequestingPermission = false);
    }
  }

  Future<void> _savePreferences(
    NotificationPreferences saved,
    NotificationPreferences preferences,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    final getPermissionStatus = ref.read(
      getNotificationPermissionStatusProvider,
    );
    final updatePreferences = ref.read(updateNotificationPreferencesProvider);
    final syncDevice = ref.read(syncNotificationDeviceForSessionProvider);
    String? syncFeedback;

    setState(() => _isSaving = true);

    try {
      if (preferences.enabled && !saved.enabled) {
        final permissionStatus = await getPermissionStatus.call();
        if (!permissionStatus.canShowNotifications) {
          if (!mounted) return;
          messenger.showSnackBar(
            const SnackBar(
              content: Text(
                'Concede el permiso de notificaciones antes de activarlas.',
              ),
            ),
          );
          return;
        }
      }

      // Persiste primero la preferencia; luego sincroniza el dispositivo
      // usando el mismo flujo que se ejecuta después del inicio de sesión.
      await updatePreferences.call(preferences);

      try {
        final uid = ref.read(notificationFirebaseAuthProvider).currentUser?.uid;
        final result = await syncDevice.call(expectedUserId: uid);

        switch (result) {
          case NotificationDeviceSyncResult.registered:
          case NotificationDeviceSyncResult.disabledByPreferences:
            break;
          case NotificationDeviceSyncResult.permissionRequired:
            syncFeedback =
                'Preferencias guardadas, pero este dispositivo no tiene '
                'permiso para mostrar notificaciones.';
            break;
          case NotificationDeviceSyncResult.sessionChanged:
            syncFeedback =
                'Preferencias guardadas, pero cambió la sesión antes de '
                'sincronizar el dispositivo.';
            break;
        }
      } catch (_) {
        syncFeedback =
            'Preferencias guardadas, pero no se pudo sincronizar este '
            'dispositivo. Vuelve a intentarlo.';
      }

      if (!mounted) return;
      _clearDraftAndRefresh();
      messenger.showSnackBar(
        SnackBar(content: Text(syncFeedback ?? 'Preferencias guardadas.')),
      );
    } catch (_) {
      if (!mounted) return;
      messenger.showSnackBar(
        const SnackBar(
          content: Text(
            'No se pudieron guardar las preferencias. Revisa tu conexión '
            'y vuelve a intentarlo.',
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<void> _pickTime(
    String currentValue,
    ValueChanged<String> onSelected,
  ) async {
    final selected = await showTimePicker(
      context: context,
      initialTime: _parseTime(currentValue),
    );
    if (!mounted || selected == null) return;
    onSelected(
      '${selected.hour.toString().padLeft(2, '0')}:'
      '${selected.minute.toString().padLeft(2, '0')}',
    );
  }

  void _setDraft(
    NotificationPreferences saved,
    NotificationPreferences updated,
  ) {
    setState(() {
      _draft = _samePreferences(saved, updated) ? null : updated;
    });
  }

  void _clearDraftAndRefresh() {
    setState(() => _draft = null);
    ref.invalidate(notificationPreferencesProvider);
    ref.invalidate(notificationPermissionStatusProvider);
  }

  bool _samePreferences(
    NotificationPreferences first,
    NotificationPreferences second,
  ) {
    return first.enabled == second.enabled &&
        first.moodReminders == second.moodReminders &&
        first.missionReminders == second.missionReminders &&
        first.wellnessRecommendations == second.wellnessRecommendations &&
        first.scheduleMode == second.scheduleMode &&
        first.morningTime == second.morningTime &&
        first.afternoonTime == second.afternoonTime &&
        first.timezone == second.timezone &&
        first.quietHoursEnabled == second.quietHoursEnabled &&
        first.quietHoursStart == second.quietHoursStart &&
        first.quietHoursEnd == second.quietHoursEnd &&
        first.maxNotificationsPerDay == second.maxNotificationsPerDay;
  }

  TimeOfDay _parseTime(String value) {
    final parts = value.split(':');
    if (parts.length != 2) return const TimeOfDay(hour: 8, minute: 0);

    final hour = int.tryParse(parts[0]);
    final minute = int.tryParse(parts[1]);
    if (hour == null ||
        minute == null ||
        hour < 0 ||
        hour > 23 ||
        minute < 0 ||
        minute > 59) {
      return const TimeOfDay(hour: 8, minute: 0);
    }

    return TimeOfDay(hour: hour, minute: minute);
  }

  String _formatTimeForDisplay(String value) {
    final time = _parseTime(value);
    return time.format(context);
  }

  String _permissionDescription(NotificationPermissionStatus status) {
    return switch (status) {
      NotificationPermissionStatus.authorized => 'Permiso concedido.',
      NotificationPermissionStatus.provisional =>
        'Permiso provisional concedido.',
      NotificationPermissionStatus.denied =>
        'Permiso denegado. Puedes volver a solicitarlo al activar la opción.',
      NotificationPermissionStatus.deniedPermanently =>
        'Permiso bloqueado. Actívalo desde los ajustes del dispositivo.',
      NotificationPermissionStatus.notDetermined =>
        'El dispositivo aún no ha solicitado permiso.',
    };
  }

  String _scheduleModeLabel(NotificationScheduleMode mode) {
    return switch (mode) {
      NotificationScheduleMode.fixed => 'Horarios fijos',
      NotificationScheduleMode.adaptive => 'Horario adaptativo',
      NotificationScheduleMode.mixed => 'Combinado',
    };
  }

  List<String> _timeZones(String current) {
    return <String>{
      current,
      'America/Managua',
      'America/Costa_Rica',
      'America/Guatemala',
      'America/Honduras',
      'America/El_Salvador',
      'America/Panama',
      'America/Mexico_City',
      'America/Bogota',
      'America/Lima',
      'America/Santiago',
      'America/Argentina/Buenos_Aires',
      'America/New_York',
      'UTC',
    }.toList();
  }
}
