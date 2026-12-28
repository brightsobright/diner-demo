# STATE.md

- **Docs Locked**: `docs/GDD.md` v1.0 and `AGENTS.md` are locked as the single source of truth for design, layout, balance, and Android/Godot 4.8 safety rules.
- **Current Build**: v0.3 vertical slice (`scenes/diner/diner_room.tscn`, `scenes/title/{title,coop_modal,credits_modal}.tscn`, `scenes/game/game.tscn`, `scripts/net.gd` autoload on port 7777).
- **Android / Godot 4.8 Safety**: `window/handheld/orientation=4`, `import/use_multiple_threads=false`, `assets/ui/kenney/.gdignore` intact, `gl_compatibility`-only, `class_name DinerJoystick` in `scripts/virtual_joystick.gd`.
- **Next Code Milestone**: `docs/GDD.md` Section 15 — Proof-of-Fun 2-phone test build (sketch layout with bottom customers / horizontal bar / flanking cooking / top portal, 1 off-camera planet + Heavy Charger, compact Cooking Mama mini-verbs, throwable `ChefBBT` + `J Mini`, 5 Papa Guo barks, and GitHub Actions Android APK with `INTERNET` permission).
