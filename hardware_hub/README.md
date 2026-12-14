# HardwareHub – PC Part Picker & Compatibility Configurator

Flutter aplikacija (Android + iOS) za pregled PC komponenti, provjeru kompatibilnosti,
sklapanje konfiguracija i lokalne oglase za polovne dijelove. Radi potpuno offline
(SQLite + ugrađeni katalog od 128 komponenti).

## Šta treba instalirati

| Alat | Zašto | Link |
|---|---|---|
| **Flutter SDK** (stable, 3.27 ili noviji) | kompajliranje aplikacije | https://docs.flutter.dev/get-started/install |
| **Android Studio** (Android SDK, emulator) | build i test na Androidu | https://developer.android.com/studio |
| **Xcode** (samo macOS) | build za iOS | Mac App Store |
| VS Code + Flutter ekstenzija (opciono) | editor | https://code.visualstudio.com |

Nakon instalacije pokreni `flutter doctor` i riješi sve što je označeno crveno
(obično `flutter doctor --android-licenses`).

## Pokretanje

```bash
cd hardware_hub

# 1. Generiše android/ i ios/ foldere (postojeći lib/, test/ i pubspec ostaju netaknuti)
flutter create . --project-name hardware_hub --org ba.hardwarehub --platforms android,ios

# 2. Paketi
flutter pub get

# 3. Testovi (CompatibilityService + formatiranje)
flutter test

# 4. Pokretanje na emulatoru ili telefonu (USB debugging uključen)
flutter run
```

APK za instalaciju: `flutter build apk --release` → `build/app/outputs/flutter-apk/app-release.apk`

### Napomena o fontovima (offline)

`google_fonts` pri prvom pokretanju skida Inter, Space Grotesk i JetBrains Mono sa
interneta (nakon toga su keširani). Ako nema interneta, koristi se sistemski font.

- Za **release APK** dodaj u `android/app/src/main/AndroidManifest.xml`, iznad `<application>`:
  `<uses-permission android:name="android.permission.INTERNET"/>`
- Za **100 % offline** fontove: skini `.ttf` fajlove sa fonts.google.com u
  `assets/google_fonts/` i otkomentariši tu liniju u `pubspec.yaml`.

## Struktura

```
lib/
  main.dart                      – otvara bazu, ProviderScope
  core/theme/app_theme.dart      – dark tema (#0D0F12 / #161A20 / #1E242D, maslinasti akcenti)
  core/utils/                    – formatiranje KM/EUR, labele specifikacija
  data/db/app_database.dart      – sqflite šema + seed iz assets/data/components_seed.json
  data/models/                   – Component, SavedBuild, Listing
  data/repositories/             – SQL pretraga/filteri, buildovi, oglasi
  domain/compatibility_service.dart – čista Dart klasa sa pravilima kompatibilnosti
  state/providers.dart           – Riverpod (trenutni build, katalog, buildovi, oglasi)
  ui/                            – Builder, odabir dijela, Katalog, Detalji, My Builds, Oglasi
assets/data/components_seed.json – 128 komponenti (8 kategorija, 2016–2025)
test/                            – unit testovi
```

## Pravila kompatibilnosti (`CompatibilityService`)

1. CPU ↔ ploča: isti socket (LGA1151, LGA1200, LGA1700, LGA1851, AM4, AM5)
2. Ploča ↔ RAM: isti tip (DDR4/DDR5) i broj modula ≤ broj slotova
3. Ploča ↔ kućište: format (ATX / Micro-ATX / Mini-ITX)
4. CPU ↔ hladnjak: podržan socket i `cooler.maxTdp >= cpu.tdp`
5. GPU ↔ kućište: `gpu.lengthMm <= case.maxGpuLengthMm`
6. Potrošnja ↔ PSU: greška ako je `psu < ukupni TDP`, upozorenje ako je `psu < TDP × 1.25`

Dodatno: visina zračnog hladnjaka / veličina AIO radijatora naspram kućišta i
SFX-only kućišta naspram ATX napajanja.

## Ažuriranje kataloga

Uredi `assets/data/components_seed.json` i povećaj `"version"` – aplikacija pri
sljedećem pokretanju ponovo uvozi katalog (sačuvani buildovi i oglasi ostaju).
Cijene su orijentacione maloprodajne cijene u KM; EUR = KM / 1,95583.

## Vanjski API-ji

### Wikipedia (bez ključa)
Ekran detalja komponente prikazuje sliku i opis serije (npr. GeForce 40, Zen 5, DDR5)
preko Wikipedia REST API-ja (`/api/rest_v1/page/summary/{naslov}`), uz rezervnu
pretragu (`/w/api.php?action=query&list=search`). Rezultati se keširaju u SQLite (7 dana).

### eBay Browse API (stvarne cijene polovnih dijelova)
- Tab **Oglasi → eBay** i sekcija „Polovno tržište" na detaljima komponente.
- Tržište: eBay DE / AT / IT / FR (EUR → KM), filter `deliveryCountry:BA` – samo ponude
  koje se šalju u BiH. Statistika: najniža cijena, medijan, prosjek i poređenje sa katalogom.
- Ključevi: besplatan račun na https://developer.ebay.com → Application Keys → **Production**.
  Za Production keyset treba riješiti *Marketplace Account Deletion* (izabrati exemption –
  aplikacija ne čuva eBay korisničke podatke). App ID i Cert ID se unose u aplikaciji
  (Oglasi → ⚙️), čuvaju se lokalno u bazi – nisu u izvornom kodu.
- **Web:** eBay ne dozvoljava pozive iz browsera (CORS). `pokreni_web.bat` zato pokreće Chrome sa
  `--disable-web-security` (samo za razvoj/demo). Na Androidu radi bez toga.
