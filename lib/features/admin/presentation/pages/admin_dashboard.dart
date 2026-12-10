import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fiuuassistant/features/courses_screen/data/models/course_model.dart';
import 'package:fiuuassistant/features/courses_screen/data/datasources/course_remote_data_source.dart';
import 'courses_manager_screen.dart';
import 'setting_screen.dart';
import 'package:fiuuassistant/features/admin_users/data/datasources/user_remote_data_source.dart';
import 'package:fiuuassistant/features/admin_users/data/repositories/user_repository_imp.dart';
import 'package:fiuuassistant/features/admin_users/domain/repositories/user_repository.dart';
import 'package:fiuuassistant/features/admin_users/domain/entities/user_creation_result.dart';
import 'package:fiuuassistant/features/admin_users/presentation/pages/admin_users_screen.dart';
import 'package:fiuuassistant/features/admin_users/presentation/widgets/admin_user_form_dialog.dart';
import 'regulation_missions_manager_screen.dart';
import '../widgets/add_course_dialog.dart';
import '../widgets/mission_form_dialog.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fiuuassistant/features/notifications/presentation/providers/notification_providers.dart';
import 'package:fiuuassistant/features/notifications/presentation/pages/notification_metrics_screen.dart';

class AdminDashboard extends ConsumerStatefulWidget {
  const AdminDashboard({super.key});

  @override
  ConsumerState<AdminDashboard> createState() => _AdminDashboardState();
}

class _AdminDashboardState extends ConsumerState<AdminDashboard> {
  int _selectedIndex = 0;
  late final CourseRemoteDataSourceImpl _courseDataSource;
  late final UserRepository _userRepository;
  late final List<Widget> _views;

