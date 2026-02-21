// Modelo de Asistencia, aqui guardamos cada vez que alguien pasa
// ya sea que asistio, falto o trajo un justificante
class Attendance {
  // ID autogenerado por la base de datos, puede ser null si todavia no se guarda
  final int? id;
  // La matricula del alumno al que le pertenece este registro
  final String studentId;
  // Fecha y hora exacta en formato ISO8601 (ej: 2024-01-15T08:30:00)
  final String timestamp;
  // Tipo de registro: siempre es 'ENTRADA' por ahora
  final String type;
  // Estado del alumno: puede ser 'ASISTENCIA', 'FALTA' o 'JUSTIFICADO'
  final String? status;
  // Notas extras: la razon de la justificacion o info adicional en JSON
  final String? notes;

  // Constructor del modelo, los campos con ? son opcionales
  Attendance({
    this.id,
    required this.studentId,
    required this.timestamp,
    required this.type,
    this.status,
    this.notes,
  });

  // Convertimos el objeto a un mapa pa meterlo a SQLite
  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'studentId': studentId,
      'timestamp': timestamp,
      'type': type,
      'status': status,
      'notes': notes,
    };
  }

  // Sacamos la asistencia de la base de datos y la convertimos a objeto
  factory Attendance.fromMap(Map<String, dynamic> map) {
    return Attendance(
      id: map['id'],
      studentId: map['studentId'],
      // Ya viene como String ISO8601 directo de la BD, no hay que convertir
      timestamp: map['timestamp'],
      type: map['type'],
      status: map['status'],
      notes: map['notes'],
    );
  }
}
