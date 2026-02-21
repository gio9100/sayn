// Pantalla para elegir si eres Administrador o Padre de Familia
// Esta es la primera pantalla que se ve al abrir la app
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'login_screen.dart';
import 'parent_login_screen.dart';

class RoleSelectScreen extends StatelessWidget {
  const RoleSelectScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        width: double.infinity,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF800000), Color(0xFF400000)], // Guinda CBTIS
          ),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            // Logo de la app
            Hero(
              tag: 'logo',
              child: Image.asset(
                'assets/logosa.png',
                height: 180,
                // Si no carga el asset, al menos no truena
                errorBuilder: (context, error, stackTrace) =>
                    const Icon(Icons.school, size: 100, color: Colors.white),
              ),
            ),
            const SizedBox(height: 20),
            Text(
              'SAYNC',
              style: GoogleFonts.poppins(
                fontSize: 40,
                fontWeight: FontWeight.bold,
                color: const Color(0xFFB49658), // Dorado
                letterSpacing: 3,
              ),
            ),
            Text(
              'CBTIS 52 - Control de Asistencia',
              style: GoogleFonts.poppins(
                fontSize: 16,
                color: Colors.white70,
              ),
            ),
            const SizedBox(height: 60),

            // Boton para Admins
            _RoleButton(
              title: 'ACCESO ADMINISTRATIVO',
              subtitle: 'Maestros y Prefectura',
              icon: Icons.admin_panel_settings,
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (c) => const LoginScreen()),
                );
              },
            ),

            const SizedBox(height: 20),

            // Boton para Padres
            _RoleButton(
              title: 'PORTAL DE PADRES',
              subtitle: 'Consulta de asistencia',
              icon: Icons.family_restroom,
              color: const Color(0xFFB49658), // Dorado
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (c) => const ParentLoginScreen()),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

// Widget personalizado para los botones de rol pa no repetir codigo
class _RoleButton extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final VoidCallback onTap;
  final Color? color;

  const _RoleButton({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.onTap,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 40),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(15),
        child: Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.1),
            borderRadius: BorderRadius.circular(15),
            border: Border.all(
              color: color ?? Colors.white24,
              width: 2,
            ),
          ),
          child: Row(
            children: [
              Icon(icon, size: 40, color: color ?? Colors.white),
              const SizedBox(width: 20),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: GoogleFonts.poppins(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                  Text(
                    subtitle,
                    style: GoogleFonts.poppins(
                      fontSize: 12,
                      color: Colors.white60,
                    ),
                  ),
                ],
              ),
              const Spacer(),
              const Icon(Icons.arrow_forward_ios, size: 16, color: Colors.white54),
            ],
          ),
        ),
      ),
    );
  }
}
