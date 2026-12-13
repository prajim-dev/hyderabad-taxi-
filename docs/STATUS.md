# Status log

Newest first. Each entry says what was done and what comes next, so work can resume cleanly.

## Fix: Android first-launch crash and PC freeze after 10 minutes (branch `claude/project-thread-xlkdwj`, 2026-12-08)
- Prajim's report: the Android build crashed on a Nothing Phone 3a on first launch; on the laptop the window froze after about 10 minutes of driving while the music kept playing.
- Evidence from the laptop: the frozen session's log ended right after start-up (nothing flushed), and its autosave showed 10 minutes in, 38 crashes, 15 pedestrian bumps and nightfall. A 12-minute headless soak drive and a Vulkan Mobile run through nightfall (software Vulkan) showed no stall and no growth in objects, nodes or memory, so the hang was outside the game loop.
- Cause: the device voice. Every bump could shout a line, and each new line cut off the one playing (`tts_speak(..., interrupt = true)`, plus `tts_stop()` when a story scene ends). In Godot 4.7.2 the Windows OneCore voice closes the playing clip from its own "line ended" callback thread while the game thread closes it too, which can hang the main thread with the audio thread still mixing (exactly the symptom). Android has the same unguarded hand-over (`TTS_Android::ids` is changed from the Java callback thread and the game thread), which can corrupt memory and crash, and a new game opens with spoken story lines.
- Fix (`scripts/audio/voice.gd`): lines are never cut off or stopped on any device. A new line waits until the voice has been quiet for 350 ms (`Voice.tick()` from Audio polls `tts_is_speaking` every 100 ms); a line that comes sooner is not spoken, its subtitle still shows. The voice list is no longer cached empty while the Android voice engine is still starting. `run_tests` fails if any script calls `tts_stop`/`tts_pause` or speaks with interrupt on.
- Safety net for driver crashes (`scripts/core/boot_guard.gd`, new autoload): each launch notes how far it got in `user://boot.json`. If the last launch died before 45 s in the city, the game switches to safe graphics (OpenGL Compatibility) through `user://override.cfg` (`application/config/project_settings_override`), restarts itself on PC, and says so in the main menu; a second crash also drops quality to Low. Settings (main menu and pause) has a "Graphics: standard / safe (OpenGL)" switch. Going to the background on a phone counts as a clean exit. Logs are now written on phones too (`debug/file_logging/enable_file_logging`), and each stage is printed.
- Smaller fixes: FSR1 is only asked for on Forward+ (the Mobile renderer warned on every start), no FXAA request on OpenGL, the AI driver's path loop can't spin forever on a tiny looped path, `add_xp` can't loop on level 0, and exports leave out `build/`, `site/` and `.github/`. Version 0.1.1 (Android version code 2).
- Tests: `tests/soak_check.tscn` drives across town for N game minutes (`-- --minutes=12 --hour=20.5 --condition=13 --scale=3`) with a watchdog thread, and fails on a frame over 2 s, a 60 s freeze, or growth in objects, nodes, orphans, resources or memory. `-- --phone` runs a desktop build the way a phone does (touch controls, phone quality). CI now adds a phone smoke run, a 10-minute soak and a Vulkan Mobile run through Mesa's software Vulkan.
- Checks here: run_tests pass, smoke runs clean, soak 12 min headless and 4 min on Vulkan Mobile clean, phone path on Vulkan clean, kill-during-start test switches to safe graphics. perf_check median 8.1 ms on this container (at the line as on main; CI is the reference).
- Next: Prajim to install 0.1.1 on the phone (uninstall the old one first if Android refuses the update) and report whether the main menu shows the safe-graphics note; if it does, the phone's Vulkan driver crashed and the log in the game's data folder says where.

## Download page and Windows installer (branch `claude/project-thread-0fjrm2`, 2026-12-08)
- Prajim asked for a quick, light install file linked from the QDynamics Games page, with a short write-up and screenshots on a download page.
- `tools/installer/hyderabad_taxi.nsi`: an NSIS per-user installer (no admin prompt, LZMA). It installs to `%LOCALAPPDATA%\Programs\Hyderabad Taxi` with Start menu and desktop shortcuts and an uninstaller, and keeps saved games on uninstall. It is 27 MB, against 39 MB for the zip. CI builds it on main and publishes `HyderabadTaxi-Setup.exe` to the `latest` release next to the zip and the APK.
- README: screenshot gallery (`docs/screenshots/`, with a `.gdignore` so Godot doesn't import them) and download links pointing to https://www.qdynamics.in/games/hyderabad-taxi/.
- Checks on main before this change: run_tests pass (521 checks) and the 900-frame smoke run is clean. perf_check is over the 8 ms line on this container (median 9.1 ms), as before; CI is the reference.
- Next: code-sign the installer to remove the SmartScreen warning, and add `good first issue` labels.

## Open source and community (branch `claude/open-source-community`, 2026-12-08)
- Prajim made the repository public and asked for a community setup: sponsor button, templates, Discussions, and docs that tell the game's story and intent.
- Added: README (story, intent, what makes it different, how to play, help wanted), CONTRIBUTING, Code of Conduct, SECURITY, MIT LICENSE for code and data with TRADEMARKS.md reserving the QDynamics brand, game name and cast, FUNDING.yml, issue forms (bug, feature, city content), PR template and an Ideas discussion form.
- No game code changed. A scan of the files and full git history found no keys, tokens or keystores.
- Next: a screenshot or short clip at the top of the README, and `good first issue` labels on a few starter tasks.

## Phase 7a: no invisible blockers, steady road arrows, soft markers, text that fits (branch `phase7a/blockers-ui`, 2026-11-25)
- Prajim's report: invisible blockades still, glitches on the road and with the waypoint, lighting inconsistencies, and menu text that doesn't fit its tiles at every aspect ratio.
- `tests/collider_audit.gd` now checks each solid shape against what is actually drawn: it builds a separate physics space of every drawn triangle (meshes and multimesh copies) and samples each collider's surface between 0.08 and 2.4 m. A point counts as seen if a drawn triangle is within 0.3 m or the point is inside a drawn solid. It also flags hidden bodies that can still stop the taxi. It found landmark colliders that were boxes or cylinders round rounder or smaller shapes (Birla Mandir's hill, the Buddha's island ring, Paradise, fountains, RGIA's vault) and outskirts boulder hulls that ignored the rock's scale.
- `Landmarks.solidify` gives each part its drawn shape: an exact box or cylinder where that fits, otherwise a hull of the part's corners (round meshes coarsened to at most 12 sides so physics stays cheap), and triangles for anything else. The four hand-made landmark colliders that didn't match are gone. Boulder hulls use the drawn rock's corners, scaled and turned the same way.
- A race rival who drops out is now frozen with no collision mask too, so it can't block the road.
- GPS arrows sit at fixed spots along the route and are laid on the road surface under them (a ray on the world layer), so they don't slide or float on flyovers and bumps. The car's place on the route is searched near the last match, so a route that doubles back doesn't jump. Map waypoints snap to the nearest road.
- Passenger and drop-off markers are soft additive beams with a glowing ground ring (`Paint.beam`, `Paint.ground_ring`, warmed up with the other shaders) instead of flat glowing pillars and discs that looked like lighting glitches at night.
- UI: `UIKit.button` wraps long labels inside the tile, garage rows wrap instead of being cut off, garage tabs shrink with an ellipsis, and the HUD's top-left money, rank and clock sit on a soft dark backing. Checked at 1280x720 (16:9), 1600x720 (20:9 phone), 1280x800 (16:10) and 1024x768 (4:3).
- Checks: run_tests, collider audit (0 problems, including the drive through 23 districts) and vehicle bench pass. perf_check is at the 8 ms line on this container both before and after (median 8.0 ms on main, 7.5 to 9.7 ms here); CI ran main at 4.1 ms.
- CI: the PR run passed every check but failed to upload its test report: the repository's Actions artifact storage is full (about 2.6 GB of old builds and reports). The test report is now uploaded only when a check fails and can't fail the job; builds are kept 7 days instead of 14.
- Next: Phase 5 (multiplayer by district rooms) and Phase 6 (polish and launch: signed Play Store build, itch.io, crash reports, store listing) from the roadmap.

