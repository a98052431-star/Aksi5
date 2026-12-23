# AKAI — THE LAST SHADOW  ·  赤い影

A premium **2.5D Japanese dark-fantasy action adventure** for Android, built with **Godot 4.8**.
Sumi-e ink painting meets cinematic parallax, horseback travel, a fictional ink-spirit combat system, and a fully trilingual interface (English, فارسی, 日本語).

> *A dying sun. One last shadow.*

![AKAI key art](assets/backgrounds/menu_bg.png)

---

## 1. Project overview

| | |
|---|---|
| **Engine** | Godot 4.8 (GL Compatibility renderer, GLES3 — runs on mid-range Android) |
| **Platform** | Android 9+ (API 28+), arm64-v8a, landscape, touch-first |
| **Package id** | `com.akai.thelastshadow` |
| **Version** | 1.0.0 (version code 1) |
| **Art direction** | Japanese sumi-e ink wash + premium dark-fantasy digital painting; palette `#090909` ink · `#E8DFCF` warm ivory · `#B51220` Japanese red |
| **Languages** | English (LTR), فارسی (full RTL), 日本語 |
| **Orientation** | Landscape (sensor-landscape, both sides) |
| **Status** | Vertical slice: 3 playable story chapters, 2 sealed future chapters |

### What is in the vertical slice

- **Cinematic intro**, main menu painted over key art, save-slot selection, character selection & information, world map (ink scroll), settings, credits.
- **Three original heroes** with their own portrait, biography, personality, stat bars and *gameplay multipliers*:
  - **Akai — The Last Shadow** (balanced)
  - **Yuki — The Whisper of Snow** (fragile, fast, quick stamina return)
  - **Kaze — The Broken Ronin** (heaviest blows, most health, slowest recovery)
- **2.5D painted world** — 10 parallax planes (sky, snow ridge, far/mid/near mountains, pagoda ridge, bamboo grove, lantern village, mist), a painted sun, drifting red maple leaves, foreground branches, ground plane, shrine markers. A 5 200 px-wide side-scrolling gameplay plane with a cinematic follow camera, look-ahead and trauma shake.
- **Movement** — walk, sprint (stamina), jump with landing, dodge with i-frames, 8-pose procedural character animation, footstep sounds.
- **Combat (fictional, non-graphic)** — katana slash with arc VFX, timing, stamina cost, hit-stop, knockback and camera shake against **Ink Spirits**: shadow-ink creatures with a bone-white Noh mask that *telegraph* their strike. Damage feedback without graphic injury.
- **Horse riding** — mount/dismount, walk/trot/gallop gaits, speed-linked hoof audio, gallop camera zoom, rear, ride-by slash, touch control layout swap.
- **Missions (data-driven)** — `m1 The Road of Ash` (tutorial: move → jump → mount → gallop → strike → chapter complete), `m2 Mistfall Temple` (purify 4 ink spirits), `m3 The Vermilion Bridge` (ride 900 m), `m4 Crimson Castle` & `m5 The Silent Shrine` (sealed — clearly marked, ready for future content).
- **World map** — 6 interactive location nodes with locked / available / current / complete states and a mission panel.
- **Save system** — 3 chronicle slots + persistent settings, atomic writes, corrupt-file quarantine & recovery.
- **Audio** — 6 original music tracks (menu, exploration, combat, world map, victory & defeat stings), 22 original sound effects & ambience loops, 4 buses (Master / Music / SFX / Ambient), live volume sliders, mute.
- **Mobile controls** — floating virtual joystick, contextual action cluster, multi-touch, adjustable sensitivity and UI scale.
- **Graphics profiles** — LOW / MEDIUM / HIGH (particle density, leaf density, quality hints).
- **Android lifecycle** — pause on background, resume safely, back button opens pause / retries from game over / returns from overlays.

### How the 2.5D look is achieved

The game deliberately stays a **2D painted game with depth**, not a 3D game:

1. A `CanvasLayer` **painted backdrop** (parallax × 0 … × 0.74) renders the sumi-e layers behind the world and always fills the screen.
2. A **world-space gameplay plane** holds the tiled ground, the hero, the horse, ink spirits and shrines.
3. A **foreground layer** (branches, drifting red leaves) sits in front.
4. The camera follows the hero with look-ahead, ride zoom and shake, so the layers slide against each other — the classic 2.5D parallax effect.

All art in the repository is **original and generated for this project** (see §7 Licensing).

---

## 2. Requirements

