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
| Performance budget (`tests/perf_check.tscn`) | An autopilot drives the taxi through traffic for 20 seconds. Game logic must average under 8 ms a frame, which leaves half of each 60 fps frame for drawing. Any frame over 50 ms counts as a stutter and fails the run. |
| Screenshots | The studio card, title, a story screen, five districts and night are captured to `test-report`, so you can glance at them before downloading. |

What it cannot check: how the game looks and feels, touch controls, real graphics speed on our devices, sound quality and fun. That is what the checklists below are for.

## 3. How to run a test session

1. Start with a **new game** unless the checklist says otherwise.
2. Laptop: turn on **Pause, Settings, Show FPS**. Phone: do the same.
3. Work through the phase checklist in order. Tick each line or mark it as a bug.
4. Measure performance at the places listed in the performance table, and write the fps you see.
5. Report bugs with the template in section 5.

## 4. Phase checklists

### Phase 0: Foundation (current build)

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

Write the fps you see at each place. Test the laptop at quality **auto** and the phone at **auto**.

| Place | Laptop target | Laptop fps | Phone target | Phone fps |
|---|---|---|---|---|
| Charminar, Old City (densest) | 45+ (never under 30) | | 30 | |
| HITEC City towers | 45+ | | 30 | |
| PVNR Expressway at speed | 45+ | | 30 | |
| During a race with rivals | 45+ | | 30 | |
| Night, Tank Bund | 45+ | | 30 | |

- [ ] Time from New Game to driving: laptop under 10 s, phone under 20 s.
- [ ] No stutter when entering a new district, starting a race or when a story scene opens.
- [ ] Phone: after 15 minutes of play it is warm but not hot, and the battery drops less than 10%.
- [ ] If either device misses its target, try quality **low** and write down the fps too.

**Phase 0 is complete when** every functionality line passes on both devices, no gameplay line is a blocker, and both devices meet their fps targets at auto or low quality.

### Phase 1: Real Hyderabad map
Real roads and building footprints from OpenStreetMap for each district, landmark models, and better car models.
- Functionality: every district loads its real roads. Roads join without gaps, and the minimap matches the streets. Landmarks sit in the right places.
- Gameplay: the main routes feel recognisable (Tank Bund Road, Necklace Road, Road No. 36, the Old City lanes). Driving between districts never strands you.
- Performance: the same fps targets as Phase 0, in the densest real district. Load time stays within the Phase 0 limits.

### Phase 2: Story campaign
All 7 chapters playable from start to finish, with missions, escorts and the recurring regular passengers.
- Functionality: every chapter starts, its missions complete and the next chapter unlocks. Each totalled-car restart scene plays. Saves taken mid-chapter load correctly.
- Gameplay: a full playthrough takes 6 to 10 hours, difficulty rises steadily and no mission needs grinding.
- Performance: story screens open in under a second, and there is no stutter between a scene and driving.

### Phase 3: Racing and garage
All 30 rivals and 6 crews, 12 race types, the upgrade shop and buying cars.
- Functionality: every race type starts, finishes and pays out. Upgrades change speed, handling and braking in ways you can measure. Bought cars appear in the garage.
- Gameplay: each crew has a clear style, and losing tells you why. Upgrades feel worth their price.
- Performance: a race with the maximum number of rivals and traffic meets the fps targets.

### Phase 4: Art and voice pass
Gouache-painted central characters, the painted-realism world, better sound and voices.
- Functionality: all characters use the painted style, and all sound files load.
- Gameplay: the city reads clearly at speed, and signs and turns are visible in time.
- Performance: the new art keeps the fps targets. If not, the low preset brings the phone back to 30 fps.

### Phase 5: Release candidate
Play Store build (signed .aab), Windows installer, crash reporting, store listing.
- Functionality: install, update and uninstall work on a clean device, and there is a privacy notice.
- Gameplay: a full playthrough by someone new to the game, with notes.
- Performance: one hour of play with no crash, memory growth or overheating.

### Phase 6: Multiplayer (later)
Planned separately once Phase 5 ships.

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
