// Clase que representa a un alumno del CBTIS 52
// Aqui se guardan todos los datos del estudiante como si fuera su expediente
class Student {
  // Matricula o Numero de Control del alumno, es unico pa cada quien
  final String id;

  // Nombre completo del alumno
  final String name;

  // Turno: 'Matutino' si entra temprano, 'Vespertino' si le gusta dormir
  final String shift;

  // Especialidad que estudia: Programacion, Contabilidad, etc.
  final String specialty;

  // El semestre en el que va: del 1 hasta el 6
  final String semester;

  // Telefono de los papas pa avisarles cuando faltan
  final String parentPhone;

  // Ruta donde se guarda la foto del alumno en el dispositivo, puede no tener
  final String? photoPath;

  // Los rasgos de la cara guardados como JSON pa reconocimiento
  // Son proporciones geometricas (distancias entre ojos, nariz y boca)
  final String? faceFeatures;

  // Constructor, aqui le pasamos los datos al crear un alumno
  Student({
    required this.id,
    required this.name,
    required this.shift,
    required this.specialty,
    required this.semester,
    required this.parentPhone,
    this.photoPath,
    this.faceFeatures,
  });

  // Convertimos el alumno a un mapa pa guardarlo en SQLite
  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'shift': shift,
      'specialty': specialty,
      'semester': semester,
      'parentPhone': parentPhone,
      'photoPath': photoPath,
      'faceFeatures': faceFeatures,
    };
  }

  // Tomamos un mapa de la BD y armamos el objeto Student de vuelta
  factory Student.fromMap(Map<String, dynamic> map) {
    return Student(
      id: map['id'],
      name: map['name'],
      shift: map['shift'],
      specialty: map['specialty'] ?? 'Programacion', // Default si no tenia (registros viejos)
      semester: map['semester'] ?? '1', // Default 1ro si no tenia dato
      parentPhone: map['parentPhone'],
      photoPath: map['photoPath'], // Null si no tiene foto todavia
      faceFeatures: map['faceFeatures'], // Null si no se le tomo biometria
    );
  }
}