## CI: fewer GitHub Actions minutes (branch `ci/save-actions-minutes`, 2026-11-23)
- Prajim is close to the free GitHub Actions allowance for a private repository. Each push used to run the full checks twice (once for the branch push, once for its pull request), about 15 minutes each.
- The workflow now runs once per pull request and once per change to main. Docs-only changes don't run, a newer push cancels the older run, and "[skip ci]" in a commit message skips it. Test reports are kept 7 days and builds 14 days, to save storage.
- Working rule: run the checks in the cloud container before pushing, push each pull request once when it is ready, and use "[skip ci]" for doc fixes and conflict merges whose tests pass locally.

## Phase 6c: clearer daylight and city lights (branch `phase6c/render-quality`, 2026-11-23)
- Prajim asked for better graphics and rendering quality. Renders with the Vulkan Mobile renderer (the one the game uses) showed washed-out, greyish daylight and noisy checkerboard windows at dusk.
- Daylight: a stronger sun (1.5 at noon), slightly lower fill light so lit walls and shade read apart, a bluer sky and a pale blue horizon instead of grey-beige, thinner fog by day (0.0009, back to 0.0016 at dusk and night), a little more saturation and contrast.
- The post-process distance haze is lighter (12 % instead of 20 %), starts further out and is tinted sky blue, so the skyline stays crisp.
- City lights: lit windows now come on floor by floor (an office floor working late, a family home with every room on), and far away they blend into an even glow instead of flickering pixel noise.
- Visual only: no gameplay, collider or performance change (same draw calls, a few more ALU ops in the building shader).
- Next: Prajim's review of Phase 6, then the next phase in PLAN.md.
## Phase 6b: story screens, menus and intro (branch `phase6b/story-screens`, 2026-11-23)
- Prajim asked for menus, the intro and the on-screen story to have more imagery and graphic style.
- `shaders/backdrop.gdshader` is rewritten as an illustrated scene in layers: sky with stars, birds, sun or moon and cloud; a hazy far skyline; the landmark; a near street (lamp posts, wires, an auto). Landmarks: Charminar (floodlit at night), the Buddha on Hussain Sagar with Tank Bund's lamps and reflections, glass towers with the cable bridge, Golconda on its rock with walls and Bala Hissar, the garage interior, the ORR flyover with moving light streaks, and Falaknuma. The layers drift apart slowly, and the picture has letterbox bars, a vignette and soft brush grain. Everything stands on a ground line above the dialogue box.
- `dialogue_ui.gd`: the place opens as an animated title card, then stays in the corner. The box sits on a `DeccanFrame` (new, `scripts/ui/deccan_frame.gd`: a pointed arch, jali rosettes, a saffron hairline, drawn in code). Speaker names are on saffron tags. New backdrop keys: `orr`, `flyover`, `airport`, `highway` (flyover), and `falaknuma`, `palace`. `tankbund` now picks the lake too.
- `MenuPanel` uses the same frame. `dock_right()` puts the main menu in a column on the right. `UIKit.button` is now dark lacquer with a saffron edge that lights up saffron on hover or focus, everywhere.
- Main menu: a two-tone stacked title with a saffron rule, a line of places, and a dark wash for legibility. The camera glides down the middle of the street, so Charminar stays in view.
- Intro: cinema bars for the flight, and a rule under the tagline. `tests/screenshot.gd` now captures the studio card and the main menu (`03b_main_menu`).
- Next: Phase 6c rendering and detail.
## Phase 6a: no invisible blockers (branch `phase6a/invisible-blockers`, 2026-11-23)
- Prajim's report: invisible collisions still happen.
- Cause: speed breakers, bollards, junction boxes, bus shelters, lamp posts, potholes, puddles and kerb clutter were each drawn as one multimesh for the whole city. Godot hides a batch by the camera's distance to the centre of its bounds, so with the Low preset's 160 m draw distance they vanished almost everywhere while their colliders stayed. A before/after render in Uppal showed kerb furniture and a puddle missing next to the taxi.
- Fix: `scripts/world/chunked_mm.gd` (`ChunkedMM`) draws copies in square cells (at least 96 m, or half the draw distance), one batch each, with the range padded by the cell size. Used for street furniture, lamp poles and heads, potholes, puddles, speed breakers and street props. Footpath kerbs pad their range by the mesh's own half-width.
- VIP convoy cars waiting at the start of their route, or parked after it, were hidden but still solid. They are now solid only while drawn.
- `tests/collider_audit.gd` now runs at the Low draw distance and checks every batch with a draw range shows its copies within 60 m of the camera (4884 batches pass).
- `tests/perf_check.gd` adds a tour: arriving in all 23 areas and starting each city event, with no frame over 50 ms (worst 30 ms here).
- Next: Phase 6b smooth play, 6c story screens, menu and intro imagery, 6d rendering and detail.

