<h1 align="center">🚕 Hyderabad Taxi – From Driver to Legend</h1>

<p align="center">
  <b>Drive his late father's taxi. Earn the fees. Race the city's crews. Find out who caused the 2007 crash.</b><br>
  A free, open-source open-world taxi and street-racing game set in a living, condensed Hyderabad. Built with Godot 4.
</p>

<p align="center">
  <a href="https://www.qdynamics.in/games/hyderabad-taxi/"><b>⬇ Download for Windows or Android</b></a> ·
  <a href="https://github.com/prajim-dev/hyderabad-taxi-/discussions">Discussions</a> ·
  <a href="CONTRIBUTING.md">Contribute</a> ·
  <a href="https://github.com/prajim-dev/hyderabad-taxi-/issues/new/choose">Report a bug</a> ·
  <a href="https://www.qdynamics.in/contact-our-expert-software-developers">♥ Support or sponsor</a>
</p>

<p align="center">
  <a href="https://github.com/prajim-dev/hyderabad-taxi-/actions/workflows/build.yml"><img src="https://github.com/prajim-dev/hyderabad-taxi-/actions/workflows/build.yml/badge.svg" alt="Build"></a>
  <img src="https://img.shields.io/badge/Godot-4.7-478cbf" alt="Godot 4.7">
  <img src="https://img.shields.io/badge/licence-MIT-2ed3c6" alt="MIT licence">
  <img src="https://img.shields.io/badge/PRs-welcome-5de033" alt="PRs welcome">
</p>

---

<p align="center">
  <img src="docs/screenshots/title.webp" width="49%" alt="Title screen: the taxi in an Old City lane at dusk">
  <img src="docs/screenshots/golconda.webp" width="49%" alt="Driving towards Golconda with the GPS arrow and district card">
  <img src="docs/screenshots/baraat.webp" width="49%" alt="A wedding baraat crossing the road in the Old City">
  <img src="docs/screenshots/night-trails.webp" width="49%" alt="Light trails on Tank Bund at night">
  <img src="docs/screenshots/city-map.webp" width="49%" alt="The city map with districts, hotspots and a waypoint">
  <img src="docs/screenshots/garage.webp" width="49%" alt="Rafiq's garage with engine and suspension upgrades">
</p>

---

## The story

**Sameer Khan** drives his late father's Ambassador-style taxi through Hyderabad. By day he earns fares to pay his sister's medical-college fees. By night he races the city's six street crews, climbing from the Old City lanes to the Financial District towers, to save his mentor Rafiq's garage and to find out who caused his father's crash in 2007.

Thirty rivals, each with a backstory and a grudge. Each one you beat hands over a fragment of the truth.

## Why this game exists

Open-world driving games usually take you to Los Angeles, Tokyo or London. We wanted one that takes you **home**: past Charminar at dusk, along Tank Bund in the monsoon, through a Ganesh procession with dappu drummers, and up to the glass towers of HITEC City, with a passenger in the back asking where to get the best haleem.

**Hyderabad is the main character.** The game is a love letter to the city: its roads, landmarks, food, languages, festivals and the people who move through it every day. It is also proof that a small team can build a rich, living 3D world entirely in the cloud, with free tools, and run it on an everyday laptop and a mid-range phone.

## What makes it different

| | |
|---|---|
| **A driver's game first** | Fares, fuel, food, repairs and traffic are the core loop. Racing is how you rise. You never leave the car; out-of-car moments are illustrated story screens. |
| **A real city, procedurally built** | 23 districts, from the Old City to Shamshabad, with real landmarks and road names. The Old City's streets come from OpenStreetMap; the rest is generated from data in `data/city/`. |
| **Almost everything is made in code** | Buildings, cars, people, animals, street clutter, shaders, music and sound effects are generated procedurally. That keeps the download small and every asset free and open. |
| **A city that lives** | Pedestrians, autos, buses, cows and stray dogs. Monsoon showers with spray and aquaplaning. Ganesh and Bonalu processions, wedding baraats, VIP convoys, biryani rush hours and Ramzan nights. |
| **Passengers with stories** | Newcomers from across India and the world, with moods, wants and voices. True anecdotes about every area, told on the ride. Regulars whose stories unfold over several trips. |
| **Forgiving, fun crashes** | Realism comes from repair costs and consequences, never from frustration. A totalled car restarts at the garage, the hospital or the safe house. |
| **Runs on everyday hardware** | Tuned for an Intel UHD laptop at 30 to 45 fps and a mid-range Android phone at 60. A performance test in CI keeps it that way. |
| **Tested like software** | Functional tests, a physics bench, a collider audit that catches invisible walls, a map audit and a frame-time budget run on every pull request. |

