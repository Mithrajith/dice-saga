# AshtaArena — Development Log

## Architecture Overview
AshtaArena is built with a strict separation between **pure data/rule logic** and **visual scene controllers**, communicating through typed signals:
- `scripts/config/`: Data-driven board definitions (`BoardDefinition.gd`), configurable rules (`GameRulesConfig.gd`), and match/player setup (`PlayerConfig.gd`).
- `scripts/core/`: Stateless rule validation (`RuleEngine.gd`), token/player models (`TokenState.gd`, `PlayerData.gd`), turn & state orchestrator (`GameManager.gd`), strategic AI (`AIController.gd`), and procedural audio (`SoundManager.gd`).
- `scripts/controllers/`: Scene rendering and UX (`BoardController.gd`, `TokenController.gd`, `DiceController.gd`, `UIController.gd`).
- `scripts/ui/`: Reusable UI widgets and menus (`MainMenu.gd`, `BoardToken.gd`, `DiceFace.gd`, `PlayerPanel.gd`, `RulesDialog.gd`, `SettingsDialog.gd`, `UIThemeHelper.gd`).
- `tests/`: Automated deterministic test suite (`TestRunner.gd`) verifying all 16 rule & state-machine scenarios plus full match and UI integration checks.

---

## Completed Milestones

### Phase 1 — Project Setup
- Configured `project.godot` for Godot 4.7.2 GL Compatibility at 1280×720 (`canvas_items`, `expand`).
- Created custom AshtaArena vector app icon (`icon.svg`) and root scene (`scenes/Main.tscn`).

### Phase 2 — Board Construction
- Built `BoardDefinition.gd` as a clearly labelled **Configurable Prototype 7×7 Layout** (`is_authenticated_traditional_board = false`) with 24 outer clockwise perimeter cells, four 2×2 player bases, four player-specific home lanes, 8 safe squares marked `X`, and central Home Sanctuary `(3, 3)`.
- Built `BoardController.gd` to render the rosewood/parchment/gold 7×7 board with clockwise directional chevrons, safe `X` emblems, base resting pads, central lotus diamond, and hover destination/capture previews.

### Phase 3 — Game Engine
- Implemented `TokenState.gd`, `PlayerData.gd`, `RuleEngine.gd`, and `GameManager.gd`.
- Enforced 2d6 movement (2–12), doubles without bonus, entry on 4 or 8 (configurable via `GameRulesConfig`), opponent capture on normal squares returning captured tokens to base and awarding 1 bonus roll, safe-square protection, exact home entry, and victory detection.
- Fixed an array-aliasing bug in `GameManager.restart_game()` caught by automated testing, and added `match_generation` guards against stale async timers.

### Phase 4 — Visual Implementation & Audio
- Implemented procedural vector `DiceFace.gd` & `DiceController.gd` with 2-die tumble animations.
- Implemented `BoardToken.gd` (`scenes/components/BoardToken.tscn`) and `TokenController.gd` with pulsing gold selection halos, hop-by-hop route tweening, cluster offset spreading on shared cells, and capture return animations.
- Implemented `SoundManager.gd` generating procedural PCM `AudioStreamWAV` effects at runtime (zero external audio asset dependencies, compatible across Desktop/Android/Web).
- Implemented `MainMenu.gd`, `UIController.gd`, `PlayerPanel.gd`, `RulesDialog.gd`, `SettingsDialog.gd`, Pause overlay, and Victory screen.

### Phase 5 & Phase 6 — Local Multiplayer & AI Opponents
- Supported 2–4 players in clockwise seat order (diagonally opposite seats `[0, 2]` for 2 players; `[0, 1, 2]` for 3; `[0, 1, 2, 3]` for 4).
- Implemented `AIController.gd` with `Easy`, `Medium`, and `Hard` difficulty tiers (prioritizing exact home entry, captures, home-lane safety, safe squares, and capture-threat/hunt heuristics on Hard).

### Phase 7 — Deployment Preparation
- Created `export_presets.cfg` with presets for **Linux (`x86_64`)**, **Windows Desktop (`x86_64`)**, **Android (`arm64-v8a` APK)**, and **Web**.
- **Note**: Godot 4.7.2 export templates are not currently installed in `~/.local/share/godot/export_templates/`, so final binary export commands (`--export-release`) cannot produce binaries until export templates are installed on the host.

---

## Verification
- Ran `godot --headless --path /project/Game-Dev/dice-saga -s res://tests/TestRunner.gd` -> **68 PASSED, 0 FAILED** (covering all 16 required gameplay rules, board validation, configurable entry rules, AI preferences, full 4-player simulated match to victory, and `Main.tscn` UI scene flow).
