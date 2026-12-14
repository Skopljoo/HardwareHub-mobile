import '../data/models/component.dart';

enum IssueSeverity { error, warning }

class CompatibilityIssue {
  const CompatibilityIssue({
    required this.severity,
    required this.title,
    required this.message,
    required this.categories,
  });

  final IssueSeverity severity;
  final String title;
  final String message;

  /// Kategorije (slotovi) na koje se problem odnosi.
  final Set<ComponentCategory> categories;

  bool get isError => severity == IssueSeverity.error;
}

class CompatibilityReport {
  const CompatibilityReport({
    required this.issues,
    required this.totalTdp,
    required this.recommendedPsuW,
  });

  final List<CompatibilityIssue> issues;

  /// Zbir TDP-a odabranih komponenti (W).
  final int totalTdp;

  /// totalTdp × 1.25, zaokruženo na sljedećih 50 W.
  final int recommendedPsuW;

  List<CompatibilityIssue> get errors => issues.where((i) => i.isError).toList();
  List<CompatibilityIssue> get warnings => issues.where((i) => !i.isError).toList();
  bool get hasErrors => issues.any((i) => i.isError);
  bool get hasWarnings => issues.any((i) => !i.isError);
  bool get isCompatible => !hasErrors;

  bool affects(ComponentCategory c, {bool errorsOnly = false}) =>
      issues.any((i) => i.categories.contains(c) && (!errorsOnly || i.isError));
}

/// Čista Dart klasa – bez Fluttera i baze, lako se testira.
class CompatibilityService {
  const CompatibilityService();

  /// Rezerva snage napajanja (25 %).
  static const double psuHeadroom = 1.25;

  int totalTdp(Map<ComponentCategory, Component> parts) => parts.entries
      .where((e) => e.key != ComponentCategory.psu)
      .fold(0, (sum, e) => sum + e.value.tdp);

  int recommendedPsu(int tdp) {
    if (tdp <= 0) return 0;
    final raw = (tdp * psuHeadroom).ceil();
    return ((raw + 49) ~/ 50) * 50;
  }

