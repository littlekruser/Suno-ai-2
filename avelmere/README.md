# Avelmere

A single-player 2D open-world RPG made with Godot 4.5. The design lives in [GAME.md](GAME.md).

**Play it from Godot:** install Godot 4.5.1, choose Import, pick `avelmere/project.godot`, press F5.

**Controls:** WASD or arrows walk, E uses, M map, mouse wheel zooms, Esc menu, F5 saves, F11 fullscreen. Touch: drag on the left to walk, tap to walk somewhere, pinch to zoom.

| Folder | What it holds |
|---|---|
| `src/` | The game's code |
| `art/` | Pictures, all drawn by `tools/make_art.py` |
| `data/` | The baked world, made by `tools/bake_world.gd` |
| `tools/` | `make_art.py`, `bake_world.gd`, `check.sh` (all automatic checks), `build_web.sh` (browser version) |
| `tests/` | The checks, and `shots.gd`, which takes screenshots |
| `fonts/` | Alegreya Sans and Cinzel, under the Open Font License |
