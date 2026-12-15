# Production Plan: Sliding Puzzle

## Overview
Take the existing Godot 4.7 sliding puzzle prototype (`control.gd` + `control.tscn`) to a production-ready state. Core gameplay (3×3 grid, swipe/click moves, tween animation, shuffle, win detection) is functional. This plan covers polish, settings, multiple levels, audio, main menu, and export configurations.

---

## 1. Project Structure & Organization

| New/Modified Path | Purpose |
|---|---|
| `res://scenes/menu/` | MainMenu, Settings, Credits scenes |
| `res://scenes/levels/` | Individual level `.tscn` + `.gd` files (Level1, Level2, …) |
| `res://core/` | Autoload scripts: `GameManager.gd`, `AudioManager.gd`, `SaveManager.gd` |
| `res://utils/` | Helper scripts: `GridUtils.gd`, `AnimationUtils.gd` |
| `res://assets/` | Fonts, icons, sound effects, organized by type |
| `res://config/` | JSON config files (default levels, keybindings) |

> **Action**: Create these directories in the Godot editor. Move `control.gd` → `core/GameManager.gd` (rename script, update `control.tscn` script reference). The existing `control.tscn` becomes `res://scenes/levels/level1.tscn`.

---

## 2. Core Features for Production

### 2.1 Difficulty Levels
- **Easy**: 3×3 (existing), 20-shuffle moves, auto-highlight valid moves
- **Medium**: 4×4 grid, 40-shuffle moves
- **Hard**: 5×5 grid, 60-shuffle moves
- **Expert**: 6×6 grid, timed mode, move counter

### 2.2 Settings Management (`GameManager.gd` autoload)
- Selected difficulty preset
- Sound FX volume / Music volume toggle
- Vibration feedback (mobile) toggle
- Theme selection (default / high-contrast / minimal)
- Keybindings remap (PC: WASD/Arrows, Mobile: swipe sensitivity)
- Persist to `user://save_game.save` via `JSON.parse/json.stringify`

### 2.3 Multiple Levels / Puzzle Generator
- **Hand-crafted levels**: design specific tile configurations (hardest-state starts)
- **Procedural generator**: `generate_puzzle(size, shuffle_count)` that mathematically guarantees solvability (inversion count parity check)
- Level selector UI with lock/unlock progression

### 2.4 Audio Design
- **Sound effects** (via `AudioPlayer` nodes or `AudioManager` autoload):
  - `slide.wav` — tile moving
  - `shuffle.wav` — shuffle complete
  - `win.wav` — puzzle solved
  - `button_click.wav` — UI interaction
- **Background music** (optional, loopable)
- Volume control per category (SFX vs BGM)
- Mute global toggle

### 2.5 Main Menu & UX
- **Start Game** → select difficulty → generate/new level
- **Level Select** → grid of locked/unlockable level icons
- **Settings** → sliders for volume, toggles for vibration/theme, keybind remap
- **Credits** — simple text scroll or static
- **Resume** (if launching from last save state)

### 2.6 Win/Lose Enhancements
- Confetti / particle burst on win
- Score display (moves taken, time elapsed, best time from `user://`)
- Share button (embed snapshot or open system share)
- "Play Again" / "Main Menu" CTA

---

## 3. Save & Progress System
- Save current puzzle state (grid, empty pos, moves, timer) to `user://`
- Load last session on project start
- "Best time" per difficulty stored in project settings or `user://`
- Export save file for cloud sync (optional)

---

## 4. Input & Accessibility
- **PC**: Mouse click, Arrow keys, WASD to focus grid, Space to swap focused tile with empty
- **Mobile**: Swipe gestures (already in `control.gd`), on-screen directional buttons as fallback
- **High-contrast theme**: tile borders color override, larger touch targets
- **Settings**: reduce animation duration toggle (`0.15s` → `0.05s` instant for accessibility)

---

## 5. Performance & Polish
- **Batching**: ensure no per-frame `get_children()` loops in `_process` — use `_physics_process` only where needed
- **Tween cleanup**: `tween.kill()` on scene freeing to avoid orphaned tweens
- **Export presets**: configure for PC (Windows/Linux/macOS), Web (HTML5), Mobile (Android touch)
- **Icon & splash**: update `icon.svg`, add `icon.png` for each export preset

---

## 6. CLAUDE.md Updates
Update the CLAUDE.md at project root to include:
- Production commands: `godot --headless --path . --quit` for CI smoke tests
- New dev commands: `GDScript formatter`, `project settings export`
- Critical production files listed
- Explicit note: `.claude/`, `.godot/`, `.gitattributes`, `.gitignore` are **ignored** in documentation/output

---

## 7. Verification Checklist (Production Readiness)
- [ ] Open project in Godot 4.7 → F5 → main menu appears
- [ ] Difficulty selection works (3×3 / 4×4 / 5×5 tile counts)
- [ ] Settings persist across sessions (`user://` save/load)
- [ ] Audio volumes adjustable, mute toggle works
- [ ] Win condition triggers confetti + score display
- [ ] "Play Again" returns to same difficulty config
- [ ] Headless mode exits 0 (basic smoke test)
- [ ] Export to Windows works (test .app/.exe launches)
- [ ] No errors in Godot editor console after 100 shuffle+ solve cycles
- [ ] CLAUDE.md updated with production commands and critical files

---

## Critical Files to Modify/Create
- `C:\Users\63966\Documents\Godot Game Projects\sliding-puzzle\control.gd` → refactor → `core/GameManager.gd`
- `C:\Users\63966\Documents\Godot Game Projects\sliding-puzzle\control.tscn` → update script reference, add menu scene links
- `C:\Users\63966\Documents\Godot Game Projects\sliding-puzzle\project.godot` → may need updated config_version or features if adding new Godot features
- `C:\Users\63966\Documents\Godot Game Projects\sliding-puzzle\res://scenes/menu/` — new scenes
- `C:\Users\63966\Documents\Godot Game Projects\sliding-puzzle\res://core/` — new autoload scripts
- `C:\Users\63966\Documents\Godot Game Projects\sliding-puzzle\res://` — new directories for assets, configs
- `C:\Users\63966\Documents\Godot Game Projects\sliding-puzzle\CLAUDE.md` — update with production commands

---

## Out of Scope (MVP)
- Multiplayer / online leaderboards (can be added later)
- Advanced AI solver or hint system
- Microtransactions or in-app purchases
- Complex 3D extrusions — this is strictly 2D UI

---

## Constraint (per project)
Ignore `.claude/`, `.godot/`, `.gitattributes`, `.gitignore` in all documentation and output. CLAUDE.md must not reference those ignored folders.