  CompatibilityReport check(Map<ComponentCategory, Component> parts) {
    final issues = <CompatibilityIssue>[];
    final cpu = parts[ComponentCategory.cpu];
    final cooler = parts[ComponentCategory.cooler];
    final mobo = parts[ComponentCategory.motherboard];
    final ram = parts[ComponentCategory.ram];
    final gpu = parts[ComponentCategory.gpu];
    final psu = parts[ComponentCategory.psu];
    final pcCase = parts[ComponentCategory.pcCase];

    void err(String title, String msg, Set<ComponentCategory> cats) => issues.add(
        CompatibilityIssue(severity: IssueSeverity.error, title: title, message: msg, categories: cats));
    void warn(String title, String msg, Set<ComponentCategory> cats) => issues.add(
        CompatibilityIssue(severity: IssueSeverity.warning, title: title, message: msg, categories: cats));

    // 1. CPU ↔ matična ploča (socket)
    if (cpu != null && mobo != null && cpu.socket != mobo.socket) {
      err(
        'Socket se ne poklapa',
        '${cpu.name} koristi ${cpu.socket}, a ${mobo.name} ima ${mobo.socket} socket.',
        {ComponentCategory.cpu, ComponentCategory.motherboard},
      );
    }

    // 2. Matična ploča ↔ RAM (tip i broj modula)
    if (mobo != null && ram != null) {
      if (mobo.ramType != ram.ramType) {
        err(
          'Pogrešan tip memorije',
          '${mobo.name} podržava ${mobo.ramType}, a odabrani RAM je ${ram.ramType}.',
          {ComponentCategory.motherboard, ComponentCategory.ram},
        );
      }
      if (ram.modules > mobo.ramSlots) {
        err(
          'Nema dovoljno RAM slotova',
          'Kit ima ${ram.modules} modula, a ploča ima samo ${mobo.ramSlots} slota.',
          {ComponentCategory.motherboard, ComponentCategory.ram},
        );
      }
    }

    // 3. Matična ploča ↔ kućište (format)
    if (mobo != null && pcCase != null && !pcCase.supportedFormFactors.contains(mobo.formFactor)) {
      err(
        'Ploča ne staje u kućište',
        '${mobo.formFactor} ploča nije podržana. ${pcCase.name} prima: '
            '${pcCase.supportedFormFactors.join(', ')}.',
        {ComponentCategory.motherboard, ComponentCategory.pcCase},
      );
    }

    // 4. CPU ↔ hladnjak (socket i TDP)
    if (cpu != null && cooler != null) {
      if (!cooler.supportedSockets.contains(cpu.socket)) {
        err(
          'Hladnjak ne podržava socket',
          '${cooler.name} podržava ${cooler.supportedSockets.join(', ')} – nema ${cpu.socket}.',
          {ComponentCategory.cpu, ComponentCategory.cooler},
        );
      }
      if (cooler.maxTdp < cpu.tdp) {
        err(
          'Hladnjak je preslab',
          '${cooler.name} hladi do ${cooler.maxTdp} W, a ${cpu.name} ima TDP ${cpu.tdp} W.',
          {ComponentCategory.cpu, ComponentCategory.cooler},
        );
      }
    }

    // 4b. Hladnjak ↔ kućište (visina / radijator)
    if (cooler != null && pcCase != null) {
      if (cooler.isAio) {
        if (cooler.radiatorMm > pcCase.maxRadiatorMm) {
          err(
            'Radijator ne staje',
            pcCase.maxRadiatorMm == 0
                ? '${pcCase.name} ne podržava AIO radijatore.'
                : 'Radijator ${cooler.radiatorMm} mm, a kućište prima najviše ${pcCase.maxRadiatorMm} mm.',
            {ComponentCategory.cooler, ComponentCategory.pcCase},
          );
        }
      } else if (cooler.heightMm > pcCase.maxCoolerHeightMm) {
        err(
          'Hladnjak je previsok',
          '${cooler.name} je visok ${cooler.heightMm} mm, kućište dozvoljava ${pcCase.maxCoolerHeightMm} mm.',
          {ComponentCategory.cooler, ComponentCategory.pcCase},
        );
      }
    }

    // 5. GPU ↔ kućište (dužina)
    if (gpu != null && pcCase != null && gpu.lengthMm > pcCase.maxGpuLengthMm) {
      err(
        'Grafička kartica je preduga',
        '${gpu.name} je duga ${gpu.lengthMm} mm, a ${pcCase.name} prima najviše ${pcCase.maxGpuLengthMm} mm.',
        {ComponentCategory.gpu, ComponentCategory.pcCase},
      );
    }

    // 5b. Napajanje ↔ kućište (ATX vs SFX)
    if (psu != null && pcCase != null && pcCase.psuFormFactor == 'SFX' && psu.formFactor != 'SFX') {
      err(
        'Napajanje ne staje u kućište',
        '${pcCase.name} prima samo SFX napajanja, a ${psu.name} je ${psu.formFactor}.',
        {ComponentCategory.psu, ComponentCategory.pcCase},
      );
    }

    // 6. Ukupna potrošnja ↔ napajanje
    final tdp = totalTdp(parts);
    final recommended = recommendedPsu(tdp);
    if (psu != null && tdp > 0) {
      final needed = tdp * psuHeadroom;
      if (psu.wattage < tdp) {
        err(
          'Napajanje je preslabo',
          '${psu.wattage} W je manje od procijenjene potrošnje ($tdp W). Preporuka: najmanje $recommended W.',
          {ComponentCategory.psu},
        );
      } else if (psu.wattage < needed) {
        warn(
          'Napajanje je na granici',
          '${psu.wattage} W pokriva potrošnju ($tdp W), ali bez 25 % rezerve. Preporuka: $recommended W.',
          {ComponentCategory.psu},
        );
      }
    }

    return CompatibilityReport(issues: issues, totalTdp: tdp, recommendedPsuW: recommended);
  }

  /// Provjera kandidata za slot: vraća samo probleme koji uključuju tu kategoriju,
  /// ako bi kandidat zamijenio trenutno odabranu komponentu.
  List<CompatibilityIssue> issuesForCandidate(
    Map<ComponentCategory, Component> parts,
    Component candidate,
  ) {
    final simulated = Map<ComponentCategory, Component>.from(parts)..[candidate.category] = candidate;
    return check(simulated).issues.where((i) => i.categories.contains(candidate.category)).toList();
  }
}
