# Building ARKEN releases

Commands are for PowerShell on Windows, run from the project root. The app
version comes from `version:` in `pubspec.yaml` (`1.0.0+1` = name `1.0.0`,
build number `1`); bump it before every release.

Release builds are obfuscated; keep the `build/symbols/…` folders (not
shipped) to decode crash stack traces with `flutter symbolize`.

## Android – release APK

### One-time setup

1. **GNU make and Git Bash** (libsodium's build hook needs both to
   cross-compile for Android on Windows). No install is needed: the Android
   NDK ships `make`, and Git for Windows ships `bash.exe`, but neither is on
   `PATH` by default (PowerShell only finds the WSL `bash`, which the hook
   rejects with "No usable bash.exe found"). Add them in the shell you build
   from (adjust the SDK path and NDK version):

   ```powershell
   $env:Path = "C:\Program Files\Git\bin;C:\Program Files\Git\usr\bin;E:\SOFTWEAR\Android_SDK\ndk\28.2.13676358\prebuilt\windows-x86_64\bin;$env:Path"
   flutter build apk --release
   ```

   This only lasts for that PowerShell window; run it again in a new one.

   Or install it permanently from an *administrator* PowerShell:
   `choco install make`. The first build compiles libsodium for every ABI
   and takes 15–20 minutes; later builds reuse it.

2. **Signing key** – create it once and keep it (and its passwords) safe and
   backed up. Losing it means you can never ship an update to installed
   copies.

   ```powershell
   New-Item -ItemType Directory -Force "$env:USERPROFILE\keys" | Out-Null
   keytool -genkeypair -v -keystore "$env:USERPROFILE\keys\arken-release.jks" `
     -keyalg RSA -keysize 4096 -validity 10000 -alias arken
   ```

3. **`android/key.properties`** (git-ignored – never commit it):

   ```properties
   storeFile=C:/Users/<you>/keys/arken-release.jks
   storePassword=<store password>
   keyAlias=arken
   keyPassword=<key password>
   ```

   Without this file, release builds fall back to the debug key and Gradle
   prints a warning. Never distribute such a build.

### Build

```powershell
flutter build apk --release --obfuscate --split-debug-info=build/symbols/android
```

Output: `build\app\outputs\flutter-apk\app-release.apk` (all ABIs).

Smaller, one APK per CPU type:

```powershell
flutter build apk --release --split-per-abi --obfuscate --split-debug-info=build/symbols/android
```

For Google Play use an App Bundle instead:

```powershell
flutter build appbundle --release --obfuscate --split-debug-info=build/symbols/android
```

Check the signature:

```powershell
& "$env:LOCALAPPDATA\Android\Sdk\build-tools\<version>\apksigner.bat" verify --print-certs `
  build\app\outputs\flutter-apk\app-release.apk
```

### Screenshot build (store / publication images only)

Android blocks screenshots and screen recording in ARKEN (`FLAG_SECURE`).
To capture marketing images, build with the switch below. **Never publish
or hand out this build**, and use a demo vault with made-up data.

```powershell
# Git Bash + NDK make on PATH first (see "One-time setup" above).
$env:Path = "C:\Program Files\Git\bin;C:\Program Files\Git\usr\bin;E:\SOFTWEAR\Android_SDK\ndk\28.2.13676358\prebuilt\windows-x86_64\bin;$env:Path"
$env:ARKEN_ALLOW_SCREENSHOTS = "true"
flutter build apk --release      # or: flutter run --release
Copy-Item build\app\outputs\flutter-apk\app-release.apk build\app\outputs\flutter-apk\arken-screenshots.apk
Remove-Item Env:ARKEN_ALLOW_SCREENSHOTS
```

The build log prints `WARNING: ARKEN_ALLOW_SCREENSHOTS=true` when it is on.
Without the variable (every normal build) screen privacy is on. To confirm,
`build\app\generated\source\buildConfig\release\com\arkenvault\arken\BuildConfig.java`
shows `ALLOW_SCREENSHOTS = false`.

## Windows – installer (`ARKEN-Setup-<version>.exe`)

### One-time setup

```powershell
winget install JRSoftware.InnoSetup
```

### Build

```powershell
flutter build windows --release --obfuscate --split-debug-info=build/symbols/windows

& "${env:ProgramFiles(x86)}\Inno Setup 6\ISCC.exe" windows\installer\arken.iss `
  /DAppVersion=1.0.0 `
  /DVCRuntimeDir="F:\PROGRAM\VS\VC\Redist\MSVC\14.52.37025\x64\Microsoft.VC145.CRT"
```

(If winget installed Inno Setup per-user, ISCC is in
`$env:LOCALAPPDATA\Programs\Inno Setup 6\`.)

Output: `build\installer\ARKEN-Setup-1.0.0.exe`.

`VCRuntimeDir` is the Visual C++ runtime folder of your Visual Studio
install; the installer copies `msvcp140.dll`, `vcruntime140.dll` and
`vcruntime140_1.dll` next to `arken.exe`, because Flutter's release bundle
doesn't include them and a PC without the runtime couldn't start the app.

The installer installs per-user by default (no admin prompt), offers a
desktop shortcut, and upgrades in place (fixed `AppId`). Uninstalling keeps
the encrypted vault in `%APPDATA%\com.arkenvault\arken`.

Optional but recommended – sign the installer and the app so SmartScreen
doesn't warn users (needs a code-signing certificate):

```powershell
signtool sign /fd SHA256 /tr http://timestamp.digicert.com /td SHA256 /a `
  build\windows\x64\runner\Release\arken.exe
signtool sign /fd SHA256 /tr http://timestamp.digicert.com /td SHA256 /a `
  build\installer\ARKEN-Setup-1.0.0.exe
```

(Sign `arken.exe` before running ISCC so the installer contains the signed
copy.)

## Icons and splash

The artwork is rendered from the in-app logo. After changing the logo:

```powershell
flutter test tool/render_branding_test.dart
dart run flutter_launcher_icons
dart run flutter_native_splash:create
```
