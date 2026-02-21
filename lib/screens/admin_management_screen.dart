import 'package:flutter/material.dart';
import '../services/database_helper.dart';

// Pantalla para gestionar a los admins (Solo el mero mero debería ver esto, pero bueno)
class AdminManagementScreen extends StatefulWidget {
  const AdminManagementScreen({super.key});

  @override
  State<AdminManagementScreen> createState() => _AdminManagementScreenState();
}

class _AdminManagementScreenState extends State<AdminManagementScreen> {
  List<Map<String, dynamic>> _users = [];
  bool _loading = true;

  // Controladores para el nuevo admin
  final _userController = TextEditingController();
  final _passController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _loadUsers();
  }

  // Cargar lista de admins desde la BD
  Future<void> _loadUsers() async {
    final list = await DatabaseHelper.instance.getAllUsers();
    if (mounted) {
      setState(() {
        _users = list;
        _loading = false;
      });
    }
  }

  // Agregar un nuevo admin
  Future<void> _addUser() async {
    final user = _userController.text.trim();
    final pass = _passController.text.trim();

    if (user.isEmpty || pass.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Escribe usuario y contraseña, no seas flojo.')),
      );
      return;
    }

    final result = await DatabaseHelper.instance.createUser(user, pass);
    if (result != -1) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Armado. Nuevo admin registrado.')),
      );
      _userController.clear();
      _passController.clear();
      _loadUsers();
      Navigator.pop(context); // Cerrar el diálogo
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Error. Igual y ese usuario ya existe.')),
      );
    }
  }

  // Borrar un admin (adiós popó)
  Future<void> _deleteUser(int id, String username) async {
    if (username == 'admin') {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Nel, no puedes borrar al jefe supremo.')),
      );
      return;
    }

    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('¿Seguro?'),
        content: Text('Vas a borrar a $username. No habrá vuelta atrás.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancelar')),
          TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('Bórralo', style: TextStyle(color: Colors.red))),
        ],
      ),
    );

    if (confirm == true) {
      await DatabaseHelper.instance.deleteUser(id);
      _loadUsers();
    }
  }

  // Mostrar el diálogo para agregar
  void _showAddDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Nuevo Admin'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _userController,
              decoration: const InputDecoration(labelText: 'Usuario', icon: Icon(Icons.person)),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _passController,
              decoration: const InputDecoration(labelText: 'Contraseña', icon: Icon(Icons.lock)),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
          ElevatedButton(onPressed: _addUser, child: const Text('Guardar')),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            color: Colors.grey[100],
            width: double.infinity,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('Gestión de Usuarios', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                ElevatedButton.icon(
                  onPressed: _showAddDialog,
                  icon: const Icon(Icons.add),
                  label: const Text('NUEVO ADMIN'),
                ),
              ],
            ),
          ),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _users.isEmpty
                    ? const Center(child: Text('No hay usuarios (¿Khé? Debería estar el admin)'))
                    : ListView.builder(
                        itemCount: _users.length,
                        itemBuilder: (context, index) {
                          final u = _users[index];
                          return ListTile(
                            leading: const CircleAvatar(child: Icon(Icons.admin_panel_settings)),
                            title: Text(u['username'], style: const TextStyle(fontWeight: FontWeight.bold)),
                            subtitle: Text('Rol: ${u['role']}'),
                            trailing: IconButton(
                              icon: const Icon(Icons.delete, color: Colors.grey),
                              onPressed: () => _deleteUser(u['id'], u['username']),
                            ),
                          );
                        },
                      ),
          ),
        ],
      ),
    );
  }
}
