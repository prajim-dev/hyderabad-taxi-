# Testing Hyderabad Taxi

This guide covers how to get each build, run it on the laptop and phone, and sign off a phase. Every phase ends with three checks: **functionality** (it works), **gameplay** (it is fun and fair) and **performance** (it runs smoothly on our devices). A phase is complete only when all three pass on both devices.

## 1. Getting a build (nothing to install)

Every push to GitHub builds the game in the cloud.

1. Open the repository on GitHub: https://github.com/prajim-dev/hyderabad-taxi-
2. Click **Actions**, then **Build and test**, then the newest run for the branch you are testing. A green tick means the automated tests passed.
3. Scroll to **Artifacts** at the bottom of the run page. You must be signed in to GitHub to download them.
   - `HyderabadTaxi-windows`: the laptop build.
   - `HyderabadTaxi-android`: the phone build.
   - `test-report`: the automated test logs and screenshots.
4. Write down the run number (for example **#14**). Put it in every bug report so we know which build you tested.

### Laptop (ASUS VivoBook, Windows)
1. Unzip `HyderabadTaxi-windows.zip` into a folder.
2. Double-click `HyderabadTaxi.exe`.
3. Windows may say "Windows protected your PC" because the game is not code-signed yet. Click **More info**, then **Run anyway**.
4. If the game shows an error, run `HyderabadTaxi.console.exe` from the same folder instead. It opens a text window that shows the error, so you can take a screenshot of it.

### Phone (Nothing Phone 3a, Android)
1. On the phone, open the run page in Chrome while signed in to GitHub, and download `HyderabadTaxi-android`. You can also download it on the laptop and copy it over USB.
2. Open the zip in the **Files** app and tap `HyderabadTaxi.apk`.
3. Allow **Install unknown apps** for Files or Chrome when Android asks.
4. If Play Protect warns you, tap **More details**, then **Install anyway**. The app is only unknown to Play Protect because it is not on the Play Store yet.
5. If Android says the app "conflicts with an existing package", uninstall the old Hyderabad Taxi first. Each test build is signed with a new key until we add a permanent one (see section 6).

## 2. What the cloud checks automatically

Each run does the following before it builds anything. If any step fails, the run goes red and no build is produced, so you never test a broken build.

| Check | What it proves |
|---|---|
| Import | Every script, shader and scene loads. Any syntax error fails the run. |
| Functional tests (`tests/run_tests.tscn`) | The game data is consistent (10 districts, 30 rivals, 6 crews, 10 passenger types). Every story scene exists. The city builds with its road network and 21 services, and a cross-city route exists. All 30 race routes build. The taxi accelerates, stays on its wheels and stays on the road. A passenger hails, boards, rides and pays. Saves write and load. Sounds generate. |
| Smoke run | The intro, main menu and city each run for 900 frames with no script errors. |
| Performance budget (`tests/perf_check.tscn`) | An autopilot drives the taxi through traffic for 20 seconds. Game logic must take under 8 ms a frame (the median of about 19 one-second samples, so one cloud hiccup does not fail it), which leaves half of each 60 fps frame for drawing. Any frame over 50 ms counts as a stutter and fails the run. |
| Map audit (`tests/map_audit.tscn`) | Drives through every district and fails on people inside walls, flipped or sunk cars, or props inside buildings. |
| Invisible-wall audit (`tests/collider_audit.tscn`) | Every solid shape the taxi can hit sits inside something you can see, and a whole-map autopilot drive has no sudden stops or crashes against anything that isn't drawn. Runs with a real renderer (xvfb). |
| Screenshots | The studio card, title, a story screen, five districts and night are captured to `test-report`, so you can glance at them before downloading. |

What it cannot check: how the game looks and feels, touch controls, real graphics speed on our devices, sound quality and fun. That is what the checklists below are for.

## 3. How to run a test session

1. Start with a **new game** unless the checklist says otherwise.
2. Laptop: turn on **Pause, Settings, Show FPS**. Phone: do the same.
3. Work through the phase checklist in order. Tick each line or mark it as a bug.
4. Measure performance at the places listed in the performance table, and write the fps you see.
5. Report bugs with the template in section 5.

## 4. Phase checklists

### Phase 0: Foundation

Goal: one playable loop across the whole city. You can drive a taxi, take fares, refuel, eat, repair, race a rival, see story scenes and save.

**Functionality**
- [ ] The Q Dynamics card with www.qdynamics.in shows, then the 3D reveal over the city, then the title. Any key or tap skips it.
- [ ] Main menu: New Game (Easy, Medium, Hard), Continue, Load (autosave plus slots 1 to 3), Settings and Quit all work.
- [ ] The opening story scene plays with subtitles, a portrait and a voice where the device supports text to speech. It can be advanced and skipped.
- [ ] Driving on the laptop: W/S or the arrow keys accelerate and brake, A/D steer, Space is the handbrake, Shift is nitro, H is the horn, C switches the camera, Q looks back, R resets the car onto the road, M opens the map, Esc pauses. The mouse looks around freely, and the camera settles back behind the car.
- [ ] Driving on the phone: the on-screen pedals, steering and buttons respond, and the camera follows.
- [ ] Gamepad (optional): the triggers drive, the left stick steers and the right stick looks around.
- [ ] HUD: cash, rank, day and time, fuel, energy and car condition bars, speed and gear, minimap and district banner all show and update.
- [ ] Every district can be reached by road: Old City, Tank Bund, Secunderabad, Banjara/Jubilee Hills, Gachibowli, Madhapur, HITEC City, the stadium area, the Financial District and Golconda. The PVNR Expressway can be driven end to end.
- [ ] Fuel station: drive onto the pad, press E (or tap) and pay. Fuel fills and cash drops.
- [ ] Food stop: drive onto the pad, buy food. Energy fills. When energy is low, the screen hazes.
- [ ] Garage and home: the car repairs to 100. The garage charges and home is free but slower.
- [ ] Fares: passengers wave from the kerb with a coloured beam. Stop beside one and they get in. A gold beam marks the destination. Arrive and you are paid a fare plus a tip, and a toast says how much.
- [ ] Crashes: bumping traffic costs condition and upsets passengers, but the taxi does not flip easily. When it is totalled you restart at the garage, hospital or safe house depending on what happened, with a story screen.
- [ ] Out of fuel: a tow to the nearest pump is offered for ₹500.
- [ ] Racing: a rival challenge appears. Accept it, race through the gates and see the result screen with cash and street cred.
- [ ] Lakes: driving into Hussain Sagar or Durgam Cheruvu splashes and the car is put back on the road.
- [ ] Day and night: time passes, lights come on at night and the city stays readable.
- [ ] Saving: autosave happens on its own. Save to slot 1, quit, Continue and Load both restore cash, position and progress.
- [ ] Settings: the volume sliders, quality (auto, low, medium, high), show FPS and voice on or off all take effect.

**Gameplay**
- [ ] Within 5 minutes of starting you know what to do next (an objective is always shown).
- [ ] Driving feels weighty but easy to control at 40 to 80 km/h. Corners do not spin you out unless you use the handbrake.
- [ ] Crashes feel forgiving and fun, not punishing. Repair costs are noticeable but affordable after two or three fares.
- [ ] A fare across town takes 2 to 5 minutes and pays enough to cover fuel and food with some left over.
- [ ] Traffic is busy but not blocking, and it drives on the left.
- [ ] Each district looks and sounds different (bazaar noise in the Old City, birds by the lake, trains in Secunderabad).
- [ ] The first race is winnable on Medium on the first or second try.

**Performance**

Write the fps you see at each place. Test with quality on **auto**: it picks the Low preset on the laptop's Intel graphics and Medium on the phone. The targets come from the requirements doc: the laptop at 720p should hold 30 to 45 fps, and the phone should aim for 60 fps and never drop below 30.

| Place | Laptop target | Laptop fps | Phone target | Phone fps |
|---|---|---|---|---|
| Charminar, Old City (densest) | 30 to 45 | | 60 (floor 30) | |
| HITEC City towers | 30 to 45 | | 60 (floor 30) | |
| PVNR Expressway at speed | 30 to 45 | | 60 (floor 30) | |
| During a race with rivals | 30 to 45 | | 60 (floor 30) | |
| Night, Tank Bund | 30 to 45 | | 60 (floor 30) | |

- [ ] Time from New Game to driving: laptop under 10 s, phone under 20 s.
- [ ] No stutter when entering a new district, starting a race or when a story scene opens.
- [ ] Phone: after 15 minutes of play it is warm but not hot, and the battery drops less than 10%.
- [ ] If either device misses its target, try quality **low** and write down the fps too.

**Phase 0 is complete when** every functionality line passes on both devices, no gameplay line is a blocker, and both devices meet their fps targets at auto or low quality.

The later phases follow the roadmap in the requirements doc. Each phase gets a full checklist like Phase 0's when it starts. The outline below says what each phase must prove.

### Phase 7a: blockers, road arrows, markers and UI fit
Get the build from the `phase7a/blockers-ui` pull request's Actions run.
- [ ] Drive round Birla Mandir's hill, the Buddha on Hussain Sagar, Paradise and the fountains: the taxi stops only where you can see the wall, hill or base, never a car length before it.
- [ ] Drive along the rocky edge past the Outer Ring Road: the taxi touches a boulder only where the boulder is drawn.
- [ ] In a street race, a rival who drops out no longer blocks the road.
- [ ] Follow a GPS route: the blue arrows stay put on the road as you drive over them (they no longer slide with the taxi), and sit on flyovers, ramps and speed breakers instead of floating or sinking.
- [ ] Set a waypoint on the city map off the road (on a park or a lake): the pin and route go to the nearest road.
- [ ] At night, passenger and drop-off markers are soft light beams with a glowing ring on the ground, not flat bright pillars and discs.
- [ ] On the laptop and the phone, every menu button shows its whole label (long ones wrap onto two lines): pause menu, Challenges and GPS, food and fuel stops, settings, garage rows and tabs.
- [ ] Money, rank and the clock in the top-left sit on a soft dark backing and read clearly over a bright sky.
### Phase 6c: clearer daylight and city lights
Get the build from the `phase6c/render-quality` pull request's Actions run.
- [ ] At midday the sky is blue, the far skyline is crisp, and sunlit walls stand out clearly from shade. Nothing looks washed out or grey.
- [ ] At dusk and night, lit windows come on in whole floors in the towers and homes. From far away they glow evenly, with no flickering speckles as the camera moves.
- [ ] Rain still greys the light and thickens the fog.
- [ ] The fps at each place is the same as before.

### Phase 6b: story screens, menus and intro
Get the build from the `phase6b/story-screens` pull request's Actions run.
- [ ] Start a new game. Each story scene opens with the place's name big in the middle, with a saffron rule and diamond. It fades after about two seconds and stays small in the top-left corner.
- [ ] The backdrops are now illustrated scenes of the place: a floodlit Charminar at night, the Buddha on Hussain Sagar with Tank Bund's lamps, glass towers and the cable bridge, Golconda on its rock, Rafiq's garage with tools and a swinging bulb, the ORR flyover with streaming lights, and Falaknuma on its hill. They drift a little, like a slow camera move, and are framed by cinema bars.
- [ ] The dialogue box has a painted Deccani arch frame, and the speaker's name sits on a saffron tag. Text is easy to read on the laptop and the phone.
- [ ] The main menu shows the title on the left and the menu on the right, with the Charminar street in view behind them. Buttons are dark with a saffron edge and light up saffron under the mouse, finger or gamepad focus.
- [ ] The pause menu, stop menus, settings and garage use the same frame and buttons.
- [ ] Intro: cinema bars slide in for the flight over the Old City, then open for the title, which now has the saffron rule under the tagline.

### Phase 6a: no invisible blockers
Get the build from the `phase6a/invisible-blockers` pull request's Actions run.
- [ ] Set Settings > Quality to Low. Drive through Uppal, HITEC City and the Old City: speed breakers (yellow and black humps), bollards, junction boxes, bus shelters, lamp posts and kerb clutter are drawn wherever you are, not only near the middle of the map.
- [ ] Nothing you can't see stops or jolts the taxi. If something does, note the area and the quality preset.
- [ ] Wait at the end of a VIP convoy's route after it has passed: the taxi drives through the spot freely.
- [ ] Frame rate on Low is the same as before on the laptop.
### Fix: clear ways out of every stop
Get the build from the `fix/clear-stop-exits` pull request's Actions run.
- [ ] Pull into a fuel station, then drive back out onto the road, straight and at an angle in both directions. Nothing stops the taxi: no yellow and black bollards, poles, trees, stalls or cones stand in the way.
- [ ] Do the same at a few other stops (food stall, garage, home). In Uppal, the stadium tiffin stop now sits on a road clear of the stadium wall.
- [ ] Kerbs elsewhere still have their lamp posts, bollards and trees.
### Phase 5c: lived-in street fronts
Get the build from the `phase5c/facades` pull request's Actions run.
- [ ] Drive slowly through the Old City and Abids: shop fronts have colourful cloth awnings, walls have AC units, and some houses have balconies with potted plants and signs sticking out from the wall.
- [ ] Drive under and past them on the footpath: nothing new stops the taxi.
- [ ] Frame rate in a busy bazaar street is the same as before on the laptop and the phone.
### Phase 5b: smooth loading
Get the build from the `phase5b/smooth-loading` pull request's Actions run.
- [ ] Start a game and watch the loading screen: the bar keeps moving the whole way, with captions such as "Paving the footpaths", "Calling the traffic" and "Hanging the lights". It never sticks for a second or more.
- [ ] Time it: loading takes about as long as before, or less, on the laptop and the phone.
- [ ] The city looks the same as before (kerbs, footpaths and the rocky outskirts are all there).
### Phase 5a: city stories and regulars
Get the build from the `phase5a/anecdotes` pull request's Actions run.
- [ ] On a few rides in different areas, listen to the chat: now and then Sameer or the passenger tells a short story about the area (Charminar's plague, the Golconda clap, the sunken Buddha). The stories fit where you are, and none repeats soon.
- [ ] On a long ride, the passenger doesn't say the same line twice.
- [ ] After a couple of fares, drive around the Old City: Nawab Saab waves with a violet beam and a toast says he's up ahead. Pick him up: his lines come in order and tell a story about Sameer's father. At the drop, a toast says "ride 1 of 3".
- [ ] He doesn't wave again the same day. On a later day his second ride continues the story. Deepa (HITEC City), Chef Yusuf (Secunderabad) and Inspector Naidu (Banjara Hills) turn up later in the same way.
- [ ] Save, load, and the regulars carry on where they left off.

### Phase 4f: light trails, speed streaks and the flow state
Get the build from the `phase4f/trails` pull request's Actions run.

Functionality
- [ ] After dusk, drive above about 25 km/h: short red light trails stream from the taxi's tail lights, and the traffic around you leaves red trails (and faint warm ones from oncoming headlights). By day they are gone.
- [ ] Handbrake into a drift: two glowing saffron ribbons are painted on the road behind the rear tyres and fade after about a second.
- [ ] Hold the nitro: blue-white ribbons stream from the exhausts.
- [ ] Above about 85 km/h, thin streaks of light rush out of the edges of the screen; more with the nitro.
- [ ] Keep driving fast and clean for a while (or drift and weave past traffic): the slim pink bar under the nitro fills. When full, "FLOW" appears and the city goes dreamy (soft glow on lights, colour fringes and a violet and rose-gold tint), and your trails turn rainbow. Slow right down or crash and it fades.
- [ ] Pause > Settings > "Light trails, speed streaks and flow: off" removes all three. Turn it on again and they come back.

Performance
- [ ] Driving at night through traffic, and in flow, holds 30–45 fps on the laptop and 60 on the phone.
### Phase 4e: Falaknuma, Osmania University, Kondapur and Attapur
Get the build from the `phase4e/districts` pull request's Actions run. Open the city map (M) to find the four new areas.

Functionality
- [ ] Falaknuma (south-east of Charminar, on the road to LB Nagar): the white palace with its curved wings and fountain stands south of the main road. Chai stop and fuel pump; dinner-guest hotspot 6–11 PM.
- [ ] Osmania University (east of Tank Bund): the grey granite Arts College with its big arch stands north-east of the junction. Vidyanagar Road runs south to Dilsukhnagar. Exam-morning hotspot 8–11 AM.
- [ ] Kondapur (west of HITEC City): towers, the Botanical Garden with trees, flower beds and a glasshouse, a café, a fuel pump and Kondapur Car Care (a garage). Lingampally Road and Kondapur Main Road reach the ring road.
- [ ] Attapur (south of Mehdipatnam, reached from the end of the PVNR Expressway or from the Old City): Mir Alam Tank with its row of stone arches on the far shore; no road runs through the water. Wedding-season hotspot 7–11 PM.
- [ ] Each new area shows its name and blurb as you drive in, and passengers sometimes ask to go there.

Performance
- [ ] Driving through the new areas holds 30–45 fps on the laptop and 60 on the phone.

### Phase 4d: reggae groove and human sounds
Get the build from the `phase4d/sound` pull request's Actions run. Use headphones once, and the phone speaker once.

- [ ] Drive in the Old City, by the lake, in Banjara Hills and in HITEC City: each tune has a relaxed reggae sway (offbeat chops, a deep bass, a drum on the third beat) under its own local instrument.
- [ ] The bass is felt but doesn't boom or drown the melody, on both the laptop and the phone speaker.
- [ ] Police chases, rush mode and processions still sound urgent, not reggae.
- [ ] Drive close to pedestrians: they gasp or shout "ae!" as they dive clear. Women, men, kids and old people sound different.
- [ ] Bazaars have crowd murmur and the odd laugh in the background. Winning a race gets a cheer.
- [ ] Shouts read short and local, and repeat less often than before.
### Phase 4c: the garage shop
Get the build from the `phase4c/garage` pull request's Actions run.

- [ ] Pause > Garage opens a full screen with the taxi turning on a stand. Drag the car (mouse or finger) to spin it.
- [ ] Highlight parts: the stat bars show the gain in green. Highlight paints, liveries and add-ons: the car on the stand changes before you buy.
- [ ] Prices from the pause menu include the ₹500 call-out. At a garage pad there is no call-out, and the Repairs tab works. From the menu, repairs say to drive to a garage.
- [ ] Locked rows say what they need ("spend ₹X more at the garage" or "win N more races"). After spending ₹10,000 a message says Rafiq trusts you more, and new rows unlock.
- [ ] Buying applies straight away in the world (paint, extras, handling). Esc or Drive on closes it and the game resumes.
- [ ] On the phone the lists scroll and every button is easy to tap.
### Phase 4b: richer story scenes
Get the build from the `phase4b/scenes` pull request's Actions run. Start a new game.

- [ ] In the opening scenes the speaker's face moves: the mouth moves while the line types out, and the eyes blink now and then.
- [ ] Faces change with the line: Iqbal laughs at "Haarne ka sawaal nakko", Rafiq looks worried, Ayesha smiles at "dheere chalana".
- [ ] When two people talk, the one who spoke last shows dimmed on the right.
- [ ] Lines read short and natural: everyday English with Hyderabadi words, never stiff.
- [ ] New scenes play after: beating Pappu (chai), the third Old City race (Imran's rooftop), Deepa's shuttle mission, and Naidu's ride to the bend.
- [ ] Skipping (Esc) still works and the game unpauses afterwards.

### Phase 4a: painted portraits
Get the build from the `phase4a/portraits` pull request's Actions run.

- [ ] Start a new game: each speaker in the opening scenes shows a painted portrait (face, hair, clothes) in place of the old round badge, and it changes with the speaker.
- [ ] The portraits look like the people: Rafiq is an old man with a white beard and topi, Ayesha wears a hijab, Inspector Naidu wears a police cap and khaki, Iqbal looks like an old photo.
- [ ] Pause > People you've met: it lists the people you've seen speak, each with portrait, role and a short bio, and scrolls on the phone.
- [ ] Load an older save: the People page already lists the characters from scenes you'd seen.
- [ ] Story scenes and the People page open with no stutter on the phone.

### Phase 3d: real Old City streets
Get the build from the `phase3d/osm-old-city` pull request's Actions run.

- [ ] Drive around Charminar: the streets now follow the real Old City, with lanes running off in every direction instead of a square grid. Laad Bazaar runs west of Charminar towards the Mecca Masjid side, lined with stalls.
- [ ] Gulzar Houz (the fountain roundabout) sits on Pathergatti Road north of Charminar; the Mecca Masjid stands south-west of Charminar.
- [ ] Every lane you can see joins up: no street stops in a wall, and the GPS route through the Old City stays on streets.
- [ ] No building stands on a street, and no invisible wall stops the taxi in the lanes.
- [ ] Credits (main menu) credit OpenStreetMap for the Old City streets.
- [ ] Driving in the Old City holds 30–45 fps on the laptop and 60 on the phone.

### Fix: black roads and freezes
Get the build from the `fix/black-roads-freezes` pull request's Actions run.

- [ ] Roads are grey asphalt with visible lane markings at morning, dusk and night, on both devices. Shadows are dark but not solid black.
- [ ] Drive for 10 minutes through several districts, honk, hit a cone, take a fare: no freezes or stutters when a sound plays or a new area comes into view.
- [ ] The loading screen shows "Warming up the paint" briefly, and loading still takes about as long as before.

### Phase 3c: Uppal, LB Nagar and Mehdipatnam
Get the build from the `phase3c/east-west-areas` pull request's Actions run. Open the city map (M) to find the three new areas.

Functionality
- [ ] Uppal (north-east, on the road out of Secunderabad): the cricket stadium stands south-west of the junction. There is a tiffin stop and a fuel pump, and from 6 PM a match-night hotspot.
- [ ] LB Nagar (south of Dilsukhnagar, on the Vijayawada Highway to the ring road): an elevated metro station, an Irani café and a fuel pump. Morning commuter hotspot 6–10 AM.
- [ ] Mehdipatnam (between Banjara Hills and the PVNR Expressway): the Rythu Bazaar sheds with heaps of vegetables, a biryani point and a new garage (Mehdipatnam Motor Works) for repairs.
- [ ] The Nagole road links Uppal down to Dilsukhnagar, and Masab Tank Road links Banjara Hills to Mehdipatnam. Each new area shows its name and blurb as you drive in.
- [ ] At busy junctions (for example Secunderabad, where the Uppal road starts) no lamp post or bench stands in a lane.

Performance
- [ ] Driving through the new areas holds 30–45 fps on the laptop and 60 on the phone.

### Phase 3b: Ramzan nights
Get the build from the `phase3b/ramzan-nights` pull request's Actions run. Ramzan days are day 2 and 3 of each week (then 9 and 10, and so on).

Functionality
- [ ] On day 2 a green message announces Ramzan days. Around 5:30 PM an iftar rush message appears; passengers say they need to get home for iftar. Drop one on time before 7 PM: they thank you and the fare includes an iftar bonus.
- [ ] After 7 PM: a message says the night bazaar is on. Drive to the Old City: strings of coloured bulbs and star lanterns hang across the streets around Charminar, and there are more people about. Tolichowki (Golconda) is lit too.
- [ ] The Old City hotspot pays ×1.5 until 3:30 AM. On day 4 nights the lights stay off.
- [ ] Any food stop on a Ramzan evening offers haleem and sheer khurma.

Performance
- [ ] Driving through the lit Old City at night holds 30–45 fps on the laptop and 60 on the phone.

### Phase 3a: No invisible walls, explorable city map
Get the build from the `phase3a/kerbs-and-ramzan` pull request's Actions run.

Functionality
- [ ] Drive around corners and along kerbs in several districts, especially the Old City, HITEC City and Secunderabad. The taxi only stops when it touches something you can see. Rotated buildings, stalls and benches now look exactly as big as they are solid.
- [ ] Hop a kerb or drive over a bump: no crash sound, no damage, no "crash" on the ride safety score.
- [ ] Jubilee Hills checkpost junction: no invisible bump in the road.
- [ ] Drive to the edge of the city past the Outer Ring Road: a stone wall marks the edge instead of an invisible barrier. Big boulders stop the car only where you can see the rock.
- [ ] Press M or choose Pause > City map. The game pauses. Drag to look around, scroll (or pinch on the phone) to zoom, and use the buttons on the right.
- [ ] Tap or click near a road: a pink pin drops, a message confirms it, and when you close the map the GPS leads there. Clear waypoint removes it. Arriving clears it too.
- [ ] Tap empty land far from roads: a message asks you to tap closer to a road.

Performance
- [ ] Laptop holds 30–45 fps and phone 60 (never below 30). The map opens instantly.

### Phase 2c: Festivals, baraats, VIP convoys, Hinglish voices, more detail
Get the build from the `phase2c/festivals` pull request's Actions run.

Functionality
- [ ] Drive for a couple of minutes: a message names an event and where it is (a Ganesh procession or a baraat in the evening, a VIP convoy in the daytime, a Bonalu procession on weekend mornings). The minimap shows it (pink column, or a red closed road) and the GPS line goes around it.
- [ ] Drive up to a procession: drummers, dancers and the float (or the band, light bearers and the groom on a white horse) walk down the road with their own music. Traffic waits behind it. Stay close and slow for a few seconds: you get a reward message.
- [ ] Drive into the crowd: people leap aside and shout, and you lose street cred (and ride safety if you have a passenger). Fast, and the police take notice.
- [ ] VIP convoy: barricades and constables close a stretch, then white SUVs with beacons and police jeeps speed through with sirens. Driving past a barricade gets you a wanted star; waiting at one earns a nod. The road reopens afterwards.
- [ ] At lunch or dinner time a biryani rush hotspot appears (Old City, Secunderabad, Kukatpally) and pays more.
- [ ] Voices sound smoother and say lines mostly in English with local slang ("bhai", "yaar", "anna", "arre").
- [ ] Reverse (hold brake when stopped) is quicker but tops out around 30 km/h.
- [ ] Close up, cars have spoked rims, side mirrors and door lines; people have faces; cows and dogs look rounder, with eyes; buildings have AC units, balconies and shop signs. Walls at sunset no longer look dotted or grainy.
- [ ] Everything from Phase 2b still works the same.

Gameplay
- [ ] Events slow you down but never trap you: the GPS always finds a way, and a closure lasts only a few minutes.

Performance
- [ ] Laptop holds 30–45 fps and phone 60 (never below 30), including next to a procession.

### Phase 2b: New 3D look, breakable carts, animals, musical streets
Get the build from the `phase2b/street-life` pull request's Actions run.

Functionality
- [ ] The taxi no longer shows three yellow lines down its sides, and no black ball appears on the bonnet when it smokes or behind it when it throws spray in the rain.
- [ ] Everything looks more solid: cars are glossy with reflections in the glass, buildings and cars cast shadows on every quality setting, corners and the ground under cars are darker, and edges are smooth.
- [ ] Hit a fruit cart at 18 km/h or more: it breaks into planks, wheels and fruit that fly and settle, the vendor is thrown down, gets up and shouts at you (spoken), you pay for the cart and people nearby turn and shout. A slower bump still just spills fruit.
- [ ] Knock someone over: they get up and complain out loud; people near them stop and shout too.
- [ ] Cows moo, goats bleat and stray dogs bark now and then as you pass. Dogs chase the taxi barking for a few seconds. A honk scatters all of them; a bump makes them cry out and run off unhurt.
- [ ] Each area has soft music in its background sound: harmonium in the bazaar, santoor by the lake and in HITEC City, sitar on the highways, shehnai at the fort, under the street noise.
- [ ] Everything from Phase 2a still works the same: rides, fares, races, police, monsoon, garage, saving.

Gameplay
- [ ] Nothing about driving, fares or controls changed with the new look.

Performance
- [ ] Laptop holds 30–45 fps and phone 60 (never below 30). If the laptop struggles, set Quality to Low in Settings.

### Phase 2a: Bigger city, monsoon, street life, lifelike people
Get the build from the `phase2a/monsoon-story` pull request's Actions run.

Functionality
- [ ] Drive to Ameerpet, Kukatpally, Begumpet, Abids–Koti, Dilsukhnagar and Airport Road: each shows its name banner, landmarks (metro stations, old airport, GPO, Residency, bus station, the Shamshabad terminal), its own stops and nothing stands on the roads.
- [ ] Play past 2 PM game time: a shower comes. The sky greys, rain falls, the road turns dark and shiny, spray comes off the taxi, and in heavy rain there's lightning and thunder. The taxi slides a little more when braking. A message says fares pay 15% more. After the rain the road stays wet for a while.
- [ ] Old City, Abids–Koti and other older areas have cows at the road edge and fruit carts along the left kerb. Honk near a cow: it walks off the road. Bump one: it moos and walks away. Clip a cart: fruit flies and the vendor shouts. Other traffic slows behind them.
- [ ] Crash a few times: scrapes and dents appear on the taxi; below about a third the bonnet steams, then smokes. A garage repair cleans it all off.
- [ ] After dusk the headlights light the road ahead; the brake lights flare when you brake.
- [ ] Passengers introduce themselves ("Priya, 27 · Office worker · on a call") and sound like it: women and men, young and old, in Indian English where your device has that voice. Their mood changes how much they talk and tip.
- [ ] Get chased: the officer has a name and a manner (Head Constable Khaja Pasha, SI Lavanya Reddy, Constable Yadagiri, Constable Shabana) with their own lines when the chase starts, when you're caught and when you get away.
- [ ] Gamepad or touch steering: small stick movements don't twitch the car, and full lock is still there.

Gameplay
- [ ] Sounds are soft and friendly: no harsh hiss, no effect much louder than the rest.
- [ ] Rain makes driving a little harder but still fun; cows and carts make the older lanes feel alive without blocking you for long.
- [ ] The prologue now dates the crash to 2007, so today's story is set in the present.

Performance
- [ ] Laptop holds 30–45 fps and phone 60 (never below 30) in heavy rain in the Old City.

### Phase 1c: Solid world, car effects, sharper cars, clearer directions
Get the build from the `phase1c/world-polish` pull request's Actions run.

Functionality
- [ ] Drive at a fuel canopy, tree, lamp post, bus shelter, stall and the Charminar: the taxi stops or bounces off; it never passes through. No building or tree stands on a road.
- [ ] Clip dustbins, chairs, boards, cartons, pots and tyre stacks: they fly and tumble, then return later. Bollards, shelters and junction boxes don't move.
- [ ] Hold nitro (Shift) while accelerating: two flames and a blue glow at the exhaust, a whoosh, a small camera kick, streaked screen edges and a wider view. They stop when you let go or the bar runs out.
- [ ] Throw the car into a hard turn at speed or stop hard from 40+ km/h: black tyre marks and smoke appear, with a squeal.
- [ ] People idle and look at the taxi, run across, leap clear when you come at them, and tumble if clipped.
- [ ] Cars look sculpted: curved bonnets, wheel arches, leaning windows, mirrors and slim lamps. Liveries sit flat on the panels.
- [ ] The card under the objective shows a drawn arrow and "Right in 120 m" style directions, says "Turn around" when you face the wrong way, and "Arriving" near the end.
- [ ] A pin with the distance floats over the destination. Turn away: it becomes an arrow on the screen edge pointing the way.

Gameplay
- [ ] You can follow a fare across the city without opening the map.
- [ ] Crashing into things feels solid but still forgiving.

Performance
- [ ] No shimmering at road junctions; the taxi looks smooth (no judder) at speed on a 60 Hz or faster screen.
- [ ] Laptop holds 30–45 fps and phone 60 (never below 30) with nitro and smoke on screen.

### Phase 1b: Looks, sound and clearer roads
Get the build from the `phase1b/skins-realism` pull request's Actions run.

Functionality
- [ ] Intro shows the real Q Dynamics logo on a white card.
- [ ] New game: the taxi starts on a street in the Old City, facing along it, with home's driveway beside you.
- [ ] Streets have raised kerbs and paved footpaths (black-and-yellow kerbs in the Old City). The kerbs open at junctions and driveways. Off the road is scrub with boulders; the boulders block you.
- [ ] Drive out past the Outer Ring Road: a rock ridge and wall stop you at the city's edge.
- [ ] Mouse look turns the camera smoothly, a little slower than before. It works on a touchscreen laptop too. If the mouse is free (after a menu), hold the right button to look.
- [ ] Look up: pigeons circle the landmarks, kites fly over the Old City, bunting hangs across bazaar lanes, trees sway.
- [ ] Garage: the paint shop has 14 colours; "Livery and decals" adds checks, stripes, flames, kites, gold trim or hazard bands. The taxi has yellow number plates.
- [ ] Traffic includes SUVs, vans, pickups and motorbikes; buses and trucks come in several colours. People wear saris, salwar kameez, sherwanis, hoodies and more.
- [ ] Engine: the taxi's engine idles, revs up with the throttle and drops at each gear change; autos putt-putt, buses rumble, bikes buzz as they pass. Tyres squeal in handbrake turns. Big crashes crunch with glass.
- [ ] Music: a police chase switches to a fast chase tune; rush mode to an upbeat brass tune; after 9 PM a slow night raga; the open road between districts its own tune.
- [ ] The sky has drifting clouds by day and stars at night.
- [ ] The line at the top always says where the blue arrows lead. Few pop-ups at the start; tips sit near the top, not over the taxi.

Gameplay
- [ ] It is easy to tell the road from everything else at a glance.
- [ ] The engine and music make the drive feel alive without getting tiring.

Performance
- [ ] Laptop holds 30–45 fps in the Old City with traffic and the new sky; phone holds 60 on Medium (never below 30).

### Phase 1: Safety, realism and a living city
Get the build from the `phase1/safety-realism` pull request's Actions run. Start a new game on Medium, then try Easy and Hard later.

Functionality
- [ ] Driving: W/S or the triggers. 0–100 km/h takes roughly 8–10 s in the Ambassador; braking from 100 stops in about 40 m. Upgrades raise the top speed only up to the car's cap.
- [ ] Hazards: a pothole jolts the car and puffs dust; a speed breaker taken fast launches you; a puddle above 55 km/h slides the car; dirt verges slow you and rumble.
- [ ] Pedestrians cross, wait at the kerb and dive clear. Hit one in a ride: the passenger shouts, and a hard hit makes them flee without paying. In a race, a hit leaves a bright paint splat (no gore) and the person gets back up.
- [ ] Police: speeding past a constable or hitting someone raises the wanted badge under the minimap. A jeep chases you; stop for 3 s to be caught and pay the challan, or get 200 m away to lose them.
- [ ] Rush mode: in a story escort or a race, the screen edges glow gold, traffic squeezes aside, and passing close to buses and autos builds a combo that pays cred and cash at the end.
- [ ] Garage: buy an add-on (bull bar, air horn, CNG kit…) and a paint job. They show on the car and change its stats. The air horn makes traffic pull aside.
- [ ] Food stop: the menu shows painted dish icons and prices. Chai keeps Sameer alert; a parcel gives the next passenger a treat and a better tip.
- [ ] Ride safety: the safety bar drops for speeding, harsh braking and crashes. The end-of-ride card shows the safety bonus or cut, any hotspot bonus, and the tip.
- [ ] Rivals: each challenge shows the rival's intro line, backstory and beef. Beating one opens a page of Abba's logbook; Pause → Abba's logbook lists every page found.
- [ ] Newcomer passengers (nurse from Kochi, student from Lagos, engineer from Seoul…) have names, ask about the city, and Sameer answers a few seconds later.
- [ ] Guidance: blue chevrons glow on the road ahead along the GPS route, and "Right in 120 m" shows under the objective. With no fare, the arrows lead to the nearest person waving. M opens the map with a legend and orange hotspot rings.
- [ ] Tips: short tip cards appear once each (driving, passengers, map, fuel, police…). Settings can turn them off, and the road arrows too.
- [ ] Street life: crates, matkas, drums, bins, cones and police barricades fly when clipped and come back later. Handbrake turns leave skid marks and tyre smoke.
- [ ] Music: each area plays its own street tune while you drive (qawwali in the Old City, sitar at Tank Bund, brass band in Secunderabad, ghazal in the hills, electronic in HITEC City, shehnai at Golconda). Settings has a switch.
- [ ] Loading: the loading screen shows each step ("Raising Old City…") with a bar.

Gameplay
- [ ] It is always clear where to go next, without opening the map.
- [ ] Safe driving clearly pays more than reckless driving, but crashes still feel forgiving and fun.
- [ ] Police chases are exciting but escapable on Medium, and gentle on Easy.
- [ ] The rival stories make you want to beat the next one to read more of the logbook.

Performance
- [ ] Laptop holds 30–45 fps in the Old City and HITEC City with traffic, pedestrians and police.
- [ ] Phone holds 60 fps on Medium (never below 30), including during a chase.
- [ ] The city loads in under 10 seconds on the phone.

### Next: real Old City streets (OSM vertical slice)
Real Old City streets from OpenStreetMap around Charminar, a better taxi model and tuned car feel.
- Functionality: the real roads load and join without gaps, the minimap matches the streets, and the landmarks sit in the right places.
- Gameplay: ten minutes of driving around Charminar feels good on keyboard, touch and gamepad. Lanes, traffic and the soundscape feel like Hyderabad.
- Performance: the Old City meets the fps targets on both devices.

### Phase 2: Taxi career
The story campaign (7 chapters, missions, escorts, the recurring regulars), earnings, upgrades and the garage.
- Functionality: every chapter starts, its missions complete and the next chapter unlocks. Each totalled-car restart scene plays. Saves taken mid-chapter load correctly.
- Gameplay: money feels tight early and comfortable later. No mission needs grinding, and the story is easy to follow.
- Performance: story screens open in under a second, with no stutter going back to driving.

### Phase 3: Racing and the first crew
All 12 race types, the first crew and its rivals, and street cred.
- Functionality: every race type starts, finishes and pays out. Upgrades change speed, handling and braking in ways you can measure.
- Gameplay: rivals have clear styles, losing tells you why, and the first crew boss is hard but fair.
- Performance: a race with all rivals plus traffic meets the fps targets.

### Phase 4: Whole city
Real OSM roads and buildings for every district, all 6 crews and 30 rivals, and the art pass (gouache-painted characters, painted-realism world).
- Functionality: every district and the routes between them load. You can drive across the city without being stranded.
- Gameplay: main routes are recognisable (Tank Bund Road, Necklace Road, Road No. 36, the Old City lanes), and the city reads clearly at speed.
- Performance: the densest real district meets the targets, and memory stays stable over a 30-minute drive.

### Phase 5: Multiplayer by district rooms
Planned in detail once Phase 4 is done.

### Phase 6: Polish and launch
A signed Play Store build (.aab), a Windows download (itch.io), crash reporting and the store listing.
- Functionality: install, update and uninstall work on a clean device, and there is a privacy notice.
- Gameplay: a full playthrough by someone new to the game, with notes.
- Performance: one hour of play with no crash, memory growth or overheating.

## 5. Bug report template

```
Build: Actions run #__ (branch ______)
Device: Laptop / Phone
Where: district or menu, and what you were doing
Expected:
What happened:
How often: always / sometimes / once
Screenshot or video: (attach)
```

## 6. Optional: a permanent Android signing key

Each phone build is currently signed with a throwaway key, which is why you have to uninstall before installing a newer build. To keep updates installing over the top, add a permanent key as three repository secrets: `ANDROID_KEYSTORE_BASE64`, `ANDROID_KEYSTORE_USER` and `ANDROID_KEYSTORE_PASSWORD`. Claude can talk you through it when you want this. The key must never be committed to the repository, and the same key is needed later for the Play Store.

## 7. For developers: running the checks in a cloud container

```
GODOT=/tmp/claude-0/godot/Godot_v4.7.2-stable_linux.x86_64
$GODOT --headless --path . --import
$GODOT --headless --path . res://tests/run_tests.tscn        # functional tests, exit 0 = pass
$GODOT --headless --path . res://tests/perf_check.tscn       # performance budget, exit 0 = pass
$GODOT --headless --path . --quit-after 900 res://scenes/city/world.tscn
xvfb-run -a -s "-screen 0 1280x720x24" $GODOT --path . --rendering-driver opengl3 --resolution 1280x720 res://tests/screenshot.tscn
```
Any `SCRIPT ERROR` or `Parse Error` in the output is a failure. Screenshots are saved to `~/.local/share/godot/app_userdata/Hyderabad Taxi/shots/`.