| Tool | Version | Notes |
|---|---|---|
| **Godot** | **4.8-stable** (standard, non-mono) | Project uses `gl_compatibility` |
| **Android export templates** | **4.8-stable** | Installed by the workflow automatically |
| **JDK** | **17** (Temurin) | Gradle / Android plugin requirement |
| **Android SDK** | cmdline-tools 11076708, `platform-tools`, `platforms;android-35`, `build-tools;35.0.0` | Needed only for *local* Android builds |
| **Python (optional)** | 3.10+ with `pillow`, `numpy`, `scipy`, `fonttools`, `ffmpeg` | Only to regenerate procedural assets in `tools/` |

The game itself needs **no external plugin, no GDExtension, no addon**.

---

## 3. Running locally (desktop)

1. Install **Godot 4.8** from <https://godotengine.org/download/archive/>.
2. Open Godot → **Import** → select `project.godot` from this folder → **Import & Edit**.
3. Godot imports all assets automatically (first import takes ~10–30 s).
4. Press **F5** (or the ▶ button). The game opens on the main menu.

**Keyboard / gamepad** (desktop testing):

| Action | Keyboard | Gamepad |
|---|---|---|
| Move | `A` `D` / `←` `→` | Left stick |
| Sprint / Gallop | `Shift` | `RB` |
| Jump / Rear | `Space` | `A` |
| Slash | `J` | `X` |
| Dodge / Dismount | `L` | `B` |
| Interact / Mount / Shrine | `E` | `Y` |
| Pause | `Esc` / `P` | `Start` |

On Android everything is driven by the on-screen touch controls (joystick + `跳` jump, `斬` slash, `避` dodge, `触` interact, and `乗 / 疾 / 跳 / 斬` while riding).

### Headless checks (no window required)

```bash
# 1. Import the project (creates .godot/ cache)
godot --headless --path . --import

# 2. Run the full automated smoke test (132 checks: menus, saves, RTL, 3 missions, combat, horse, audio)
godot --headless --path . -- --smoke-test
# → prints "SMOKE_TEST_RESULT=PASS" and exits with code 0
```

### Regenerating the procedural assets (optional)

```bash
python3 tools/generate_audio.py       # music + SFX (numpy/scipy/ffmpeg)
python3 tools/generate_ambience.py    # wind & water ambience loops
python3 tools/generate_env.py         # parallax layers, UI textures, icon
```

The AI-authored key art (`assets/backgrounds/*.png`) and hero portraits (`assets/characters/*.png`) are committed directly and do not need regeneration.

---

## 4. Uploading to GitHub

1. Create a new **empty** repository on GitHub (e.g. `AKAI-THE-LAST-SHADOW`). Do **not** add a README or .gitignore.
2. From this folder:
   ```bash
   git init -b main
   git add .
   git commit -m "AKAI — The Last Shadow: vertical slice (Godot 4.8, Android)"
   git remote add origin https://github.com/<YOUR_USER>/AKAI-THE-LAST-SHADOW.git
   git push -u origin main
   ```
   (Or use GitHub Desktop → *Add existing repository* → *Publish*.)
3. **Git LFS is optional.** The repository is ~25 MB, below LFS thresholds. If you later add large assets, uncomment the LFS lines in `.gitattributes` and run `git lfs install && git lfs track "*.png"`.
4. Open the repository's **Actions** tab and enable workflows if GitHub asks.
5. The `Android Debug Build` workflow starts automatically on the first push.

---

## 5. Generating the APK (no local Android setup needed)

The `Android Debug Build` workflow runs on every push to `main`, on pull requests, and on demand.

1. Open your repository on GitHub → **Actions**.
2. In the left list select **Android Debug Build**.
3. Click **Run workflow** → keep branch `main` → **Run workflow**.
4. Wait for the run to turn green (first run ≈ 6–10 min: it downloads Godot + export templates).
5. Open the finished run. The **Summary** shows the preset, Godot version and APK size.
6. Scroll to **Artifacts** → download **`akai-debug-apk`** → extract `akai-debug.apk`.
7. Copy the APK to an Android device and install it (allow *Install unknown apps* for your file manager / browser).
   Or via adb: `adb install -r akai-debug.apk`.

The workflow verifies the APK is a real ZIP/APK containing `AndroidManifest.xml` and `lib/arm64-v8a/` before uploading, and it runs the full smoke test before exporting. The debug APK is signed with the standard Android debug key, so it installs on any device without extra setup.

