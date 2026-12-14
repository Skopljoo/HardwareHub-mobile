import 'dart:convert';

import 'package:flutter/material.dart';

/// 8 glavnih kategorija komponenti (redoslijed = redoslijed slotova u Builderu).
enum ComponentCategory {
  cpu('cpu', 'CPU', 'Procesor', Icons.memory),
  cooler('cooler', 'Hladnjak', 'CPU hladnjak', Icons.ac_unit),
  motherboard('motherboard', 'Ploča', 'Matična ploča', Icons.developer_board),
  ram('ram', 'RAM', 'Memorija (RAM)', Icons.view_week),
  gpu('gpu', 'GPU', 'Grafička kartica', Icons.videogame_asset),
  storage('storage', 'Storage', 'Skladištenje (SSD / NVMe / HDD)', Icons.storage),
  psu('psu', 'PSU', 'Napajanje', Icons.bolt),
  pcCase('case', 'Kućište', 'Kućište', Icons.desktop_windows);

  const ComponentCategory(this.key, this.shortLabel, this.label, this.icon);

  final String key;
  final String shortLabel;
  final String label;
  final IconData icon;

  static ComponentCategory fromKey(String key) =>
      ComponentCategory.values.firstWhere((c) => c.key == key);
}

/// Jedna hardverska komponenta. Zajednička polja su kolone u bazi,
/// a specifične specifikacije se čuvaju kao JSON mapa ([specs]).
class Component {
  const Component({
    required this.id,
    required this.category,
    required this.name,
    required this.brand,
    required this.priceKm,
    required this.releaseYear,
    required this.generation,
    required this.tdp,
    required this.specs,
  });

  final String id;
  final ComponentCategory category;
  final String name;
  final String brand;
  final double priceKm;
  final int releaseYear;
  final String generation;

  /// TDP / procijenjena potrošnja komponente u W (za PSU = 0).
  final int tdp;
  final Map<String, dynamic> specs;

  // ---- tipizirani pristup specifikacijama ----
  String? _str(String k) => specs[k]?.toString();
  int _int(String k) => (specs[k] as num?)?.toInt() ?? 0;
  List<String> _list(String k) => (specs[k] as List?)?.map((e) => e.toString()).toList() ?? const [];

  String? get socket => _str('socket');
  String? get ramType => _str('ramType');
  String? get formFactor => _str('formFactor');
  int get ramSlots => _int('ramSlots');
  int get modules => _int('modules');
  List<String> get supportedSockets => _list('sockets');
  int get maxTdp => _int('maxTdp');
  int get heightMm => _int('heightMm');
  int get radiatorMm => _int('radiatorMm');
  bool get isAio => _str('type') == 'AIO';
  int get lengthMm => _int('lengthMm');
  int get maxGpuLengthMm => _int('maxGpuLengthMm');
  int get maxCoolerHeightMm => _int('maxCoolerHeightMm');
  int get maxRadiatorMm => _int('maxRadiatorMm');
  List<String> get supportedFormFactors => _list('supportedFormFactors');
  String? get psuFormFactor => _str('psuFormFactor');
  int get wattage => _int('wattage');

  /// Naslov Wikipedia članka o seriji / tehnologiji komponente.
  String get wikiTitle => _str('wiki') ?? name;

  /// Kratak upit za pretragu tržišta (npr. "RTX 4060").
  String get searchQuery => _str('searchQuery') ?? name;

  factory Component.fromSeed(Map<String, dynamic> j) => Component(
        id: j['id'] as String,
        category: ComponentCategory.fromKey(j['category'] as String),
        name: j['name'] as String,
        brand: j['brand'] as String,
        priceKm: (j['price'] as num).toDouble(),
        releaseYear: (j['year'] as num).toInt(),
        generation: j['generation'] as String,
        tdp: (j['tdp'] as num).toInt(),
        specs: Map<String, dynamic>.from(j['specs'] as Map),
      );

  factory Component.fromDb(Map<String, Object?> row) => Component(
        id: row['id'] as String,
        category: ComponentCategory.fromKey(row['category'] as String),
        name: row['name'] as String,
        brand: row['brand'] as String,
        priceKm: (row['price'] as num).toDouble(),
        releaseYear: (row['release_year'] as num).toInt(),
        generation: row['generation'] as String,
        tdp: (row['tdp'] as num).toInt(),
        specs: Map<String, dynamic>.from(jsonDecode(row['specs'] as String) as Map),
      );

  Map<String, Object?> toDb() => {
        'id': id,
        'category': category.key,
        'name': name,
        'brand': brand,
        'price': priceKm,
        'release_year': releaseYear,
        'generation': generation,
        'tdp': tdp,
        'specs': jsonEncode(specs),
      };

  @override
  bool operator ==(Object other) => other is Component && other.id == id;

  @override
  int get hashCode => id.hashCode;
}