## Play

Get it from the **[download page](https://www.qdynamics.in/games/hyderabad-taxi/)**, or straight from **[Releases → latest](https://github.com/prajim-dev/hyderabad-taxi-/releases/tag/latest)**:

- **Windows:** run `HyderabadTaxi-Setup.exe` (about 27 MB, no admin rights needed). Windows may say it "protected your PC" because the installer isn't code-signed yet: choose **More info → Run anyway**. Prefer no installer? Unzip `HyderabadTaxi-windows.zip` and run `HyderabadTaxi.exe`.
- **Android:** install `HyderabadTaxi-android.apk` (about 27 MB; allow installs from your browser when asked).

**Controls:** WASD or arrows to drive, Space handbrake, Shift nitro, H horn, E interact, C camera, Q look back, M map, R reset, Esc pause. Gamepads and on-screen touch controls work too.

## Join the community

- 💬 **[Discussions](https://github.com/prajim-dev/hyderabad-taxi-/discussions):** share your favourite route, suggest a district or a festival, post screenshots, swap race tips.
- 🐞 **[Issues](https://github.com/prajim-dev/hyderabad-taxi-/issues/new/choose):** report a bug (an invisible wall, a glitch, a crash) or propose a feature.
- 🛠️ **[Contribute](CONTRIBUTING.md):** code, city data, passenger lines, true anecdotes, translations and testing on your device are all welcome. Look for [`good first issue`](https://github.com/prajim-dev/hyderabad-taxi-/labels/good%20first%20issue) and [`help wanted`](https://github.com/prajim-dev/hyderabad-taxi-/labels/help%20wanted).
- ⭐ **Star and watch** the repository (Releases only) to hear about new builds.
- ♥ **[Support or sponsor](https://www.qdynamics.in/contact-our-expert-software-developers)** to keep the game free and growing.

### Where we would love help

- **Know Hyderabad?** Add true stories to `data/city/anecdotes.json`, food stops, landmarks and passenger lines in Hinglish, Telugu and Dakhni.
- **More real streets** from OpenStreetMap with `tools/osm_to_city.py`, district by district.
- **Multiplayer by district rooms**, the next big phase on the roadmap.
- **Testing on real devices:** tell us your laptop or phone and the fps you get.
- **Translations and voice**, and accessibility options.

## Build and test

Godot **4.7.2** (standard build). Open the folder in the Godot editor and press Play, or run the checks headless:

```bash
godot --headless --path . --import
godot --headless --path . res://tests/run_tests.tscn      # functional tests, exit 0 = pass
godot --headless --path . res://tests/perf_check.tscn     # frame-time budget
godot --headless --path . res://tests/vehicle_bench.tscn  # after any physics change
```

Any `SCRIPT ERROR` or `Parse Error` in the output is a failure. GitHub Actions runs the same checks on every pull request and builds Windows and Android exports. Visual and device checks are in [docs/TESTING.md](docs/TESTING.md).

## How it is built

```
scripts/core/    autoloads: Settings, DataDB, GameState, SaveSystem, SceneRouter
scripts/         gameplay by area: vehicle, traffic, world, procgen, gameplay, ui, audio, fx, camera, menus
scenes/          thin .tscn files; most nodes are built in code so scenes stay small and merge-friendly
data/            all game content as JSON: vehicles, upgrades, rivals, passengers, city, story, missions
shaders/         the lit model shader and the world post-process (AO, sharpen, grading)
tools/           OpenStreetMap conversion and helper scripts
tests/           functional, performance, physics, collider and map audits
docs/            design document, plan, testing guide, status log, licences
```

Change content in `data/`, not in code. The design rules are in [docs/GAME_DESIGN_DOCUMENT.md](docs/GAME_DESIGN_DOCUMENT.md), the roadmap in [docs/PLAN.md](docs/PLAN.md), and what changed recently in [docs/STATUS.md](docs/STATUS.md).

## Licence

The code and game data are [MIT licensed](LICENSE). The QDynamics name and logo, the game's name and the story's cast are reserved: see [TRADEMARKS.md](TRADEMARKS.md). Every third-party asset is free and open and listed in [docs/LICENSES.md](docs/LICENSES.md). Map data © OpenStreetMap contributors (ODbL).

Made for Hyderabad by [QDynamics](https://www.qdynamics.in) and the people in the [contributors list](https://github.com/prajim-dev/hyderabad-taxi-/graphs/contributors).
