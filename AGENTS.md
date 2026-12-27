# AGENTS.md — BETWEEN BITES

Permanent rules for all future sessions working in this repository.

## Engine & Target
- Godot 4.8, GDScript only.
- Renderer: `gl_compatibility` (desktop + mobile). No Forward+, SDFGI, VolumetricFog, or heavy mobile-unfriendly shaders.
- Target: Android mobile (landscape 1280x720) + PC. Stretch mode `canvas_items`, aspect `expand`.

## Game Tone & Visual Style
- Whimsical intergalactic chaotic diner ("BETWEEN BITES").
- Stylized low-poly 3D rooms (`restaurant` / `planet` kits) + animated 2D `Sprite3D` creatures.
- Warm, tactile, expressive "Occult Cozy Diner" UI — never generic gray Godot defaults.

## Folder Map
- `res://assets/` — third-party 3D, sprites, UI, fonts, audio, VFX (see `ASSET_MAP.md`).
- `res://scenes/title/` — title screen scenes.
- `res://scenes/kitchen/` — 3D diner kitchen gameplay scenes.
- `res://scenes/planet/` — 3D planet / exterior scenes.
- `res://scripts/` — GDScript logic and shared UI helpers (`ui_style.gd`).
- `res://data/` — themes (`ui_theme.tres`), recipes, and data resources.

## Quota & Context Rule
- ALWAYS read `AGENTS.md`, `ASSET_MAP.md`, and `STATE.md` first.
- NEVER recursively scan all of `res://assets/`. Use `ASSET_MAP.md` for exact paths.

## UI Rule
- ALWAYS apply `res://data/ui_theme.tres` and reuse helpers/constants in `res://scripts/ui_style.gd` (`UIStyle`).
- Keep interactive buttons mobile thumb-friendly: minimum `64px` height.

## Scene & Path Rule
- Keep `.tscn` files minimal, valid Godot 4 `format=3`, omit guessed `uid://` IDs.
- Put logic in `.gd` scripts, not embedded scene scripts.
- Match exact `res://` filename casing (Android filesystem is case-sensitive).

## Session End Rule
- Update `STATE.md` (keep under 8 lines), commit all changes, and push to `main`.