> **What the workflow does, step by step:** checkout (LFS) → verify project layout → JDK 17 → Android SDK (`platform-tools`, `android-35`, `build-tools 35.0.0`) → licences → Linux libs → download Godot 4.8 + export templates → create debug keystore & Godot editor settings → `--import` → `-- --smoke-test` → `--export-debug "Android Debug"` → validate APK → summary → upload artifact.

---

## 6. Release builds (signed APK + AAB)

`.github/workflows/android-release.yml` builds a **signed release APK** and an **Android App Bundle (AAB)**. It runs manually (`Actions → Android Release Build → Run workflow`) or on any tag `v*` (e.g. `git tag v1.0.0 && git push --tags`).

### Required GitHub secrets

Settings → **Secrets and variables → Actions → New repository secret**:

| Secret | Meaning |
|---|---|
| `ANDROID_KEYSTORE_BASE64` | base64 of your release keystore file: `base64 -w0 release.keystore` (Linux) / `certutil -encode release.keystore ks.b64` (Windows, remove header/footer/newlines) |
| `ANDROID_KEYSTORE_PASSWORD` | keystore password |
| `ANDROID_KEY_ALIAS` | key alias inside the keystore |
| `ANDROID_KEY_PASSWORD` | key password |
| `ANDROID_KEYSTORE_FILENAME` *(optional)* | filename to restore, default `release.keystore` |

Create a keystore once (keep it safe — **never commit it**):

```bash
keytool -genkeypair -v -keystore release.keystore -alias akai \
  -keyalg RSA -keysize 2048 -validity 10000 -storetype PKCS12
```

The workflow injects the keystore through environment variables, writes Godot's editor settings with `printf` (so secrets are never echoed), exports **Android Release** (`.apk`) and **Android Release AAB** (`.aab`), verifies the signature with `apksigner`, uploads both as the `akai-release` artifact, and attaches them to the GitHub Release for `v*` tags.

**Release versioning**: edit `version/code` and `version/name` in `export_presets.cfg` (three presets) before tagging a release.

**Google Play**: upload `akai-release.aab`.

### Local Android export (optional)

1. Install JDK 17 + Android SDK (see §2) and set the SDK/JDK paths in *Editor Settings → Export → Android*.
2. Install the 4.8-stable export templates (*Editor → Manage Export Templates*).
3. Create a debug keystore (`~/.android/debug.keystore`, alias `androiddebugkey`, pass `android`) and set it in *Editor Settings → Export → Android*.
4. *Project → Export…* → choose **Android Debug** / **Android Release** / **Android Release AAB**.

Or from the command line:

```bash
godot --headless --path . --export-debug  "Android Debug"        build/akai-debug.apk
godot --headless --path . --export-release "Android Release"     build/akai-release.apk
godot --headless --path . --export-release "Android Release AAB" build/akai-release.aab
```

---

## 7. Project structure

```
AKAI-THE-LAST-SHADOW/
├── project.godot               # Godot 4.8 config, autoloads, input map, renderer
├── export_presets.cfg          # Android Debug / Release / Release AAB
├── icon.svg                    # Source icon (the game uses the PNG icons below)
├── scenes/
│   ├── main/Main.tscn          # Boot → router → main menu (or smoke test)
│   ├── menus/                  # MainMenu, SaveSelect, CharacterSelect, WorldMap, Settings, Credits
│   └── gameplay/Gameplay.tscn  # World, hero, horse, spirits, camera, HUD, touch, pause
├── scripts/
│   ├── core/        Game.gd (state, roster, inputs, quality), Router.gd (ink-fade scenes, back button), CameraRig.gd
│   ├── save/        SaveSystem.gd (slots, settings, corruption recovery)
│   ├── localization/Loc.gd (en / fa RTL / ja, font resolution)
│   ├── audio/       AudioManager.gd (music crossfade, ambience, SFX pool, buses)
│   ├── gameplay/    Gameplay.gd (mission state machine, HUD, touch wiring, overlays)
│   ├── player/      Player.gd (movement, combat, riding, stats), HeroRig.gd (procedural painted hero)
│   ├── horse/       Horse.gd (gaits, mounting, hoof audio)
│   ├── combat/      InkSpirit.gd (telegraphed ink enemy, state machine)
│   ├── world/       Backdrop.gd (10-plane parallax), ShrineMarker.gd (save point)
│   ├── missions/    MissionDB.gd (chapters, locations — data-driven)
│   ├── ui/          MainMenu, SaveSelect, CharacterSelect, WorldMap, Settings, Credits, HUD,
│   │                PauseMenu, TouchControls, UiKit, UiFx
│   └── main/        Main.gd, SmokeTest.gd (automated QA harness)
├── assets/
│   ├── backgrounds/   menu_bg.png, world_map.png        (AI-authored key art, original)
│   ├── characters/    portrait_akai.png, portrait_yuki.png, portrait_kaze.png
│   ├── environments/  sky, mountains(far/mid/near), ridge_pagoda, bamboo, village, mist_wide,
│   │                  mist_low, ground, fg_branches, forest_dark, snow_ridge
│   ├── music/         6 OGG tracks      ├── sfx/   22 OGG effects & ambience loops
│   ├── ui/            seal, vignette, brush lines, ink splash, leaf, petal, glow, paper panel
│   ├── icons/         icon_512.png, icon_192.png        └── fonts/  Shippori Mincho (R/J), Vazirmatn (FA)
├── localization/strings.json   # 192 keys × en / fa / ja (single source of truth)
├── tools/                      # Asset generators (audio, ambience, environment/UI/icons)
├── android/README.md           # Android build & signing notes
├── docs/TESTING.md             # Test report & known limitations
├── .github/workflows/          # android-debug.yml, android-release.yml
├── .gitignore  .gitattributes  LICENSE (MIT)
```

