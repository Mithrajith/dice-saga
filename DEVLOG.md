# AshtaArena — Development Log

## Architecture Overview
AshtaArena is built with a strict separation between **pure data/rule logic** and **visual scene controllers**, communicating through typed signals:
- `scripts/config/`: Authoritative 7×7 board geometry (`BoardDefinition.gd`), configurable rules (`GameRulesConfig.gd`), and match/player setup (`PlayerConfig.gd`).
- `scripts/core/`: Independent two-dice turn tracker (`DiceTurnController.gd`), stateless rule validation (`RuleEngine.gd`), token/player models (`TokenState.gd`, `PlayerData.gd`), turn & state orchestrator (`GameManager.gd`), strategic AI (`AIController.gd`), and procedural audio (`SoundManager.gd`).
- `scripts/controllers/`: Scene rendering and UX (`BoardController.gd`, `TokenController.gd`, `DiceController.gd`, `UIController.gd`).
- `scripts/ui/`: Reusable UI widgets and menus (`MainMenu.gd`, `BoardToken.gd`, `DiceFace.gd`, `PlayerPanel.gd`, `RulesDialog.gd`, `SettingsDialog.gd`, `UIThemeHelper.gd`).
- `tests/`: Automated deterministic test suite (`TestRunner.gd`).

---

## Completed Milestones

### Authoritative Board Geometry & Spiral Route Update
- Updated `BoardDefinition.gd` to match the two authoritative Ashta Chamma reference boards:
  - 7×7 grid with 4 middle-side starting squares: `(6,3)` Bottom, `(3,0)` Left, `(0,3)` Top, `(3,6)` Right.
  - Exact 9 `X`-marked safe squares: `(0,3)`, `(1,1)`, `(1,5)`, `(3,0)`, `(3,3)`, `(3,6)`, `(5,1)`, `(5,5)`, `(6,3)`.
  - Central destination at `(3,3)` (`HOME`).
  - Complete 49-cell per-player route: 24-cell outer counter-clockwise ring -> diagonal corner transition -> 16-cell middle 5×5 clockwise ring -> 8-cell inner 3×3 clockwise ring -> `(3,3)` HOME.
- Updated `BoardController.gd` and `TokenController.gd` to render traditional cream/sage parchment styling, bold `X` safe squares, directional route arrows, and 4 external `START` staging bases.

### Independent Two-Dice Movement & Configurable Entry Rules
- Created `DiceTurnController.gd` tracking `die1_value`, `die2_value`, individual completion/forfeiture flags, per-die legal move lists, active die selection, bonus roll accumulation, and turn completion while preventing any die from being consumed twice.
- Replaced combined-total movement in `RuleEngine.gd`, `GameManager.gd`, `DiceController.gd`, `UIController.gd`, and `AIController.gd` with independent two-dice movement actions.
- Removed automatic application of the combined-total (4/8) entry rule; entry is now configurable (`SPECIFIC_VALUES` defaulting to `[1, 6]` or `FREE_ENTRY`, adjustable in `SettingsDialog.gd`) pending final rule confirmation.

### Deployment Preparation
- `export_presets.cfg` prepared for Linux, Windows Desktop, Android, and Web (awaiting host export templates in `~/.local/share/godot/export_templates/`).

### Asset Integration, Kill Gate & Pairing ("Jodi") Rules
- Created `AssetLibrary.gd` loading Kenney Board Game Icons from `Asserts/kenney_board-game-icons/PNG/Double (128px)/` (`dice_1.png`–`dice_6.png`, `pawn.png`, `pawns.png`, `crown_a.png`, `sword.png`, `lock_closed.png`, `book_open.png`) across `DiceFace.gd`, `BoardToken.gd`, `BoardController.gd`, `PlayerPanel.gd`, and `UIController.gd`.
- Confirmed entry rule: individual die `1` or `6` enters a coin from `START` onto its outer starting square (`entry_rule_confirmed = true`).
- Implemented team-wide **kill gate**: coins stay outside the inner 5×5 green zone (`progress <= 23`) until the player captures at least 1 enemy coin (`PlayerData.inner_ring_unlocked = true`).
- Enforced **outer no-stacking** (`allow_own_stacking_outside_inner_x = false`) outside the 4 inner dark-green `X` boxes `(1,1)`, `(1,5)`, `(5,1)`, `(5,5)` (and `HOME (3,3)`).
- Implemented **pairing ("jodi")**: landing two same-color coins in any of `(1,1)`, `(1,5)`, `(5,1)`, `(5,5)` pairs them (`pawns.png` badge); pairs move together by `value / 2` steps for even values `2, 4, 6, 8, 10, 12` (using an even single die or combined dice sum) and can separate **only** when standing on an `X` safe square.
- Verified with `TestRunner.gd`: **126 PASSED, 0 FAILED** including full 4-player simulated match (`125` rolls).
