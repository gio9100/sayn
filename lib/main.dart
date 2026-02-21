// Paquetes principales de Dart y Flutter
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
// Para la base de datos en Windows/Linux/Mac
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
// La pantalla de login es lo primero que ve el usuario
import 'screens/login_screen.dart';
// Para que las fechas salgan en espanol
import 'package:intl/date_symbol_data_local.dart';
// La splash de flutter_native_splash
import 'package:flutter_native_splash/flutter_native_splash.dart';
import 'screens/role_select_screen.dart'; // Importamos la nueva pantalla de inicio
import 'services/database_helper.dart';

// Aqui empieza todo, el main pa los que no saben
void main() async {
  // Esto siempre va primero si usas async en el main, no lo borres o no va a funcionar el splash
  WidgetsBinding widgetsBinding = WidgetsFlutterBinding.ensureInitialized();
  // Le decimos al splash que se quede hasta que mandemos quitarlo
  FlutterNativeSplash.preserve(widgetsBinding: widgetsBinding);

  // Si la app corre en compu (Windows, Linux, Mac) hay que inicializar
  // la base de datos de forma diferente porque sqflite normal no funciona ahi
  if (!kIsWeb && (Platform.isWindows || Platform.isLinux || Platform.isMacOS)) {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  }

  // Inicializamos el formato de fechas en espanol (Mexico) pa el historial
  await initializeDateFormatting('es_MX', null);

  // Aqui quitamos el splash una vez que todo esta listo
  FlutterNativeSplash.remove();

  // Arrancamos la app
  runApp(const SayncApp());
}

// La clase principal de la app, todo sale de aqui
class SayncApp extends StatelessWidget {
  const SayncApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      // Titulo de la app (el que sale en el administrador de tareas del cel)
      title: 'SAYN - CBTIS 52',
      // Quitamos el banner rojo de debug que avergüenza
      debugShowCheckedModeBanner: false,
      // Tema general de la app, colores institucionales del CBTIS
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          // Color guinda del CBTIS 52, el mero mero
          seedColor: const Color(0xFF800000),
          brightness: Brightness.light,
          primary: const Color(0xFF800000),
          onPrimary: Colors.white,
          // Dorado pa combinar
          secondary: const Color(0xFFB49658),
          onSecondary: Colors.white,
          surface: Colors.white,
          onSurface: Colors.black,
          background: Colors.white,
        ),
        // Fondo blanco limpiecito
        scaffoldBackgroundColor: Colors.white,
        // Fuente Poppins, que se ve muy bien
        textTheme: GoogleFonts.poppinsTextTheme(Theme.of(context).textTheme),
        // La barra de arriba con colores del CBTIS
        appBarTheme: const AppBarTheme(
          backgroundColor: Color(0xFF800000), // Guinda en la barra
          foregroundColor: Colors.white, // Letras blancas pa que se lean
          centerTitle: true, // Titulo centrado, mas bonito
          elevation: 4, // Sombrita pa que se vea que flota
        ),
        // Estilo de todos los botones elevados de la app
        elevatedButtonTheme: ElevatedButtonThemeData(
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFF800000), // Guinda
            foregroundColor: Colors.white, // Texto blanco
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(8), // Un poquito cuadrado
            ),
            textStyle: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
      ),
      home: const RoleSelectScreen(), // Ahora empezamos por aqui pa elegir si eres papa o admin
    );
  }
}
