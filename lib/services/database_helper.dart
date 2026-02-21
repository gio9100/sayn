// Importamos lo que necesitamos pa manejar los datos y la BD
import 'dart:async';
import 'dart:io';
import 'dart:convert'; // Pa convertir cosas a JSON y viceversa
import 'package:path/path.dart';
import 'package:path_provider/path_provider.dart';
// Para Windows, Linux y Mac - sqflite normal no funciona en escritorio
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import '../models/student.dart';
import '../models/attendance.dart';

// Esta clase es la que maneja TODO lo de la base de datos
// Aqui guardamos alumnos, usuarios, asistencias y especialidades
class DatabaseHelper {

  // Patron Singleton: solo existe UNA instancia de esta clase en toda la app
  // Si creamos mas de una, puede haber problemas con la BD
  static final DatabaseHelper instance = DatabaseHelper._init();
  static Database? _database;

  // Constructor privado, nadie puede hacer 'new DatabaseHelper()' desde afuera
  DatabaseHelper._init();

  // Getter de la base de datos
  // Si ya esta abierta la regresamos, si no la abrimos primero
  Future<Database> get database async {
    if (_database != null) return _database!;
    // v6 pa asegurarse de que tenga los campos nuevos (semestre y especialidad)
    _database = await _initDB('sayn_database_v7.db'); // Subimos a la version 7 pa' los papas
    return _database!;
  }

  // Inicializamos la BD buscando donde guardar el archivo segun el sistema operativo
  Future<Database> _initDB(String filePath) async {
    // En escritorio (Windows, Linux, Mac) hay que usar FFI porque sqflite
    // normal solo funciona en movil
    if (Platform.isWindows || Platform.isLinux || Platform.isMacOS) {
      sqfliteFfiInit();
      final databaseFactory = databaseFactoryFfi;
      // Guardamos en la carpeta de documentos del usuario
      final appDocDir = await getApplicationDocumentsDirectory();
      final dbPath = join(appDocDir.path, filePath);
      return await databaseFactory.openDatabase(
        dbPath,
        options: OpenDatabaseOptions(
          version: 1, // En FFI usualmente se maneja asi o con scripts de migra
          onCreate: _createDB, // Crea las tablas la primera vez
        ),
      );
    }
    // En celular (Android/iOS) usamos el metodo normal de sqflite
    else {
      final dbPath = await getDatabasesPath();
      final path = join(dbPath, filePath);
      return await openDatabase(path, version: 1, onCreate: _createDB);
    }
  }

  // Se ejecuta una sola vez cuando se instala la app por primera vez
  // Aqui armamos todas las tablas que necesitamos
  Future _createDB(Database db, int version) async {
    // TABLA 1: Usuarios del sistema (los maestros y prefectos que usan la app)
    await db.execute('''
      CREATE TABLE users (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        username TEXT UNIQUE NOT NULL,
        password TEXT NOT NULL,
        role TEXT DEFAULT 'admin'
      )
    ''');

    // Metemos un admin por defecto pa que puedan entrar desde el primer dia
    // Despues pueden cambiar la contrasena desde la app
    await db.execute("INSERT INTO users (username, password, role) VALUES ('admin', 'admin123', 'superadmin')");

    // TABLA 2: Especialidades (las carreras que ofrece el CBTIS)
    await db.execute('''
      CREATE TABLE specialties (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT UNIQUE NOT NULL
      )
    ''');

    // Especialidades que vienen de fabrica, el admin puede agregar mas despues
    final defaultSpecialties = [
      'Programacion',
      'Contabilidad',
      'Administracion',
      'Electricidad',
      'Mecanica',
      'Laboratorista',
      'Logistica'
    ];
    // Las insertamos una por una
    for (String spec in defaultSpecialties) {
      await db.insert('specialties', {'name': spec});
    }

    // TABLA 3: Alumnos con todos sus datos
    await db.execute('''
      CREATE TABLE students (
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        shift TEXT NOT NULL,
        specialty TEXT NOT NULL,
        semester TEXT NOT NULL,
        parentPhone TEXT NOT NULL,
        photoPath TEXT,
        faceFeatures TEXT
      )
    ''');

    // TABLA 4: Registro de asistencias
    // Cada fila es un evento de entrada de un alumno en un dia
    await db.execute('''
      CREATE TABLE attendance (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        studentId TEXT NOT NULL,
        timestamp TEXT NOT NULL,
        type TEXT NOT NULL,
        status TEXT,
        notes TEXT,
        FOREIGN KEY (studentId) REFERENCES students (id)
      )
    ''');

    // TABLAS NUEVAS PARA PADRES (v7)
    await db.execute('''
      CREATE TABLE parents (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        phone TEXT UNIQUE NOT NULL,
        password TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE parent_student (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        parentId INTEGER NOT NULL,
        studentId TEXT NOT NULL,
        FOREIGN KEY (parentId) REFERENCES parents (id) ON DELETE CASCADE,
        FOREIGN KEY (studentId) REFERENCES students (id) ON DELETE CASCADE
      )
    ''');
  }

