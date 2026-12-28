# STATE.md

- **Docs Locked**: `docs/GDD.md` v1.0 and `AGENTS.md` remain the single source of truth for design, layout, balance, and Android/Godot 4.8 safety rules.
- **Current Build**: v0.4 Sprint 5A Proof-of-Fun Kitchen Half on branch `sprint-5a-sketch-bar-verbs` (host-authoritative Solo + LAN Co-op on port 7777).
- **Open Landscape Bar**: Rebuilt `diner_room.tscn`/`diner_room.gd` with unobstructed bottom customer stools + empty Demon Bar Stool, waist-high horizontal preparing/plating bar (2-plate Pass cap), curved U-flanks, top Handoff Triangle (`FRIDGE`, `HATCH`, `PORTAL`, `DIAL`), warm lanterns/brass/crooked floor accents, and reframed Title Showcase with bobbing pets.
- **Mini-Verbs & Pet Guides**: Added compact translucent `MiniVerbOverlay` (Rhythm Chop + Skillet Hold & Release Maillard sweet-spot), chunky `THROW` button, expressive 3D `GuidePet` (`ChefBBT` stamp + 5s lid-slam throw, `J Mini` fire extinguish + Warped Direction cure, 5s pedestal auto-respawn), and `TEST CURSE` probabilistic reversal prototype button.
- **Pacing, Grading & Barks**: Calm ~100s patience starting with 1 ticket (25s ramp / 4s post-serve, max 3), overlapping starter dish pools, focusable tickets + live next-step beacon + `?` recipe strip, 3-Tier Grading Lite with 5 Reputation Stars, and Papa Guo's 5 comic toast barks.
- **Android / Godot 4.8 Safety**: `orientation=4`, `import/use_multiple_threads=false`, `assets/ui/kenney/.gdignore` intact, `gl_compatibility`-only, `class_name DinerJoystick` snapping to dead-center.
- **Next Code Milestone**: Sprint 5B — Off-camera hunt planet + Heavy Charger + live Portal Dial / Drop Hatch / Mini-Fridge wiring, followed by GitHub Actions Android APK build (`INTERNET` permission) once vertical slice is verified fun.
