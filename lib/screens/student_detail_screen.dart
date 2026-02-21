// Pantalla de detalle de un alumno especifico
// Aqui puedes ver toda su informacion, historial de asistencias
// y justificar faltas pasadas si trajo su justificante
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:camera/camera.dart';
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as p;
import 'package:intl/intl.dart';
import '../models/student.dart';
import '../models/attendance.dart';
import '../services/database_helper.dart';

// Widget con estado porque el historial se carga de forma asincrona
class StudentDetailScreen extends StatefulWidget {
  // El alumno que queremos ver (viene de la pantalla anterior)
  final Student student;
  // Si viene en true, abre automaticamente el dialogo de justificacion al entrar
  final bool openJustifyOnOpen;

  const StudentDetailScreen({
    super.key,
    required this.student,
    this.openJustifyOnOpen = false, // Por default no abre el dialogo
  });

  @override
  State<StudentDetailScreen> createState() => _StudentDetailScreenState();
}

class _StudentDetailScreenState extends State<StudentDetailScreen> {
  // Historial de asistencias del alumno
  List<Attendance> _history = [];
  // Indicador de que estamos cargando los datos
  bool _loading = true;
  // Ruta del archivo adjunto cuando se justifica una falta con foto
  String? _attachmentPath;
  // Lista de camaras pa poder tomar foto de evidencia
  List<CameraDescription> _cameras = [];

