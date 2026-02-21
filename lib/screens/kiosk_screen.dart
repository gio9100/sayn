// Pantalla del Kiosco de Asistencia - La pantalla que usa la camara
// Aqui los alumnos pasan y el sistema los reconoce con la cara (biometria)
// Funciona en modo pantalla completa con la camara de fondo
import 'dart:async';
import 'dart:io';
import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:intl/intl.dart';
import '../models/attendance.dart';
import '../models/student.dart';
import '../services/database_helper.dart';
import '../services/biometric_service.dart';

// Widget con estado porque necesitamos manejar la camara y sus actualizaciones
class KioskScreen extends StatefulWidget {
  const KioskScreen({super.key});

  @override
  State<KioskScreen> createState() => _KioskScreenState();
}

class _KioskScreenState extends State<KioskScreen> {
  // El controlador de la camara, lo usamos para ver y capturar frames
  CameraController? _controller;
  // Lista de camaras disponibles en el dispositivo
  List<CameraDescription> _cameras = [];
  // Bandera pa saber si la camara ya cargo y podemos mostrarla
  bool _isCameraInitialized = false;
  // Mensaje que se muestra en pantalla al alumno
  String _statusMessage = 'Validando identidad...';
  // Color del mensaje (verde = ok, rojo = error, blanco = esperando)
  Color _statusColor = Colors.white;
  // Cual camara estamos usando (0 = trasera, 1 = frontal o viceversa segun el cel)
  int _selectedCameraIndex = 0;
  // Controlador del campo de texto (ya no se usa pero lo dejamos pa compatibilidad)
  final TextEditingController _idController = TextEditingController();

  // Detector de caras de ML Kit configurado pa biometria
  // enableLandmarks es clave pa sacar los puntos de la cara
  final FaceDetector _faceDetector = FaceDetector(
    options: FaceDetectorOptions(
      enableContours: true,
      enableLandmarks: true, // Necesario para biometria
      enableClassification: true,
      minFaceSize: 0.15, // La cara debe ocupar al menos 15% del frame
    ),
  );

  // Bandera pa no procesar dos imagenes al mismo tiempo y no tronar la app
  bool _isProcessingImage = false;
  // True cuando el detector encuentra una cara en el frame actual
  bool _faceDetected = false;

  // Cache de todos los alumnos en memoria pa la identificacion rapida
  // No queremos ir a la BD en cada frame (seria muy lento)
  List<Student> _allStudents = [];
  // Evitar que se haga check-in doble si el sistema detecta rapido
  bool _isIdentifying = false;
  // Para el cooldown: no registrar de nuevo hasta que pasen 5 segundos
  DateTime? _lastCheckInTime;
  // Para timeout: si detecto cara pero no reconocio a nadie en X tiempo
  DateTime? _firstDetectionTime;

  @override
  void initState() {
    super.initState();
    // Cargamos los alumnos al arrancar pa tenerlos listos en memoria
    _loadStudentsForBiometrics();
    // Inicializamos las camaras
    _initCameras();
  }

  @override
  void dispose() {
    // Muy importante: cerrar el detector y la camara al salir
    // Si no lo hacemos, el detector se queda en memoria y hay leaks
    _faceDetector.close();
    _controller?.dispose();
    _idController.dispose();
    super.dispose();
  }

  // Cargamos todos los alumnos de la BD a la memoria del dispositivo
  // Asi la busqueda de coincidencias biometricas es instantanea
  Future<void> _loadStudentsForBiometrics() async {
    _allStudents = await DatabaseHelper.instance.getAllStudents();
  }

  // Buscamos todas las camaras del dispositivo y elegimos la frontal por default
  Future<void> _initCameras() async {
    try {
      _cameras = await availableCameras();
      if (_cameras.isEmpty) {
        // Si no hay camaras, no podemos hacer nada
        setState(() => _statusMessage = 'No se encontraron camaras');
        return;
      }

      // Intentamos usar la camara frontal (mejor pa reconocimiento facial)
      final frontIndex = _cameras.indexWhere((c) => c.lensDirection == CameraLensDirection.front);
      // Si no hay frontal, usamos la que sea (index 0)
      _selectedCameraIndex = frontIndex != -1 ? frontIndex : 0;

      _startCamera();
    } catch (e) {
      if (mounted) setState(() => _statusMessage = 'Error al iniciar camaras: $e');
    }
  }