  // ==========================================
  //        SECCION: PADRES DE FAMILIA
  // ==========================================

  // Crear una nueva cuenta para un padre de familia
  Future<int> createParent(String name, String phone, String password) async {
    final db = await instance.database;
    try {
      return await db.insert('parents', {
        'name': name,
        'phone': phone,
        'password': password,
      });
    } catch (e) {
      return -1; // Numero ya registrado
    }
  }

  // Login para que el padre entre a ver a su hijo
  Future<Map<String, dynamic>?> loginParent(String phone, String password) async {
    final db = await instance.database;
    final results = await db.query(
      'parents',
      where: 'phone = ? AND password = ?',
      whereArgs: [phone, password],
    );
    return results.isNotEmpty ? results.first : null;
  }

  // Listar todos los padres (pa' que el admin los vea)
  Future<List<Map<String, dynamic>>> getAllParents() async {
    final db = await instance.database;
    return await db.query('parents', orderBy: 'name ASC');
  }

  // Borrar cuenta de padre
  Future<int> deleteParent(int id) async {
    final db = await instance.database;
    return await db.delete('parents', where: 'id = ?', whereArgs: [id]);
  }

  // Unir a un padre con un alumno mediante la matricula
  Future<int> linkParentStudent(int parentId, String studentId) async {
    final db = await instance.database;
    // Checamos si ya estan unidos pa no repetir
    final check = await db.query(
      'parent_student',
      where: 'parentId = ? AND studentId = ?',
      whereArgs: [parentId, studentId],
    );
    if (check.isNotEmpty) return 0;
    
    return await db.insert('parent_student', {
      'parentId': parentId,
      'studentId': studentId,
    });
  }

  // Quitar el link entre padre e hijo
  Future<int> unlinkParentStudent(int parentId, String studentId) async {
    final db = await instance.database;
    return await db.delete(
      'parent_student',
      where: 'parentId = ? AND studentId = ?',
      whereArgs: [parentId, studentId],
    );
  }

  // Traer los hijos vinculados a un padre especifico
  Future<List<Student>> getStudentsOfParent(int parentId) async {
    final db = await instance.database;
    final results = await db.rawQuery('''
      SELECT s.* FROM students s
      JOIN parent_student ps ON s.id = ps.studentId
      WHERE ps.parentId = ?
    ''', [parentId]);
    return results.map((m) => Student.fromMap(m)).toList();
  }

  // Traer los padres de un alumno (por si un alumno tiene varios papas registrados)
  Future<List<Map<String, dynamic>>> getParentsOfStudent(String studentId) async {
    final db = await instance.database;
    final results = await db.rawQuery('''
      SELECT p.* FROM parents p
      JOIN parent_student ps ON p.id = ps.parentId
      WHERE ps.studentId = ?
    ''', [studentId]);
    return results;
  }

  // ==========================================
  //        SECCION: USUARIOS (LOGIN)
  // ==========================================

  // Checar si el usuario y contrasena son correctos
  // Regresa los datos del usuario si existe, null si no
  Future<Map<String, dynamic>?> login(String user, String pass) async {
    final db = await instance.database;
    final result = await db.query(
      'users',
      where: 'username = ? AND password = ?',
      whereArgs: [user, pass],
    );
    // Si encontro algo, regresamos el primer resultado
    if (result.isNotEmpty) return result.first;
    return null; // Nope, no existe ese usuario
  }

