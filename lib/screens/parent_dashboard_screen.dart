// Dashboard donde el padre ve la asistencia de sus hijos vinculados
// Mostramos estadisticas rapidas y el historial de cada alumno
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../models/parent.dart';
import '../models/student.dart';
import '../models/attendance.dart';
import '../services/database_helper.dart';
import 'package:intl/intl.dart';
import 'dart:io';

class ParentDashboardScreen extends StatefulWidget {
  final Parent parent;
  const ParentDashboardScreen({super.key, required this.parent});

  @override
  State<ParentDashboardScreen> createState() => _ParentDashboardScreenState();
}

class _ParentDashboardScreenState extends State<ParentDashboardScreen> {
  List<Student> _children = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  // Cargamos los hijos vinculados a este padre
  Future<void> _loadData() async {
    setState(() => _loading = true);
    try {
      final list = await DatabaseHelper.instance.getStudentsOfParent(
        widget.parent.id!,
      );
      setState(() {
        _children = list;
        _loading = false;
      });
    } catch (e) {
      if (mounted) {
        setState(() => _loading = false);
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Error al cargar hijos: $e')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[100],
      appBar: AppBar(
        title: Text('HOLA, ${widget.parent.name.split(' ')[0].toUpperCase()}'),
        backgroundColor: const Color(0xFFB49658),
        actions: [
          // Menu desplegable para cerrar sesion
          PopupMenuButton<String>(
            onSelected: (val) {
              if (val == 'logout') {
                Navigator.of(context).popUntil((route) => route.isFirst);
              }
            },
            itemBuilder: (c) => [
              const PopupMenuItem(
                value: 'logout',
                child: Row(
                  children: [
                    Icon(Icons.exit_to_app, color: Colors.red),
                    SizedBox(width: 8),
                    Text('Cerrar Sesión'),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _children.isEmpty
          ? _buildEmptyState()
          : _buildChildrenList(),
    );
  }

  // Si el padre no tiene hijos vinculados todavia
  Widget _buildEmptyState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.person_search, size: 80, color: Colors.grey),
            const SizedBox(height: 20),
            Text(
              'No tienes hijos vinculados',
              style: GoogleFonts.poppins(
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
            const Text(
              'Pide en el area administrativa que vinculen la matricula de tu hijo a tu cuenta.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.grey),
            ),
            const SizedBox(height: 30),
            ElevatedButton(onPressed: _loadData, child: const Text('RECARGAR')),
          ],
        ),
      ),
    );
  }

  // Lista de hijos con su info y graficas rapidas
  Widget _buildChildrenList() {
    return ListView(
      primary: true,
      padding: const EdgeInsets.all(16),
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 20),
          child: Text(
            'MIS HIJOS REGISTRADOS',
            style: GoogleFonts.poppins(
              fontSize: 14,
              fontWeight: FontWeight.bold,
              color: Colors.grey[700],
              letterSpacing: 1.2,
            ),
          ),
        ),
        ..._children.map((child) => _ChildCard(student: child)),
      ],
    );
  }
}

// Widget de tarjeta para cada hijo
class _ChildCard extends StatefulWidget {
  final Student student;
  const _ChildCard({required this.student});

  @override
  State<_ChildCard> createState() => _ChildCardState();
}

class _ChildCardState extends State<_ChildCard> {
  List<Attendance> _history = [];
  bool _loadingDetails = true;
  int _asistencias = 0;
  int _faltas = 0;
  int _justificados = 0;

  @override
  void initState() {
    super.initState();
    _loadDetails();
  }

  Future<void> _loadDetails() async {
    final list = await DatabaseHelper.instance.getStudentAttendance(
      widget.student.id,
    );
    int a = 0, f = 0, j = 0;
    for (var r in list) {
      if (r.status == 'ASISTENCIA') a++;
      if (r.status == 'FALTA') f++;
      if (r.status == 'JUSTIFICADO') j++;
    }
    if (mounted) {
      setState(() {
        _history = list;
        _asistencias = a;
        _faltas = f;
        _justificados = j;
        _loadingDetails = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 20),
      elevation: 4,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
      child: Column(
        children: [
          // Info superior: Foto y nombre
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 35,
                  backgroundImage: widget.student.photoPath != null
                      ? FileImage(File(widget.student.photoPath!))
                      : null,
                  child: widget.student.photoPath == null
                      ? const Icon(Icons.person, size: 30)
                      : null,
                ),
                const SizedBox(width: 15),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.student.name,
                        style: GoogleFonts.poppins(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Text(
                        'Matricula: ${widget.student.id} | ${widget.student.specialty}',
                        style: const TextStyle(
                          color: Colors.grey,
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          const Divider(height: 1),

          // Estadisticas rapidas
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 15),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _StatItem(
                  label: 'ASISTENCIAS',
                  count: _asistencias,
                  color: Colors.green,
                ),
                _StatItem(label: 'FALTAS', count: _faltas, color: Colors.red),
                _StatItem(
                  label: 'JUSTIFICADOS',
                  count: _justificados,
                  color: Colors.blue,
                ),
              ],
            ),
          ),

          // Boton para ver historial completo
          ExpansionTile(
            title: const Text('Ver Historial Reciente'),
            leading: const Icon(Icons.history),
            children: [
              if (_loadingDetails)
                const Padding(
                  padding: EdgeInsets.all(20),
                  child: CircularProgressIndicator(),
                )
              else if (_history.isEmpty)
                const Padding(
                  padding: EdgeInsets.all(20),
                  child: Text('Sin registros aun'),
                )
              else
                SizedBox(
                  height: 300,
                  child: ListView.separated(
                    itemCount: _history.length > 20 ? 20 : _history.length,
                    separatorBuilder: (c, i) => const Divider(height: 1),
                    itemBuilder: (c, i) {
                      final r = _history[i];
                      return ListTile(
                        dense: true,
                        title: Text(_formatDate(r.timestamp)),
                        subtitle: Text('Estado: ${r.status}'),
                        trailing: Icon(
                          r.status == 'ASISTENCIA'
                              ? Icons.check_circle
                              : r.status == 'FALTA'
                              ? Icons.cancel
                              : Icons.info,
                          color: r.status == 'ASISTENCIA'
                              ? Colors.green
                              : r.status == 'FALTA'
                              ? Colors.red
                              : Colors.blue,
                        ),
                      );
                    },
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  String _formatDate(String ts) {
    try {
      final dt = DateTime.parse(ts);
      return DateFormat('EEEE d MMMM, y', 'es_MX').format(dt);
    } catch (e) {
      return ts;
    }
  }
}

// Sub-widget para los cuadros de estadisticas
class _StatItem extends StatelessWidget {
  final String label;
  final int count;
  final Color color;

  const _StatItem({
    required this.label,
    required this.count,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          '$count',
          style: GoogleFonts.poppins(
            fontSize: 24,
            fontWeight: FontWeight.bold,
            color: color,
          ),
        ),
        Text(
          label,
          style: GoogleFonts.poppins(
            fontSize: 10,
            fontWeight: FontWeight.bold,
            color: Colors.grey,
          ),
        ),
      ],
    );
  }
}