  // Arrancamos la camara seleccionada y empezamos a procesar los frames
  Future<void> _startCamera() async {
    if (_cameras.isEmpty) return;

    // Si habia una camara antes, la cerramos primero
    if (_controller != null) {
      await _controller!.dispose();
    }

    _controller = CameraController(
      _cameras[_selectedCameraIndex],
      ResolutionPreset.medium, // Medium pa no usar demasiados recursos
      enableAudio: false, // No necesitamos sonido
      // El formato cambia segun el sistema operativo del dispositivo
      imageFormatGroup: Platform.isAndroid ? ImageFormatGroup.nv21 : ImageFormatGroup.bgra8888,
    );

    try {
      await _controller!.initialize();
      if (!mounted) return;

      setState(() => _isCameraInitialized = true);

      // Iniciamos el stream de imagenes: en cada frame llama a _processCameraImage
      _controller!.startImageStream(_processCameraImage);
    } catch (e) {
      if (mounted) setState(() => _statusMessage = 'Error camara: $e');
    }
  }

  // Cambiamos de camara (frontal/trasera) cuando el usuario presiona el icono
  void _switchCamera() {
    if (_cameras.length < 2) return; // Si solo hay una, no podemos cambiar
    setState(() => _isCameraInitialized = false);
    // Ciclo entre las camaras disponibles
    _selectedCameraIndex = (_selectedCameraIndex + 1) % _cameras.length;
    _startCamera();
  }

  // Se ejecuta en cada frame de la camara (muchas veces por segundo)
  // Por eso tenemos la bandera _isProcessingImage pa no saturar el sistema
  void _processCameraImage(CameraImage image) async {
    // Si ya estamos procesando o identificando, saltamos este frame
    if (_isProcessingImage || _isIdentifying) return;
    _isProcessingImage = true;

    try {
      // Convertimos la imagen al formato que necesita ML Kit
      final inputImage = _inputImageFromCameraImage(image);
      if (inputImage == null) return;

      // PASO 1: Detectar si hay cara en el frame (pa el feedback visual)
      final faces = await _faceDetector.processImage(inputImage);

      if (mounted) {
        setState(() {
          _faceDetected = faces.isNotEmpty;
          if (_faceDetected) {
            // Hay cara: mostramos que estamos analizando
            _statusMessage = 'Analizando biometria...';
            _statusColor = Colors.blueAccent;
            // Guardamos cuando vimos la cara por primera vez (pa timeout)
            _firstDetectionTime ??= DateTime.now();
          } else {
            // No hay cara: pedimos al usuario que se encuadre
            _statusMessage = 'Encuadre su rostro...';
            _statusColor = Colors.white;
            _firstDetectionTime = null; // Reseteamos el timer
          }
        });
      }

      // PASO 2: Si hay cara y tenemos alumnos en cache, intentamos identificar
      if (_faceDetected && _allStudents.isNotEmpty) {
        // Cooldown de 5 segundos pa no identificar al mismo alumno 50 veces
        if (_lastCheckInTime != null && DateTime.now().difference(_lastCheckInTime!).inSeconds < 5) {
           _isProcessingImage = false;
           return;
        }

        // Extraemos los features biometricos de la cara detectada
        final featuresJson = await BiometricService.extractFeaturesFromStream(inputImage);

        if (featuresJson != null) {
          // Si sacamos features, buscamos a quien corresponden
          _identifyStudent(featuresJson);
        }
      }

    } catch (e) {
      debugPrint('Error detectando rostro: $e');
    } finally {
      // Siempre liberamos la bandera al terminar (en exito o error)
      _isProcessingImage = false;
    }
  }

  // Busca en la lista de alumnos cual tiene la cara mas parecida al JSON de features
  void _identifyStudent(String featuresJson) {
    // Si ya estamos identificando, no hacemos otro intento encimado
    if (_isIdentifying) return;

    Student? match;
    // Recorremos todos los alumnos buscando el que mas se parece
    for (final student in _allStudents) {
      if (student.faceFeatures != null) {
        // Comparamos los features del alumno con los de la cara en camara
        final isMatch = BiometricService.matchFaces(featuresJson, student.faceFeatures!);
        if (isMatch) {
          match = student;
          break; // Encontramos al alumno, ya no seguimos buscando
        }
      }
    }

    if (match != null) {
      // Encontramos a alguien, procesamos su check-in
      _isIdentifying = true;
      _lastCheckInTime = DateTime.now();

      if (mounted) {
        _processCheckIn(match.id).then((_) {
           _isIdentifying = false; // Liberamos cuando termina
        });
      }
    }
  }

