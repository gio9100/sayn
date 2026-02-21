import 'dart:io';
import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as p;
import '../models/attendance.dart';
import '../models/student.dart';
import '../services/database_helper.dart';
import '../services/biometric_service.dart';
import 'admin_management_screen.dart';
import 'student_detail_screen.dart';

// Variables globales pa' comunicarnos entre widgets
final GlobalKey<RegisterStudentTabState> _registerTabKey =
    GlobalKey<RegisterStudentTabState>();

// Pantalla principal del Administrador
class AdminScreen extends StatefulWidget {
  const AdminScreen({super.key});

  @override
  State<AdminScreen> createState() => _AdminScreenState();
}

class _AdminScreenState extends State<AdminScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    // 3 pestañas: Alumnos, Reportes y Admins
    _tabController = TabController(length: 3, vsync: this);
  }

  // Dialogo para Editar Especialidades (Carreras)
  void _showManageSpecialtiesDialog() async {
    final TextEditingController specController = TextEditingController();
    List<String> specialties = [];

    // Intentamos cargar las especialidades. Si falla (por tabla inexistente tras update), avisamos.
    try {
      specialties = await DatabaseHelper.instance.getSpecialties();
    } catch (e) {
      if (mounted) {
        showDialog(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('⚠️ Actualización Necesaria'),
            content: const Text(
              'Parece que la base de datos se actualizó pero la app necesita reiniciarse para aplicar los cambios.\n\n'
              'Por favor, cierra la app completamente y vuelve a abrirla.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Entendido'),
              ),
            ],
          ),
        );
      }
      return; // No seguimos
    }

    // Función local pa' refrescar la lista dentro del dialogo
    // Usamos StatefulBuilder para que el dialogo se pueda redibujar solito
    if (!mounted) return;

    await showDialog(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setStateDialog) {
            return AlertDialog(
              title: const Text('Gestionar Especialidades'),
              content: SizedBox(
                width: double.maxFinite,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Lista de carreras existentes
                    Flexible(
                      child: ListView.builder(
                        shrinkWrap: true,
                        itemCount: specialties.length,
                        itemBuilder: (context, index) {
                          return ListTile(
                            title: Text(specialties[index]),
                            trailing: IconButton(
                              icon: const Icon(Icons.delete, color: Colors.red),
                              onPressed: () async {
                                // Borrar carrera
                                await DatabaseHelper.instance.deleteSpecialty(
                                  specialties[index],
                                );
                                final updated = await DatabaseHelper.instance
                                    .getSpecialties();
                                setStateDialog(
                                  () => specialties = updated,
                                ); // Actualizar lista visual
                              },
                            ),
                          );
                        },
                      ),
                    ),
                    const Divider(),
                    // Campo para agregar nueva
                    TextField(
                      controller: specController,
                      decoration: InputDecoration(
                        labelText: 'Nueva Especialidad',
                        suffixIcon: IconButton(
                          icon: const Icon(
                            Icons.add_circle,
                            color: Colors.green,
                          ),
                          onPressed: () async {
                            if (specController.text.isNotEmpty) {
                              await DatabaseHelper.instance.addSpecialty(
                                specController.text,
                              );
                              specController.clear();
                              final updated = await DatabaseHelper.instance
                                  .getSpecialties();
                              setStateDialog(() => specialties = updated);
                            }
                          },
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Cerrar'),
                ),
              ],
            );
          },
        );
      },
    );
    // Al cerrar, le avisamos a la pestaña de registro que recargue los datos
    _registerTabKey.currentState?.loadSpecialties();
  }

  // Dialogo para buscar y Editar un Alumno (Nombre, Carrera, etc.)
  void _showEditStudentDialog() {
    // Variable para guardar el ID que vamos a buscar
    String searchId = "";

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Editar Alumno'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('Ingresa la Matrícula del alumno a editar:'),
            TextField(
              onChanged: (val) => searchId = val,
              decoration: const InputDecoration(hintText: 'Ej. 12345'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancelar'),
          ),
          TextButton(
            child: const Text('Buscar'),
            onPressed: () async {
              Navigator.pop(context); // Cerrar dialogo de búsqueda
              final student = await DatabaseHelper.instance.getStudent(
                searchId,
              );
              if (student != null) {
                // Si existe, abrimos el mero editor
                if (mounted) _showEditorForm(student);
              } else {
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('No encontré a ese alumno.')),
                  );
                }
              }
            },
          ),
        ],
      ),
    );
  }

  // El formulario real de edición
  void _showEditorForm(Student student) async {
    final specList = await DatabaseHelper.instance.getSpecialties();
    final nameCtrl = TextEditingController(text: student.name);
    final phoneCtrl = TextEditingController(text: student.parentPhone);
    String selShift = student.shift;
    String selSpec = specList.contains(student.specialty)
        ? student.specialty
        : (specList.isNotEmpty ? specList.first : 'Programación');
    String selSem = student.semester;
    final semesters = ['1', '2', '3', '4', '5', '6'];

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setStateParams) {
          return AlertDialog(
            title: Text('Editando a ${student.id}'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: nameCtrl,
                    decoration: const InputDecoration(labelText: 'Nombre'),
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    initialValue: selShift,
                    items: ['Matutino', 'Vespertino']
                        .map((e) => DropdownMenuItem(value: e, child: Text(e)))
                        .toList(),
                    onChanged: (v) => setStateParams(() => selShift = v!),
                    decoration: const InputDecoration(labelText: 'Turno'),
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    initialValue: selSpec,
                    items: specList
                        .map((e) => DropdownMenuItem(value: e, child: Text(e)))
                        .toList(),
                    onChanged: (v) => setStateParams(() => selSpec = v!),
                    decoration: const InputDecoration(
                      labelText: 'Especialidad',
                    ),
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    initialValue: selSem,
                    items: semesters
                        .map((e) => DropdownMenuItem(value: e, child: Text(e)))
                        .toList(),
                    onChanged: (v) => setStateParams(() => selSem = v!),
                    decoration: const InputDecoration(labelText: 'Semestre'),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: phoneCtrl,
                    decoration: const InputDecoration(labelText: 'Teléfono'),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Cancelar'),
              ),
              ElevatedButton(
                onPressed: () async {
                  final updated = Student(
                    id: student.id, // ID no se cambia, es llave
                    name: nameCtrl.text,
                    shift: selShift,
                    specialty: selSpec,
                    semester: selSem,
                    parentPhone: phoneCtrl.text,
                    photoPath: student.photoPath, // Mantenemos foto
                    faceFeatures: student.faceFeatures, // Mantenemos biometría
                  );
                  await DatabaseHelper.instance.updateStudent(updated);
                  Navigator.pop(ctx);
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Datos actualizados.')),
                  );
                  // Refrescar lista de alumnos si estaba cargada
                  _registerTabKey.currentState?._loadStudents();
                  setState(() {});
                },
                child: const Text('Guardar Cambios'),
              ),
            ],
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('PANEL ADMINISTRATIVO'),
        actions: [
          // MENÚ HAMBURGUESA / OPCIONES
          PopupMenuButton<String>(
            onSelected: (value) {
              if (value == 'specialties') _showManageSpecialtiesDialog();
              if (value == 'edit_student') _showEditStudentDialog();
              if (value == 'logout') Navigator.pop(context); // Salir al Login
            },
            itemBuilder: (BuildContext context) {
              return [
                const PopupMenuItem(
                  value: 'specialties',
                  child: Row(
                    children: [
                      Icon(Icons.category, color: Colors.blue),
                      SizedBox(width: 8),
                      Text('Gestionar Especialidades'),
                    ],
                  ),
                ),
                const PopupMenuItem(
                  value: 'edit_student',
                  child: Row(
                    children: [
                      Icon(Icons.edit, color: Colors.orange),
                      SizedBox(width: 8),
                      Text('Editar Alumno'),
                    ],
                  ),
                ),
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
              ];
            },
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          indicatorColor: Colors.white,
          labelColor: Colors.white,
          unselectedLabelColor: Colors.white70,
          tabs: const [
            Tab(icon: Icon(Icons.person_add), text: 'ALUMNOS'),
            Tab(icon: Icon(Icons.list_alt), text: 'REPORTES'),
            Tab(icon: Icon(Icons.manage_accounts), text: 'ADMINISTRADORES'),
            Tab(icon: Icon(Icons.family_restroom), text: 'PADRES'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          RegisterStudentTab(key: _registerTabKey), // Pestaña 1 con Key
          const AbsenceReportTab(), // Pestaña 2
          const AdminManagementScreen(), // Pestaña 3
          const ParentsTab(), // Pestaña 4: NUEVA
        ],
      ),
    );
  }
}