### Adding content later

- **New chapter** → add an entry to `MISSIONS` and `ORDER` in `scripts/missions/MissionDB.gd`, add its strings (`mN_title`, `mN_desc`, …) to `localization/strings.json` in the three languages, and (optionally) a location in `LOCATION_NODES`. `Gameplay.gd` reads spawn positions, foe positions and the objective type (`hunt` / `ride` / `tutorial`) from the data.
- **New location visuals** → drop a layer PNG into `assets/environments/` and add one row to `LAYERS` in `scripts/world/Backdrop.gd` (`p` = parallax factor, `y`/`h` = placement).
- **New enemy** → extend `scripts/combat/InkSpirit.gd` or duplicate it; it joins the `ink_spirits` group and the player's slash and the mission counter pick it up automatically.

---

## 8. Troubleshooting

| Symptom | Fix |
|---|---|
| `Export: No export template found at .../4.8.stable/android_debug.apk` | Export templates are missing. In the workflow the download step handles this; locally use *Editor → Manage Export Templates → Download for 4.8-stable*. |
| `Invalid Java SDK setup` / `Unable to find Android SDK package 'platform-tools'` | Set *Editor Settings → Export → Android* → `Java SDK Path` (JDK 17) and `Android SDK Path`. In CI the workflow writes these automatically. |
| `Debug keystore not configured` | Create `~/.android/debug.keystore` (see §6 debug command) and point *Editor Settings → Export → Android* at it. The workflow creates it for you. |
| Workflow fails at *Validate signing secrets* | A required secret is missing — add all four secrets listed in §6. Secret names are case-sensitive. |
| `gradle_build` fails on AAB | Ensure the workflow's `android-actions/setup-android` step installed `build-tools;35.0.0`; Godot 4.8's Gradle plugin expects it (already in both workflows). |
| Smoke test fails in CI | The step prints `FAIL` lines and `SCRIPT ERROR` lines. Run locally: `godot --headless --path . -- --smoke-test`. |
| Font tofu (□□□) for Persian or Japanese | Make sure `assets/fonts/` is present and `loc_font` paths in `scripts/localization/Loc.gd` match. All three fonts are OFL and committed. |
| `icon.svg` not showing as app icon | The game uses `assets/icons/icon_512.png` / `icon_192.png` (set in `project.godot` and `export_presets.cfg`). `icon.svg` is only the source artwork. |
| APK does not install on device | Ensure *Install unknown apps* is allowed for the installer, and that the device is **arm64** (only arm64-v8a is built to keep the APK small). |

More detail: [`docs/TESTING.md`](docs/TESTING.md), [`android/README.md`](android/README.md).

---

## 9. Licensing & credits

- **Game code, scenes, localization, procedural art, music and sound design:** original work created for this project — MIT licence (see `LICENSE`).
- **Key art & hero portraits:** generated originally for this project with an AI image model, then edited; no third-party artwork is included.
- **Fonts:** *Shippori Mincho* and *Vazirmatn* — SIL Open Font License 1.1.
- **Engine:** Godot Engine 4 — MIT licence.
- **Audio:** every track and effect is synthesised from scratch by `tools/generate_audio.py` / `generate_ambience.py` (no samples, no recordings, no third-party music).

No copyrighted commercial assets are used anywhere in the repository.
