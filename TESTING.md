# AKAI — THE LAST SHADOW · Testing & Limitations Report

_Last verified: 2026-12-23 · Godot 4.8-stable (official) · Linux aarch64 headless_

Everything below was **actually executed** in the build environment. Items that could
not be executed are listed separately and explicitly in §4.

---

## 1. Environment used for verification

| Component | Status |
|---|---|
| Godot 4.8-stable editor binary (linux arm64) | installed & run (`--version` → `4.8.stable.official.6b1d9928d`) |
| Project import (`--headless --import`) | **PASS** (exit 0, 60 assets imported) |
| Android export templates | **not installed locally** (1.35 GB download); installed and used by the GitHub Actions workflows |
| JDK 17 / Android SDK | **not installed locally**; installed by both workflows |
| Physical Android device / emulator | **not available** here |
| X11 / OpenGL display | **not available** here (headless only — no screenshots were rendered) |

---

## 2. Automated smoke test — 132 checks, 0 failures

Command:

```bash
godot --headless --path . -- --smoke-test
```

Result: `=== RESULT: 132 checks, 0 failures ===` · `SMOKE_TEST_RESULT=PASS` · exit code 0.
The harness is `scripts/main/SmokeTest.gd`, launched by `scenes/main/Main.tscn` when `--smoke-test` is passed. It drives the **real game objects** (no mocks of game logic).

### Coverage — verified by the run

| Area | What was actually exercised | Checks |
|---|---|---|
| Localization | 3 languages present, identical key sets, core keys non-empty; `strings.json` has 192 keys per language | 6 |
| Fonts | 3 OFL fonts load; Persian `ف` glyph present in Vazirmatn; Japanese `赤` present in Shippori Mincho | 6 |
| Assets | 24 required runtime assets exist and load (backgrounds, portraits, UI, environment layers, 6 music tracks, SFX, ambience, localization JSON) | 2 |
| Scripts | every `.gd` file in `scripts/` loads without parse errors | 1 |
| Save system | new-game slot write; settings + slot survive reload from `user://akai_save.json`; `load_slot` restores hero; **corrupt JSON is quarantined** to `.corrupt` and defaults restored; mission completion unlocks next chapter; sealed chapters stay locked | 9 |
| Main menu | loads; all 7 entries exist **and are wired** to handlers; CONTINUE enabled with a save; language buttons switch EN → FA (RTL flag + layout direction) → JA → EN and persist | 9 |
| Save select | NEW GAME entry opens it; 3 slot cards rendered and populated | 2 |
| Character select | loads; 3 heroes; info panel updates when cycling; confirm stores selection on the slot and in settings | 5 |
| Settings | 6 sliders exist; music slider persists; LOW/MEDIUM/HIGH apply `0.45 / 0.75 / 1.0` particle budgets; mute on/off; tab switching; language buttons; back returns to menu | 13 |
| Credits | loads with localized body | 1 |
| World map | loads; 6 nodes; sealed chapter blocks "walk this road"; available chapter allows it; back returns to menu | 6 |
| Mission 1 (tutorial) | spawn positions match data; **walk via virtual stick**; jump leaves ground & lands; dodge moves hero; mount prompt shown; mount via interact; touch layout switches to riding; gallop speed > 200 & gait = gallop; horse travels > 200 px; ride flag; dismount; touch layout reverts; katana strike lowers spirit HP; spirit defeated & counted; overlay shown; slot recorded; mission 2 active; continue opens world map | 27 |
| Mission 2 (hunt) | loads; 4 ink spirits spawned; hero health tracked while spirits are near; all 4 purified → chapter complete; recorded; continue opens map | 7 |
| Mission 3 (ride) | loads; mounts near horse; ride distance goal (900 m) reached; chapter complete; recorded; mission 4 unlocked in order but stays sealed/ unplayable; map reflects it | 7 |
| Pause / game over / retry | pause opens & pauses tree; resume unpauses; keyboard `move_right` moves hero; keyboard attack triggers slash; lethal damage → dead state + game-over overlay; back button retries with full HP; Android back opens pause while playing; pause → settings → back returns to gameplay | 10 |
| All heroes | Akai / Yuki / Kaze each load into gameplay with their own `hp_mult` and portrait path; attack runs without errors | 7 |
| Audio | music players + ambience player exist; `play_music` starts playback; SFX stream loads into cache; ambience starts | 5 |
| Hero script loading | 28 `.gd` scripts load (HeroRig, HorseRig, InkSpirit, Player, Gameplay, all UI) | — |

### Bugs found by the smoke test and fixed during development

