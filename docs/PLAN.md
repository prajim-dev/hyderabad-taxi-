# Master plan: every request so far

This is the single checklist of what Prajim has asked for. Build against it, tick items off in `docs/STATUS.md`, and test each phase with `docs/TESTING.md`. The rules in `CLAUDE.md` always apply.

## Core identity (never changes)
- A driver's game first and a racing game second, in the spirit of the classic taxi-driver games. It is open world, with structured progress through levels and three difficulty levels (Easy, Medium, Hard).
- The player never leaves the car. Out-of-car moments are painted story screens.
- The world is the whole of Hyderabad. Everything uses one lit, stylised-3D look (Prajim switched from gouache on 2026-11-21). Gameplay never changes for the look.
- Saving is an autosave plus 3 slots. Fuel and food are drive-in stops. Repairs happen at home or a garage. A totalled car restarts at the garage, hospital or safe house.

## Driving and physics
- [x] Realistic acceleration, braking and top speed. Installed mods change and cap them. `tests/vehicle_bench.tscn` measures every car.
- [x] Road hazards that act like real ones:
  - Potholes jolt the car, cost condition and upset passengers.
  - Speed breakers are physical bumps that launch you if taken fast.
  - Puddles and waterlogging cut grip, splash and aquaplane.
  - Off-road dirt is slower and rumbles.
  - Lamp posts and trees are solid. Bins, cones, crates and fruit carts get knocked flying.
  - Deep water floods the engine.
- [x] Story race mode, the "superpowers": in story pickup races the car gets extra grip, a nitro recharge and sharper steering, and traffic swerves aside, so you weave through traffic the Indian way.

