@echo off
setlocal
set SDK=%LOCALAPPDATA%\Android\Sdk
set ADB=%SDK%\platform-tools\adb.exe
set SDKMANAGER=%SDK%\cmdline-tools\latest\bin\sdkmanager.bat
set FLUTTER=%USERPROFILE%\development\flutter\bin\flutter.bat
set AVD=pixel_7_-_api_35

echo === HardwareHub: priprema Android emulatora ===

if not exist "%SDKMANAGER%" (
  echo.
  echo [GRESKA] Nedostaju Android SDK Command-line Tools.
  echo Android Studio -^> More Actions -^> SDK Manager -^> SDK Tools -^>
  echo oznaci "Android SDK Command-line Tools (latest)" -^> Apply, pa pokreni ovu skriptu ponovo.
  pause
  exit /b 1
)

echo.
echo [1/4] Prihvatam Android licence...
(for /l %%i in (1,1,30) do @echo y) | "%SDKMANAGER%" --licenses >nul

echo [2/4] Preuzimam system image i alate (oko 1.5 GB, moze potrajati)...
(for /l %%i in (1,1,10) do @echo y) | "%SDKMANAGER%" "system-images;android-35;google_apis_playstore;x86_64" "platforms;android-35" "emulator" "platform-tools"
if errorlevel 1 (
  echo [GRESKA] Preuzimanje nije uspjelo.
  pause
  exit /b 1
)

echo [3/4] Pokrecem emulator %AVD%...
start "" "%SDK%\emulator\emulator.exe" -avd %AVD%
%ADB% wait-for-device
:waitboot
%ADB% shell getprop sys.boot_completed 2>nul | find "1" >nul
if errorlevel 1 (
  timeout /t 3 /nobreak >nul
  goto waitboot
)
echo Emulator je spreman.

echo [4/4] Pokrecem HardwareHub (prvi build traje nekoliko minuta)...
cd /d "%USERPROFILE%\development\hardware_hub"
call "%FLUTTER%" pub get
call "%FLUTTER%" run
pause