  @override
  void initState() {
    super.initState();
    _courseDataSource = CourseRemoteDataSourceImpl(
      firestore: FirebaseFirestore.instance,
    );
    _userRepository = UserRepositoryImp(
      remoteDataSource: UserRemoteDataSource(
        firestore: FirebaseFirestore.instance,
      ),
    );
    _views = [
      CoursesManagerScreen(),
      AdminUsersScreen(repository: _userRepository),
      const RegulationMissionsManagerScreen(),
      const SettingsScreen(),
      const NotificationMetricsScreen(),
    ];
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Row(
        children: [
          NavigationRail(
            selectedIndex: _selectedIndex,
            onDestinationSelected: (int index) {
              setState(() {
                _selectedIndex = index;
              });
            },
            labelType: NavigationRailLabelType.all,
            backgroundColor: const Color(0xFF1A237E),
            unselectedIconTheme: const IconThemeData(color: Colors.white70),
            selectedIconTheme: const IconThemeData(color: Colors.white),
            unselectedLabelTextStyle: const TextStyle(color: Colors.white70),
            selectedLabelTextStyle: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.bold,
            ),
            leading: Column(
              children: [
                const SizedBox(height: 20),
                const CircleAvatar(
                  backgroundColor: Colors.white24,
                  child: Icon(Icons.person, color: Colors.white),
                ),
                const SizedBox(height: 50),
              ],
            ),
            destinations: const [
              NavigationRailDestination(
                icon: Icon(Icons.book),
                label: Text('Cursos'),
              ),
              NavigationRailDestination(
                icon: Icon(Icons.group),
                label: Text('Usuarios'),
              ),
              NavigationRailDestination(
                icon: Icon(Icons.self_improvement),
                label: Text('Missiones'),
              ),
              NavigationRailDestination(
                icon: Icon(Icons.settings),
                label: Text('Ajustes'),
              ),
              NavigationRailDestination(
                icon: Icon(Icons.analytics_outlined),
                label: Text('Métricas'),
              ),
              // Agrega más destinos aquí si es necesario
            ],
            trailing: Expanded(
              child: Align(
                alignment: Alignment.bottomCenter,
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 20.0),
                  child: IconButton(
                    icon: const Icon(Icons.logout, color: Colors.white70),
                    onPressed: () async {
                      try {
                        await ref.read(authServiceProvider).signOut();
                      } catch (error) {
                        if (!mounted) return;
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text('Error al cerrar sesión: $error'),
                          ),
                        );
                      }
                    },
                    tooltip: "Cerrar sesión",
                  ),
                ),
              ),
            ),
          ),
          const VerticalDivider(thickness: 1, width: 1),
          Expanded(
            child: Container(
              color: Colors.grey[50],
              child: Column(
                children: [
                  _buildHeader(),
                  Expanded(child: _views[_selectedIndex]),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeader() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
      color: Colors.white,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            _panelTitle(),
            style: const TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.bold,
              color: Color(0xFF1A237E),
            ),
          ),
          Row(children: [..._titleButtons()]),
        ],
      ),
    );
  }

  String _panelTitle() {
    switch (_selectedIndex) {
      case 0:
        return "Panel de gestión de curso";
      case 1:
        return "Gestión de Usuarios";
      case 2:
        return "Géstion de Missiones de Regulación";
      case 3:
        return "Ajustes";
      case 4:
        return "Métricas de notificaciones";
      default:
        return "Panel Administrativo";
    }
  }

  List<Widget> _titleButtons() {
    switch (_selectedIndex) {
      case 0:
        return <Widget>[
          ElevatedButton.icon(
            onPressed: () {
              setState(() {
                _views[0] = CoursesManagerScreen();
              });
            },
            icon: const Icon(Icons.refresh),
            label: const Text("Actualizar"),
          ),
          ElevatedButton.icon(
            onPressed: () => _showAddCourseDialog(context),
            icon: const Icon(Icons.add),
            label: const Text("NUEVO CURSO"),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.indigo[900],
              foregroundColor: Colors.white,
            ),
          ),
        ];
      case 1:
        return [
          ElevatedButton.icon(
            onPressed: _showAddUserDialog,
            icon: const Icon(Icons.person_add_alt_1),
            label: const Text('NUEVO USUARIO'),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.indigo[900],
              foregroundColor: Colors.white,
            ),
          ),
        ];
      case 2:
        return [
          ElevatedButton.icon(
            onPressed: () {
              showDialog(
                context: context,
                builder: (_) => const MissionFormDialog(),
              ); // Crear nueva misión
            },
            icon: const Icon(Icons.add_task),
            label: const Text('NUEVA MISIÓN'),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.indigo[900],
              foregroundColor: Colors.white,
            ),
          ),
        ];
      case 3:
        return [
          ElevatedButton.icon(
            onPressed: () {
              // Acción para guardar ajustes
            },
            icon: const Icon(Icons.save),
            label: const Text("GUARDAR AJUSTES"),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.indigo[900],
              foregroundColor: Colors.white,
            ),
          ),
        ];
      default:
        return List<Widget>.empty();
    }
  }

  Future<void> _showAddUserDialog() async {
    final result = await showDialog<UserCreationResult>(
      context: context,
      barrierDismissible: false,
      builder: (context) => AdminUserFormDialog(repository: _userRepository),
    );

    if (result == null || !mounted) return;
    await _showCreatedUserDialog(result);
  }

  Future<void> _showCreatedUserDialog(UserCreationResult result) async {
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Usuario creado'),
        content: SizedBox(
          width: 480,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Comparte este enlace de forma segura para que configure su contraseña. '
                'El enlace es de un solo uso y permite acceder a la configuración de la cuenta.',
              ),
              const SizedBox(height: 14),
              SelectableText(result.passwordResetLink),
              const SizedBox(height: 12),
              Text(
                'UID: ${result.uid}',
                style: Theme.of(dialogContext).textTheme.bodySmall,
              ),
            ],
          ),
        ),
        actions: [
          TextButton.icon(
            onPressed: () async {
              await Clipboard.setData(
                ClipboardData(text: result.passwordResetLink),
              );
              if (!mounted || !dialogContext.mounted) return;
              Navigator.of(dialogContext).pop();
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Enlace copiado al portapapeles.'),
                ),
              );
            },
            icon: const Icon(Icons.copy),
            label: const Text('Copiar enlace'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Cerrar'),
          ),
        ],
      ),
    );
  }

  Future<void> _showAddCourseDialog(BuildContext dialogContext) async {
    final result = await showDialog(
      context: dialogContext,
      builder: (context) => const AddCourseDialog(),
    );

    if (result == null) return;

    try {
      // Crear CourseModel con los datos del diálogo
      final newCourse = CourseModel(
        id: result['id'],
        title: result['title'],
        description: result['description'],
        imgUrl: result['imgUrl'],
        rating: result['rating'] ?? 0.0,
        instructor: result['instructor'] ?? 'Anónimo',
        duration: result['duration'] ?? 'N/A',
        isNew: result['isNew'] ?? true,
        category: result['category'] ?? 'PSI',
        module: [],
      );

      // Guardar en Firestore
      await _courseDataSource.createCourse(newCourse);

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Curso "${newCourse.title}" creado con éxito'),
          backgroundColor: Colors.green,
        ),
      );
    } on FirebaseException catch (e) {
      if (!mounted) return;

      final message = switch (e.code) {
        'permission-denied' =>
          'No tienes permiso para crear cursos. Verifica tus permisos en Firestore.',
        'unauthenticated' => 'Sesión expirada. Inicia sesión nuevamente.',
        _ => 'Error al crear el curso: ${e.message}',
      };
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(message), backgroundColor: Colors.red),
      );
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error inesperado: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }
}
