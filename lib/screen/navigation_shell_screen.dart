import 'package:fiuuassistant/features/daily_mood/presentation/screens/mood_auth_guard_screen.dart';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:fiuuassistant/features/courses_screen/presentation/pages/courses_screen.dart';
import 'package:fiuuassistant/features/courses_screen/presentation/pages/my_course_screen.dart';
import 'package:fiuuassistant/features/home_screen/presentation/pages/home_screen.dart';
import 'package:fiuuassistant/features/daily_mood/presentation/screens/mood_registration_screen.dart';
import 'package:flutter_native_splash/flutter_native_splash.dart';
import 'package:fiuuassistant/features/profile/presentation/profile_screen.dart';

class NavigationShellScreen extends StatefulWidget {
  const NavigationShellScreen({super.key});

  @override
  NavigationShellScreenState createState() => NavigationShellScreenState();
}

class NavigationShellScreenState extends State<NavigationShellScreen> {
  // Rastrear el índice seleccionado para saber qué pantalla mostrar
  int _selectedIndex = 0;

  @override
  void initState() {
    super.initState();
    inicializarApp();
  }

  void inicializarApp() async {
    await Future.delayed(const Duration(seconds: 2));
    FlutterNativeSplash.remove();
  }

  void selectTab(int index) {
    if (!mounted || index < 0 || index >= 5 || index == _selectedIndex) return;
    setState(() => _selectedIndex = index);
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            body: Center(
              child: CircularProgressIndicator(color: Color(0xFF58A6A6)),
            ),
          );
        }
        final bool isAuthenticated = snapshot.hasData && snapshot.data != null;
        final List<Widget> screens = [
          HomeScreen(),
          MyCourseScreen(),
          CoursesScreen(),
          isAuthenticated ? MoodRegistrationScreen() : MoodAuthGuardScreen(),
          ProfileScreen(),
        ];
        return Scaffold(
          body: IndexedStack(index: _selectedIndex, children: screens),
          bottomNavigationBar: _buildBottomNav(),
        );
      },
    );
  }

  // --- TU CÓDIGO DE BARRA DE NAVEGACIÓN, CON LÓGICA DE RUTAS ---

  Widget _buildBottomNav() {
    return BottomAppBar(
      height: 70,
      notchMargin: 10,
      shape: const CircularNotchedRectangle(),
      elevation: 5.0,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          // Pasamos el índice (0, 1, 2) y la ruta
          _buildNavItem(Icons.home_filled, 'Inicio', '/', 0),
          _buildNavItem(
            Icons.auto_stories_outlined,
            'Mis Cursos',
            '/myCourses',
            1,
          ),
          _buildNavItem(Icons.school_outlined, 'Cursos', '/cursos', 2),
          _buildNavItem(
            Icons.auto_stories_outlined,
            'Diario',
            '/configuracion',
            3,
          ),
          _buildNavItem(Icons.person_2_outlined, 'Yo', '/profile', 4),
        ],
      ),
    );
  }

  // Modificamos _buildNavItem para aceptar el índice y la ruta
  Widget _buildNavItem(
    IconData icon,
    String label,
    String routeName,
    int index,
  ) {
    // Calculamos isActive basándonos en el índice seleccionado
    bool isActive = _selectedIndex == index;

    return InkWell(
      // Añadimos interactividad de toque con un InkWell
      onTap: () {
        // Al tocar, no usamos pushNamed puro (eso abriría encima).
        // En su lugar, actualizamos el estado para cambiar de pantalla internamente.
        setState(() {
          _selectedIndex = index;
        });

        // Opcional: Si necesitas realizar una acción específica de navegación al cambiar,
        // puedes usarNavigator.of(context).pushNamed(routeName) pero
        // la estructura de IndexedStack es superior para mantener la barra visible.
        // La mejor práctica con BottomNav es usarIndexedStack o PageView en el body.
      },
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            icon,
            color: isActive ? const Color(0xFF58A6A6) : Colors.grey,
            size: 26,
          ),
          Text(
            label,
            style: TextStyle(
              fontSize: 10,
              color: isActive ? const Color(0xFF58A6A6) : Colors.grey,
            ),
          ),
        ],
      ),
    );
  }
}
