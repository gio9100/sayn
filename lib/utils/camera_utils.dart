// Paquetes necesarios pa manejar la camara y convertir las imagenes
import 'dart:ui';
import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';

// Clase de utilidades pa la camara
// Basicamente convierte las imagenes que llegan del stream de la camara
// al formato que entiende ML Kit para detectar caras
class CameraUtils {
  // Convierte un frame de la camara a InputImage que necesita ML Kit
  // Recibe la imagen cruda, la descripcion de la camara y la rotacion
  static InputImage? convertCameraImage(
    CameraImage image,
    CameraDescription camera,
    InputImageRotation rotation,
  ) {
    // Juntamos todos los bytes de los planos de la imagen en uno solo
    // (las imagenes YUV tienen varios planos separados: Y, U, V)
    final WriteBuffer allBytes = WriteBuffer();
    for (final Plane plane in image.planes) {
      allBytes.putUint8List(plane.bytes);
    }
    // Ya tenemos todos los bytes en un solo arreglo
    final bytes = allBytes.done().buffer.asUint8List();

    // Sacamos el tamano de la imagen en pixeles
    final Size imageSize = Size(
      image.width.toDouble(),
      image.height.toDouble(),
    );

    // Detectamos el formato de la imagen (NV21, YUV420, etc.)
    // Si no se reconoce el formato, usamos NV21 que es el mas comun en Android
    final InputImageFormat inputImageFormat =
        InputImageFormatValue.fromRawValue(image.format.raw) ??
        InputImageFormat.nv21;

    // Armamos los metadatos que ML Kit necesita pa procesar la imagen
    final inputImageData = InputImageMetadata(
      size: imageSize,
      rotation: rotation, // La rotacion depende de como esta montada la camara
      format: inputImageFormat,
      bytesPerRow: image.planes[0].bytesPerRow, // Ancho de fila en bytes
    );

    // Regresamos la imagen ya en formato que entiende ML Kit
    return InputImage.fromBytes(bytes: bytes, metadata: inputImageData);
  }

  // Convierte un angulo de rotacion (0, 90, 180, 270) al enum que usa ML Kit
  // Esto lo necesitamos pa que la deteccion de cara no salga rotada
  static InputImageRotation rotationIntToImageRotation(int rotation) {
    switch (rotation) {
      case 90:
        return InputImageRotation.rotation90deg;
      case 180:
        return InputImageRotation.rotation180deg;
      case 270:
        return InputImageRotation.rotation270deg;
      default:
        // Si no es ninguno de los anteriores, asumimos 0 grados
        return InputImageRotation.rotation0deg;
    }
  }
}
