import 'api_client.dart';

/// Repositorio para la base de datos relacional (PostgreSQL): Mascotas y Auditoría.
class ApiDogRepository {
  final ApiClient _api;
  ApiDogRepository(this._api);

  Future<List<Map<String, dynamic>>> listDogs() async {
    final res = await _api.get('/dogs');
    return List<Map<String, dynamic>>.from(res as List);
  }

  Future<Map<String, dynamic>> createDog({
    required String name,
    String breed = 'Mestizo',
    double? weightKg,
    String notes = '',
  }) async {
    final res = await _api.post('/dogs', {
      'name': name,
      'breed': breed,
      if (weightKg != null) 'weightKg': weightKg,
      'notes': notes,
    });
    return Map<String, dynamic>.from(res as Map);
  }

  Future<void> deleteDog(String id) async {
    await _api.delete('/dogs/$id');
  }

  Future<List<Map<String, dynamic>>> listAudit() async {
    final res = await _api.get('/audit');
    return List<Map<String, dynamic>>.from(res as List);
  }
}