1. `HeroRig.gd` / `InkSpirit.gd`: untyped `lerp()`/`ease()` results caused GDScript "cannot infer type" parse errors → switched to typed `lerpf()`.
2. `InkSpirit.gd` was not in the `ink_spirits` group → player's slash could never find targets.
3. `prompt_mount` string was formatted with an unnecessary `%s` argument → localized string error spam.
4. `Gameplay.gd` ignored the `mission` parameter on scene change → always restarted mission 1.
5. `WorldMap.gd` drew node seals outside `_draw()` (draw calls are only valid inside `_draw`).
6. `CharacterSelect.gd` did not highlight/restore the saved hero when re-entering.
7. Smoke test itself used `process_frame` for timing; in headless mode physics ticks run in real time → switched waits to `physics_frame`.

---

## 3. Art / asset validation performed

| Check | Result |
|---|---|
| AI key art (menu, world map, 3 portraits) — subject, palette, text-free, watermark location | visually inspected; small corner watermark patched by texture mirroring |
| Layered parallax composite (sky → mountains → pagoda ridge → village → mist → ground → foreground) | visually inspected; hard mist band and ambiguous ground path were found and fixed (tile-safe mist profile, staggered stone slabs) |
| Environment layers resized to mobile-friendly widths (1280 px) | done; 13 PNG layers, 4.8 MB total |
| Audio files decode & are non-silent | generated by script and encoded by ffmpeg (Vorbis); 6 music tracks + 22 SFX/ambience |
| Localization key parity across en / fa / ja | 192 keys each, asserted in test |
| Secret scan | no keystores, passwords or private keys in the repository |

---

## 4. NOT verified in this environment (honest limitations)

| Item | Reason | Mitigation in the repo |
|---|---|---|
| **An installable APK was not produced here** | No JDK 17, no Android SDK and no export templates in the sandbox; templates alone are ~1.35 GB | `.github/workflows/android-debug.yml` installs everything and produces `akai-debug-apk`; the export preset was confirmed to be **recognised** by Godot (`--export-debug` reached the template/SDK check and only reported the missing local templates/Java/SDK) |
| **Release APK / AAB signing** | requires your private keystore (must not live in the repo) | `.github/workflows/android-release.yml` with 4 documented secrets; YAML + all shell blocks validated |
| **GitHub Actions run itself** | cannot push to GitHub from here | workflows parsed with a YAML parser; trigger conditions and all 18 `run` blocks passed `bash -n` |
| **On-device rendering, FPS, touch feel** | no display / no Android device in the sandbox; Godot ran with `--headless` only | Rendering path is pure `gl_compatibility` 2D canvas; 3 quality profiles; particle counts scale with `Game.particle_budget()` |
| **Real GPU frames / screenshots of the UI** | no X11/OpenGL in the sandbox | UI layout is anchor/offset based at a 1280×720 base with `stretch=canvas_items, aspect=expand`; written to be verified visually after the first APK install |
| **Persian shaping on-device** | Text shaping itself is performed by Godot's TextServer (HarfBuzz) on device; headless test only asserts glyph presence + RTL flags | Fonts (Vazirmatn) and `layout_direction=RTL` / mirrored buttons, rails and HUD bars were implemented |
| **Long-session performance / memory** | not measurable headless here | Assets are 1280 px PNGs, OGG Vorbis audio ≤ 1.1 MB per track, procedural rigs draw with `_draw` primitives (no per-frame allocations of textures) |

---

## 5. Manual test checklist for the first device run

1. Install `akai-debug.apk` → app icon **AKAI** appears; launch in landscape.
2. Main menu: background painting, title "AKAI / THE LAST SHADOW", leaf particles; tap language buttons (EN / فارسی / 日本語) — Persian must read right-to-left.
3. NEW GAME → pick an empty slot → character select → pick Yuki → BEGIN → intro (3 pages) → slot 1 created.
4. World map: first chapter node is red & selectable; sealed nodes show an ✕; tap **Walk this road**.
5. Tutorial: left stick spawns anywhere on the left half; walk right (objective 1 ✓); 跳 jump (2 ✓); move near the horse → 触 to mount (3 ✓); hold 疾 + stick to gallop; 触 to dismount; 斬 near the ink spirit until it disperses (4 ✓) → CHAPTER COMPLETE overlay.
6. Continue → world map shows chapter 2 available.
7. Pause via the top corner button; resume; put the app in the background and return — gameplay must resume paused or running without audio glitches.
8. Settings: move every slider, toggle mute, change quality profile, change language — re-enter the screen to confirm persistence.
9. Kill and relaunch: CONTINUE returns to the last saved chronicle.
