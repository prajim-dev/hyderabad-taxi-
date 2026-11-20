# Status log

Newest first. Each entry says what was done and what comes next, so work can resume cleanly.

## Phase 0: foundation (branch `phase0/foundation`, 2026-11-20)
Done
- Project settings and autoloads: Settings, DataDB, GameState, SaveSystem, SceneRouter, Story, Audio.
- Data: 10 districts, 14 roads, 21 services, 4 vehicles, 10 upgrade segments, 6 crews, 30 rivals, 10 passenger types plus 4 regulars, 8 missions, 7 chapters. The story script has 25 scenes.
- Intro: Q Dynamics card, 3D reveal, title. Main menu with new game, continue, load, settings.
- World: city builder (lattice streets per district, MultiMesh buildings, landmarks, lakes, PVNR Expressway, roundabouts), taxi physics, traffic, chase camera with mouse look, HUD, minimap, service stops, fares, 12 race types, story screens, day and night, totalled-car restarts, autosave plus 3 slots.
- Audio: everything is synthesised procedurally. It is made on a worker thread at boot to avoid stutters, and any sound can be replaced by a file in assets/audio/.
- Tests: `tests/run_tests.tscn` (functional), `tests/perf_check.tscn` (performance budget), `tests/screenshot.tscn` (visual).
- CI: `.github/workflows/build.yml` runs the tests, then exports the Windows .exe and Android .apk as artifacts.
- docs/TESTING.md: how to get and run builds, and the phase-by-phase checklists.

Known gaps
- The visuals are flat, low-poly placeholders (procedural boxes). Real OSM streets and better models come in Phase 1.
- The OSM fetch workflow (`tools/osm_to_city.py` plus `.github/workflows/osm.yml`) is not written yet.
- Voices use the device's text to speech. Piper or Indic Parler-TTS voices are planned for Phase 4.
- Android builds are signed with a throwaway key until the release-key secrets are added.

Next (in order)
1. Prajim tests the Phase 0 builds against docs/TESTING.md, then we fix what comes back.
2. Phase 1: the OSM fetch workflow, real roads and buildings per district, landmark and car models.

## Earlier
Done
- Project settings, autoloads (Settings, DataDB, GameState, SaveSystem, SceneRouter).
- Data: 10 districts, 14 roads, 21 services, 4 vehicles, 10 upgrade segments, 6 crews and 30 rivals.

Next (in order)
1. Passengers, story and missions data, game design doc and story script.
2. Intro (Q Dynamics splash, 3D grand reveal), main menu.
3. World: city builder, taxi physics, chase camera, HUD, services, passengers, races, audio.
4. CI builds for Windows and Android, OSM fetch workflow.