## Fix: knocked-over traffic always gets back up (2026-11-23)
- The map audit sometimes found one traffic car on its side (Osmania, Financial District). A car tipped by a knock is set back on its wheels after 2 s, but two cases skipped that: a car at a dead end (no lane to return to), and a car that had come to rest, because a resting body skips the physics step that applies the reset.
- `traffic_car.gd` now rights a dead-end car where it lies and wakes the body for the reset. The audit gives a just-knocked car the same 2 s grace before counting it as flipped.

## Fix: clear ways out of every stop (branch `fix/clear-stop-exits`, 2026-11-22)
- Prajim's report: coming back onto the road from a fuel station, the yellow and black bollards stopped the taxi dead.
- Cause: kerbside furniture (bollards, junction boxes, lamp posts, stalls, cones, street trees) was placed without knowing where the stops' driveways run.
- Each stop's driveway is now a reserved strip. Nothing solid is placed on it or on the pad (`_at_stop` in `city_builder.gd`). Bollards are checked one by one, so a row keeps the posts that are clear.
- Stops no longer land against a landmark: `_pad_spot` tries the next nearest road points (left kerb first, then the other kerb) when a pad or driveway would run into a landmark's footprint. This moved Uppal's stadium tiffin stop off the stadium wall.
- New test: from every stop's pad, a taxi-sized box sweeps to the lane and 12 m up and down the road. Any solid in the way fails the run. Main had 3 blocked exits (Uppal Stadium Tiffins, Uppal Fuels, Highway Fuels LB Nagar); now 0.
- Next: Phase 5 (deeper characters, natural speech, city anecdotes, finer details, load-time and freeze checks).
## Phase 5c: lived-in street fronts (branch `phase5c/facades`, 2026-11-22)
- Prajim asked for more finesse in the details of the surroundings.
- `_build_facades` in `city_builder.gd` adds detail to the street side of every low and mid-rise building (up to 26 m, not the glass towers):
  - AC units hung under the painted windows.
  - In the Old City and other heritage or market areas: balconies with a low parapet in the house colour, often with potted plants.
  - Slanted cloth shop awnings with a coloured front edge, in six colours.
  - Signs that stick out from the wall, readable from down the street.
- Buildings with no street-front record get their details on the side facing the nearest road.
- All of it is visual only: no colliders, so nothing new can stop the taxi. It is drawn as one batch per district with no shadows, and only near the camera. Its visibility range is measured from the district centre, like the other details.
- It uses its own random numbers, so the rest of the city is generated exactly as before. About 13,000 parts in all.
- Test: the street fronts have parts, are range-limited and have no colliders. Functional tests and the collider audit pass.
- Next: Prajim's review of Phase 5.
## Phase 5b: smooth loading (branch `phase5b/smooth-loading`, 2026-11-22)
- Prajim asked that the place renders fast and the screen never freezes.
- Measured the loading screen frame by frame. Laying the footpaths blocked a single frame for about 2 s, so the bar froze. The outskirts, the street lattices and the world setup after the city added 300 to 450 ms each.
- Footpaths now go straight into packed vertex arrays (`CityBuilder.MeshBuf`) in place of a `SurfaceTool`, and the work is spread over frames by time (`STEP_MS`, 40 ms). The outskirts and the street lattices yield the same way. The world setup (traffic, police, street life, lights) is split over four frames with their own captions.
- Result in the container: the longest frame on the loading screen fell from about 2,000 ms to about 260 ms, and the city builds about 15% faster. The generated city is unchanged: the build order and random numbers are the same.
- `tests/perf_check.gd` now reports loading time and the longest loading frame, and fails above 700 ms.
- Next: finer details in the surroundings.
## Phase 5a: city stories and regulars (branch `phase5a/anecdotes`, 2026-11-22)
- Prajim asked for more natural speech, fun cultural anecdotes and more depth in the characters.
- `data/city/anecdotes.json`: two to five short, true stories for every area, 23 areas in all, including the four from the districts PR. Some are told by Sameer, with the passenger reacting ("Wah, I didn't know that!"). Others are a passenger's question with Sameer's answer. Examples: the Golconda clap, the Buddha that sank in Hussain Sagar, the Residency love story in Koti, Falaknuma's 101-seat table.
  - On a ride, about a third of the chat is a story about where the taxi is. A story isn't retold until about 40 others have been told.
- Ride chat no longer repeats: the last 12 lines said are skipped when picking the next one.
- Regulars: Nawab Saab (Old City), Deepa (HITEC City), Chef Yusuf (Secunderabad) and Inspector Naidu (Banjara Hills).
  - The four regulars were in the data but never appeared. Each one now waves with a violet beam in their home area, once a day at most. They unlock after 2, 4, 6 and 10 fares.
  - Each has three rides in order, each with its own pickup, a few lines said one after another, and a drop line. Their stories run as follows:
    - Nawab Saab remembers Sameer's father.
    - Deepa quits her job to build a fair-fare app.
    - Chef Yusuf opens his grandfather's biryani stall.
    - Naidu talks about the case he never closed.
  - Each ride gives +2 street cred, and a toast shows "ride 2 of 3". Progress is saved in `GameState.regulars`.
- Tests:
  - Every area has stories.
  - Each story is told once, never twice, and spoken cleanly.
  - Chat doesn't repeat.
  - A regular is due at home, waves, boards for ride one, says their lines in order, is remembered, doesn't come back the same day, and picks up at ride two the next day.
  - Every regular's rides use real places.
- Next: finer details in the surroundings, then load-time and freeze checks.

## Phase 4f: light trails, speed streaks and the flow state (branch `phase4f/trails`, 2026-11-22)
- `scripts/fx/light_trails.gd` (`LightTrails`): long-exposure light trails in one mesh and one draw call.
  - After dusk: red tail-light trails behind the taxi and the nearest traffic, plus faint warm headlight trails in front of oncoming cars.
  - In a drift: glowing saffron ribbons laid flat on the road by the rear tyres.
  - On nitro: blue-white ribbons from the exhausts.
  - Trails fade close to the camera, so they never smear across the view.
  - Cost: worst case (every trail full) about 1 ms of script on the laptop. The low preset trails only the four nearest cars.
- Speed streaks: thin lines of light rush out of the edges of the view from about 85 km/h, stronger with the nitro (`speed_lines` in `shaders/painted_world.gdshader`, set by the chase camera).
- `scripts/gameplay/flow_state.gd` (`FlowState`): the flow meter.
  - Speed over 55 km/h, drifts, near misses and the nitro fill the meter. Full means flow.
  - In flow the world goes dreamy: colour fringes at the edges, a glow round bright lights, violet shadows and rose-gold highlights, a slow wash of colour at the edges, a slightly wider view, and longer, wider trails that cycle through colours.
  - Crawling under 30 km/h or a real crash (over 5 m/s) breaks it.
  - It is a look only: pay, safety and physics never change.
  - The HUD shows a slim pink flow meter under the nitro bar, a "FLOW" banner and a one-time tip.
