import 'dart:convert';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../providers/core_providers.dart';

class ProjectMaterialItem {
  final String productId;
  final String name;
  final String slug;
  final String brand;
  final String unit;
  final double price;
  final int quantity;
  final String vendorId;
  final String vendorName;

  const ProjectMaterialItem({
    required this.productId,
    required this.name,
    required this.slug,
    this.brand = '',
    this.unit = 'unit',
    required this.price,
    this.quantity = 1,
    this.vendorId = 'vnd-apex-01',
    this.vendorName = 'Verified Buildora Supplier',
  });

  double get lineTotal => price * quantity;

  ProjectMaterialItem copyWith({int? quantity}) {
    return ProjectMaterialItem(
      productId: productId,
      name: name,
      slug: slug,
      brand: brand,
      unit: unit,
      price: price,
      quantity: quantity ?? this.quantity,
      vendorId: vendorId,
      vendorName: vendorName,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'productId': productId,
        'name': name,
        'slug': slug,
        'brand': brand,
        'unit': unit,
        'price': price,
        'quantity': quantity,
        'vendorId': vendorId,
        'vendorName': vendorName,
      };

  factory ProjectMaterialItem.fromJson(Map<String, dynamic> json) {
    return ProjectMaterialItem(
      productId: (json['productId'] ?? '').toString(),
      name: (json['name'] ?? 'Material').toString(),
      slug: (json['slug'] ?? '').toString(),
      brand: (json['brand'] ?? '').toString(),
      unit: (json['unit'] ?? 'unit').toString(),
      price: (json['price'] as num?)?.toDouble() ?? 0,
      quantity: ((json['quantity'] as num?)?.toInt() ?? 1).clamp(1, 9999),
      vendorId: (json['vendorId'] ?? 'vnd-apex-01').toString(),
      vendorName:
          (json['vendorName'] ?? 'Verified Buildora Supplier').toString(),
    );
  }
}

class SiteProjectEntity {
  final String id;
  final String title;
  final String type; // RESIDENTIAL | COMMERCIAL | RENOVATION
  final String location;
  final String pincode;
  final double budget;
  final String notes;
  final String status; // PLANNING | ACTIVE | COMPLETED
  final List<ProjectMaterialItem> materials;
  final String createdAt;

  const SiteProjectEntity({
    required this.id,
    required this.title,
    this.type = 'RESIDENTIAL',
    required this.location,
    required this.pincode,
    this.budget = 0,
    this.notes = '',
    this.status = 'ACTIVE',
    this.materials = const [],
    this.createdAt = '',
  });

  double get estimatedMaterialCost =>
      materials.fold<double>(0, (sum, m) => sum + m.lineTotal);

  SiteProjectEntity copyWith({
    String? title,
    String? type,
    String? location,
    String? pincode,
    double? budget,
    String? notes,
    String? status,
    List<ProjectMaterialItem>? materials,
  }) {
    return SiteProjectEntity(
      id: id,
      title: title ?? this.title,
      type: type ?? this.type,
      location: location ?? this.location,
      pincode: pincode ?? this.pincode,
      budget: budget ?? this.budget,
      notes: notes ?? this.notes,
      status: status ?? this.status,
      materials: materials ?? this.materials,
      createdAt: createdAt,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'title': title,
        'type': type,
        'location': location,
        'pincode': pincode,
        'budget': budget,
        'notes': notes,
        'status': status,
        'materials': materials.map((m) => m.toJson()).toList(),
        'createdAt': createdAt,
      };

  factory SiteProjectEntity.fromJson(Map<String, dynamic> json) {
    final rawMaterials = json['materials'];
    final list = rawMaterials is List
        ? rawMaterials
            .whereType<Map>()
            .map((e) => ProjectMaterialItem.fromJson(
                  e.map((k, v) => MapEntry(k.toString(), v)),
                ))
            .where((m) => m.productId.isNotEmpty)
            .toList()
        : const <ProjectMaterialItem>[];
    return SiteProjectEntity(
      id: (json['id'] ?? '').toString(),
      title: (json['title'] ?? 'Untitled Site Project').toString(),
      type: (json['type'] ?? 'RESIDENTIAL').toString().toUpperCase(),
      location: (json['location'] ?? 'Bengaluru').toString(),
      pincode: (json['pincode'] ?? '560001').toString(),
      budget: (json['budget'] as num?)?.toDouble() ?? 0,
      notes: (json['notes'] ?? '').toString(),
      status: (json['status'] ?? 'ACTIVE').toString().toUpperCase(),
      materials: list,
      createdAt: (json['createdAt'] ?? '').toString(),
    );
  }
}

class ProjectsNotifier extends Notifier<List<SiteProjectEntity>> {
  static const String _storageKey = 'buildora_site_projects_json';

