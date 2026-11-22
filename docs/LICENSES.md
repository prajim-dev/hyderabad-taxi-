# Third-party assets and tools

| What | Source | Licence | Where used |
|---|---|---|---|
| Godot Engine 4.7.2 | godotengine.org | MIT | engine |
| Q Dynamics logo | Supplied by Q Dynamics (the studio's own mark, resized to 640 px) | All rights reserved by Q Dynamics; used by permission | `assets/branding/qdynamics_logo.png`, intro card |
| console-skill test method (no code copied) | github.com/Jakeschincariol/console-skill | MIT | idea behind `tools/soak.sh` and the radial stick deadzone |
| OpenStreetMap data (Old City streets around Charminar, bbox 78.4700,17.3572,78.4794,17.3660, fetched 2026-11-22 from the OSM API) | openstreetmap.org | ODbL 1.0. Credit: © OpenStreetMap contributors, shown in the game's Credits | `data/city/osm/old_city.json`, made by `tools/osm_to_city.py` |

All other art, geometry and sound in this repository is made procedurally in code by this project.
Add a row here for every asset you add.
