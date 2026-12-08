import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/api/api_endpoints.dart';
import '../../../core/network/dio_client.dart';
import '../../../providers/core_providers.dart';
import '../domain/construction_calculator_engine.dart';

class ConstructionCalculatorFailure implements Exception {
  final String message;
  const ConstructionCalculatorFailure(this.message);

  @override
  String toString() => message;
}

abstract class ConstructionCalculatorRepository {
  Future<ConstructionCalculatorConfigDto> fetchConfig();

  Future<ConstructionEstimateResult> calculate(
    ConstructionCalculatorInputDto input,
  );

  Future<List<SavedConstructionProjectDto>> fetchSavedProjects({
    String? userId,
  });

  Future<SavedConstructionProjectDto> saveProject({
    required String projectName,
    required ConstructionCalculatorInputDto input,
    String? userId,
  });

  Future<void> deleteProject(String projectId);

  Future<void> submitQuotationRequest({
    required String customerName,
    required String phone,
    String? email,
    required String state,
    required String city,
    required double builtUpArea,
    required List<String> categoriesRequested,
    String? notes,
  });
}

class RemoteConstructionCalculatorRepository
    implements ConstructionCalculatorRepository {
  final BuildoraApiClient _client;

  const RemoteConstructionCalculatorRepository(this._client);

  @override
  Future<ConstructionCalculatorConfigDto> fetchConfig() async {
    try {
      final raw = await _client.get<Map<String, dynamic>>(
        ApiEndpoints.constructionCalculatorConfig,
        unwrap: false,
        parser: (d) => Map<String, dynamic>.from(d as Map),
      );
      return ConstructionCalculatorConfigDto.fromJson(raw);
    } catch (e) {
      throw ConstructionCalculatorFailure(
        'Unable to load master calculator configuration: $e',
      );
    }
  }

  @override
  Future<ConstructionEstimateResult> calculate(
    ConstructionCalculatorInputDto input,
  ) async {
    try {
      final data = await _client.post<Map<String, dynamic>>(
        ApiEndpoints.constructionCalculatorCalculate,
        data: input.toJson(),
        parser: (d) => Map<String, dynamic>.from(d as Map),
      );
      return ConstructionEstimateResult.fromApiJson(data);
    } catch (e) {
      throw ConstructionCalculatorFailure(
        'Unable to calculate construction estimate right now: $e',
      );
    }
  }

  @override
  Future<List<SavedConstructionProjectDto>> fetchSavedProjects({
    String? userId,
  }) async {
    try {
      final data = await _client.get<List<dynamic>>(
        ApiEndpoints.constructionCalculatorProjects,
        queryParameters:
            userId != null && userId.isNotEmpty ? {'userId': userId} : null,
        parser: (d) => List<dynamic>.from(d as List),
      );
      return data
          .whereType<Map>()
          .map(
            (e) => SavedConstructionProjectDto.fromJson(
              Map<String, dynamic>.from(e),
            ),
          )
          .toList();
    } catch (e) {
      throw ConstructionCalculatorFailure(
        'Unable to load saved construction projects: $e',
      );
    }
  }

  @override
  Future<SavedConstructionProjectDto> saveProject({
    required String projectName,
    required ConstructionCalculatorInputDto input,
    String? userId,
  }) async {
    try {
      final data = await _client.post<Map<String, dynamic>>(
        ApiEndpoints.constructionCalculatorProjects,
        data: {
          'projectName': projectName.trim(),
          'input': input.toJson(),
          if (userId != null && userId.isNotEmpty) 'userId': userId,
        },
        parser: (d) => Map<String, dynamic>.from(d as Map),
      );
      return SavedConstructionProjectDto.fromJson(data);
    } catch (e) {
      throw ConstructionCalculatorFailure(
        'Unable to save construction project: $e',
      );
    }
  }

  @override
  Future<void> deleteProject(String projectId) async {
    try {
      await _client.delete<dynamic>(
        ApiEndpoints.constructionCalculatorProjectById(projectId),
        unwrap: false,
      );
    } catch (e) {
      throw ConstructionCalculatorFailure(
        'Unable to delete saved project: $e',
      );
    }
  }

  @override
  Future<void> submitQuotationRequest({
    required String customerName,
    required String phone,
    String? email,
    required String state,
    required String city,
    required double builtUpArea,
    required List<String> categoriesRequested,
    String? notes,
  }) async {
    try {
      await _client.post<dynamic>(
        ApiEndpoints.constructionCalculatorQuotes,
        data: {
          'customerName': customerName.trim(),
          'phone': phone.trim(),
          if (email != null && email.trim().isNotEmpty) 'email': email.trim(),
          'state': state,
          'city': city,
          'builtUpArea': builtUpArea,
          'categoriesRequested': categoriesRequested,
          if (notes != null && notes.trim().isNotEmpty) 'notes': notes.trim(),
        },
        unwrap: false,
      );
    } catch (e) {
      throw ConstructionCalculatorFailure(
        'Unable to submit quotation request: $e',
      );
    }
  }
}

final constructionCalculatorRepositoryProvider =
    Provider<ConstructionCalculatorRepository>((ref) {
  return RemoteConstructionCalculatorRepository(ref.watch(apiClientProvider));
});

