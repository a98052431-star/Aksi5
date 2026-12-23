# Android build notes

- **Package id:** `com.akai.thelastshadow`
- **App name:** AKAI — The Last Shadow
- **Version:** 1.0.0 (code 1) — bump `version/code` and `version/name` in `export_presets.cfg` for each release.
- **Min SDK:** default Godot 4.8 minimum (Android 9 / API 28+ supported by the engine's manifest defaults).
- **Target SDK:** `android-35` (installed by the CI workflows).
- **Architectures:** `arm64-v8a` only (keeps the APK small; covers modern mid-range devices).
- **Orientation:** landscape (sensor-landscape, both sides) — set in `project.godot`.
- **Renderer:** `gl_compatibility` (GLES3) — required for broad mid-range device support.
- **Permissions:** none enabled. The game is fully offline.

## Presets in `export_presets.cfg`

| Preset | Output | Gradle build | Notes |
|---|---|---|---|
| `Android Debug` | `build/akai-debug.apk` | no | Debug-signed by the standard Android debug keystore; used by `android-debug.yml` |
| `Android Release` | `build/akai-release.apk` | no | Signed with your release keystore via Editor Settings / CI secrets |
| `Android Release AAB` | `build/akai-release.aab` | **yes** | App Bundle for Google Play; uses the bundled Android build template |

Godot builds the Gradle template for the AAB preset automatically in CI
(`--install-android-build-template` is not required for the first export in Godot 4.x
because the template is downloaded with the export templates).

## Local build checklist

1. JDK **17** installed and `JAVA_HOME` set.
2. Android SDK: `platform-tools`, `platforms;android-35`, `build-tools;35.0.0`.
3. Godot **4.8-stable** export templates installed.
4. Editor Settings → Export → Android: Java SDK path, Android SDK path, debug keystore.
5. `godot --headless --path . --import`
6. `godot --headless --path . --export-debug "Android Debug" build/akai-debug.apk`

## CI

See `.github/workflows/android-debug.yml` and `android-release.yml`; secrets are listed in
the project `README.md` §6.
