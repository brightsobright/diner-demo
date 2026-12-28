# AGENTS.md — BETWEEN BITES

Permanent standing rules for every future coding and design task in `brightsobright/diner-demo`.

## Mandatory Pre-Read
- ALWAYS read `docs/GDD.md`, `STATE.md`, and `ASSET_MAP.md` BEFORE making changes. Also read `data/credits.json` whenever touching UI or assets.
- NEVER recursively scan `res://assets/`; use `ASSET_MAP.md` for exact paths.

## Design Lock (`docs/GDD.md` v1.0)
- Follow `docs/GDD.md` v1.0 strictly — NEVER silently revert the spatial sketch layout, tone, Cooking Mama mini-verbs, pet-like guides, or Milestone 15 Proof-of-Fun scope.
- Never delete or break the `CREDITS` modal, `docs/CREDITS.md`, or `data/credits.json`.

## Git & PR Workflow
- NEVER push directly to `main` (returns HTTP 403). Always branch off the latest `main` and open a Pull Request.

## Engine, Godot 4.8 & Android Safety
- Godot 4.8, GDScript only, target Android mobile (landscape 1280x720, `canvas_items` / `expand`) + PC.
- Stay strictly `gl_compatibility`-safe — NO Forward+, SDFGI, VolumetricFog, SSAO, SSIL, or `GPUParticles3D`.
- NEVER touch or delete `assets/ui/kenney/.gdignore`.
- NEVER flip `import/use_multiple_threads=false` in `project.godot`.
- NEVER bulk-add, move, or rename files inside `assets/`.
- Keep `.godot/` and `.nomedia` ignored in `.gitignore`, and keep `*.import` tracked.
- NEVER name any class `VirtualJoystick` (keep `class_name DinerJoystick` in `scripts/virtual_joystick.gd`) and audit all new `class_name` declarations against Godot 4.8 native classes.
- For Android APK builds, ensure `INTERNET` permission is enabled so ENet LAN traffic (port 7777) works on phones.

## UI, Scene & Path Rules
- Apply `res://data/ui_theme.tres` and reuse helpers/constants in `res://scripts/ui_style.gd` (`UIStyle`); keep interactive buttons >= `64px` height.
- Keep `.tscn` files minimal, valid Godot 4 `format=3`, omit guessed `uid://` IDs, put logic in `.gd` scripts, and match exact `res://` filename casing (Android is case-sensitive).

## Session End Rule
- Update `STATE.md` concisely (<= 15 lines), commit to your feature branch, push, open a PR, and report exact files changed + the PR URL.