// --- PESTAÑA DE REGISTRO Y LISTA ---
class RegisterStudentTab extends StatefulWidget {
  const RegisterStudentTab({super.key});

  @override
  State<RegisterStudentTab> createState() => RegisterStudentTabState();
}

// OJO: Le quité el guión bajo para que sea pública y podamos acceder al método loadSpecialties
class RegisterStudentTabState extends State<RegisterStudentTab> {
  final _formKey = GlobalKey<FormState>();

  final _idController = TextEditingController();
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();

  String _selectedShift = 'Matutino';
  String? _selectedSpecialty;
  String _selectedSemester = '1';

  List<String> _specialties = [];
  final List<String> _semesters = ['1', '2', '3', '4', '5', '6'];

  List<Student> _students = [];
  List<Student> _filteredStudents = [];
  String _searchQuery = '';
  String? _filterSpecialty;
  String? _filterSemester;

  CameraController? _cameraController;
  List<CameraDescription> _cameras = [];
  int _selectedCameraIndex = 0;
  String? _capturedImagePath;
  bool _showCamera = false;

  @override
  void initState() {
    super.initState();
    _initData();
  }

  @override
  void dispose() {
    _cameraController?.dispose();
    super.dispose();
  }

  Future<void> _initData() async {
    await _initCameras();
    await loadSpecialties(); // Primero carreras
    await _loadStudents(); // Luego alumnos
  }

  Future<void> _initCameras() async {
    _cameras = await availableCameras();
  }

  // Método público para recargar especialidades desde fuera (el Dialogo del padre)
  Future<void> loadSpecialties() async {
    final specs = await DatabaseHelper.instance.getSpecialties();
    setState(() {
      _specialties = specs;
      // Si la que teníamos seleccionada ya no existe, seleccionamos la primera
      if (_selectedSpecialty != null &&
          !_specialties.contains(_selectedSpecialty)) {
        _selectedSpecialty = _specialties.isNotEmpty
            ? _specialties.first
            : null;
      }
      // Si no hay nada seleccionado y hay opciones, agarramos la primera
      if (_specialties.isNotEmpty && _selectedSpecialty == null) {
        _selectedSpecialty = _specialties.first;
      }
    });
  }

  Future<void> _startCamera() async {
    if (_cameras.isEmpty) return;
    if (_cameraController != null) await _cameraController!.dispose();

    _cameraController = CameraController(
      _cameras[_selectedCameraIndex],
      ResolutionPreset.medium,
      enableAudio: false,
    );

    try {
      await _cameraController!.initialize();
      if (mounted) setState(() => _showCamera = true);
    } catch (e) {
      debugPrint("Error cámara: $e");
    }
  }

  void _switchCamera() {
    if (_cameras.length < 2) return;
    _selectedCameraIndex = (_selectedCameraIndex + 1) % _cameras.length;
    _startCamera();
  }