- Settings: "Light trails, speed streaks and flow" (on by default) turns all three off.
- Tests: tail trails at night and gone by day, nitro and drift ribbons, switching off; the flow fills, breaks on a crash, fades when slow, near misses top it up, does nothing when off; the post-process has the new uniforms. Screenshots `32_night_trails` and `33_flow`. Functional tests and perf pass (7.8 ms median).
- Next: Prajim's review of Phase 4, then the remaining PLAN items.
## Phase 4e: Falaknuma, Osmania University, Kondapur and Attapur (branch `phase4e/districts`, 2026-11-22)
- Four more districts in `data/city/hyderabad.json` (23 in all), placed in the open ground left inside the ORR:
  - Falaknuma [380, 700], heritage, south-east of the Old City: Falaknuma Palace (white Palladian front, two curved wings with domed ends, marble fountain, lawn and trees).
  - Osmania University [480, 0], campus, between Tank Bund and Uppal: the granite Arts College (great pointed arch, twin minarets, arcaded wings, tree-lined path).
  - Kondapur [-1440, -200], tech, west of HITEC City and Gachibowli: the Botanical Garden (lawns, about 70 trees, a domed glasshouse, flower beds, a ring path).
  - Attapur [-420, 700], market, south of Mehdipatnam: Mir Alam Tank, a new city lake with its curved bund of round arches.
- Roads: Falaknuma · Chandrayangutta Road (Abids–Charminar road to LB Nagar), Amberpet · OU Road (Tank Bund Road to the Nagole road), Vidyanagar Road (OU down to Dilsukhnagar), Kondapur Main Road (HITEC–Gachibowli road to the ORR), Lingampally Road (Kondapur to the ORR) and Attapur · Rajendranagar Road (PVNR end through Attapur to the Old City).
- Nine stops (Irani chai, tiffins, café, mandi biryani, four fuel pumps, a Kondapur garage) and four hotspots (palace dinner guests, OU exam mornings, Kondapur evening commute, Attapur wedding season).
- Passengers now ask for the new places: tourists for Falaknuma, students for OU, office workers and engineers for Kondapur, families and food vloggers for Attapur, with a few new lines.
- Tests: counts updated (23 districts, 47 stops). Functional tests, map audit (all 23 districts drive clean), collider audit and perf pass. Screenshots `28_falaknuma`–`31_attapur` now face each area's landmark from the nearest road.
- Next: Phase 4f, light trails and the dreamlike flow state.
## Phase 4d: reggae groove and natural human sounds (branch `phase4d/sound`, 2026-11-22)
Prajim asked (2:48 PM IST) for a reggae vibe in the background music, more natural and varied sounds for characters and pedestrians, and simpler, more authentic language.
- **Reggae riddim** (`Synth._riddim`) under seven street tunes: Old City qawwali, lake, Secunderabad band, hills ghazal, HITEC electro, campus and night.
  - A one-drop beat (kick and rim together on beat 3), a swung hi-hat, short muted skank chords on every offbeat, built from the area's raga, and a round dub bass that leaves the downbeat empty.
  - The tabla stays, lighter, playing fills between the drops.
  - Tempos are eased to 68–92 bpm.
  - Chases, rush mode, highways, processions and the fort's shehnai keep their own drive.
  - The mix is balanced so the bass carries on phone and laptop speakers. The spectrum is close to the old tunes, without the sub-bass taking over.
- **Human sounds** from a small formant voice (no recordings): gasp, "ae!", laugh, kid's laugh, crowd cheer and crowd murmur.
  - People gasp or call out when they dive clear or freeze, and shout when bumped. Pitch follows their gender and age, with a little random spread, so a crowd never sounds like one voice.
  - Bazaars, the lake, the fort and HITEC City get crowd murmur, and bazaars and the lake get laughter.
  - A race win gets a cheer.
- 26 more pedestrian lines (65 in all), in everyday Hyderabadi: "Nakko re baba, my cart!", "Kya bolte, F1 driver?", "Em chestunnav? Look properly!"
- Tests: at least 7 riddim tunes; chase and teenmaar left alone; a riddim tune made in under 4 s (607 ms here, on the boot worker); every new vocal sound is real and pre-made at boot; 60+ street lines.
## Phase 4c: the garage as an interactive shop (branch `phase4c/garage`, 2026-11-22)
Prajim asked (2:50 PM IST): make the garage reachable from the menu, with car improvements that unlock only after spending cash, and make it interactive.
- `scripts/ui/garage_screen.gd` replaces the garage's text menus. The car turns on a lit stand; drag to spin it.
- Six tabs: Parts, Add-ons, Paint, Livery, Cars and Repairs.
- Highlighting a row previews it: paint, livery and add-ons appear on the car, and six stat bars show the gain in green or the loss in red (power, top speed, grip, brakes, toughness, fuel economy).
- **Rafiq's trust:** every rupee spent at the garage counts (`GameState.garage_spent`, saved). Levels unlock at ₹10k, ₹30k, ₹70k and ₹150k: New face, Regular, Trusted, Family, Legend of the lane.
- Each part, add-on, paint and livery has a `level` in `data/upgrades/*.json`. The best performance tiers also still need race wins (3, or 6 for the turbo), so racing still matters.
- Reachable from anywhere: Pause > Garage. Imran brings the toolbox for a ₹500 call-out added to each item. Repairs still need a real garage, as the rules say. Garage pads open the same screen, with no call-out.
- New add-ons: LED taxi sign (night tips), neon underglow (+10% race winnings, with a real glow under the car), Nizam chrome kit (tips).
- Tests (`_test_garage`): opens and pauses; every tab has rows; no repairs away from a garage; locks; stat preview; price plus call-out; trust gain and level up; the wins gate; paint purchase; repairs at a garage without a call-out; unpause. Screenshots `26_garage` and `27_garage_paint`.
## Phase 4b: richer story scenes (branch `phase4b/scenes`, 2026-11-22)
Prajim asked (2:46 PM IST) for deep characterisation, more of the world, surreal effects and trails. Then (2:48 PM) for reggae-flavoured music, natural sounds and simpler language, and (2:50 PM) for a garage in the menu. Phase 4 is split into 4b (scenes), 4c (garage), 4d (sound), 4e (districts) and 4f (effects).
- Living portraits: speakers blink, their mouths move while a line types out, and their faces show a mood (smile, laugh, sad, angry, worried, surprised).
- Moods come from `NAME [mood]:` in `data/story/script.md`, or from a stage direction like `(laughing)`.
- Two-person staging: the last other speaker listens, dimmed, on the right. Speakers fade in when they change.
- Nine new character scenes, each tied to a race or mission:
  - Pappu's chai (r01)
  - Imran's rooftop (r03)
  - Deepa after the shuttle ride
  - Ayesha's night shift (r08)
  - Nawab at the lake (r12)
  - Rafiq's burnt photos (r19)
  - Rani on the ORR (r22)
  - Naidu at the bend, after his ride. He reveals he wrote the true 2007 report and was made to change it.
  - Vikram's phone call (r26)
