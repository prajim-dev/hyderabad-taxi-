# Hyderabad Taxi – From Driver to Legend (Q Dynamics)

Read this first when resuming work. Then read `docs/STATUS.md` for what is done and what is next.

## What this is
An open-world taxi and street-racing game set in a condensed, fictionalised Hyderabad.
Godot 4.7.2 (GDScript, Mobile renderer). Targets Windows (ASUS VivoBook, Intel UHD) and Android (Nothing Phone 3a).
The owner (Prajim) does not install tools locally: everything is built in the cloud, and GitHub Actions makes the builds.

## Rules that never change
- A driver's game first, a racing game second. Racing earns street cred and money.
- The player never leaves the car. Out-of-car moments are in-between story screens.
- Fuel and food are drive-in stops paid from earnings. Repairs to 100 at home or a garage.
- Crashes are forgiving and fun. Realism comes from repair costs and consequences.
- Totalled car: restart at garage (breakdown), hospital (driver hurt) or safe house (race or chase).
- Saving: autosave (slot 0) plus 3 manual slots, with .bak backups.
- Art: a lit, stylised-3D look (changed by Prajim on 2026-11-21 from gouache): physically lit models with a faint painted grain, real shadows, ambient occlusion and reflections, warm Hyderabad colour. Gameplay never changes for the look.
- Cars are unbranded. Whole Hyderabad, not just the Old City.
- Only free and open-source tools and assets. Log every third-party asset in `docs/LICENSES.md`.

## Quality bar (Prajim's standing instructions)
- Build from `docs/PLAN.md` and project memory. Every request from the chats is listed there, so check it before each chunk of work.
- Aim for the best gameplay, lighting, visuals, sound and animation the target devices can run smoothly. Go hyperrealistic where it helps, without breaking the stylised-3D look or the fps targets (laptop 30–45, phone 60 with a floor of 30).
- Keep the game easy to understand: always show the next objective, use clear markers and waypoints, and give feedback (icon, sound, effect) for every action.
- Keep the download small and loading fast. Prefer procedural content and compressed assets, and never block a frame for more than about 50 ms (see the perf test).
- Work in small, tested, committed steps, and run `tests/vehicle_bench.tscn` after any physics change.

## Layout
- `scripts/core/` autoloads: Settings, DataDB, GameState, SaveSystem, SceneRouter.
- `data/` all game content as JSON (vehicles, upgrades, rivals, passengers, city, story, missions). Change content here, not in code.
- `scripts/` gameplay code by area; `scenes/` are thin .tscn files that attach scripts. Most nodes are built in code so scenes stay small and merge-friendly.
- `shaders/` the lit model shader (`gouache.gdshader`, kept under its old name) and the world post-process (AO, sharpen, grading).
- `docs/` design docs, story script, status log.
- `tools/` OSM conversion and helper scripts. `.github/workflows/` builds.

## How to validate (cloud container)
```
GODOT=/tmp/claude-0/godot/Godot_v4.7.2-stable_linux.x86_64   # download from github.com/godotengine/godot/releases if missing
$GODOT --headless --path . --import
$GODOT --headless --path . res://tests/run_tests.tscn     # functional, exit 0 = pass
$GODOT --headless --path . res://tests/perf_check.tscn    # perf budget, exit 0 = pass
$GODOT --headless --path . --quit-after 900 res://scenes/city/world.tscn
```
Any `SCRIPT ERROR` or `Parse Error` in the output is a failure. For visuals, see `docs/TESTING.md` section 7.
CI (`.github/workflows/build.yml`) runs the same checks and then exports Windows and Android builds.
Before calling a phase done, walk its checklist in `docs/TESTING.md` (functionality, gameplay, performance).

## Pitfalls already hit
- Teleport a RigidBody through `Vehicle.place()`, which applies it in `_integrate_forces`. Setting `global_transform` alone gets undone by physics.
- Synthesising sounds takes up to 0.6 s each in GDScript. Audio pre-makes them on a worker thread, so never call `Synth` on the main thread in play.
- On the OpenGL fallback renderer, CPUParticles3D draws not-yet-born particles as black discs. Keep continuous emitters emitting (with `preprocess`) and show or hide them; give one-shot bursts `explosiveness = 1`.
- Soft shadow filters (and PCSS from `light_angular_distance`) rotate their samples with per-pixel noise that only TAA hides. The Mobile renderer has no TAA, so keep shadow filtering hard and give the map more resolution instead.
- Road closures go through `RoadNet.set_closed(tag, ids)`. Never disable AStar points directly, or routes can't reopen them.
- Use explicit types where the right-hand side is a Variant (`var x: float = d.get(...)`). Inference fails at parse time.
- Size a turned box with `basis.scaled_local(size)`, never `basis.scaled(size)`: `scaled` stretches along world axes, so the drawn box comes out skewed and no longer matches its collider. `tests/collider_audit.tscn` catches any mismatch.
- A landmark part removed for a road must lose its collider too (`_clear_roads`), whatever the collider's shape.
- Give a collider the drawn part's own shape (`Landmarks.solidify`), never a bounding box round a dome, hill or cone: the gap is an invisible wall. Keep hulls to a few dozen points, since many-point hulls cost physics time every frame.

- Never cut off or stop the device voice (`tts_speak(..., true)`, `tts_stop()`): the Windows and Android voice drivers race their own "line ended" thread and froze or crashed the game. Speak only through `Voice.speak`, which waits for a quiet moment.
- `user://override.cfg` holds safe graphics (OpenGL) after a start-up crash (`BootGuard`). If a test run looks like OpenGL unexpectedly, delete it.

## Git workflow
One branch and PR per chunk of work. Commit small and often so an interrupted session loses little.
Update `docs/STATUS.md` in the same commit as the work it describes.
