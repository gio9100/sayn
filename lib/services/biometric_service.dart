// Paquetes pa el servicio biometrico
import 'dart:convert'; // Pa convertir los features a JSON
import 'dart:io';      // Pa trabajar con archivos de imagen
import 'dart:math';    // Pa calculos matematicos (distancias)
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';

// Servicio que maneja el reconocimiento facial
// Aqui es donde pasa la magia de detectar a quienes son con la camara
class BiometricService {
  // Detector de caras compartido pa toda la app, no necesitamos crear uno nuevo
  // cada vez que queremos detectar una cara
  static final FaceDetector _faceDetector = FaceDetector(
    options: FaceDetectorOptions(
      enableLandmarks: true,      // Necesitamos los puntos de ojos, nariz y boca
      enableClassification: true,  // Pa saber si esta sonriendo o tiene ojos abiertos (opcional)
      minFaceSize: 0.15,           // Minimo 15% del frame debe ser la cara
      performanceMode: FaceDetectorMode.accurate, // Modo preciso aunque sea mas lento
    ),
  );

  // Extrae la firma biometrica de una imagen guardada en disco (File)
  // Regresa un String JSON con los features, o null si no encontro cara
  static Future<String?> extractFeaturesFromFile(File imageFile) async {
    final inputImage = InputImage.fromFile(imageFile);
    return _processInputImage(inputImage);
  }

  // Extrae la firma biometrica de una imagen del stream de la camara en vivo
  // Regresa un String JSON con los features, o null si no encontro cara
  static Future<String?> extractFeaturesFromStream(InputImage inputImage) async {
    return _processInputImage(inputImage);
  }

  // Funcion interna que procesa la imagen sin importar de donde venga
  static Future<String?> _processInputImage(InputImage inputImage) async {
    try {
      // Le mandamos la imagen al detector de ML Kit
      final faces = await _faceDetector.processImage(inputImage);
      // Si no detecto ninguna cara, no podemos hacer nada
      if (faces.isEmpty) return null;

      // Si detecto varias caras, tomamos la primera (la mas grande normalmente)
      final face = faces.first;

      // Calculamos las proporciones geometricas del rostro
      final features = _calculateGeometricFeatures(face);
      // Si no se pudieron calcular los features, regresamos null
      if (features == null) return null;

      // Convertimos la lista de numeros a JSON pa guardarla en la BD
      return jsonEncode(features);
    } catch (e) {
      print('Error en biometria: $e');
      return null; // Si truena, regresamos null sin romper la app
    }
  }

  // Aqui calculamos las proporciones geometricas de la cara
  // Son ratios (divisiones) pa que no importen el tamano ni la distancia a la camara
  static List<double>? _calculateGeometricFeatures(Face face) {
    // Sacamos los puntos clave que necesitamos de la cara
    final leftEye = face.landmarks[FaceLandmarkType.leftEye];
    final rightEye = face.landmarks[FaceLandmarkType.rightEye];
    final noseBase = face.landmarks[FaceLandmarkType.noseBase];
    final leftMouth = face.landmarks[FaceLandmarkType.leftMouth];
    final rightMouth = face.landmarks[FaceLandmarkType.rightMouth];

    // Log pa debug: ver cuales landmarks detecto
    print('Biometria - Landmarks encontrados: OjoI:${leftEye != null}, OjoD:${rightEye != null}, Nariz:${noseBase != null}, BocaI:${leftMouth != null}, BocaD:${rightMouth != null}');

    // Sin estos puntos no podemos calcular nada, regresamos null
    if (leftEye == null || rightEye == null || noseBase == null || leftMouth == null || rightMouth == null) {
      print('Biometria - Faltan landmarks criticos, no se puede hacer reconocimiento.');
      return null;
    }

    // Convertimos los puntos de int a double pa los calculos de distancia
    final pLeftEye = Point<double>(leftEye.position.x.toDouble(), leftEye.position.y.toDouble());
    final pRightEye = Point<double>(rightEye.position.x.toDouble(), rightEye.position.y.toDouble());
    final pNose = Point<double>(noseBase.position.x.toDouble(), noseBase.position.y.toDouble());
    final pLeftMouth = Point<double>(leftMouth.position.x.toDouble(), leftMouth.position.y.toDouble());
    final pRightMouth = Point<double>(rightMouth.position.x.toDouble(), rightMouth.position.y.toDouble());

    // Distancia entre ojos: la usamos como referencia pa normalizar todo
    // (si esta mas lejos de la camara los ojos se ven mas chicos, pero el ratio queda igual)
    final eyeDist = pLeftEye.distanceTo(pRightEye);
    if (eyeDist == 0) return null; // Evitar division por cero

    // Calculamos las distancias que nos interesan
    final eyeToNose = _midPoint(pLeftEye, pRightEye).distanceTo(pNose);
    final noseToMouth = pNose.distanceTo(_midPoint(pLeftMouth, pRightMouth));
    final mouthWidth = pLeftMouth.distanceTo(pRightMouth);
    final eyeToMouth = _midPoint(pLeftEye, pRightEye).distanceTo(_midPoint(pLeftMouth, pRightMouth));

    // Vector de proporciones: dividimos todo entre la distancia entre ojos
    // Esto hace que el vector sea invariante a escala y distancia
    final features = [
      eyeToNose / eyeDist,    // Que tan larga es la nariz respecto a los ojos
      noseToMouth / eyeDist,  // Distancia de nariz a boca
      mouthWidth / eyeDist,   // Que tan ancha es la boca
      eyeToMouth / eyeDist,   // Altura total de la cara desde ojos hasta boca
    ];

    return features;
  }

  // Calcula el punto medio entre dos puntos
  // Lo usamos pa encontrar el centro entre los dos ojos o las dos comisuras de la boca
  static Point<double> _midPoint(Point<double> p1, Point<double> p2) {
    return Point((p1.x + p2.x) / 2, (p1.y + p2.y) / 2);
  }

  // Compara dos firmas biometricas y dice si son la misma persona
  // features1Json y features2Json son los JSONs que guardamos en la BD
  // threshold: que tan diferente puede ser pa aun considerarse el mismo (default 0.15)
  static bool matchFaces(String features1Json, String features2Json, {double threshold = 0.15}) {
    try {
      // Convertimos los JSON de vuelta a listas de doubles
      final List<dynamic> f1Dyn = jsonDecode(features1Json);
      final List<dynamic> f2Dyn = jsonDecode(features2Json);

      final f1 = f1Dyn.cast<double>();
      final f2 = f2Dyn.cast<double>();

      // Si tienen diferente numero de features, algo salio mal
      if (f1.length != f2.length) return false;

      // Calculamos la distancia euclidiana entre los dos vectores
      // Entre mas chica la distancia, mas parecidos son
      double distance = 0;
      for (int i = 0; i < f1.length; i++) {
        distance += pow(f1[i] - f2[i], 2); // Diferencia al cuadrado
      }
      distance = sqrt(distance); // Raiz cuadrada pa la distancia real

      // Si la distancia es menor al umbral = misma persona
      return distance < threshold;
    } catch (e) {
      // Si hay algun error al parsear los JSON, no hacemos match
      return false;
    }
  }
}
