// Pantalla de inicio (Home) donde el usuario elige que quiere hacer
// Desde aqui se va al panel de admin o al punto de asistencia (kiosco)
import 'package:flutter/material.dart';
import 'admin_screen.dart';
import 'kiosk_screen.dart';

// Pantalla del menu principal, sin mucho rollo
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white, // Fondo blanco clean
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center, // Todo centrado verticalmente
          children: [
            // Logo del CBTIS arriba pa que se vea bonito
            Image.asset('assets/logosa.png', height: 120),
            const SizedBox(height: 20),

            // Nombre del sistema bien grande
            const Text(
              'SAYN',
              style: TextStyle(
                fontSize: 48,
                fontWeight: FontWeight.bold,
                color: Color(0xFF800000), // Guinda institucional
                letterSpacing: 2.0, // Un poco separado pa que se vea elegante
              ),
            ),

            // Subtitulo del sistema
            const Text(
              'SISTEMA DE ASISTENCIA Y NOTIFICACION',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w500,
                color: Colors.black54, // Grisito
              ),
            ),

            // El nombre de la escuela en dorado
            const Text(
              'CBTIS 52',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: Color(0xFFB49658), // Dorado
              ),
            ),
            const SizedBox(height: 60), // Espacio antes de los botones

            // Boton pa ir al Panel Administrativo (maestros y directivos)
            _MenuButton(
              label: 'PANEL ADMINISTRATIVO',
              color: const Color(0xFF800000), // Guinda
              onTap: () {
                // Vamos a la pantalla de administracion
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (context) => const AdminScreen()),
                );
              },
            ),
            const SizedBox(height: 20),

            // Boton pa ir al Punto de Asistencia (donde pasan lista con la camara)
            _MenuButton(
              label: 'PUNTO DE ASISTENCIA',
              color: const Color(0xFFB49658), // Dorado
              isPrimary: true, // Este va relleno de color
              onTap: () {
                // Vamos al kiosco de asistencia
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (context) => const KioskScreen()),
                );
              },
            ),
            const SizedBox(height: 40),

            // Boton pa cerrar sesion y volver al login
            TextButton.icon(
              onPressed: () => Navigator.of(
                context,
              ).pushNamedAndRemoveUntil('/login', (route) => false),
              icon: const Icon(Icons.logout, color: Colors.grey),
              label: const Text(
                'CERRAR SESION',
                style: TextStyle(color: Colors.grey),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// Widget privado para los botones del menu principal
// Lo separamos pa no repetir codigo de estilo
class _MenuButton extends StatelessWidget {
  // El texto que muestra el boton
  final String label;
  // El color principal del boton
  final Color color;
  // Lo que pasa cuando lo presionan
  final VoidCallback onTap;
  // Si es primario va relleno de color, si no va solo con borde
  final bool isPrimary;

  const _MenuButton({
    required this.label,
    required this.color,
    required this.onTap,
    this.isPrimary = false, // Por default no es primario
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 350, // Ancho fijo pa que todos los botones se vean igual
      height: 70,
      child: ElevatedButton(
        style: ElevatedButton.styleFrom(
          // Si es primario va relleno, si no va blanco con borde de color
          backgroundColor: isPrimary ? color : Colors.white,
          foregroundColor: isPrimary ? Colors.white : color,
          side: BorderSide(color: color, width: 2), // Borde de 2px
          elevation: isPrimary ? 4 : 0, // Sombra solo pa el primario
        ),
        onPressed: onTap,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [Text(label, style: const TextStyle(fontSize: 18))],
        ),
      ),
    );
  }
}
