# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working in this repository.

## Project Overview
**Sliding Puzzle** — Godot 4.7 2D puzzle game (uid `chgkqglhli0dv`), 3×3 sliding tile grid.

### Key Configuration (`project.godot`)
- **Godot version:** 4.7 (feature `"4.7"` in `config/features`)
- **Rendering:** GL Compatibility (`gl_compatibility`), D3D12 driver on Windows
- **Physics:** Jolt Physics (3D engine — unused by this 2D UI game)
- **Window stretch:** `mode="canvas_items"`, `aspect="expand"`
- **Main scene:** `res://control.tscn` (root `Control` with script `control.gd`)
- **App icon:** `res://icon.svg`

---

## Commands / Workflow
Godot projects have **no traditional build/lint/test pipeline** — development happens entirely in the editor. The "build" is running the project.

| Action | Command / Method |
|--------|------------------|
| **Run project (editor)** | Open `project.godot` in Godot 4.7+ → **F5** (or Play button) |
| **Run headless (CI/smoke)** | `godot --headless --path . --quit` |
| **Export** | Editor → Project → Export → add templates → Export (Windows/Linux/macOS/Android/Web) |
| **Format GDScript** | In editor: **F4** (formats current file) |
| **Tests** | None configured. Add `GUT` or `gdUnit4` as autoload if needed. |

---

## Project Structure

```
sliding-puzzle/
├── control.gd                  # Main puzzle logic (extends Control)
├── control.gd.uid              # Godot resource UID for control.gd
├── control.tscn                # Main scene: Control(root) → PuzzleGrid(GridContainer)
├── icon.svg                    # App icon (vector)
├── icon.svg.import             # Import metadata for icon
├── project.godot               # Engine config (see above)
```

### Code Architecture

**Scene hierarchy** (`control.tscn`):
```
Control (root, script=control.gd)
└── PuzzleGrid (GridContainer, columns=3, h/v_separation=10)
```

**Script architecture** (`control.gd`):
- Extends `Control` (root node of main scene)
- `@onready var grid_container = $PuzzleGrid` — reference to GridContainer child
- **State**: `GRID_SIZE = 3`, `grid: Array[Array[Button?]]`, `empty_pos: Vector2i(2,2)`
- **Logic flow**:
  1. `_ready()` → `setup_grid()` creates 8 `Button` nodes (1–8), leaves bottom-right empty
  2. Each button: `button.pressed.connect(_on_tile_pressed.bind(Vector2i(x, y)))`
  3. `_on_tile_pressed()` validates adjacency (Manhattan distance = 1), calls `swap_tiles()`
  4. `swap_tiles()` updates logical `grid` array + visual order via `GridContainer.move_child()`
  5. Re-binds click handler to tile's new grid address

**Conventions used**:
- `@onready` for child node references (Godot 4 standard)
- `bind()` for signal argument passing
- `Vector2i` for grid coordinates
- UID-based resource references (`project.godot`, `.tscn`, `.gd.uid`)

---

## Future Expansion Notes
If adding features, consider:
- **Autoloads** (Project → Project Settings → Autoload): Name with `Global` or `Manager` suffix (e.g., `GameManager`, `AudioManager`)
- **Scenes vs Scripts**: New levels/UI → separate `.tscn` + `.gd`; reusable logic → `.gd` only
- **Testing**: Add `GUT` (Godot Unit Test) as autoload for GDScript tests
- **Static analysis**: `gdtoolkit` or `gdscript-linter` via command line if CI needed
- **Export presets**: Configure in Editor → Export for Windows/Linux/Web/Android

---

## Critical Files for Implementation
- `C:\Users\63966\Documents\Godot Game Projects\sliding-puzzle\control.gd`
- `C:\Users\63966\Documents\Godot Game Projects\sliding-puzzle\control.tscn`
- `C:\Users\63966\Documents\Godot Game Projects\sliding-puzzle\project.godot`