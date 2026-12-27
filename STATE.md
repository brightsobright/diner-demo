# STATE.md

- **Milestone**: v0.3 — Prompt 3 complete (cosmic twilight diner glow-up, single-path Solo + LAN Co-op, playable kitchen vertical slice).
- **Scenes**: `scenes/diner/diner_room.tscn`, `scenes/title/{title,coop_modal,credits_modal}.tscn`, `scenes/game/game.tscn`.
- **Scripts**: `scripts/net.gd` (autoload, port 7777), `scripts/{recipes,monster_sprite_db,vfx_helper,audio_manager,chef_actor,customer_actor,kitchen_station,virtual_joystick (DinerJoystick),game_hud,game_controller,coop_modal,title_screen,diner_room}.gd`.
- **Android safety**: `window/handheld/orientation=4` (sensor landscape), `import/use_multiple_threads=false`, `assets/ui/kenney/.gdignore` intact, `gl_compatibility`-only.
- **Next step**: Playtest Solo + 2-phone LAN Co-op on Android (Godot 4.8 `VirtualJoystick` collision fixed), tune shift pacing/recipes, and expand orders/planets.