  @override
  List<SiteProjectEntity> build() {
    final cache = ref.watch(localCacheProvider);
    final raw = cache.getCustomString(_storageKey);
    if (raw == null || raw.isEmpty) {
      return const [];
    }
    try {
      final decoded = jsonDecode(raw);
      if (decoded is List) {
        return decoded
            .whereType<Map>()
            .map((e) => SiteProjectEntity.fromJson(
                  e.map((k, v) => MapEntry(k.toString(), v)),
                ))
            .where((p) => p.id.isNotEmpty)
            .toList();
      }
    } catch (_) {
      // Ignore corrupt cache
    }
    return const [];
  }

  Future<void> _persist(List<SiteProjectEntity> list) async {
    state = list;
    await ref
        .read(localCacheProvider)
        .saveCustomString(_storageKey, jsonEncode(list.map((e) => e.toJson()).toList()));
  }

  Future<SiteProjectEntity> createProject({
    required String title,
    String type = 'RESIDENTIAL',
    required String location,
    required String pincode,
    double budget = 0,
    String notes = '',
  }) async {
    final created = SiteProjectEntity(
      id: 'proj-${DateTime.now().millisecondsSinceEpoch}',
      title: title.trim(),
      type: type.trim().toUpperCase(),
      location: location.trim(),
      pincode: pincode.trim(),
      budget: budget,
      notes: notes.trim(),
      status: 'ACTIVE',
      materials: const [],
      createdAt: DateTime.now().toIso8601String(),
    );
    await _persist([created, ...state]);
    return created;
  }

  Future<void> deleteProject(String projectId) async {
    await _persist(state.where((p) => p.id != projectId).toList());
  }

  Future<void> updateStatus(String projectId, String status) async {
    await _persist([
      for (final p in state)
        if (p.id == projectId) p.copyWith(status: status) else p,
    ]);
  }

  Future<void> addMaterial(
    String projectId,
    ProjectMaterialItem material,
  ) async {
    await _persist([
      for (final p in state)
        if (p.id == projectId) _mergeMaterial(p, material) else p,
    ]);
  }

  Future<void> updateMaterialQty(
    String projectId,
    String productId,
    int quantity,
  ) async {
    await _persist([
      for (final p in state)
        if (p.id == projectId)
          p.copyWith(
            materials: quantity <= 0
                ? p.materials.where((m) => m.productId != productId).toList()
                : [
                    for (final m in p.materials)
                      if (m.productId == productId)
                        m.copyWith(quantity: quantity)
                      else
                        m,
                  ],
          )
        else
          p,
    ]);
  }

  SiteProjectEntity _mergeMaterial(
    SiteProjectEntity project,
    ProjectMaterialItem incoming,
  ) {
    final idx =
        project.materials.indexWhere((m) => m.productId == incoming.productId);
    if (idx < 0) {
      return project.copyWith(materials: [...project.materials, incoming]);
    }
    return project.copyWith(
      materials: [
        for (var i = 0; i < project.materials.length; i++)
          if (i == idx)
            project.materials[i].copyWith(
              quantity: project.materials[i].quantity + incoming.quantity,
            )
          else
            project.materials[i],
      ],
    );
  }
}

final projectsProvider =
    NotifierProvider<ProjectsNotifier, List<SiteProjectEntity>>(
  ProjectsNotifier.new,
);
