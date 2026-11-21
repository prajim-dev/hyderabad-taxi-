# Hyderabad Taxi – From Driver to Legend
### Game design document · Q Dynamics · www.qdynamics.in

The requirements doc is the guiding document. This file turns it into the rules the code follows.
The story itself is in [`data/story/script.md`](../data/story/script.md).

## 1. Pitch
Sameer Khan drives his late father's Ambassador-style taxi through a painted, living Hyderabad.
By day he earns fares to pay his sister's medical-college fees. By night he races the city's six crews,
climbing from the Old City lanes to the Financial District towers, to save his mentor's garage and to
find out who caused his father's crash in 2007.

## 2. Pillars
1. **A driver's game first.** Fares, fuel, food, repairs and traffic are the core loop. Racing is how you rise.
2. **Hyderabad is the main character.** Ten districts, real landmarks, real road names, food, languages and sounds.
3. **Fun over punishment.** Crashes are bouncy and forgiving. Consequences are money, time and story, never frustration.
4. **Painted look.** Gouache-painted characters and cars, a painted-realism world.

## 3. Core loop
Drive → pick up a fare → deliver (fare + tip, based on speed, smoothness and the passenger's wants) →
spend on fuel, food, repairs and upgrades → take on rivals → unlock districts and story → repeat.

## 4. The world
A condensed Hyderabad, about 3.4 km by 2 km at game scale, from `data/city/hyderabad.json`.

| District | Style | Landmarks | Crew |
|---|---|---|---|
| Old City · Charminar | heritage lanes, bazaars | Charminar, Mecca Masjid, Gulzar Houz, Laad Bazaar | Old City Runners |
| Tank Bund · Hussain Sagar | lakefront | Hussain Sagar, Buddha statue, Birla Mandir, Necklace Road | – |
| Secunderabad | colonial | Clock Tower, railway station, Paradise junction | – |
| Banjara Hills | winding hills | KBR Park | Banjara Elite |
| Jubilee Hills | hills, underground garages | Checkpost | Jubilee Outlaws |
| Madhapur | tech | Durgam Cheruvu, cable bridge | Madhapur Syndicate |
| HITEC City | glass towers | Cyber Towers, Mindspace | – |
| Gachibowli | campus, open roads | stadium | Gachibowli Circuit |
| Financial District | tallest towers | FD towers | Hyderabad Legends |
| Golconda | fort | Golconda Fort, Qutb Shahi tombs | – |

Roads: Pathergatti, Tank Bund Road, Necklace Road, Road No. 1, Road No. 36, Old Mumbai Highway,
the elevated PVNR Expressway, Golconda Fort Road, Gachibowli Road, Lakdi-ka-pul and the Outer Ring Road loop.
When `data/city/osm/<district>.json` exists (made by the OSM workflow), the city builder uses the real street network for that district.

Locked districts are drivable but have no crew races until the story opens them.

## 5. Driving
- Raycast vehicle: four suspension rays, tyre grip curves, engine torque through gears, handbrake drift, light nitro.
- Arcade-leaning realism: weight transfer and body roll, but strong grip assist and stability control on Easy.
- **Camera:** GTA-style chase camera. Mouse (PC), right stick (pad) or a drag on the right half of the screen (phone) orbits it; it recentres after 1.5 s.
  In races it leans toward the next checkpoint and the nearest rival, so the main event stays in frame.
  Look-back, hood and far chase views on the camera button.
- **Controls:** WASD/arrows, Space handbrake, Shift nitro, H horn, E interact, C camera, Q look back, M map, Esc pause, R reset.
  Gamepad and on-screen touch controls are mapped too.

## 6. Damage and repair
- Condition 0–100. Damage = impact speed × the other object's weight factor ÷ toughness × 0.35 (the player takes about a third of a real hit).
- Below 60 the car pulls to one side a little; below 30 it loses top speed and smokes. Never below 5 from one hit.
- Repair to 100 at home (slow, cheap) or a garage (fast, costs ₹ per point). The race version of a car always starts at its current condition.
- **Totalled** (condition 0): restart at the garage (mechanical, low fuel, solo crashes), the hospital (big crash at speed, driver hurt) or Imran's safe house (in a race or chase). Each has a short story card and a cost.

## 7. Fuel, food and energy
- Fuel burns with throttle and distance. ₹6 per percent at any fuel station. Empty tank = coast, then a breakdown tow.
- Driver energy drops with time on the road. Low energy makes the steering slower and the screen slightly hazy. Food stops refill it:
  Irani chai ₹40, corn ₹30, tiffin ₹90, café ₹180, biryani ₹220.
- Services are drive-in pads: stop on the pad, press interact, a short in-between card plays. The player never leaves the car.

## 8. Fares and passengers
Ten passenger types (`data/passengers/passengers.json`), each with pay, patience, comfort sensitivity and wants
(on time, landmarks, smooth, gentle, cheap...). Fare = flag fare + distance × ₹22 × type pay, plus a tip
based on time and smoothness. Four regulars carry side stories that feed the main plot.

## 9. Racing
Twelve race types: sprint, circuit, checkpoint, time trial, no-collision, pursuit, top speed, endurance, combat, drift, escape, elimination.
Rival AI follows the race line with personality (reckless, clean, aggressive, tactical) and rubber-banding that is gentle on Easy.
Winning pays the rival's reward plus street cred. Every rival has a rematch.

## 10. Progression
- Street cred ranks: Rookie → Rising Driver → City Challenger → Hyderabad Legend.
- Cars: Badshah (classic, tough), Chotu (light hatch), Sultan (sedan, best for upgrades).
- Ten upgrade segments in `data/upgrades/upgrades.json`. Race wins unlock the higher parts.

## 11. Story
Seven chapters (prologue + six crews), 30 rivals, story missions and regulars. See the script.
Chapter gates are in `data/story/story.json`.

## 12. Art
- **Central characters** (the taxi, rival cars, story portraits): a gouache spatial shader – flat opaque colour bands,
  paper grain, painted rim light, slightly broken outlines.
- **World:** painted realism – PBR-lit, then a post-process with a soft Kuwahara brush, depth-based ink edges, warm-cool grading and paper grain.
- Low preset (Intel UHD) turns the post-process brush to one cheap pass and halves the render scale.

## 13. Audio
- Engine: procedural, from each car's idle and redline pitch, plus gear shifts, tyre squeal, horn.
- District ambience: bazaar (vendors, autos, pigeons, azaan), lake (water, wind, boats), railway (announcements, trains),
  upscale (birds, fountains, quiet traffic), tech (hum, crowds), open roads (wind), fort (echo, drums, birds).
- Challenge sounds: countdown, checkpoint chime, crowd swell, police siren, win and lose stings.
- Everything is synthesised in code first; CC0 recordings fetched by CI replace them when available (`docs/LICENSES.md`).
- Speech: Piper TTS and AI4Bharat Indic Parler-TTS (Hindi, Telugu, Urdu voices) are planned for spoken lines; subtitles always on.

## 14. Saving
Autosave every 3 minutes, on service stops, after races and when the phone app is paused. Three manual slots in the pause menu.
Saves are JSON in `user://saves` with a backup copy.

## 15. Multiplayer (later)
District rooms (one host per district), hosted on a free Oracle Cloud server in the Hyderabad region. Out of scope for the first prototype.

## 16. Performance budgets
- Laptop (Intel UHD): 720p render at 0.75 scale, 30–60 fps, 120 traffic-free draw calls per district via MultiMesh.
- Phone (Nothing Phone 3a): Mobile renderer, 0.7 scale, 30 fps target, visibility ranges stream districts in and out.
