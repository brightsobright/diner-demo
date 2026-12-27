# Credits & Licenses — BETWEEN BITES

This file tracks every third-party engine, art, font, VFX, UI, and audio pack in the repository.
The in-game Credits modal reads the matching structured registry at [`data/credits.json`](../data/credits.json).

## Engine

| Asset / Tool | Creator | License | Source URL | Status |
| --- | --- | --- | --- | --- |
| Godot Engine | Godot Engine contributors | MIT License | https://godotengine.org/license | Active |

## 3D Models

| Asset Pack | Creator | License | Source URL | Local Path | Status |
| --- | --- | --- | --- | --- | --- |
| KayKit: Restaurant Bits | Kay Lousberg | CC0 1.0 | https://kaylousberg.itch.io/restaurant-bits | `res://assets/3d/restaurant/` | Active |
| KayKit: Space Base Bits | Kay Lousberg | CC0 1.0 | https://kaylousberg.itch.io/space-base-bits | `res://assets/3d/planet/` | Active |

## Fonts

| Font | Creator | License | Source URL | Local Path | Status |
| --- | --- | --- | --- | --- | --- |
| Fredoka | The Fredoka Project Authors | SIL OFL 1.1 | https://fonts.google.com/specimen/Fredoka | `res://assets/fonts/fredoka_*.ttf` | Active |
| Lilita One | Juan Montoreano | SIL OFL 1.1 | https://fonts.google.com/specimen/Lilita+One | `res://assets/fonts/lilitaone_regular.ttf` | Active |

## VFX

| Asset Pack | Creator | License | Source URL | Local Path | Status | Notes |
| --- | --- | --- | --- | --- | --- | --- |
| PVFX Foundry (1.4.0) | nerijs | CC0 1.0 Public Domain | https://nerijs.itch.io/pvfx-foundry | `res://assets/vfx/pvfx/` | Active / Ready | Locally confirmed CC0 1.0 Public Domain in `assets/vfx/pvfx/CATALOG.html`, `IMPORTING.md`, and `godot4_importer/pvfx_import.gd` (companion catalog: https://pvfx.deimos.studio). |

## 2D Sprites

| Asset Pack | Creator | License | Source URL | Local Path | Status | Notes |
| --- | --- | --- | --- | --- | --- | --- |
| SpriteCanvas Fantasy Monsters | SpriteCanvas | CC0 1.0 Universal (Public Domain Dedication) | https://spritecanvas.com/free-sprite-sheets/ | `res://assets/sprites/monsters/` | Active / Ready | Confirmed locally via `assets/sprites/monsters/README.txt` and per-folder `LICENSE.txt` (goblin, golem, mushroom, slime). AI-generated in the SpriteCanvas workflow; credit welcome but not required ("Sprites by SpriteCanvas (spritecanvas.com)"). |
| Food & Space Rations Icons (32 PNGs) | `[TODO: confirm source & license]` | `[TODO: confirm source & license]` | `[TODO: confirm source & license]` | `res://assets/sprites/icons/` | Unverified — `[TODO: confirm source & license]` | No local `README` or `LICENSE` file found in `assets/sprites/icons/`. |

## Audio

| Asset Pack | Creator | License | Source URL | Local Path | Status | Notes |
| --- | --- | --- | --- | --- | --- | --- |
| Audio SFX & Ambience (`cafe_`, `kitchen_`, `tea_`) | `[TODO: confirm source & license]` | `[TODO: confirm source & license]` | `[TODO: confirm source & license]` | `res://assets/audio/` | Unverified — `[TODO: confirm source & license]` | No local `README` or `LICENSE` file found in `assets/audio/sfx/` (77 files) or `assets/audio/ambience/` (5 files). |

## UI Packs

| Asset Pack | Creator | License | Source URL | Local Path | Status | Notes |
| --- | --- | --- | --- | --- | --- | --- |
| Kenney UI Pack | Kenney | CC0 1.0 | https://kenney-assets.itch.io/ui-pack | `res://assets/ui/kenney/` | Currently unused / ignored | Ignored via `assets/ui/kenney/.gdignore` for Android import speed; UI currently uses procedural `StyleBoxFlat` styling in `data/ui_theme.tres`. |
