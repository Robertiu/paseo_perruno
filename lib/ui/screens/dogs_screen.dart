import 'package:flutter/material.dart';
import '../../data/api_client.dart';
import '../../data/api_dog_repository.dart';

/// Pantalla para administrar mascotas en PostgreSQL (Base Relacional).
class DogsScreen extends StatefulWidget {
  final ApiClient api;
  const DogsScreen({super.key, required this.api});

  @override
  State<DogsScreen> createState() => _DogsScreenState();
}

class _DogsScreenState extends State<DogsScreen> {
  late final ApiDogRepository _repo = ApiDogRepository(widget.api);
  List<Map<String, dynamic>> _dogs = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final dogs = await _repo.listDogs();
      if (mounted) setState(() => _dogs = dogs);
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _addDog() async {
    final nameCtrl = TextEditingController();
    final breedCtrl = TextEditingController(text: 'Mestizo');
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Registrar Mascota (PostgreSQL)'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Nombre')),
            TextField(controller: breedCtrl, decoration: const InputDecoration(labelText: 'Raza')),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Guardar')),
        ],
      ),
    );
    if (ok == true && nameCtrl.text.trim().isNotEmpty) {
      await _repo.createDog(name: nameCtrl.text.trim(), breed: breedCtrl.text.trim());
      await _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Mis Mascotas (SQL)')),
      floatingActionButton: FloatingActionButton(onPressed: _addDog, child: const Icon(Icons.add)),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(child: Text(_error!, style: const TextStyle(color: Colors.red)))
              : _dogs.isEmpty
                  ? const Center(child: Text('No hay mascotas registradas aún.'))
                  : ListView.builder(
                      itemCount: _dogs.length,
                      itemBuilder: (_, i) {
                        final d = _dogs[i];
                        return ListTile(
                          leading: const Icon(Icons.pets),
                          title: Text(d['name'] ?? ''),
                          subtitle: Text('Raza: ${d['breed'] ?? 'Mestizo'} • v${d['version']}'),
                          trailing: IconButton(
                            icon: const Icon(Icons.delete_outline),
                            onPressed: () async {
                              await _repo.deleteDog(d['id'].toString());
                              await _load();
                            },
                          ),
                        );
                      },
                    ),
    );
  }
}