## Taxi career
- [x] Ride safety score covering speeding against posted limits, harsh braking and cornering, the wrong side of the road, going off-road, crashes and hazards. It sets the fare (−25% to +10%), the tip and the driver rating. Premium passengers only book well-rated drivers.
- [x] Serious accidents. If you crash hard with a passenger aboard, they jump out and run off without paying.
- [x] Passenger variety: newcomers to the city from across India and abroad (a Malayali nurse, a Bengali student, a Punjabi trucker's son, a Nigerian student, a Korean engineer, a Gulf-returned uncle), each with their own lines.
- [x] Food stops with a real menu (Irani chai, Osmania biscuits, biryani, haleem, mirchi bajji, kebabs). Each has an icon and a price, and fills energy by a different amount.
- [x] Prajim, 2026-11-22: the garage reachable from the menu, as an interactive shop whose upgrades unlock only after spending cash (Phase 4c: turntable preview, stat bars, Rafiq's trust levels, three new add-ons).
- [x] Garage with performance upgrades, add-ons (bull bar, roof carrier, fog lamps, horns) and paint.

## Living city
- [x] Pedestrians of varied types (office goers, students, vendors, burqa-clad shoppers, labourers, kids, elderly) who cross the road and dive out of the way. In races, a hit leaves a gouache paint splat with no gore. In taxi mode, it brings cops and a safety hit.
- [x] Indian police: Hyderabad-style patrol jeeps and Interceptor cars in khaki uniforms. Heat builds from speeding, crashes and hitting people. Escape by breaking line of sight, or get caught and pay a challan.
- [x] Lifelike passengers and police: each passenger has a gender, an age and a mood that change how they talk, tip and sound; four named officers with their own manner; voices matched by gender and age, in Indian English where the device has it.
- [x] The rest of Hyderabad. Done: Ameerpet · Punjagutta, Kukatpally · KPHB, Begumpet, Abids · Koti, Dilsukhnagar, Airport Road · Shamshabad, Uppal, LB Nagar, Mehdipatnam, and (Phase 4e) Falaknuma, Osmania University, Kondapur and Attapur, with their landmarks, roads, stops and hotspots (23 districts), and the Old City's real streets from OpenStreetMap.
- [x] Variety in road decor (autos, buses, bikes, hand carts, cows), shop fronts, signboards, buildings and cars for each district. Done: shop signboards, hoardings, rooftop tanks, tower crowns, knockable crates, matkas, drums, bins, cones and barricades. SUVs, vans, pickups, motorbikes with riders, varied bus and truck paint, 13 outfits on the pavements, cows that cross and move off for a honk, fruit carts pushed along the kerb.
- [x] Prajim, 2026-11-21 evening: breakable carts with flying pieces and a complaining vendor; people react to hits; cows moo, more animals (stray dogs, goats); musical background per place; remove the stray lines on the car; higher render quality and a more 3D style everywhere with the same gameplay. Done in Phase 2b.
- [x] Prajim, 2026-11-21 night: Hinglish lines (mostly English with local slang) and more natural voices; more detail across the world, cars, people and animals; a slightly faster reverse. Done in Phase 2c.
- [x] Inventive extras of Claude's own. Done: hotspots by time of day, near-miss combos in rush mode, Abba's logbook, newcomers asking Sameer about the city, food parcels as treats for the next passenger, the air horn that parts traffic. Monsoon showers with wet roads, spray, thunder and rain fares. Ganesh and Bonalu processions, wedding baraats, VIP convoys and biryani rush hours (Phase 2c). Ramzan nights (Phase 3b).

## Story
- [x] 30 rivals, each with a backstory and a beef with Sameer. Each beaten rival reveals a fragment of Sameer's father's taxi years, building to the 2007 crash.
- [x] Character profiles with painted portraits (Phase 4a: a painted bust, role and bio for all 20 characters, a People page).
- [x] Prajim, 2026-11-22: finer detail in the surroundings, fast rendering with no freezes, no surprise blockers anywhere. Done: clear stop exits with a sweep test (PR 24), smooth loading (Phase 5b), lived-in street fronts (Phase 5c).
- [x] Prajim, 2026-11-22: more natural speech, fun cultural anecdotes, more depth in the characters. Done in Phase 5a: true stories about every area told on rides, chat that doesn't repeat, and four regulars (Nawab Saab, Deepa, Chef Yusuf, Inspector Naidu) whose stories unfold over three rides each.
- [x] Richer scenes with more characterisation (Phase 4b: living portraits that blink, talk and show moods, two-person staging, nine new character scenes, simpler everyday lines).
- [x] Prajim, 2026-11-22: continue building the rest of the world, with finer detail that makes the game stand out. Test everything. Deep characterisation. Better in-game elements, effects and visual trails for a surreal feel. Done in Phases 4b to 4f.
- [x] Prajim, 2026-11-22: background music with a reggae vibe. More natural, varied sounds for characters, pedestrians and others. Simpler, more authentic language. Done in Phase 4d.
- [x] Prajim, 2026-11-22: the garage reachable from the menu, as an interactive shop whose upgrades unlock only after spending cash. Done in Phase 4c.

## Guidance and UX
- [x] A GPS line on the road, waypoints, and markers for hotspots, passengers and challenges, with a legend on the map.
- [x] A sat-nav card with drawn turn arrows and "Turn around", a pin over the destination that becomes an edge arrow when off screen, and highlighted objective and prompts.
- [x] First-drive hints that teach one thing at a time. Icons for actions such as ordering food, refuelling and repairing.

## Look and sound
- [x] Clear boundaries between road and everything else: kerbs, footpaths, driveways, scrub and boulders off-road, a ridge at the city's edge. The taxi starts on a street.
- [x] More skins: 14 paints, 6 liveries, number plates. More 3D life: birds, kites, bunting, swaying trees, dust.
- [x] Engine sounds for every vehicle, tyre squeal and road roar; music that follows the moment (chase, rush, night, open road).
- [x] Mouse look fixed and gentler.
- [x] A solid world: the car never passes through buildings, trees, lamps, stalls, shelters or landmarks, and a mix of hard and flyable street clutter (dustbins, chairs, boards, cartons, pots, tyres).
- [x] Car effects: nitro flames, glow and streaked view; tyre burns and smoke on hard turns; smooth, judder-free motion.
- [x] Prajim, 2026-11-22: visual trails and effects for a surreal experience. Done in Phase 4f: night light trails on the taxi and traffic, glowing drift and nitro ribbons, speed streaks, and a dreamlike flow state, with one setting to turn them off.
- [x] Sharper, more modern car models in the same painted style, and livelier pedestrian animation.
- [x] Better lighting, shadows, fog and 3D depth. Particles for dust, splashes, sparks and smoke. Skid marks and camera shake. (Particles, glows and beams now draw over the painted filter.)
- [x] Prajim, 2026-11-22: a reggae vibe in the background music; more natural, varied sounds for characters and pedestrians; simpler, more authentic language (Phase 4d: a reggae riddim under seven area tunes, formant-voiced gasps, calls, laughs, cheers and crowd murmur, 26 more street lines; story lines simplified in 4b).
- [x] Richer sound effects. Hyderabadi music for each place: qawwali and dholak in the Old City, Deccani folk at Golconda, lounge in the hills, electronic in HITEC City.

- [ ] Prajim, 2026-11-23: no invisible collisions anywhere (audit the map); better graphics, detail and rendering quality; no latency or freezing; menus, intro and story screens with more imagery and graphic style; check everything for errors and inconsistencies, then continue to the next phase. Done so far: Phase 6a (no invisible blockers), Phase 6b (illustrated story screens, menus and intro), Phase 6c (clearer daylight and city lights).
- [ ] Prajim, 2026-11-25: still some invisible blockades; glitches on the road and waypoint; lighting inconsistencies; better UI and experience with text that fits its tiles; fit every aspect ratio; remove glitches and errors; scan the code for improvements; continue to the next phase; then merge everything and share the builds. Done so far: Phase 7a (drawn-shape colliders and a stricter audit, steady GPS arrows on the road surface, road-snapped waypoints, soft marker beams, wrapping buttons and a HUD backing, checked at 16:9, 20:9, 16:10 and 4:3).

## Delivery
- [x] A small download, easy install and fast loading (a progress bar, and the city built in steps).
- [ ] Every phase is tested with docs/TESTING.md (functionality, gameplay, performance) before it is called done.