  Future<void> _loadStudents() async {
    final list = await DatabaseHelper.instance.getAllStudents();
    setState(() {
      _students = list;
      _applyFilters();
    });
  }

  void _applyFilters() {
    setState(() {
      _filteredStudents = _students.where((s) {
        final matchText =
            s.name.toLowerCase().contains(_searchQuery.toLowerCase()) ||
            s.id.toLowerCase().contains(_searchQuery.toLowerCase());
        final matchSpec =
            _filterSpecialty == null || s.specialty == _filterSpecialty;
        final matchSem =
            _filterSemester == null || s.semester == _filterSemester;
        return matchText && matchSpec && matchSem;
      }).toList();
    });
  }

  Future<void> _takePicture() async {
    if (_cameraController == null || !_cameraController!.value.isInitialized) {
      return;
    }
    try {
      final image = await _cameraController!.takePicture();
      setState(() {
        _capturedImagePath = image.path;
        _showCamera = false;
      });
    } catch (e) {
      debugPrint("Error foto: $e");
    }
  }

  Future<void> _deleteStudent(Student student) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Eliminar Alumno'),
        content: Text('¿Seguro que deseas eliminar a ${student.name}?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Eliminar', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );

    if (confirm == true) {
      await DatabaseHelper.instance.deleteStudent(student.id);
      _loadStudents();
    }
  }

  Future<void> _saveStudent() async {
    if (_formKey.currentState!.validate()) {
      if (_capturedImagePath == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              '¡Oye! Falta la foto, es necesaria para la biometría.',
            ),
          ),
        );
        return;
      }
      // Validar que tengamos especialidad seleccionada
      if (_selectedSpecialty == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Debes seleccionar una especialidad. Si no hay, agrégala en el menú.',
            ),
          ),
        );
        return;
      }

      String? features;
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (c) => const Center(child: CircularProgressIndicator()),
      );

      try {
        features = await BiometricService.extractFeaturesFromFile(
          File(_capturedImagePath!),
        );
      } catch (e) {
        debugPrint("Error biométrico: $e");
      }

      if (mounted) Navigator.pop(context);

      if (features == null) {
        if (mounted) {
          await showDialog(
            context: context,
            builder: (ctx) => AlertDialog(
              title: const Text('⚠️ Biometría Fallida'),
              content: const Text(
                'No te reconocí la cara.\n\nTips:\n1. Que haya luz.\n2. Quítate los lentes oscuros.\n3. Mira de frente.',
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('Vale'),
                ),
              ],
            ),
          );
        }
        return;
      }

      // Try-Catch para atrapar errores de DB
      try {
        final student = Student(
          id: _idController.text,
          name: _nameController.text,
          parentPhone: _phoneController.text,
          shift: _selectedShift,
          specialty: _selectedSpecialty!,
          semester: _selectedSemester,
          photoPath: _capturedImagePath,
          faceFeatures: features,
        );

        await DatabaseHelper.instance.createStudent(student);

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('¡Listo! Alumno registrado con biometría.'),
            ),
          );
          _idController.clear();
          _nameController.clear();
          _phoneController.clear();
          setState(() => _capturedImagePath = null);
          _loadStudents();
        }
      } catch (e) {
        // Aquí cachamos si la base de datos se pone roñosa
        if (mounted) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text('Error al guardar: $e')));
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        // --- COLUMNA IZQUIERDA: FORMULARIO ---
        Expanded(
          flex: 4,
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24.0),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'Registro de Alumno',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF800000),
                    ),
                  ),
                  const SizedBox(height: 15),

                  // CÁMARA
                  GestureDetector(
                    onTap: () {
                      _startCamera();
                    },
                    child: Container(
                      height: 200,
                      decoration: BoxDecoration(
                        color: Colors.grey[200],
                        border: Border.all(color: Colors.grey),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child:
                          _showCamera &&
                              _cameraController != null &&
                              _cameraController!.value.isInitialized
                          ? ClipRRect(
                              borderRadius: BorderRadius.circular(12),
                              child: Stack(
                                fit: StackFit.expand,
                                children: [
                                  CameraPreview(_cameraController!),
                                  Positioned(
                                    bottom: 10,
                                    left: 0,
                                    right: 0,
                                    child: Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: [
                                        IconButton(
                                          icon: const Icon(
                                            Icons.cameraswitch,
                                            color: Colors.white,
                                            size: 30,
                                          ),
                                          onPressed: _switchCamera,
                                        ),
                                        const SizedBox(width: 20),
                                        IconButton(
                                          icon: const Icon(
                                            Icons.camera,
                                            color: Colors.white,
                                            size: 50,
                                          ),
                                          onPressed: _takePicture,
                                        ),
                                        const SizedBox(width: 50),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            )
                          : _capturedImagePath != null
                          ? ClipRRect(
                              borderRadius: BorderRadius.circular(12),
                              child: Image.file(
                                File(_capturedImagePath!),
                                fit: BoxFit.cover,
                              ),
                            )
                          : const Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(Icons.face, size: 50, color: Colors.grey),
                                Text('Tocar para Iniciar Cámara'),
                              ],
                            ),
                    ),
                  ),
                  const SizedBox(height: 15),

                  Row(
                    children: [
                      Expanded(
                        child: TextFormField(
                          controller: _idController,
                          decoration: const InputDecoration(
                            labelText: 'Matrícula',
                            border: OutlineInputBorder(),
                            prefixIcon: Icon(Icons.badge),
                          ),
                          validator: (v) =>
                              v!.isEmpty ? 'Pon la matrícula' : null,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          initialValue: _selectedShift,
                          decoration: const InputDecoration(
                            labelText: 'Turno',
                            border: OutlineInputBorder(),
                          ),
                          items: const [
                            DropdownMenuItem(
                              value: 'Matutino',
                              child: Text('Matutino'),
                            ),
                            DropdownMenuItem(
                              value: 'Vespertino',
                              child: Text('Vespertino'),
                            ),
                          ],
                          onChanged: (val) =>
                              setState(() => _selectedShift = val!),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 15),

                  TextFormField(
                    controller: _nameController,
                    decoration: const InputDecoration(
                      labelText: 'Nombre Completo',
                      border: OutlineInputBorder(),
                      prefixIcon: Icon(Icons.person),
                    ),
                    validator: (v) => v!.isEmpty ? 'Pon el nombre' : null,
                  ),
                  const SizedBox(height: 15),

                  // COMBOS: ESPECIALIDAD Y SEMESTRE
                  Row(
                    children: [
                      Expanded(
                        flex: 2,
                        child: DropdownButtonFormField<String>(
                          initialValue:
                              _selectedSpecialty, // Puede ser null si no hay datos
                          decoration: const InputDecoration(
                            labelText: 'Especialidad',
                            border: OutlineInputBorder(),
                          ),
                          // Mapeamos la lista de la BD
                          items: _specialties
                              .map(
                                (e) =>
                                    DropdownMenuItem(value: e, child: Text(e)),
                              )
                              .toList(),
                          onChanged: (val) =>
                              setState(() => _selectedSpecialty = val!),
                          validator: (v) =>
                              v == null ? 'Elige una carrera' : null,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        flex: 1,
                        child: DropdownButtonFormField<String>(
                          initialValue: _selectedSemester,
                          decoration: const InputDecoration(
                            labelText: 'Semestre',
                            border: OutlineInputBorder(),
                          ),
                          items: _semesters
                              .map(
                                (e) =>
                                    DropdownMenuItem(value: e, child: Text(e)),
                              )
                              .toList(),
                          onChanged: (val) =>
                              setState(() => _selectedSemester = val!),
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 15),

                  TextFormField(
                    controller: _phoneController,
                    keyboardType: TextInputType.phone,
                    decoration: const InputDecoration(
                      labelText: 'Teléfono Padres',
                      border: OutlineInputBorder(),
                      prefixIcon: Icon(Icons.phone),
                    ),
                    validator: (v) => v!.isEmpty ? 'Pon el teléfono' : null,
                  ),
                  const SizedBox(height: 20),

                  ElevatedButton.icon(
                    onPressed: _saveStudent,
                    icon: const Icon(Icons.save),
                    label: const Text('GUARDAR ALUMNO'),
                    style: ElevatedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 18),
                      textStyle: const TextStyle(fontSize: 18),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        const VerticalDivider(width: 1),

        // --- COLUMNA DERECHA: DIRECTORIO ---
        Expanded(
          flex: 3,
          child: Column(
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                color: const Color(0xFFF5F5F5),
                width: double.infinity,
                child: const Text(
                  'Directorio de Alumnos',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                ),
              ),
              // Filtros
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                color: Colors.grey[100],
                child: Column(
                  children: [
                    TextField(
                      decoration: const InputDecoration(
                        hintText: 'Buscar...',
                        prefixIcon: Icon(Icons.search),
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                      onChanged: (val) {
                        _searchQuery = val;
                        _applyFilters();
                      },
                    ),
                    const SizedBox(height: 5),
                    Row(
                      children: [
                        Expanded(
                          child: DropdownButton<String>(
                            value: _filterSpecialty,
                            hint: const Text('Todas Especialidades'),
                            isExpanded: true,
                            underline: Container(height: 1, color: Colors.grey),
                            items: [
                              const DropdownMenuItem<String>(
                                value: null,
                                child: Text("Todas"),
                              ),
                              ..._specialties.map(
                                (e) => DropdownMenuItem<String>(
                                  value: e,
                                  child: Text(e),
                                ),
                              ),
                            ],
                            onChanged: (val) {
                              _filterSpecialty = val;
                              _applyFilters();
                            },
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: DropdownButton<String>(
                            value: _filterSemester,
                            hint: const Text('Todos Semestres'),
                            isExpanded: true,
                            underline: Container(height: 1, color: Colors.grey),
                            items: [
                              const DropdownMenuItem<String>(
                                value: null,
                                child: Text("Todas"),
                              ),
                              ..._semesters.map(
                                (e) => DropdownMenuItem<String>(
                                  value: e,
                                  child: Text(e),
                                ),
                              ),
                            ],
                            onChanged: (val) {
                              _filterSemester = val;
                              _applyFilters();
                            },
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              // Lista
              Expanded(
                child: _filteredStudents.isEmpty
                    ? const Center(child: Text('No encontré a nadie.'))
                    : ListView.separated(
                        itemCount: _filteredStudents.length,
                        separatorBuilder: (c, i) => const Divider(height: 1),
                        itemBuilder: (context, index) {
                          final s = _filteredStudents[index];
                          return ListTile(
                            onTap: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (c) =>
                                      StudentDetailScreen(student: s),
                                ),
                              );
                            },
                            leading: s.photoPath != null
                                ? CircleAvatar(
                                    backgroundImage: FileImage(
                                      File(s.photoPath!),
                                    ),
                                  )
                                : const CircleAvatar(child: Icon(Icons.person)),
                            title: Text(
                              s.name,
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            subtitle: Text(
                              '${s.id} • ${s.specialty} ${s.semester}º',
                            ),
                            trailing: IconButton(
                              icon: const Icon(Icons.delete, color: Colors.red),
                              onPressed: () => _deleteStudent(s),
                            ),
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

// --- PESTAÑA DE REPORTES AVANZADOS ---
class AbsenceReportTab extends StatefulWidget {
  const AbsenceReportTab({super.key});

  @override
  State<AbsenceReportTab> createState() => _AbsenceReportTabState();
}

class _AbsenceReportTabState extends State<AbsenceReportTab> {
  DateTime _selectedDate = DateTime.now();
  String _selectedShift = 'Matutino';
  List<Student> _absentees = [];
  List<Attendance> _attendances = [];
  bool _loading = false;
  int _totalStudents = 0;
  List<Student> _presentStudents = [];
  String _activeList = 'ausentes';
  String _searchQuery = '';
  String? _filterSpecialty;
  String? _filterSemester;
  List<String> _specialties = [];
  final List<String> _semesters = ['1', '2', '3', '4', '5', '6'];

  @override
  void initState() {
    super.initState();
    _generateReport();
    _loadSpecialties();
  }

  Future<void> _loadSpecialties() async {
    final specs = await DatabaseHelper.instance.getSpecialties();
    if (mounted) setState(() => _specialties = specs);
  }

  Future<void> _selectDate(BuildContext context) async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2024),
      lastDate: DateTime.now(),
    );
    if (picked != null && picked != _selectedDate) {
      setState(() {
        _selectedDate = picked;
      });
      _generateReport();
    }
  }

  void _generateReport() async {
    setState(() => _loading = true);

    // Obtener inasistencias
    final absenteesList = await DatabaseHelper.instance.getAbsenteesByDate(
      _selectedDate,
      _selectedShift,
    );

    // Obtener asistencias (para estadísticas)
    final attendanceList = await DatabaseHelper.instance.getAttendanceByDate(
      _selectedDate,
    );

    final allStudents = await DatabaseHelper.instance.getAllStudents();
    final shiftStudents = allStudents
        .where((s) => s.shift == _selectedShift)
        .length;

    List<Student> finalAbsentees = absenteesList;

    // Regla de Negocio: No mostrar "Faltas" hasta que pase la hora límite del turno
    // Matutino: 2:00 PM (14:00)
    // Vespertino: 6:00 PM (18:00)
    final now = DateTime.now();
    // Solo si estamos viendo el reporte de HOY
    if (_selectedDate.year == now.year &&
        _selectedDate.month == now.month &&
        _selectedDate.day == now.day) {
      if (_selectedShift == 'Matutino' && now.hour < 14) {
        finalAbsentees = []; // Todavía es temprano pa' decir que faltaron
      } else if (_selectedShift == 'Vespertino' && now.hour < 18) {
        finalAbsentees = [];
      }
    }

    setState(() {
      _absentees = finalAbsentees;
      _attendances =
          attendanceList; // Esto trae de TODO el día, habría que filtrar por turno si quisiéramos precisión milimétrica visual.
      _totalStudents = shiftStudents;
      _loading = false;
      final present = allStudents
          .where(
            (s) =>
                s.shift == _selectedShift &&
                !finalAbsentees.any((a) => a.id == s.id),
          )
          .toList();
      _presentStudents = present;
    });
  }

  List<Student> _getFilteredAbsentees() {
    return _absentees.where((s) {
      final mt =
          s.name.toLowerCase().contains(_searchQuery.toLowerCase()) ||
          s.id.toLowerCase().contains(_searchQuery.toLowerCase());
      final ms = _filterSpecialty == null || s.specialty == _filterSpecialty;
      final me = _filterSemester == null || s.semester == _filterSemester;
      return mt && ms && me;
    }).toList();
  }

  Future<void> _exportCsv() async {
    final dateStr =
        "${_selectedDate.year}-${_selectedDate.month.toString().padLeft(2, '0')}-${_selectedDate.day.toString().padLeft(2, '0')}";
    final list = _activeList == 'ausentes'
        ? _getFilteredAbsentees()
        : _presentStudents;
    final typeLabel = _activeList;
    const csvHeader = 'ID,Nombre,Especialidad,Semestre,Turno,Estado\n';
    final rows = list
        .map((s) {
          final estado = _activeList == 'ausentes' ? 'FALTA' : 'ASISTENCIA';
          final name = s.name.replaceAll(',', ' ');
          final spec = s.specialty.replaceAll(',', ' ');
          return '${s.id},$name,$spec,${s.semester},${s.shift},$estado';
        })
        .join('\n');
    final content = csvHeader + rows;
    try {
      final dir = await getApplicationDocumentsDirectory();
      final fileName =
          'reporte_${typeLabel}_${dateStr}_${_selectedShift.toLowerCase()}.csv';
      final path = p.join(dir.path, fileName);
      final f = File(path);
      await f.writeAsString(content);
      final uri = Uri.file(path);
      if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) {
        if (mounted) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text('Exportado en: $path')));
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('No se pudo exportar CSV')),
        );
      }
    }
  }

  Future<void> _notifyAllAbsentees() async {
    final list = _getFilteredAbsentees();
    if (list.isEmpty) return;
    final proceed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Notificar a todos'),
        content: Text('Se abrirá WhatsApp para ${list.length} ausentes.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Continuar'),
          ),
        ],
      ),
    );
    if (proceed != true) return;
    for (final s in list) {
      _sendWhatsApp(s.parentPhone, s.name);
    }
  }

  void _sendWhatsApp(String phone, String studentName) async {
    final dateStr =
        "${_selectedDate.day}/${_selectedDate.month}/${_selectedDate.year}";
    final message = Uri.encodeComponent(
      'Estimado padre de familia, le informamos del CBTIS 52 que el alumno(a) $studentName no registró asistencia el día $dateStr en el turno $_selectedShift.',
    );
    final url = Uri.parse('https://wa.me/$phone?text=$message');

    if (await canLaunchUrl(url)) {
      await launchUrl(url, mode: LaunchMode.externalApplication);
    } else {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('No se pudo abrir WhatsApp')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    // Calcular estadísticas simples
    final presentCount = _totalStudents - _absentees.length;
    final presencePercentage = _totalStudents == 0
        ? 0
        : (presentCount / _totalStudents * 100).toStringAsFixed(1);
    final filteredAbsentees = _absentees.where((s) {
      final mt =
          s.name.toLowerCase().contains(_searchQuery.toLowerCase()) ||
          s.id.toLowerCase().contains(_searchQuery.toLowerCase());
      final ms = _filterSpecialty == null || s.specialty == _filterSpecialty;
      final me = _filterSemester == null || s.semester == _filterSemester;
      return mt && ms && me;
    }).toList();

    return Padding(
      padding: const EdgeInsets.all(16.0),
      child: Column(
        children: [
          // Controles de Filtro
          Card(
            elevation: 2,
            child: Padding(
              padding: const EdgeInsets.all(12.0),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final isNarrow = constraints.maxWidth < 600;
                  final children = [
                    Expanded(
                      child: InkWell(
                        onTap: () => _selectDate(context),
                        child: InputDecorator(
                          decoration: const InputDecoration(
                            labelText: 'Fecha del Reporte',
                            border: OutlineInputBorder(),
                            prefixIcon: Icon(Icons.calendar_today),
                          ),
                          child: Text(
                            "${_selectedDate.day}/${_selectedDate.month}/${_selectedDate.year}",
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        initialValue: _selectedShift,
                        decoration: const InputDecoration(
                          border: OutlineInputBorder(),
                          labelText: 'Turno',
                        ),
                        items: const [
                          DropdownMenuItem(
                            value: 'Matutino',
                            child: Text('Matutino'),
                          ),
                          DropdownMenuItem(
                            value: 'Vespertino',
                            child: Text('Vespertino'),
                          ),
                        ],
                        onChanged: (val) {
                          setState(() => _selectedShift = val!);
                          _generateReport();
                        },
                      ),
                    ),
                  ];
                  if (isNarrow) {
                    return Column(
                      children: [
                        Row(children: [children[0]]),
                        const SizedBox(height: 10),
                        Row(children: [children[2]]),
                      ],
                    );
                  }
                  return Row(children: children);
                },
              ),
            ),
          ),
          const SizedBox(height: 10),

          // Tarjetas de Resumen
          LayoutBuilder(
            builder: (context, constraints) {
              final isNarrow = constraints.maxWidth < 600;
              final cards = [
                _StatCard(
                  title: 'Total Alumnos',
                  value: '$_totalStudents',
                  color: Colors.blue,
                ),
                _StatCard(
                  title: 'Presentes',
                  value: '$presentCount',
                  color: Colors.green,
                  selected: _activeList == 'presentes',
                  onTap: () => setState(() => _activeList = 'presentes'),
                ),
                _StatCard(
                  title: 'Ausentes',
                  value: '${_absentees.length}',
                  color: Colors.red,
                  selected: _activeList == 'ausentes',
                  onTap: () => setState(() => _activeList = 'ausentes'),
                ),
                _StatCard(
                  title: '% Asistencia',
                  value: '$presencePercentage%',
                  color: Colors.orange,
                ),
              ];
              if (isNarrow) {
                return Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: cards
                      .map(
                        (c) => SizedBox(
                          width:
                              (MediaQuery.of(context).size.width - 16) / 2 - 8,
                          child: c,
                        ),
                      )
                      .toList(),
                );
              }
              return Row(
                children: [
                  Expanded(child: cards[0]),
                  const SizedBox(width: 5),
                  Expanded(child: cards[1]),
                  const SizedBox(width: 5),
                  Expanded(child: cards[2]),
                  const SizedBox(width: 5),
                  Expanded(child: cards[3]),
                ],
              );
            },
          ),

          const SizedBox(height: 15),
          const Divider(),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8.0),
            child: Text(
              _activeList == 'ausentes'
                  ? "Lista de Inasistencias (Requieren Acción)"
                  : "Lista de Presentes",
              style: TextStyle(
                fontWeight: FontWeight.bold,
                color: _activeList == 'ausentes' ? Colors.red : Colors.green,
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  ElevatedButton.icon(
                    onPressed: _exportCsv,
                    icon: const Icon(Icons.file_download),
                    label: const Text('Exportar CSV'),
                  ),
                  if (_activeList == 'ausentes')
                    ElevatedButton.icon(
                      onPressed: _notifyAllAbsentees,
                      icon: const Icon(Icons.campaign),
                      label: const Text('Notificar a todos'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.red,
                        foregroundColor: Colors.white,
                      ),
                    ),
                ],
              ),
            ),
          ),

          if (_activeList == 'ausentes')
            Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: Padding(
                padding: const EdgeInsets.all(12.0),
                child: Column(
                  children: [
                    TextField(
                      decoration: const InputDecoration(
                        hintText: 'Buscar por nombre o matrícula',
                        prefixIcon: Icon(Icons.search),
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                      onChanged: (val) => setState(() => _searchQuery = val),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: DropdownButton<String>(
                            value: _filterSpecialty,
                            hint: const Text('Todas Especialidades'),
                            isExpanded: true,
                            underline: Container(height: 1, color: Colors.grey),
                            items: [
                              const DropdownMenuItem<String>(
                                value: null,
                                child: Text('Todas'),
                              ),
                              ..._specialties.map(
                                (e) => DropdownMenuItem<String>(
                                  value: e,
                                  child: Text(e),
                                ),
                              ),
                            ],
                            onChanged: (val) =>
                                setState(() => _filterSpecialty = val),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: DropdownButton<String>(
                            value: _filterSemester,
                            hint: const Text('Todos Semestres'),
                            isExpanded: true,
                            underline: Container(height: 1, color: Colors.grey),
                            items: [
                              const DropdownMenuItem<String>(
                                value: null,
                                child: Text('Todos'),
                              ),
                              ..._semesters.map(
                                (e) => DropdownMenuItem<String>(
                                  value: e,
                                  child: Text(e),
                                ),
                              ),
                            ],
                            onChanged: (val) =>
                                setState(() => _filterSemester = val),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),

          if (_loading)
            const CircularProgressIndicator()
          else if (_totalStudents == 0)
            const Expanded(
              child: Center(
                child: Text(
                  'No hay alumnos registrados en la Base de Datos.\nVe a la pestaña "ALUMNOS" para registrar.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Colors.red,
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            )
          else if (_activeList == 'ausentes' && filteredAbsentees.isEmpty)
            Expanded(
              child: Center(
                child: Text(
                  _getEmptyStateMessage(),
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.green, fontSize: 16),
                ),
              ),
            )
          else
            Expanded(
              child: ListView.builder(
                itemCount: _activeList == 'ausentes'
                    ? filteredAbsentees.length
                    : _presentStudents.length,
                itemBuilder: (context, index) {
                  final student = _activeList == 'ausentes'
                      ? filteredAbsentees[index]
                      : _presentStudents[index];
                  return Card(
                    margin: const EdgeInsets.only(bottom: 8),
                    child: ListTile(
                      leading: student.photoPath != null
                          ? CircleAvatar(
                              backgroundImage: FileImage(
                                File(student.photoPath!),
                              ),
                            )
                          : const CircleAvatar(child: Icon(Icons.person)),
                      title: Text(
                        student.name,
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      subtitle: Text(
                        'ID: ${student.id} • ${student.specialty} ${student.semester}º',
                      ),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (_activeList == 'ausentes')
                            ElevatedButton.icon(
                              icon: const Icon(
                                Icons.mark_chat_read,
                                color: Colors.white,
                                size: 16,
                              ),
                              label: const Text('NOTIFICAR'),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.green,
                                foregroundColor: Colors.white,
                              ),
                              onPressed: () => _sendWhatsApp(
                                student.parentPhone,
                                student.name,
                              ),
                            )
                          else
                            const Icon(Icons.check_circle, color: Colors.green),
                          const SizedBox(width: 8),
                          PopupMenuButton<String>(
                            onSelected: (v) {
                              if (v == 'detail') {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (c) =>
                                        StudentDetailScreen(student: student),
                                  ),
                                );
                              } else if (v == 'justify') {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (c) => StudentDetailScreen(
                                      student: student,
                                      openJustifyOnOpen: true,
                                    ),
                                  ),
                                );
                              }
                            },
                            itemBuilder: (c) => [
                              const PopupMenuItem(
                                value: 'detail',
                                child: Text('Ver detalle'),
                              ),
                              if (_activeList == 'ausentes')
                                const PopupMenuItem(
                                  value: 'justify',
                                  child: Text('Justificar falta'),
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
        ],
      ),
    );
  }

  String _getEmptyStateMessage() {
    final now = DateTime.now();
    if (_selectedDate.year == now.year &&
        _selectedDate.month == now.month &&
        _selectedDate.day == now.day) {
      if (_selectedShift == 'Matutino' && now.hour < 14) {
        return 'Aún es temprano para determinar faltas del Turno Matutino.\nEl reporte se genera después de las 2:00 PM.';
      }
      if (_selectedShift == 'Vespertino' && now.hour < 18) {
        return 'Aún es temprano para determinar faltas del Turno Vespertino.\nEl reporte se genera después de las 6:00 PM.';
      }
    }
    return '¡Excelente! Todos asistieron este día.';
  }
}

class _StatCard extends StatelessWidget {
  final String title;
  final String value;
  final Color color;
  final bool selected;
  final VoidCallback? onTap;
  const _StatCard({
    required this.title,
    required this.value,
    required this.color,
    this.selected = false,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final bg = selected ? color.withOpacity(0.2) : color.withOpacity(0.1);
    final bdr = selected ? 2.0 : 1.0;
    final child = Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: bg,
        border: Border.all(color: color, width: bdr),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        children: [
          Text(
            value,
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
          Text(
            title,
            style: TextStyle(fontSize: 12, color: color),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
    if (onTap != null) {
      return InkWell(onTap: onTap, child: child);
    }
    return child;
  }
}

// --- PESTAÑA DE GESTION DE PADRES DE FAMILIA ---
// Aqui el admin crea las cuentas de los papas y los une a sus hijos
class ParentsTab extends StatefulWidget {
  const ParentsTab({super.key});

  @override
  State<ParentsTab> createState() => _ParentsTabState();
}

class _ParentsTabState extends State<ParentsTab> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _passController = TextEditingController();

  List<Map<String, dynamic>> _parents = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadParents();
  }

  // Cargamos todos los papas registrados en la BD
  Future<void> _loadParents() async {
    setState(() => _loading = true);
    final list = await DatabaseHelper.instance.getAllParents();
    setState(() {
      _parents = list;
      _loading = false;
    });
  }

  // Crear una nueva cuenta de papa
  Future<void> _saveParent() async {
    if (_formKey.currentState!.validate()) {
      final res = await DatabaseHelper.instance.createParent(
        _nameController.text.trim(),
        _phoneController.text.trim(),
        _passController.text.trim(),
      );

      if (res != -1) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Padre registrado con éxito.')),
        );
        _nameController.clear();
        _phoneController.clear();
        _passController.clear();
        _loadParents();
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Ese teléfono ya está registrado con otro padre.')),
        );
      }
    }
  }

  // Borrar cuenta de un papa
  Future<void> _confirmDeleteParent(int id, String name) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Eliminar Cuenta'),
        content: Text('¿Seguro que quieres borrar la cuenta de $name?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('No')),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Sí, borrar')),
        ],
      ),
    );

    if (confirm == true) {
      await DatabaseHelper.instance.deleteParent(id);
      _loadParents();
    }
  }

  // Dialogo para unir al papa con un alumno mediante matricula
  Future<void> _linkStudent(int parentId) async {
    String studentId = "";
    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Vincular con Alumno'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('Ingresa la matrícula del hijo:'),
            TextField(
              onChanged: (v) => studentId = v,
              decoration: const InputDecoration(hintText: 'Ej. 12345'),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
          ElevatedButton(
            onPressed: () async {
              // Primero checamos si el alumno existe
              final student = await DatabaseHelper.instance.getStudent(studentId);
              if (student == null) {
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('No encontré ningún alumno con esa matrícula.')),
                  );
                }
                return;
              }

              // Vinculamos
              await DatabaseHelper.instance.linkParentStudent(parentId, studentId);
              if (mounted) {
                Navigator.pop(ctx);
                _loadParents(); // Recargamos pa mostrar el cambio
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Vínculo creado con éxito.')),
                );
              }
            },
            child: const Text('Vincular'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        // COLUMNA IZQUIERDA: REGISTRO
        Expanded(
          flex: 4,
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'Registrar Nuevo Padre',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF800000),
                    ),
                  ),
                  const SizedBox(height: 15),
                  TextFormField(
                    controller: _nameController,
                    decoration: const InputDecoration(
                      labelText: 'Nombre Completo',
                      border: OutlineInputBorder(),
                      prefixIcon: Icon(Icons.person),
                    ),
                    validator: (v) => v!.isEmpty ? 'Pon el nombre' : null,
                  ),
                  const SizedBox(height: 15),
                  TextFormField(
                    controller: _phoneController,
                    keyboardType: TextInputType.phone,
                    decoration: const InputDecoration(
                      labelText: 'Teléfono',
                      border: OutlineInputBorder(),
                      prefixIcon: Icon(Icons.phone),
                    ),
                    validator: (v) => v!.isEmpty ? 'Pon el teléfono' : null,
                  ),
                  const SizedBox(height: 15),
                  TextFormField(
                    controller: _passController,
                    decoration: const InputDecoration(
                      labelText: 'Contraseña (para su portal)',
                      border: OutlineInputBorder(),
                      prefixIcon: Icon(Icons.lock),
                    ),
                    validator: (v) => v!.isEmpty ? 'Pon una contraseña' : null,
                  ),
                  const SizedBox(height: 20),
                  ElevatedButton.icon(
                    onPressed: _saveParent,
                    icon: const Icon(Icons.person_add),
                    label: const Text('CREAR CUENTA DE PADRE'),
                    style: ElevatedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 18),
                      backgroundColor: const Color(0xFFB49658), // Dorado
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        
        const VerticalDivider(width: 1),

        // COLUMNA DERECHA: LISTA DE PADRES
        Expanded(
          flex: 6,
          child: Column(
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                color: Colors.grey[100],
                width: double.infinity,
                child: const Text(
                  'Cuentas de Padres y Vínculos',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
              Expanded(
                child: _loading
                    ? const Center(child: CircularProgressIndicator())
                    : _parents.isEmpty
                        ? const Center(child: Text('No hay padres registrados.'))
                        : ListView.builder(
                            itemCount: _parents.length,
                            itemBuilder: (context, index) {
                              final p = _parents[index];
                              return _ParentListItem(
                                parentItem: p,
                                onDelete: () => _confirmDeleteParent(p['id'], p['name']),
                                onLink: () => _linkStudent(p['id']),
                              );
                            },
                          ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

// Sub-widget para cada renglon de papa en la lista
class _ParentListItem extends StatelessWidget {
  final Map<String, dynamic> parentItem;
  final VoidCallback onDelete;
  final VoidCallback onLink;

  const _ParentListItem({
    required this.parentItem,
    required this.onDelete,
    required this.onLink,
  });

  @override
  Widget build(BuildContext context) {
    return ExpansionTile(
      leading: const Icon(Icons.family_restroom, color: Color(0xFFB49658)),
      title: Text(parentItem['name'], style: const TextStyle(fontWeight: FontWeight.bold)),
      subtitle: Text('Tel: ${parentItem['phone']}'),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            icon: const Icon(Icons.person_add_alt_1, color: Colors.blue),
            tooltip: 'Vincular hijo',
            onPressed: onLink,
          ),
          IconButton(
            icon: const Icon(Icons.delete, color: Colors.red),
            tooltip: 'Borrar papá',
            onPressed: onDelete,
          ),
        ],
      ),
      children: [
        // Aqui mostramos los hijos vinculados
        FutureBuilder<List<Student>>(
          future: DatabaseHelper.instance.getStudentsOfParent(parentItem['id']),
          builder: (context, snapshot) {
            if (!snapshot.hasData || snapshot.data!.isEmpty) {
              return const Padding(
                padding: EdgeInsets.all(8.0),
                child: Text('Sin hijos vinculados aún.', style: TextStyle(fontSize: 12, color: Colors.grey)),
              );
            }
            return Column(
              children: snapshot.data!.map((s) => ListTile(
                dense: true,
                leading: const Icon(Icons.child_care, size: 20),
                title: Text(s.name),
                subtitle: Text('Matrícula: ${s.id}'),
                trailing: IconButton(
                  icon: const Icon(Icons.link_off, size: 18, color: Colors.orange),
                  onPressed: () async {
                    await DatabaseHelper.instance.unlinkParentStudent(parentItem['id'], s.id);
                    // Como es un ExpansionTile no se puede redibujar facil sin un provider o algo asi
                    // pero para esta app sencilla, el usuario puede abrir/cerrar pa ver el cambio
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Vínculo eliminado. Cierra y abre la lista para ver el cambio.')),
                    );
                  },
                ),
              )).toList(),
            );
          },
        ),
      ],
    );
  }
}