  // Crear un nuevo usuario administrador
  // Regresa -1 si ya existe el nombre de usuario
  Future<int> createUser(String username, String password) async {
    final db = await instance.database;
    try {
      return await db.insert('users', {
        'username': username,
        'password': password,
        'role': 'admin'
      });
    } catch (e) {
      return -1; // El nombre ya estaba ocupado
    }
  }

  // Traer la lista de todos los usuarios del sistema
  Future<List<Map<String, dynamic>>> getAllUsers() async {
    final db = await instance.database;
    return await db.query('users');
  }

  // Borrar un usuario por su ID
  Future<int> deleteUser(int id) async {
    final db = await instance.database;
    return await db.delete('users', where: 'id = ?', whereArgs: [id]);
  }

  // ==========================================
  //        SECCION: ESPECIALIDADES
  // ==========================================

  // Traer todas las especialidades ordenadas por nombre A-Z
  Future<List<String>> getSpecialties() async {
    final db = await instance.database;
    final result = await db.query('specialties', orderBy: 'name ASC');
    // Convertimos la lista de mapas a lista de strings limpiecita
    return result.map((row) => row['name'] as String).toList();
  }

  // Agregar una nueva especialidad/carrera al sistema
  // Regresa -1 si ya existia esa especialidad
  Future<int> addSpecialty(String name) async {
    final db = await instance.database;
    try {
      return await db.insert('specialties', {'name': name});
    } catch (e) {
      return -1; // Ya existia, no se puede duplicar
    }
  }

  // Borrar una especialidad que ya no se imparte
  Future<int> deleteSpecialty(String name) async {
    final db = await instance.database;
    return await db.delete('specialties', where: 'name = ?', whereArgs: [name]);
  }

  // ==========================================
  //        SECCION: ALUMNOS
  // ==========================================

  // Guardar un alumno nuevo en la BD
  // Si ya existe uno con el mismo ID lo reemplaza (en caso de editar)
  Future<int> createStudent(Student student) async {
    final db = await instance.database;
    return await db.insert('students', student.toMap(),
        conflictAlgorithm: ConflictAlgorithm.replace);
  }

  // Buscar un alumno especifico por su matricula/ID
  // Regresa null si no existe
  Future<Student?> getStudent(String id) async {
    final db = await instance.database;
    final maps = await db.query(
      'students',
      where: 'id = ?',
      whereArgs: [id],
    );

    if (maps.isNotEmpty) {
      return Student.fromMap(maps.first);
    } else {
      return null; // No encontramos a nadie con ese ID
    }
  }

  // Traer todos los alumnos registrados, ordenados por nombre
  Future<List<Student>> getAllStudents() async {
    final db = await instance.database;
    final result = await db.query('students', orderBy: 'name ASC');
    return result.map((json) => Student.fromMap(json)).toList();
  }

  // Actualizar los datos de un alumno que ya existe
  Future<int> updateStudent(Student student) async {
    final db = await instance.database;
    return await db.update(
      'students',
      student.toMap(),
      where: 'id = ?',
      whereArgs: [student.id],
    );
  }

  // Borrar a un alumno y todas sus asistencias
  // CUIDADO: esto no se puede deshacer
  Future<void> deleteStudent(String id) async {
    final db = await instance.database;
    // Primero borramos sus asistencias pa no dejar datos huerfanos
    await db.delete('attendance', where: 'studentId = ?', whereArgs: [id]);
    // Luego borramos al alumno
    await db.delete('students', where: 'id = ?', whereArgs: [id]);
  }

  // ==========================================
  //        SECCION: ASISTENCIAS
  // ==========================================

  // Guardar un nuevo registro de asistencia
  Future<int> createAttendance(Attendance attendance) async {
    final db = await instance.database;
    return await db.insert('attendance', attendance.toMap());
  }

  // Ver si el alumno ya paso lista HOY
  // Util pa no registrarle doble asistencia en el mismo dia
  Future<Attendance?> getTodayAttendance(String studentId) async {
    final db = await instance.database;
    // Sacamos solo la fecha de hoy (YYYY-MM-DD) sin la hora
    final now = DateTime.now();
    final dateStr = now.toIso8601String().substring(0, 10);

    // Buscamos registros del alumno que empiecen con la fecha de hoy
    final maps = await db.query(
      'attendance',
      where: 'studentId = ? AND timestamp LIKE ?',
      whereArgs: [studentId, '$dateStr%'], // El % es comodin pa cualquier hora
    );

    if (maps.isNotEmpty) {
      return Attendance.fromMap(maps.first);
    }
    return null; // No fue hoy
  }

