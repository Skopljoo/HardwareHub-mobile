@echo off
setlocal
set FLUTTER=%USERPROFILE%\development\flutter\bin\flutter.bat
set DART=%USERPROFILE%\development\flutter\bin\dart.bat
cd /d "%USERPROFILE%\development\hardware_hub"

echo === HardwareHub u Chrome-u ===
echo [1/4] Dodajem web podrsku...
call "%FLUTTER%" create . --project-name hardware_hub --platforms web
echo [2/4] Preuzimam pakete...
call "%FLUTTER%" pub get
if errorlevel 1 ( pause & exit /b 1 )
echo [3/4] Postavljam SQLite za web (sqlite3.wasm)...
call "%DART%" run sqflite_common_ffi_web:setup
echo [4/4] Pokrecem aplikaciju u Chrome-u...
echo (Chrome se pokrece sa --disable-web-security da bi eBay API radio - samo za razvoj!)
call "%FLUTTER%" run -d chrome --web-browser-flag "--disable-web-security"
pause