  // Convierte un frame de la camara al formato que usa ML Kit
  // Muy parecido a CameraUtils pero incrustado aqui pa evitar importar otra clase
  InputImage? _inputImageFromCameraImage(CameraImage image) {
    try {
      final camera = _cameras[_selectedCameraIndex];
      // La rotacion depende de como esta fisicamente montada la camara en el cel
      final rotation = InputImageRotationValue.fromRawValue(camera.sensorOrientation) ?? InputImageRotation.rotation0deg;
      final format = InputImageFormatValue.fromRawValue(image.format.raw) ?? InputImageFormat.nv21;

      // Unimos todos los planos de la imagen en un solo buffer de bytes
      final WriteBuffer allBytes = WriteBuffer();
      for (final Plane plane in image.planes) {
        allBytes.putUint8List(plane.bytes);
      }
      final bytes = allBytes.done().buffer.asUint8List();

      final size = Size(image.width.toDouble(), image.height.toDouble());

      final metadata = InputImageMetadata(
        size: size,
        rotation: rotation,
        format: format,
        bytesPerRow: image.planes[0].bytesPerRow,
      );

      return InputImage.fromBytes(bytes: bytes, metadata: metadata);
    } catch (e) {
      return null; // Si algo truena, regresamos null y el frame se ignora
    }
  }

  // Registra la asistencia del alumno en la BD y manda la notificacion al papa/mama
  Future<void> _processCheckIn(String studentId) async {
    // Si no hay cara detectada y no venimos de identificacion automatica, error
    if (!_faceDetected && !_isIdentifying) {
      _showError('No se detecta rostro. Mire a la camara.');
      return;
    }

    // Buscamos al alumno en la BD pa tener sus datos completos
    final student = await DatabaseHelper.instance.getStudent(studentId);

    if (student == null) {
      _showError('No se encontro matricula: $studentId');
      return;
    }

    // Verificamos si ya registro asistencia hoy pa no duplicar
    final existing = await DatabaseHelper.instance.getTodayAttendance(student.id);
    if (existing != null) {
      _showError('El alumno ${student.name} ya registro entrada hoy.');
      return;
    }

    // Todo bien, creamos el registro de asistencia
    final attendance = Attendance(
      studentId: student.id,
      timestamp: DateTime.now().toIso8601String(),
      type: 'ENTRADA',
      status: 'ASISTENCIA' // Por default cuando entra
    );

    await DatabaseHelper.instance.createAttendance(attendance);

    // Mostramos el dialogo de bienvenida al alumno
    _showVerificationSuccess(student);

    // Mandamos el WhatsApp al papa/mama
    _sendAutoNotification(student);
  }

  // Muestra un mensaje de error en pantalla por 3 segundos
  void _showError(String message) {
    if (!mounted) return;
    setState(() {
      _statusMessage = message;
      _statusColor = Colors.red;
    });
    // Despues de 3 segundos reset automatico de la UI
    Future.delayed(const Duration(seconds: 3), _resetUI);
  }

  // Resetea la interfaz al estado inicial de espera
  void _resetUI() {
    if (mounted) {
      setState(() {
        _statusMessage = 'Validando identidad...';
        _statusColor = Colors.white;
        _idController.clear();
      });
    }
  }

