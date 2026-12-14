import 'package:flutter_test/flutter_test.dart';
import 'package:hardware_hub/data/models/component.dart';
import 'package:hardware_hub/domain/compatibility_service.dart';

Component _c(ComponentCategory cat, String id, {int tdp = 0, Map<String, dynamic> specs = const {}}) => Component(
      id: id,
      category: cat,
      name: id,
      brand: 'Test',
      priceKm: 100,
      releaseYear: 2024,
      generation: 'test',
      tdp: tdp,
      specs: specs,
    );

void main() {
  const service = CompatibilityService();

  final cpuAm5 = _c(ComponentCategory.cpu, 'cpu-am5', tdp: 120, specs: {'socket': 'AM5'});
  final moboAm5 = _c(ComponentCategory.motherboard, 'mobo-am5', tdp: 50, specs: {
    'socket': 'AM5',
    'formFactor': 'ATX',
    'ramType': 'DDR5',
    'ramSlots': 4,
  });
  final moboItx = _c(ComponentCategory.motherboard, 'mobo-itx', tdp: 35, specs: {
    'socket': 'AM5',
    'formFactor': 'Mini-ITX',
    'ramType': 'DDR5',
    'ramSlots': 2,
  });
  final ddr4 = _c(ComponentCategory.ram, 'ddr4', tdp: 6, specs: {'ramType': 'DDR4', 'modules': 2});
  final ddr5x4 = _c(ComponentCategory.ram, 'ddr5x4', tdp: 12, specs: {'ramType': 'DDR5', 'modules': 4});
  final itxCase = _c(ComponentCategory.pcCase, 'itx-case', specs: {
    'supportedFormFactors': ['Mini-ITX'],
    'maxGpuLengthMm': 300,
    'maxCoolerHeightMm': 70,
    'maxRadiatorMm': 0,
    'psuFormFactor': 'SFX',
  });
  final longGpu = _c(ComponentCategory.gpu, 'gpu', tdp: 450, specs: {'lengthMm': 336});
  final weakCooler = _c(ComponentCategory.cooler, 'cooler', tdp: 5, specs: {
    'type': 'Zračni',
    'sockets': ['AM4', 'AM5'],
    'maxTdp': 65,
    'heightMm': 54,
  });

  test('ispravan build nema problema', () {
    final r = service.check({ComponentCategory.cpu: cpuAm5, ComponentCategory.motherboard: moboAm5});
    expect(r.issues, isEmpty);
    expect(r.totalTdp, 170);
  });

  test('socket mismatch', () {
    final cpu = _c(ComponentCategory.cpu, 'intel', tdp: 125, specs: {'socket': 'LGA1700'});
    final r = service.check({ComponentCategory.cpu: cpu, ComponentCategory.motherboard: moboAm5});
    expect(r.hasErrors, isTrue);
  });

  test('DDR4 u DDR5 ploči i previše modula', () {
    expect(service.check({ComponentCategory.motherboard: moboAm5, ComponentCategory.ram: ddr4}).errors, hasLength(1));
    expect(service.check({ComponentCategory.motherboard: moboItx, ComponentCategory.ram: ddr5x4}).errors, hasLength(1));
  });

  test('ATX ploča ne staje u ITX kućište, GPU predug', () {
    final r = service.check({
      ComponentCategory.motherboard: moboAm5,
      ComponentCategory.pcCase: itxCase,
      ComponentCategory.gpu: longGpu,
    });
    expect(r.errors, hasLength(2));
  });

  test('hladnjak preslab za CPU', () {
    final r = service.check({ComponentCategory.cpu: cpuAm5, ComponentCategory.cooler: weakCooler});
    expect(r.errors.single.title, 'Hladnjak je preslab');
  });

  test('PSU: preslabo, na granici, ok', () {
    Component psu(int w) => _c(ComponentCategory.psu, 'psu$w', specs: {'wattage': w, 'formFactor': 'ATX'});
    final base = {ComponentCategory.cpu: cpuAm5, ComponentCategory.gpu: longGpu}; // 570 W
    expect(service.check({...base, ComponentCategory.psu: psu(550)}).hasErrors, isTrue);
    final edge = service.check({...base, ComponentCategory.psu: psu(650)});
    expect(edge.hasErrors, isFalse);
    expect(edge.hasWarnings, isTrue);
    expect(service.check({...base, ComponentCategory.psu: psu(750)}).issues, isEmpty);
    expect(service.recommendedPsu(570), 750);
  });

  test('ATX napajanje u SFX kućištu', () {
    final psu = _c(ComponentCategory.psu, 'atx', specs: {'wattage': 750, 'formFactor': 'ATX'});
    final r = service.check({ComponentCategory.psu: psu, ComponentCategory.pcCase: itxCase});
    expect(r.hasErrors, isTrue);
  });
}
