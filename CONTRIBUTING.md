# Contributing to Hyderabad Taxi

Thank you for climbing into the taxi. Drivers, coders, Hyderabadis, artists, writers, translators and testers are all welcome, and your first contribution can be small.

## Ways to help

- **Play and report.** Hit an invisible wall, saw a glitch, or got a low frame rate? [Open an issue](https://github.com/prajim-dev/hyderabad-taxi-/issues/new/choose) with your device.
- **Share the city.** True stories, food stops, landmarks and everyday lines live in `data/` as JSON. You don't need to write code to add them.
- **Write code.** Pick an issue labelled `good first issue` or `help wanted`, or propose your own in [Discussions → Ideas](https://github.com/prajim-dev/hyderabad-taxi-/discussions/categories/ideas).
- **Map more streets.** `tools/osm_to_city.py` turns OpenStreetMap data into a district. The Old City is done; every other district is waiting.

## Set up

1. Install [Godot 4.7.2](https://godotengine.org/download) (standard, not .NET).
2. Clone the repository and open `project.godot` in Godot.
3. Press Play. The city is generated on first load.

No accounts or keys are needed. Android signing keys are only used by the official build.

## The rules of the game

These never change, so please keep to them:

- A driver's game first, a racing game second. Racing earns street cred and money.
- The player never leaves the car. Out-of-car moments are story screens.
- Crashes are forgiving and fun. Realism comes from repair costs and consequences.
- Cars are unbranded. Only free and open tools and assets: log every third-party asset in [docs/LICENSES.md](docs/LICENSES.md).
- Write about Hyderabad, its people, faiths and festivals with warmth and respect. Anecdotes must be true; add a source in your pull request.

## Before you open a pull request

1. Branch from `main`, and keep one change per pull request.
2. Run the checks headless (CI runs the same):
   ```bash
   godot --headless --path . --import
   godot --headless --path . res://tests/run_tests.tscn
   godot --headless --path . res://tests/perf_check.tscn
   ```
   Changed physics? Also run `res://tests/vehicle_bench.tscn`. Changed the world or colliders? Run `res://tests/collider_audit.tscn`.
3. Any `SCRIPT ERROR` or `Parse Error` is a failure.
4. Respect the performance budget: laptop 30 to 45 fps, phone 60 with a floor of 30, and no frame blocked for more than about 50 ms.
5. Put content in `data/`, not in code. Use explicit types where the right-hand side is a Variant.
6. Fill in the pull request template, with a screenshot or short clip for anything visual.

Known pitfalls (teleporting rigid bodies, particles on the OpenGL fallback, soft shadows on Mobile, collider shapes) are listed in [CLAUDE.md](CLAUDE.md#pitfalls-already-hit). Read them before touching those areas.

## Licence of contributions

By contributing you agree that your code and data are released under the [MIT licence](LICENSE), and that characters and story you add become part of the official game under [TRADEMARKS.md](TRADEMARKS.md).

Please follow our [Code of Conduct](CODE_OF_CONDUCT.md). Thank you, and drive safe!