  @override
  void initState() {
    super.initState();
    // Cargamos el historial al arrancar
    _loadHistory();
    // Inicializamos camaras pa si quieren adjuntar evidencia
    _initCameras();
    // Si nos mandaron con openJustifyOnOpen=true, abrimos el dialogo cuando ya cargue todo
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (widget.openJustifyOnOpen) {
        _showJustificationDialog();
      }
    });
  }

  // Cargamos el historial de asistencias del alumno de la BD
  Future<void> _loadHistory() async {
    final list = await DatabaseHelper.instance.getStudentAttendance(
      widget.student.id,
    );
    if (mounted) {
      setState(() {
        _history = list;
        _loading = false; // Ya termino de cargar
      });
    }
  }

  // Buscamos las camaras disponibles pa poder tomar foto de evidencia
  Future<void> _initCameras() async {
    try {
      _cameras = await availableCameras();
    } catch (_) {} // Si no hay camaras, no importa, el boton de adjuntar simplemente no funciona
  }

  // Abre la camara pa tomar una foto que sirve como evidencia de la justificacion
  // Regresa la ruta donde se guardo la foto, o null si cancelo o fallo
  Future<String?> _captureAttachment() async {
    if (_cameras.isEmpty) return null; // Sin camaras no hay foto
    final controller = CameraController(
      _cameras.first,
      ResolutionPreset.medium,
      enableAudio: false,
    );

    // Intentamos inicializar la camara
    try {
      await controller.initialize();
    } catch (e) {
      return null; // Si falla al inicializar, regresamos null
    }

    // Abrimos una pantalla nueva con el preview de la camara pa tomar la foto
    return await Navigator.push<String?>(
      context,
      MaterialPageRoute(
        builder: (ctx) {
          return Scaffold(
            appBar: AppBar(title: const Text('Capturar Evidencia')),
            body: Column(
              children: [
                // Preview de la camara ocupa la mayor parte de la pantalla
                Expanded(child: CameraPreview(controller)),
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: ElevatedButton.icon(
                    onPressed: () async {
                      try {
                        // Tomamos la foto
                        final shot = await controller.takePicture();
                        // La copiamos a la carpeta de documentos de la app
                        final dir = await getApplicationDocumentsDirectory();
                        final fileName =
                            'evidencia_${DateTime.now().millisecondsSinceEpoch}.jpg';
                        final newPath = p.join(dir.path, fileName);
                        await File(shot.path).copy(newPath);
                        // Regresamos la ruta de la foto guardada
                        if (context.mounted) Navigator.pop(ctx, newPath);
                      } catch (e) {
                        if (context.mounted) Navigator.pop(ctx, null);
                      }
                    },
                    icon: const Icon(Icons.camera_alt),
                    label: const Text('Tomar Foto'),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    ).whenComplete(() async {
      // Siempre cerramos la camara cuando termina (pa liberar recursos)
      await controller.dispose();
    });
  }

  // Dialogo para justificar una falta de un dia pasado
  // El usuario elige la fecha, escribe el motivo y puede adjuntar foto
  void _showJustificationDialog() {
    final reasonController = TextEditingController();
    // Por default seleccionamos ayer, la falta mas comun a justificar
    DateTime selectedDate = DateTime.now().subtract(
      const Duration(days: 1),
    );
    String? localAttachment = _attachmentPath;

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Justificar Inasistencia'),
        content: Column(
          mainAxisSize: MainAxisSize.min, // No mas grande de lo necesario
          children: [
            // Indicacion al usuario
            const Text('Selecciona la fecha que falto:'),
            const SizedBox(height: 10),

            // Boton pa abrir el date picker y elegir la fecha de la falta
            ElevatedButton(
              onPressed: () async {
                final picked = await showDatePicker(
                  context: context,
                  initialDate: selectedDate,
                  firstDate: DateTime(2024), // No antes de 2024
                  lastDate: DateTime.now(), // No en el futuro
                );
                if (picked != null) {
                  selectedDate = picked;
                }
              },
              child: const Text('Seleccionar Fecha'),
            ),
            const SizedBox(height: 10),

            // Campo de texto pa escribir el motivo (enfermedad, tramite, etc)
            TextField(
              controller: reasonController,
              decoration: const InputDecoration(
                labelText: 'Motivo (Enfermedad, Tramite...)',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 10),

            // Boton pa tomar foto de evidencia (justificante, receta, etc)
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () async {
                      final result = await _captureAttachment();
                      if (result != null) {
                        localAttachment = result;
                        setState(() {
                          _attachmentPath = result;
                        });
                      }
                    },
                    icon: const Icon(Icons.attachment),
                    label: const Text('Adjuntar evidencia'),
                  ),
                ),
              ],
            ),

            // Texto confirmando que ya tiene foto adjunta
            if (localAttachment != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  'Evidencia lista',
                  style: TextStyle(color: Colors.green[700]),
                ),
              ),
          ],
        ),
        actions: [
          // Boton de cancelar sin guardar nada
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancelar'),
          ),
          // Boton de guardar la justificacion
          ElevatedButton(
            onPressed: () async {
              // No guardamos si no tiene motivo escrito
              if (reasonController.text.isEmpty) return;
              // Guardamos la justificacion con toda la info
              await DatabaseHelper.instance.justifyAbsenceAdvanced(
                widget.student.id,
                selectedDate,
                reason: reasonController.text,
                attachmentPath: localAttachment,
              );
              Navigator.pop(context);
              _loadHistory(); // Recargamos el historial pa que se vea el cambio
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Justificacion Guardada')),
              );
            },
            child: const Text('Guardar'),
          ),
        ],
      ),
    );
  }

  // Dialogo pa corregir el estado de una asistencia ya registrada
  // Por ejemplo si por error se grabo como FALTA pero en realidad asistio
  void _showCorrectionDialog(Attendance record) {
    // Estado actual del registro, puede ser ASISTENCIA, FALTA o JUSTIFICADO
    String newStatus = record.status ?? 'ASISTENCIA';

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Corregir Registro'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Mostramos la fecha del registro que se va a corregir
            Text(
              'Fecha: ${DateFormat('dd/MM/yyyy HH:mm').format(DateTime.parse(record.timestamp))}',
            ),
            const SizedBox(height: 20),

            // Dropdown pa elegir el nuevo estado del registro
            DropdownButtonFormField<String>(
              initialValue: newStatus,
              decoration: const InputDecoration(
                labelText: 'Estado',
                border: OutlineInputBorder(),
              ),
              items: const [
                DropdownMenuItem(
                  value: 'ASISTENCIA',
                  child: Text('ASISTENCIA'),
                ),
                DropdownMenuItem(
                  value: 'JUSTIFICADO',
                  child: Text('JUSTIFICADO'),
                ),
                DropdownMenuItem(value: 'FALTA', child: Text('FALTA')),
              ],
              onChanged: (val) => newStatus = val!,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancelar'),
          ),
          ElevatedButton(
            onPressed: () async {
              // Creamos una copia del registro con el nuevo estado
              final newRecord = Attendance(
                id: record.id,         // Mismo ID pa actualizar el correcto
                studentId: record.studentId,
                timestamp: record.timestamp,
                type: record.type,
                status: newStatus,     // Aqui va el estado corregido
                notes: record.notes,   // Las notas se conservan
              );
              await DatabaseHelper.instance.updateAttendance(newRecord);
              Navigator.pop(context);
              _loadHistory(); // Refrescamos la lista pa ver el cambio
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Registro Corregido')),
              );
            },
            child: const Text('Actualizar'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      // La barra de arriba muestra el nombre del alumno
      appBar: AppBar(title: Text(widget.student.name)),
      // Boton flotante pa justificar falta
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _showJustificationDialog,
        label: const Text('JUSTIFICAR FALTA'),
        icon: const Icon(Icons.note_add),
        backgroundColor: const Color(0xFFB49658), // Dorado
      ),
      body: Column(
        children: [
          // HEADER: Foto del alumno e info basica
          Container(
            padding: const EdgeInsets.all(20),
            color: Colors.grey[100], // Fondito grisito
            child: Row(
              children: [
                // Foto redonda del alumno, si no tiene muestra un icono
                CircleAvatar(
                  radius: 40,
                  backgroundImage: widget.student.photoPath != null
                      ? FileImage(File(widget.student.photoPath!))
                      : null,
                  child: widget.student.photoPath == null
                      ? const Icon(Icons.person, size: 40)
                      : null,
                ),
                const SizedBox(width: 20),
                // Datos del alumno al lado de la foto
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.student.name,
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Text('Matricula: ${widget.student.id}'),
                      Text('Turno: ${widget.student.shift}'),
                      Text('Tel. Padres: ${widget.student.parentPhone}'),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 1),

          // Titulo de la seccion de historial
          const Padding(
            padding: EdgeInsets.all(12.0),
            child: Text(
              'Historial de Asistencias',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
            ),
          ),

          // HISTORIAL DE ASISTENCIAS: lista desplazable con todos los registros
          Expanded(
            child: _loading
                // Si esta cargando mostramos el spinner
                ? const Center(child: CircularProgressIndicator())
                : _history.isEmpty
                // Si no tiene ningun registro mostramos mensaje
                ? const Center(child: Text('Sin registros de asistencia'))
                // Si tiene registros los mostramos en una lista
                : ListView.builder(
                    itemCount: _history.length,
                    itemBuilder: (context, index) {
                      final record = _history[index];

                      // Color e icono segun el estado del registro
                      Color statusColor = Colors.green; // ASISTENCIA = verde
                      IconData statusIcon = Icons.check_circle;

                      if (record.status == 'JUSTIFICADO') {
                        statusColor = Colors.blue;          // JUSTIFICADO = azul
                        statusIcon = Icons.assignment_turned_in;
                      } else if (record.status == 'FALTA') {
                        statusColor = Colors.red;            // FALTA = rojo
                        statusIcon = Icons.cancel;
                      }

                      return ListTile(
                        leading: Icon(statusIcon, color: statusColor),
                        title: Text(_formatDateSafe(record.timestamp)),
                        subtitle: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Hora: ${_formatTimeSafe(record.timestamp)}'),
                            // Solo mostramos el estado si no es null
                            if (record.status != null)
                              Text(
                                record.status!,
                                style: TextStyle(
                                  color: statusColor,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            // Mostramos las notas si tiene (justificaciones)
                            if (record.notes != null)
                              Text(
                                'Nota: ${record.notes}',
                                style: const TextStyle(
                                  fontStyle: FontStyle.italic,
                                ),
                              ),
                          ],
                        ),
                        // Boton pa editar/corregir este registro
                        trailing: IconButton(
                          icon: const Icon(Icons.edit, color: Colors.grey),
                          onPressed: () => _showCorrectionDialog(record),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  // Formatea el timestamp a fecha legible en espanol (lunes 15 enero 2024)
  // Si el formato falla (por ejemplo si el dato esta corrupto) regresa el string tal cual
  String _formatDateSafe(String timestamp) {
    try {
      return DateFormat(
        'EEEE d MMMM y',
        'es_MX', // Formato en espanol de Mexico
      ).format(DateTime.parse(timestamp));
    } catch (e) {
      return timestamp; // Si falla, al menos mostramos algo
    }
  }

  // Formatea el timestamp a hora legible (12:30 PM)
  // Si falla regresa guiones pa que no truene la app
  String _formatTimeSafe(String timestamp) {
    try {
      return DateFormat.jm().format(DateTime.parse(timestamp));
    } catch (e) {
      return "--:--"; // Algo salio mal con el formato pero no tronamos
    }
  }
}