  // Muestra el dialogo de CHECK-IN exitoso con la foto del alumno
  // Se cierra automaticamente a los 3 segundos
  void _showVerificationSuccess(Student student) {
    showDialog(
      context: context,
      barrierDismissible: false, // El usuario no puede cerrarlo tocando afuera
      builder: (context) {
        // Timer pa cerrarse automaticamente a los 3 segundos
        Future.delayed(const Duration(seconds: 3), () {
          if (mounted && Navigator.canPop(context)) {
            Navigator.pop(context);
            _resetUI();
          }
        });

        return Dialog(
          backgroundColor: Colors.transparent,
          child: Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: Colors.green, width: 5), // Borde verde pa indicar exito
            ),
            // Widget aparte que muestra los datos del alumno
            child: ComponentVerify(student: student),
          ),
        );
      },
    );
  }

  // Manda un mensaje de WhatsApp automatico al papa/mama del alumno
  // Abre la app de WhatsApp con el mensaje pre-escrito
  void _sendAutoNotification(Student student) async {
    final now = DateTime.now();
    // Formato de hora: 02:30:15 PM
    final timeStr = DateFormat('hh:mm:ss a').format(now);
    final dateStr = DateFormat('dd/MM/yyyy').format(now);

    // Armamos el mensaje y lo codificamos pa la URL
    final message = Uri.encodeComponent(
      'Estimado padre de familia, le informamos del CBTIS 52 que el alumno(a) ${student.name} ha ingresado al plantel correctamente el dia $dateStr a las $timeStr.'
    );
    // URL de WhatsApp con el numero y el mensaje
    final url = Uri.parse('https://wa.me/${student.parentPhone}?text=$message');

    try {
      if (await canLaunchUrl(url)) {
        // Abrimos WhatsApp (o el navegador si no esta instalado)
        await launchUrl(url, mode: LaunchMode.externalApplication);
      }
    } catch (e) {
      debugPrint('Error enviando notificacion: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black, // Fondo negro pa que se vea la camara
      body: Stack(
        fit: StackFit.expand, // Que la camara ocupe toda la pantalla
        children: [
          // FONDO: Preview de la camara o mensaje de carga
          if (_isCameraInitialized && _controller != null)
            CameraPreview(_controller!) // La imagen en vivo de la camara
          else
            const Center(child: Text('Iniciando camara...', style: TextStyle(color: Colors.white))),

          // UI ENCIMA DE LA CAMARA (overlay)
          Column(
            children: [
              // Header con titulo, mensaje de estado y boton de cambiar camara
              Container(
                width: double.infinity,
                padding: const EdgeInsets.only(top: 40, bottom: 20, left: 20, right: 20),
                color: Colors.black54, // Semitransparente pa ver la camara detras
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    // Boton de regresar
                    IconButton(icon: const Icon(Icons.arrow_back, color: Colors.white), onPressed: () => Navigator.pop(context)),
                    // Titulo y estado
                    Column(
                      children: [
                        const Text('SAYN - ASISTENCIA', style: TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold)),
                        const SizedBox(height: 5),
                        Text(_statusMessage, style: TextStyle(color: _statusColor, fontSize: 16, fontWeight: FontWeight.bold)),
                      ],
                    ),
                    // Boton pa cambiar entre camaras
                    IconButton(
                      icon: const Icon(Icons.cameraswitch, color: Colors.white),
                      onPressed: _switchCamera,
                    ),
                  ],
                ),
              ),

              // CENTRO: Marco donde el alumno debe posicionar su cara
              // Cambia de color segun si detecta cara o no
              Expanded(
                child: Center(
                  child: Container(
                    width: 280,
                    height: 280,
                    decoration: BoxDecoration(
                      border: Border.all(
                        // Verde cuando detecta cara, blanco semitransparente cuando no
                        color: _faceDetected ? Colors.greenAccent : Colors.white.withOpacity(0.5),
                        width: 4
                      ),
                      borderRadius: BorderRadius.circular(16),
                      // Efecto de glow verde cuando hay cara detectada
                      boxShadow: _faceDetected ? [
                        BoxShadow(color: Colors.greenAccent.withOpacity(0.5), blurRadius: 20, spreadRadius: 5)
                      ] : [],
                    ),
                    // Icono de cara cuando detecto una
                    child: _faceDetected
                      ? const Icon(Icons.face_retouching_natural, color: Colors.greenAccent, size: 50)
                      : null, // Si no hay cara, el marco esta vacio
                  ),
                ),
              ),

              // Nota de que solo se permite acceso biometrico
              const SizedBox(height: 20),
              const Text(
                'Solo Acceso Biometrico',
                style: TextStyle(color: Colors.white54, fontSize: 12),
              ),
              const SizedBox(height: 20),
            ],
          ),
        ],
      ),
    );
  }
}

// Widget que muestra el dialogo de verificacion exitosa con los datos del alumno
// Se usa en el showDialog de arriba
class ComponentVerify extends StatelessWidget {
  final Student student;
  const ComponentVerify({super.key, required this.student});

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min, // Solo ocupa el espacio necesario
      children: [
        // Icono verde de verificado
        const Icon(Icons.verified_user, color: Colors.green, size: 60),
        const SizedBox(height: 10),
        const Text(
          'IDENTIDAD VERIFICADA',
          style: TextStyle(color: Colors.green, fontWeight: FontWeight.bold, fontSize: 22),
          textAlign: TextAlign.center,
        ),
        const Divider(),
        const SizedBox(height: 10),

        // Foto del alumno si tiene, si no un icono generico
        if (student.photoPath != null)
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: Image.file(
              File(student.photoPath!),
              height: 150,
              width: 150,
              fit: BoxFit.cover,
            ),
          )
        else
          const Icon(Icons.person, size: 100, color: Colors.grey),

        const SizedBox(height: 15),
        // Nombre del alumno
        Text(
          student.name,
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 24),
          textAlign: TextAlign.center,
        ),
        // Matricula del alumno
        Text(
          'Matricula: ${student.id}',
          style: const TextStyle(fontSize: 16, color: Colors.grey),
        ),
        const SizedBox(height: 10),
        // Confirmacion de asistencia
        const Text(
          'ASISTENCIA REGISTRADA',
          style: TextStyle(color: Colors.blue, fontWeight: FontWeight.bold),
        ),
      ],
    );
  }
}
