// Pantalla de Login - Lo primero que ve el usuario al abrir la app
// Aqui verificamos que solo entren los que tienen acceso
import 'package:flutter/material.dart';
import '../services/database_helper.dart';
import 'home_screen.dart';

// Pantalla de Login con estado pa manejar los campos y el loading
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  // Controladores pa leer lo que el usuario escribe en los campos
  final _userController = TextEditingController();
  final _passController = TextEditingController();

  // Estado del boton: si esta cargando no queremos que lo presionen dos veces
  bool _isLoading = false;
  // Mensaje de error que se muestra si los datos estan mal
  String? _errorMessage;

  // Esta funcion se ejecuta al presionar el boton de entrar
  void _login() async {
    // Activamos el estado de carga y borramos el error anterior
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    // Sacamos el texto de los campos y le quitamos espacios de los extremos
    final user = _userController.text.trim();
    final pass = _passController.text.trim();

    // Validacion basica: no dejar campos vacios
    if (user.isEmpty || pass.isEmpty) {
      setState(() {
        _isLoading = false;
        _errorMessage = 'Escribe algo, no lo dejes vacio.';
      });
      return; // Salimos sin hacer nada mas
    }

    // Le preguntamos a la base de datos si el usuario existe con esa contrasena
    final result = await DatabaseHelper.instance.login(user, pass);

    if (result != null) {
      // Si si existe, lo mandamos al menu principal
      if (mounted) {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (context) => const HomeScreen()),
        );
      }
    } else {
      // Si no existe, mostramos el error y desactivamos el loading
      setState(() {
        _isLoading = false;
        _errorMessage = 'Usuario o contrasena incorrectos. Intenta de nuevo.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    // Scaffold blanco y limpio pa el login
    return Scaffold(
      backgroundColor: Colors.white,
      body: Stack(
        children: [
          Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: ConstrainedBox(
                // Maximo 400px pa que no se vea horrible en pantallas grandes
                constraints: const BoxConstraints(maxWidth: 400),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    // Logo del CBTIS centrado arriba
                    Image.asset('assets/logosa.png', height: 120),
                    const SizedBox(height: 10),

                    // Nombre del sistema
                    const Text(
                      'SAYN',
                      style: TextStyle(
                        fontSize: 28,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF800000), // Guinda
                      ),
                    ),

                    // Subtitulo de la escuela
                    const Text(
                      'CBTIS 52 - Control Escolar',
                      style: TextStyle(fontSize: 16, color: Colors.grey),
                    ),
                    const SizedBox(height: 40),

                    // Campo pa escribir el usuario
                    TextField(
                      controller: _userController,
                      decoration: const InputDecoration(
                        labelText: 'Usuario',
                        prefixIcon: Icon(
                          Icons.person,
                          color: Color(0xFFB49658), // Icono dorado
                        ),
                        border: OutlineInputBorder(),
                        focusedBorder: OutlineInputBorder(
                          // Borde guinda cuando esta seleccionado
                          borderSide: BorderSide(color: Color(0xFF800000)),
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),

                    // Campo pa la contrasena (con puntos pa que no vean)
                    TextField(
                      controller: _passController,
                      obscureText: true, // Oculta el texto con puntitos
                      decoration: const InputDecoration(
                        labelText: 'Contrasena',
                        prefixIcon: Icon(Icons.lock, color: Color(0xFFB49658)),
                        border: OutlineInputBorder(),
                        focusedBorder: OutlineInputBorder(
                          borderSide: BorderSide(color: Color(0xFF800000)),
                        ),
                      ),
                      // Si le dan Enter en el campo de contrasena, intenta hacer login
                      onSubmitted: (_) => _login(),
                    ),
                    const SizedBox(height: 10),

                    // Si hay un error lo mostramos aqui en rojo
                    if (_errorMessage != null)
                      Text(
                        _errorMessage!,
                        style: const TextStyle(
                          color: Colors.red,
                          fontWeight: FontWeight.bold,
                        ),
                      ),

                    const SizedBox(height: 30),

                    // Boton pa entrar al sistema
                    SizedBox(
                      width: double.infinity, // Ocupa todo el ancho
                      height: 50,
                      child: ElevatedButton(
                        // Si esta cargando desactivamos el boton pa evitar doble tap
                        onPressed: _isLoading ? null : _login,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF800000),
                        ),
                        // Mientras carga mostramos un spinner, si no el texto
                        child: _isLoading
                            ? const CircularProgressIndicator(
                                color: Colors.white,
                              )
                            : const Text(
                                'INICIAR SESION',
                                style: TextStyle(fontSize: 18),
                              ),
                      ),
                    ),

                    const SizedBox(height: 20),
                    // Texto de pie de pagina con el nombre del departamento
                    const Text(
                      'Departamento de Servicios Escolares',
                      style: TextStyle(color: Colors.grey, fontSize: 12),
                    ),
                  ],
                ),
              ),
            ),
          ),

          // Version de la app en la esquina inferior izquierda
          const Positioned(
            bottom: 10,
            left: 10,
            child: Text(
              'v1.0',
              style: TextStyle(color: Colors.grey, fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );
  }
}