  // Traer todo el historial de asistencias de un alumno, del mas reciente al mas viejo
  Future<List<Attendance>> getStudentAttendance(String studentId) async {
    final db = await instance.database;
    final result = await db.query(
      'attendance',
      where: 'studentId = ?',
      whereArgs: [studentId],
      orderBy: 'timestamp DESC', // Mas reciente primero
    );
    return result.map((json) => Attendance.fromMap(json)).toList();
  }

  // Checar quien falto en un turno especifico tomando en cuenta las justificaciones
  // El limitTime ya no se usa activamente pero lo dejamos pa compatibilidad
  Future<List<Student>> getAbsenteesWithRules(DateTime date, String shift, DateTime limitTime) async {
    final db = await instance.database;
    final dateStr = date.toIso8601String().substring(0, 10);

    // Traemos todos los alumnos de ese turno
    final allStudents = await db.query('students', where: 'shift = ?', whereArgs: [shift]);

    List<Student> faltistas = [];

    // Revisamos uno por uno
    for (var sMap in allStudents) {
      final student = Student.fromMap(sMap);

      // Buscamos si tuvo alguna asistencia ese dia
      final attendanceList = await db.query(
        'attendance',
        where: 'studentId = ? AND timestamp LIKE ?',
        whereArgs: [student.id, '$dateStr%']
      );

      if (attendanceList.isEmpty) {
        // Ni siquiera tiene registro ese dia = FALTA
        faltistas.add(student);
      } else {
        final att = Attendance.fromMap(attendanceList.first);
        // Si esta justificado lo saltamos, no es faltista propiamente
        if (att.status == 'JUSTIFICADO') {
           continue;
        }
      }
    }
    return faltistas;
  }

  // Actualizar un registro de asistencia existente (por ejemplo pa corregir el estado)
  Future<int> updateAttendance(Attendance att) async {
    final db = await instance.database;
    return await db.update(
      'attendance',
      att.toMap(),
      where: 'id = ?',
      whereArgs: [att.id]
    );
  }

  // Justificar una falta de forma basica (solo con texto)
  Future<int> justifyAbsence(String studentId, DateTime date, String reason) async {
    final db = await instance.database;
    // Creamos un registro de JUSTIFICADO pa ese dia
    final att = Attendance(
      studentId: studentId,
      timestamp: date.toIso8601String(),
      type: 'ENTRADA',
      status: 'JUSTIFICADO',
      notes: reason // La razon en texto simple
    );
    return await db.insert('attendance', att.toMap());
  }

  // Justificar una falta con mas detalle, incluyendo archivo adjunto opcional
  Future<int> justifyAbsenceAdvanced(String studentId, DateTime date, {required String reason, String? attachmentPath}) async {
    final db = await instance.database;
    // Guardamos la razon y la ruta del documento como JSON en el campo notes
    final notesMap = {'reason': reason, 'attachmentPath': attachmentPath};
    final att = Attendance(
      studentId: studentId,
      timestamp: date.toIso8601String(),
      type: 'ENTRADA',
      status: 'JUSTIFICADO',
      notes: jsonEncode(notesMap), // Guardamos como JSON pa poder sacar los datos despues
    );
    return await db.insert('attendance', att.toMap());
  }

  // Traer los alumnos que faltaron en una fecha y turno especifico
  // Usamos el fin del dia como limite de tiempo
  Future<List<Student>> getAbsenteesByDate(DateTime date, String shift) async {
    return await getAbsenteesWithRules(date, shift, DateTime(date.year, date.month, date.day, 23, 59));
  }

  // Traer todos los registros de asistencia de un dia especifico
  // Ordenados del mas reciente al mas viejo
  Future<List<Attendance>> getAttendanceByDate(DateTime date) async {
    final db = await instance.database;
    final dateStr = date.toIso8601String().substring(0, 10);
    final result = await db.query(
      'attendance',
      where: 'timestamp LIKE ?',
      whereArgs: ['$dateStr%'],
      orderBy: 'timestamp DESC',
    );
    return result.map((json) => Attendance.fromMap(json)).toList();
  }
}
