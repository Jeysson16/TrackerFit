# Run & Build

Repo root: [TrackerFit](file:///d:/ProgramasFlutter/TrackerFit)

## Prerequisites (Windows)

- Flutter SDK installed and on PATH (`flutter doctor -v` should be clean).
- Dart SDK compatibility: this project requires `sdk: ^3.9.2` ([pubspec.yaml](file:///d:/ProgramasFlutter/TrackerFit/pubspec.yaml#L21-L23)).
- Android (optional):
  - Android Studio + Android SDK
  - Java 11 toolchain is configured for Android builds ([android/app/build.gradle.kts](file:///d:/ProgramasFlutter/TrackerFit/android/app/build.gradle.kts#L16-L24))
- Windows desktop (optional):
  - Visual Studio 2022 with “Desktop development with C++” workload

## Install Dependencies

```powershell
cd d:\ProgramasFlutter\TrackerFit
flutter pub get
```

## Run (Common)

```powershell
cd d:\ProgramasFlutter\TrackerFit
flutter run
```

## Run by Platform

### Windows

```powershell
cd d:\ProgramasFlutter\TrackerFit
flutter config --enable-windows-desktop
flutter run -d windows
```

### Android

```powershell
cd d:\ProgramasFlutter\TrackerFit
flutter run -d android
```

### Web

```powershell
cd d:\ProgramasFlutter\TrackerFit
flutter run -d chrome
```

## Build

### Windows

```powershell
cd d:\ProgramasFlutter\TrackerFit
flutter build windows
```

### Android

```powershell
cd d:\ProgramasFlutter\TrackerFit
flutter build apk
```

```powershell
cd d:\ProgramasFlutter\TrackerFit
flutter build appbundle
```

### Web

```powershell
cd d:\ProgramasFlutter\TrackerFit
flutter build web
```

## Test & Analyze

```powershell
cd d:\ProgramasFlutter\TrackerFit
flutter test
```

```powershell
cd d:\ProgramasFlutter\TrackerFit
flutter analyze
```

## Code Generation (Freezed/JSON)

If you modify Freezed/`json_serializable` models, regenerate code:

```powershell
cd d:\ProgramasFlutter\TrackerFit
dart run build_runner build --delete-conflicting-outputs
```

