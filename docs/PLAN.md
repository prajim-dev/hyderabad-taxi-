# Master plan: every request so far

This is the single checklist of what Prajim has asked for. Build against it, tick items off in `docs/STATUS.md`, and test each phase with `docs/TESTING.md`. The rules in `CLAUDE.md` always apply.

## Core identity (never changes)
- A driver's game first and a racing game second, in the spirit of the classic taxi-driver games. It is open world, with structured progress through levels and three difficulty levels (Easy, Medium, Hard).
- The player never leaves the car. Out-of-car moments are painted story screens.
- The world is the whole of Hyderabad. Gouache-painted central characters sit in a painted-realism world. Extra styles are fine only if gameplay doesn't suffer.
- Saving is an autosave plus 3 slots. Fuel and food are drive-in stops. Repairs happen at home or a garage. A totalled car restarts at the garage, hospital or safe house.

## Driving and physics
- [x] Realistic acceleration, braking and top speed. Installed mods change and cap them. `tests/vehicle_bench.tscn` measures every car.
- [ ] Road hazards that act like real ones:
  - Potholes jolt the car, cost condition and upset passengers.
  - Speed breakers are physical bumps that launch you if taken fast.
  - Puddles and waterlogging cut grip, splash and aquaplane.
  - Off-road dirt is slower and rumbles.
  - Lamp posts and trees are solid. Bins, cones, crates and fruit carts get knocked flying.
  - Deep water floods the engine.
- [ ] Story race mode, the "superpowers": in story pickup races the car gets extra grip, a nitro recharge and sharper steering, and traffic swerves aside, so you weave through traffic the Indian way.

## Taxi career
- [x] Ride safety score covering speeding against posted limits, harsh braking and cornering, the wrong side of the road, going off-road, crashes and hazards. It sets the fare (−25% to +10%), the tip and the driver rating. Premium passengers only book well-rated drivers.
- [ ] Serious accidents. If you crash hard with a passenger aboard, they jump out and run off without paying.
- [ ] Passenger variety: newcomers to the city from across India and abroad (a Malayali nurse, a Bengali student, a Punjabi trucker's son, a Nigerian student, a Korean engineer, a Gulf-returned uncle), each with their own lines.
- [ ] Food stops with a real menu (Irani chai, Osmania biscuits, biryani, haleem, mirchi bajji, kebabs). Each has an icon and a price, and fills energy by a different amount.
- [ ] Garage with performance upgrades, add-ons (bull bar, roof carrier, fog lamps, horns) and paint.

## Living city
- [ ] Pedestrians of varied types (office goers, students, vendors, burqa-clad shoppers, labourers, kids, elderly) who cross the road and dive out of the way. In races, a hit leaves a gouache paint splat with no gore. In taxi mode, it brings cops and a safety hit.
- [ ] Indian police: Hyderabad-style patrol jeeps and Interceptor cars in khaki uniforms. Heat builds from speeding, crashes and hitting people. Escape by breaking line of sight, or get caught and pay a challan.
- [ ] Variety in road decor (autos, buses, bikes, hand carts, cows), shop fronts, signboards, buildings and cars for each district.
- [ ] Inventive extras of Claude's own: monsoon showers, the Ganesh and Bonalu festival processions blocking roads, a biryani rush hour, wedding baraats, and VIP convoys that close roads.

## Story
- [ ] 30 rivals, each with a backstory and a beef with Sameer. Each beaten rival reveals a fragment of Sameer's father's taxi years, building to the 1998 crash.
- [ ] Character profiles with painted portraits, and richer scenes with more characterisation.

## Guidance and UX
- [ ] A GPS line on the road, waypoints, and markers for hotspots, passengers and challenges, with a legend on the map.
- [ ] First-drive hints that teach one thing at a time. Icons for actions such as ordering food, refuelling and repairing.

## Look and sound
- [ ] Better lighting, shadows, fog and 3D depth. Particles for dust, splashes, sparks and smoke. Skid marks and camera shake.
- [ ] Richer sound effects. Hyderabadi music for each place: qawwali and dholak in the Old City, Deccani folk at Golconda, lounge in the hills, electronic in HITEC City.

## Delivery
- [ ] A small download, easy install and fast loading (a progress bar, and the city built in steps).
- [ ] Every phase is tested with docs/TESTING.md (functionality, gameplay, performance) before it is called done.