- The ending now has the rescued family visit the garage.
- Every line is shorter and simpler: everyday English with real Hyderabadi words. A timeline slip is fixed ("twenty-six years" is now nineteen).
- Tests: valid moods, at least 60 tagged lines, no spoken line over 32 words, tag parsing, talking while typing, listener staging. Screenshot `04b_story_two_people`.

## Phase 4a: painted portraits and character profiles (branch `phase4a/portraits`, 2026-11-22)
- Every story character (20) now has a role, a short bio and a painted "look" in `data/story/story.json`: skin, hair, facial hair, headwear, clothes, age, plus glasses, shades, bindi, scar, chain and a sepia tint for the late Iqbal.
- `scripts/ui/portrait.gd` (`Portrait`) paints a bust from the look in code: a colour wash card, lit shapes with soft painted form, brows, eyes, age creases, hijab, topi, police cap, kurta, sherwani, suit, uniform and so on, with a faint grain. Nothing to download, any size.
- Story scenes show the painted portrait in place of the old medallion, and the first line a character speaks marks them as met.
- Pause > "People you've met" lists everyone met so far with portrait, name, role and bio. Older saves count everyone from scenes already seen.
- Tests: every character has a look, role and bio with known kinds; every speaker in the script has a profile; every portrait paints at two sizes; met and old-save rules; menu rows clear on reopen. Screenshots `24_people`, `25_people_more`.
- Next in PLAN: richer scenes with more characterisation.

