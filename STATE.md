# STATE.md

- **Milestone**: v0.1 — Prompt 2 complete (2.5D diner room, live Title Screen, Credits modal).
- **Scenes**: `scenes/diner/diner_room.tscn` (KayKit restaurant + planet backdrop, warm `gl_compatibility` lighting), `scenes/title/title.tscn`, `scenes/title/credits_modal.tscn`.
- **Scripts**: `scripts/diner_room.gd`, `scripts/title_screen.gd`, `scripts/credits_modal.gd`, `scripts/ui_style.gd`.
- **Credits**: `docs/CREDITS.md` + `data/credits.json` (SpriteCanvas monsters & PVFX confirmed CC0; icons & audio marked `[TODO: confirm source & license]`).
- **Android safety**: `import/use_multiple_threads=false`, `assets/ui/kenney/.gdignore` intact, `.nomedia` added to `.gitignore`.
- **Next step**: Prompt 3 — Playable chef movement, station interactions, and first order loop inside `scenes/diner/diner_room.tscn`.
