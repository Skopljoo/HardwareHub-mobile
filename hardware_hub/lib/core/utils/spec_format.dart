import '../../data/models/component.dart';

/// Kratke specifikacije za prikaz u listama (chipovi).
List<String> keySpecs(Component c) {
  final s = c.specs;
  switch (c.category) {
    case ComponentCategory.cpu:
      return [c.socket ?? '', '${s['cores']}C/${s['threads']}T', '${s['boostClockGhz']} GHz', '${c.tdp} W'];
    case ComponentCategory.cooler:
      return [
        s['type'].toString(),
        if (c.isAio) '${c.radiatorMm} mm rad.' else '${c.heightMm} mm',
        'do ${c.maxTdp} W',
      ];
    case ComponentCategory.motherboard:
      return [c.socket ?? '', s['chipset'].toString(), c.formFactor ?? '', c.ramType ?? ''];
    case ComponentCategory.ram:
      return [c.ramType ?? '', '${s['capacityGb']} GB', '${c.modules}x modul', '${s['speedMhz']} MT/s', 'CL${s['casLatency']}'];
    case ComponentCategory.gpu:
      return ['${s['vramGb']} GB ${s['vramType']}', '${c.lengthMm} mm', '${c.tdp} W'];
    case ComponentCategory.storage:
      return [s['type'].toString(), _capacity(s['capacityGb'] as num), s['interface'].toString()];
    case ComponentCategory.psu:
      return ['${c.wattage} W', s['efficiency'].toString(), c.formFactor ?? '', if (s['atx3'] == true) 'ATX 3.x'];
    case ComponentCategory.pcCase:
      return [s['type'].toString(), 'GPU ≤ ${c.maxGpuLengthMm} mm', 'Hladnjak ≤ ${c.maxCoolerHeightMm} mm'];
  }
}

String _capacity(num gb) => gb >= 1000 ? '${(gb / 1000).toStringAsFixed(gb % 1000 == 0 ? 0 : 1)} TB' : '$gb GB';

const _labels = <String, (String, String)>{
  // ključ: (labela, jedinica)
  'socket': ('Socket', ''),
  'cores': ('Jezgre', ''),
  'threads': ('Niti', ''),
  'baseClockGhz': ('Bazni takt', 'GHz'),
  'boostClockGhz': ('Boost takt', 'GHz'),
  'integratedGraphics': ('Integrisana grafika', ''),
  'type': ('Tip', ''),
  'sockets': ('Podržani socketi', ''),
  'maxTdp': ('Maks. TDP hlađenja', 'W'),
  'heightMm': ('Visina', 'mm'),
  'radiatorMm': ('Radijator', 'mm'),
  'chipset': ('Čipset', ''),
  'formFactor': ('Format', ''),
  'ramType': ('Tip memorije', ''),
  'ramSlots': ('RAM slotovi', ''),
  'maxRamGb': ('Maks. RAM', 'GB'),
  'm2Slots': ('M.2 slotovi', ''),
  'capacityGb': ('Kapacitet', 'GB'),
  'modules': ('Broj modula', ''),
  'speedMhz': ('Brzina memorije', 'MT/s'),
  'casLatency': ('CAS latencija', 'CL'),
  'chipBrand': ('Proizvođač čipa', ''),
  'vramGb': ('VRAM', 'GB'),
  'vramType': ('Tip VRAM-a', ''),
  'lengthMm': ('Dužina', 'mm'),
  'slots': ('Širina', 'slota'),
  'powerConnector': ('Konektor napajanja', ''),
  'interface': ('Interfejs', ''),
  'readMbs': ('Sekvencijalno čitanje', 'MB/s'),
  'writeMbs': ('Sekvencijalno pisanje', 'MB/s'),
  'wattage': ('Snaga', 'W'),
  'efficiency': ('Efikasnost', ''),
  'modular': ('Modularno', ''),
  'atx3': ('ATX 3.x / 12V-2x6', ''),
  'supportedFormFactors': ('Podržane ploče', ''),
  'maxGpuLengthMm': ('Maks. dužina GPU-a', 'mm'),
  'maxCoolerHeightMm': ('Maks. visina hladnjaka', 'mm'),
  'maxRadiatorMm': ('Maks. radijator', 'mm'),
  'psuFormFactor': ('Format napajanja', ''),
};

const _hidden = {'wiki', 'searchQuery'};

/// Sve specifikacije kao (labela, vrijednost) parovi za ekran detalja.
List<(String, String)> specRows(Component c) {
  final rows = <(String, String)>[];
  for (final e in c.specs.entries) {
    if (_hidden.contains(e.key)) continue;
    final meta = _labels[e.key] ?? (e.key, '');
    final v = e.value;
    String value;
    if (v is bool) {
      value = v ? 'Da' : 'Ne';
    } else if (v is List) {
      value = v.join(', ');
    } else if (e.key == 'maxRadiatorMm' && v == 0) {
      value = 'Nije podržano';
    } else if (e.key == 'capacityGb') {
      value = _capacity(v as num);
    } else if (e.key == 'casLatency') {
      value = 'CL$v';
    } else {
      value = meta.$2.isEmpty ? '$v' : '$v ${meta.$2}';
    }
    rows.add((meta.$1, value));
  }
  if (c.category != ComponentCategory.psu) rows.add(('TDP / potrošnja', '${c.tdp} W'));
  rows.add(('Godina izlaska', '${c.releaseYear}'));
  rows.add(('Generacija / serija', c.generation));
  return rows;
}