## Phase 3d: real Old City streets from OpenStreetMap (branch `phase3d/osm-old-city`, 2026-11-22)
- The Old City's procedural grid is replaced by its real streets around Charminar: 200 streets, about 10.5 km, from OpenStreetMap (© OpenStreetMap contributors, ODbL; credited in the game's Credits and `docs/LICENSES.md`).
- `tools/osm_to_city.py` converts an OSM API extract to `data/city/osm/old_city.json`: it projects around Charminar, splits at junctions, simplifies, keeps streets inside the district, cuts them back from the roundabouts and the Mecca Masjid, drops streets that duplicate an arterial or would weld to a neighbour through the houses, and keeps only streets that connect to the rest of the city. Laad Bazaar and the other bazaar lanes are in, as narrow streets.
- Mecca Masjid, Gulzar Houz and Laad Bazaar now sit at their real places relative to Charminar. Gulzar Houz lands on Pathergatti Road, as in the city.
- Streets from OSM are laid as one ribbon each, so bends have no gaps; buildings still line each straight piece.
- To redo it: fetch `https://api.openstreetmap.org/api/0.6/map.json?bbox=78.4700,17.3572,78.4794,17.3660`, then `python3 tools/osm_to_city.py extract.json old_city > data/city/osm/old_city.json`. (The container's network blocks the OSM hosts directly; the extract was fetched through a web reader.)

## Fix: pitch-black roads and first-time freezes (branch `fix/black-roads-freezes`, 2026-11-21)
- Black roads: the world post-process (`shaders/painted_world.gdshader`) applied its contrast curve to linear colour on Vulkan (Mobile renderer), which crushed every dark value, so asphalt and shadows went pitch black. OpenGL hands the pass display colour, so the bug never showed in OpenGL screenshots. Grading now converts to display colour first and back after, and the depth read handles both renderers. Asphalt is a shade lighter too.
- Freezes: a sound effect was synthesised on the main thread the first time it played (4–50 ms, more on a phone), and Vulkan compiled each new material the first time it was drawn. All 42 effects are now made at boot on a worker thread, and a late one plays from the next frame instead of stalling. `scripts/fx/shader_warmup.gd` draws every material kind once behind the loading screen.
- Testing: Vulkan screenshots now run in the container (lavapipe). New run_tests checks: every effect is pre-made, an uncached effect returns in under 3 ms, the warm-up finds at least 10 material kinds.

## Phase 3c: Uppal, LB Nagar and Mehdipatnam (branch `phase3c/east-west-areas`, 2026-11-21)
- Three market districts in `data/city/hyderabad.json` (19 in all): Uppal [720, -240], LB Nagar [680, 620] and Mehdipatnam [-360, 320]. LB Nagar sits inside the ORR: further east it fell past the city's edge wall.
- Roads: Tarnaka · Uppal Road (Secunderabad to the ORR), Uppal · Nagole Road (down to Dilsukhnagar), Vijayawada Highway (Dilsukhnagar through LB Nagar to the ORR) and Masab Tank · Mehdipatnam Road (Banjara Hills to the PVNR Expressway).
- Landmarks: the Uppal cricket stadium (stadium model), the LB Nagar metro terminal (metro model) and a new Mehdipatnam Rythu Bazaar. Six stops (tiffin, Irani café, biryani, two fuel pumps, a garage) and three hotspots.
- Fix: lamp poles and street furniture beside one road could stand in the lanes of another at a junction (the new Uppal road showed it at Secunderabad). They now skip any spot on another road.
- Tests: counts updated; the wall-leaper test picks open ground; the map audit names what a stuck taxi is touching. Functional tests, map audit, collider audit (under xvfb), perf and screenshots `24`–`26` pass.

## Phase 3b: Ramzan nights (branch `phase3b/ramzan-nights`, 2026-11-21)
Content in `data/city/ramzan.json`; logic in `DataDB.is_ramzan` / `ramzan_phase`, `scripts/world/ramzan_lights.gd`, `FareManager._board/_arrive`, `World._update_ramzan`.
- Ramzan days come round each week (day % 7 in 2, 3). A night belongs to the evening it began, so it runs until sehri (3:30 AM).
- Iftar rush (5:30–7 PM): passengers say they're racing home; drop them on time before 7 PM for an ₹80 iftar bonus. Abids gets an iftar hotspot.
- Night bazaar (7 PM–3:30 AM): hotspots in the Old City (×1.5) and Tolichowki/Golconda (×1.3), 50% more people on the footpaths there, Ramzan passenger lines.
- About 1,000 strings of coloured bulbs zig-zag across the Old City and Tolichowki streets (densest near Charminar), with star lanterns; in 200 m patches that fade out past 380 m. Shown only on Ramzan nights.
- Haleem and sheer khurma on every food stop's menu on Ramzan evenings.
- Tests: calendar, phases, hotspots, lights built and toggled, lines and dish. Screenshot `23_ramzan_night`.

## Phase 3a: no invisible walls, explorable city map (branch `phase3a/kerbs-and-ramzan`, 2026-11-21)
Prajim asked (10:02 PM IST) to make sure nothing unseen stops or stuns the taxi on kerbs or turns, and for a city map you can explore from the menu with a custom waypoint.
- **Invisible walls:** rotated boxes were drawn with `Basis.scaled()` (world-axis scaling, so a turned building came out skewed) while their colliders used the real size and turn. About 1,400 buildings, stalls and benches had solid parts sticking out past what you see. All procedural placements now use `scaled_local()`.
- Landmarks: stadium stand colliders now turn with the stands; tomb plinth and tomb get their own exact boxes; the checkpost lawn collider matches its mesh; `_clear_roads` now removes cylinder colliders together with their meshes (the Jubilee Hills checkpost junction had an invisible 0.8 m disc in the road).
- Boulders use a hull of the drawn rock instead of an oversized sphere. The city-edge barrier past the ORR is now drawn as a stone wall.
- Landing on the ground (kerb hop, bump) is no longer a crash; only sideways jolts over 6 m/s count when the only contact is the ground.
- New `tests/collider_audit.tscn` (in CI, under xvfb): every solid shape must sit inside something drawn (0 of 15,926 fail), and a whole-map autopilot drive must have no sudden stops or crashes against anything undrawn.
- **City map** (`scripts/ui/city_map.gd`): M or Pause > City map. Pauses the game; drag, wheel, pinch, keys or stick to pan and zoom; tap a road to drop a pin that becomes the GPS waypoint; clear, centre on taxi, legend toggle. Tests cover open, centre, zoom, pan, pick, clear and close.

## Fix: steady CI runs (branch `fix/map-audit-flakes`, 2026-11-21)
Two earlier cloud runs failed on the map audit by chance: a traffic car left on its roof, and people who leapt or were knocked into a wall. Fixes:
- Traffic cars on their side or roof for 2 s are set back on their wheels in their lane (through `_integrate_forces`, so physics keeps it).
- People who dive, stagger or get flung stop at walls and pillars instead of ending up inside them.
- Street-prop timers hold a weak ref to the piece, which removes the "Lambda capture was freed" error from the test log.
- New tests for both. Functional tests, perf check, vehicle bench, smoke run and three map audits all pass.

## Phase 2c: festivals, baraats, VIP convoys, Hinglish voices, detail pass (merged in PR 10, 2026-11-21)
Done
- City events (`scripts/world/city_events.gd`, content in `data/city/events.json`): one at a time, a few hundred metres from the taxi. Ganesh processions (evenings) with dappu drummers, dancers and a decorated float carrying a stylised idol; Bonalu processions (weekend mornings) led by a Potharaju dancer, with women carrying lit bonam pots and the goddess's ghatam; wedding baraats (evenings) with a red-coated brass band, light bearers, dancing relatives and the groom on a white horse; VIP convoys (daytime) that shut a stretch behind barricades and constables, then race through with beacons and sirens.
- Each event shuts the road points it covers (`RoadNet.set_closed`): the GPS routes around them, traffic queues behind and turns back after a wait, and avoids turning into closed roads. The minimap shows the column in pink and a closure in red (legend updated). A toast names the event and district; the passenger remarks on it; processions bring their own band (teenmaar on dappu drums, or the wedding brass) and the area tune steps aside nearby.
- Waiting patiently earns a reward (a laddu for energy, turmeric water for street cred, a ₹100 tip from the groom's uncle, a nod from the constable). Driving into a crowd makes people leap aside and costs street cred and ride safety; at speed, or by breaking or blocking a VIP closure, the police get involved.
- Biryani rush hotspots (Old City and Kukatpally dinners, Secunderabad lunch) pay more, and families and food vloggers wave more often there.
- Voices: lines are mostly English with Hyderabadi and Indian slang (Hinglish) instead of whole Hindi sentences. Speech prefers Indian-English neural or "natural" device voices, uses gentler pitch and speed changes, and reads rupees, initialisms and pauses as people say them.
- Reverse is about a third quicker off the line, with a soft limit near 31 km/h.
- Detail: cars have five-spoke rims, wing mirrors, door shut-lines, handles and wipers (merged, cached meshes, so three draws a car). People have eyes, brows, noses, necks, rounded shoulders, plaits and belts (baked into the body mesh). Cows, dogs and goats have rounded bodies, eyes, patches and collars. Buildings have AC units, balconies, lit shop signboards and monsoon weathering, drawn in the shader.
- Rendering fixes: far or grazing walls fade the window grid to its average instead of dotted moire; ambient occlusion compares opposite samples so flat walls don't self-shadow; shadows use hard filtering with a larger map, because the soft filters' per-pixel noise showed as grain without TAA on the Mobile renderer.
- Checks: functional tests (new event, closure, voice-text and reverse tests), vehicle bench and smoke run pass locally. Local perf is noisy here (main measured 10.1 ms, this branch 9.5 ms on the same machine); CI is the reference.

Next
- Prajim tests against the Phase 2c checklist in docs/TESTING.md.
- Then: Ramzan nights, painted portraits for the story characters, the OSM Old City slice, Uppal, LB Nagar and Mehdipatnam.

## Phase 2b: new 3D look, breakable carts, animals, musical streets (branch `phase2b/street-life`, 2026-11-21)
Done
- Glitches: the taxi's yellow pillars read as three stray lines, so they now take the body colour. Continuous particles (bonnet smoke, rain spray, nitro trail) drew a solid black disc for their first lifetime on the OpenGL fallback renderer; they now keep emitting and are shown or hidden instead. Dents are flush marks, not spheres poking out of the panels.
- New look (Prajim asked for a more 3D style everywhere, same gameplay): the shared model shader is physically lit (smooth shading, real specular, clear-coat car paint, rim light) instead of flat colour bands. The post-process now does screen-space ambient occlusion, a light sharpen and grading; the brush filter and ink outlines are gone. Sun shadows and anti-aliasing on every quality preset (Low renders at 80% with FSR upscaling), AgX tonemapping, sky reflections, soft shadow penumbra, reflective glass, a contact shadow under every car and recessed windows with sills.
- Breakable fruit carts: a hit at 18 km/h or more smashes the cart into loose planks, wheels and fruit (physics bodies on the props layer, cleared after ~12 s). The vendor is thrown, lies flat, gets up and shouts (spoken), the taxi pays ₹250 to ₹900, and nearby people react.
- Bystanders: people near a smash or a knocked-down pedestrian stop, turn and shout; the one who was knocked over complains out loud on getting up. Voices match the person (gender, age) and never talk over each other.
- Animals: stray dogs (most districts) doze by the kerb and chase a passing taxi barking; goats graze in the old quarters. Cows moo, goats bleat, dogs bark now and then near the taxi; a bump makes them cry out and bolt; the horn scatters them. New synthesised bark, bleat and yelp.
- Musical ambience: each district's background is a soft tanpura drone and a few notes of the local raga under quieter street sounds, in the same key as the place's street tune (12 s loops, made on the audio worker thread).
- Pedestrians no longer walk into landmark walls and pillars on the footpath (the Charminar's legs and gateways): they never spawn inside one and turn back when one is a step ahead. The map audit caught 2 of 16 people inside a landmark in one CI run.
- Checks: functional tests, whole-map audit (0 problems), vehicle bench, compile check and smoke run pass locally. Local perf runs are noisy here (main measures 8.0 ms on this machine today); CI is the reference.

Next
- Prajim tests against the Phase 2b checklist in docs/TESTING.md.
- Then the plan's next items: festivals (Bonalu, Ganesh, Ramzan nights), baraats, VIP convoys, painted portraits, the OSM Old City slice.

## Phase 2a: whole-map check, softer sound, lifelike people (branch `phase2a/monsoon-story`, 2026-11-21)
Done
- Whole-map audit (`tests/map_audit.tscn`, also in CI): the taxi drives every district on autopilot and the test fails on props inside walls, on the carriageway or floating, people inside walls, cars flipped or sunk, or a stuck taxi. Fixed 735 props on roads, 495 inside stalls and trees, and a pedestrian inside a stall.
- Softer sound: every synthesised sound is low-passed and gently saturated, engines and squeals lose their rasp, each effect has a level trim, and the mix runs through a compressor and a limiter so nothing spikes.
- Lifelike passengers and police: each passenger has a gender, an age and a mood (chatty, on a call, in a hurry, grumpy, hungry, full of stories...) that sets how often they talk, how much rough driving bothers them, the tip and how they sound. Four named officers with their own manner chase you. Speech uses the device's Indian English voice where it has one, a woman's or man's voice to match, with pitch and pace by age. Story people keep their own voices.
- More city: Ameerpet · Punjagutta, Kukatpally · KPHB, Begumpet, Abids · Koti, Dilsukhnagar and Airport Road · Shamshabad, joined by NH 65, Punjagutta, Greenlands, Koti, Afzalgunj, Malakpet and the Airport Expressway. New landmarks: two elevated metro stations, the old Begumpet airport, Abids GPO, the Koti Residency, Dilsukhnagar bus station and the Shamshabad terminal. A new "market" district style (dense, stalls, autos and bikes), 11 new stops and 4 new hotspots. 16 districts in all; map audit clean (5,534 props), perf median 6.3 ms.
- Monsoon showers: now and then (most often on afternoons) the sky greys, rain sweeps in and the light and fog close down. Roads go dark and glossy with standing water, grip drops by up to a fifth, the taxi throws spray, and heavy storms bring lightning and rolling thunder. Roads stay wet for a while after the rain. Fares picked up in the rain pay 15% more and passengers talk about the weather. Settings key `weather` turns it off. (Container perf runs are noisy at 7 to 13 ms; CI measured 3.7 ms on the same code.)
- Cows and hand carts: zebu cows with painted horns stand, lie and chew at the road edge and sometimes amble across; a honk sends them off at a trot. Fruit carts are pushed along the left kerb by their vendors. Both are solid and other traffic brakes for them. Bumping a cow makes it moo and walk off; clipping a cart spills fruit and gets you an earful; both cost ride safety. Map audit checks them too.
- The taxi wears its day: scrapes and dents appear on the panels as condition drops, the bonnet steams below 35% and smokes black when it's nearly gone, and a repair wipes it clean. Headlights throw real light from dusk and in heavy rain; brake lights flare when you brake. Cows now and then moo in the bazaar and fort soundscapes.
- Modern story and chats: new lines for ten passenger types (UPI, metro, startups, placements, reels, coaching classes, hybrid work), rain lines, and the backstory crash moved from 1998 to 2007 so today is the present (Sameer 24, Ayesha 19, Vikram 39 all line up). The first shower brings back Sameer's memory of his father's last night.
- Controls: a radial stick deadzone that still reaches full lock and is gentle near the centre, for steering and camera look. `tools/soak.sh` starts the city several times and calls each run PASS, HANG or CRASH (method from console-skill, MIT).
- Physics safety net: a car can never go faster than 306 km/h or spin faster than 12 rad/s, so a solver glitch can't fling it across the city (seen once in CI). Cows and carts are placed before they enter the scene, so they never jump into place.

Next
- Prajim tests against the Phase 2a checklist in docs/TESTING.md.
- Then: festivals and baraats blocking roads, VIP convoys, painted portraits, the OSM Old City slice, Uppal, LB Nagar and Mehdipatnam.

## Phase 1c: solid world, car effects, sharper cars, clearer directions (branch `phase1c/world-polish`, 2026-11-21)
Done
- Solid world: service stops, trees, lamp posts, stalls, bus shelters, junction boxes, bollards and every landmark part now have colliders, so the taxi can't drive through them. Buildings, trees and stalls are no longer placed on roads, and landmarks clear the roads they used to sit on. Arterials stop at roundabouts instead of crossing them.
- Hard and flyable street clutter: dustbins, plastic chairs, sandwich boards, cartons, flower pots and tyre stacks fly when hit and come back later; shelters, junction boxes and bollards stay put.
- Car effects: twin nitro flames with a glow, heat trail, camera kick, whoosh and a streaked, wider view. Tyre burns and smoke on hard turns and panic stops, not only handbrake turns. Squeal follows real cornering force.
- People: a breathing idle that turns to watch the taxi, a proper run with lean and arm pump, a leaping dive and a tumbling flail when clipped, with dust on landing.
- Rendering: physics interpolation for smooth motion on high refresh screens; road layers spaced so they never flicker; world-space road paint that fades at road ends, so junctions don't shimmer; soft round smoke and dust; a calmer painted filter with static grain.
- Car models: taxi, hatch, sedan, coupe, interceptor, SUV and police jeep are sculpted shells with a curved bonnet, wheel arches, a leaning glasshouse, a crowned roof, pillars, mirrors, door seams, sills and shaped lamps. Liveries hug the panels. Shells are cached, so traffic costs no more.
- Directions: a sat-nav card with drawn turn arrows ("Right in 120 m", "Turn around", "Arriving") and distance to the destination; a pin with the distance floats over the destination, and slides to the screen edge as an arrow when it's off screen or behind you; the objective and the E prompt sit on dark chips that flash when they change.

Next
- Prajim tests against the "Phase 1c" checklist in docs/TESTING.md.
- Then Phase 2 work from PLAN: monsoon, festivals, baraats, VIP convoys, hand carts and cows, painted portraits, the OSM Old City slice.

## Fix: Q Dynamics logo in the intro (branch `fix/intro-logo`, 2026-11-21)
- Prajim didn't see the logo on their devices. The logo was in the build, but the studio card ran on a clock that a slow first frame (3D set shaders compiling behind the card) could use up, and any click in the first seconds skipped it.
- The intro clock now starts after the card has drawn, each step is capped at 50 ms, the 3D set stays hidden until the card ends, and the card can't be skipped for its first 2.5 s.
- The main menu footer now carries a small Q Dynamics logo too.
- New tests: the logo loads, survives a slow first frame, and an early click doesn't skip it.

## Phase 1b: looks, sound and clearer roads (merged in PR 5, 2026-11-21)
Done
- Intro: the real Q Dynamics logo on a paper-white studio card.
- Road edges: striped kerbs (black-and-yellow in the Old City and at Golconda, black-and-white in the cantonment) and paved footpaths along every street and arterial, opening at junctions and driveways. Each service pad has a paved driveway. Open ground is dry scrub with granite boulders, and a rock ridge with a wall past the ORR marks the city's edge.
- Start: home moved inside the Old City; the taxi starts on the road beside it, facing along the street.
- Mouse look: fixed on touchscreen laptops (the mouse was never captured there), read before the HUD can swallow it, works with the right button held, about 20% gentler and smoothed.
- City life: pigeons wheeling over landmarks, kites over the rooftops, bunting across bazaar lanes, swaying trees and sunlit dust, all animated on the GPU.
- Skins: 8 more paints (14 in all), a livery shop with 6 decal sets (checks, stripes, flames, kites, Nizami gold, hazard bands), yellow commercial number plates.
- Traffic: SUVs, vans, pickups and motorbikes with riders; varied bus and truck paint. People: salwar kameez, sherwani, chai boy and techie outfits (13 kinds).
- Sound: synthesised engines (petrol car, two-stroke auto, diesel, motorbike) with low and high layers pitched by rpm; the nearest six traffic vehicles run theirs. Tyre squeal, road roar, crash sounds layered by impact.
- Music: police chases, rush mode, night and the open road get their own tunes; otherwise each place keeps its street tune.
- Realism: painted sky with clouds, sun halo and stars; building grime, lit ledges and street-level shade; worn road lanes, patches and oil drips; clear-coat sheen on car paint.
- Directions: the objective line always names where the GPS leads; district blurbs only on a first visit; at most three toasts; the tip card sits under the place banner, and the passenger tip only shows when the arrows lead to a passenger.

Next
- Prajim tests against the "Phase 1b" checklist in docs/TESTING.md.
- Still open in PLAN: monsoon, festivals, baraats, VIP convoys, hand carts and cows, painted portraits, the OSM Old City slice.

## Phase 1: safety, realism and a living city (branch `phase1/safety-realism`, merged in PR 4)
Done
- Ride safety scores speeding, harsh driving, lane discipline, crashes and pedestrian hits; it sets fare, tip and driver rating.
- Physics: power-limited engine, drag, tyre rolling resistance, engine braking, mod-set top speed (bench: 130–178 km/h, 0–100 in 5.5–10 s).
- Road hazards: potholes, speed breakers, puddles, off-road grip, with particles and sounds.
- Living city: 9 kinds of Hyderabadi pedestrians who walk, jaywalk and dive clear; non-gory knock-downs; race hits leave gouache paint splats. Passengers flee serious crashes.
- Indian traffic police: constables at junctions, jeeps and interceptors, wanted badges, chase, challan (bust) and evasion.
- Rush mode on story runs and races: extra grip and steering, fast nitro, near-miss combos, traffic squeezing aside.
- Garage add-ons (8) and paint jobs (6); food stops with full menus and painted dish icons.
- All 30 rivals have a backstory, a beef with Sameer, intro and beaten lines, and a page of Abba's (Iqbal Khan's) logbook. Beating a rival unlocks the page; the pause menu has "Abba's logbook".
- 9 newcomer passenger types (nurse from Kochi, student from Lagos, engineer from Seoul, and more) with personal names. They ask about the city and Sameer answers.

- Guidance: glowing GPS chevrons painted on the road, "Right in 120 m" turn guide, the GPS leads to the nearest waving passenger when idle, story stops and escorts, fuel or food when low. Coloured routes on the minimap.
- Hotspots by time of day (trains at Secunderabad, office rush at HITEC City, dinner in Banjara Hills): more passengers and fares up to ×1.4, orange rings on the map, a toast when one opens, GPS menu entries.
- City map legend. First-drive tips (13) shown once per save, with a Settings switch; road GPS arrows can be switched off too.
- Street life: about 1,900 knockable props (fruit crates and matkas by stalls, drums, dustbins, cones, yellow police barricades) that fly off as physics bodies and come back later; knocking a barricade draws police attention, and passengers mind it.
- Skid marks from handbrake turns, drifts and hard braking, with tyre smoke. Rooftop water tanks, hoardings, stepped tower crowns and bright shop signboards.
- Street music per area, made procedurally from ragas and tabla thekas: qawwali harmonium in the Old City, sitar by Tank Bund, a brass band in Secunderabad, ghazal santoor in the hills, Indo-electronic in HITEC City, shehnai at Golconda. Quieter while a passenger rides; Settings switch.
- Loading screen shows each build step with a progress bar (the city builds one step per frame).
- Perf check now waits for the sound warm-up, as the intro and menu do in the real game (about 6 s on the cloud VM).
- Fix: the painted-world filter now draws first in the transparent pass, so beams, particles and glows are no longer painted over.

Next
- Prajim tests the Phase 1 build against the Phase 1 checklist in docs/TESTING.md.
- Later polish: richer car and building models, CC0 recordings to replace synth sounds where they help.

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
