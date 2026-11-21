# Hyderabad Taxi – From Driver to Legend
## Story script

A Q Dynamics game. This file is both the readable script and the data the game plays.
The game reads every `## scene <id>` block below. Inside a block:

- `bg:` is the painted backdrop, `music:` the cue, `place:` the caption.
- `> text` is narration or a stage direction, shown as a caption.
- `NAME: text` is a spoken line. Names map to characters in `data/story/story.json`.
- `(Dakhni)`, `(Telugu)` and `(Hindi)` lines are shown with an English subtitle after ` // `.

Keep the scene ids stable. `data/story/story.json` decides when each scene plays.

---

## The people

- **Sameer Khan** (24). Taxi driver from the Old City. Quiet, stubborn, funny when he forgets to be serious. Drives his late father's Ambassador-style cab, the *Badshah*.
- **Ayesha Khan** (19). His sister, born five months after the crash, a first-year medical student at Osmania. The only person who can make him slow down.
- **Ustad Rafiq** (63). Mechanic, mentor, once the fastest driver in the twin cities. Runs Ustad Rafiq Motors in a lane behind Charminar.
- **Imran** (25). Sameer's best friend and Rafiq's apprentice. Talks too much, fixes anything. His flat is the safe house.
- **Iqbal Khan** (late). Sameer's father. A taxi driver and street racer who died in a crash in 2007 on the old Tank Bund road.
- **Vikram Rao** (39). Property tycoon, Rao Infra. Buying up the Old City lane by lane. In 2007 he was a young racer with rich friends.
- **Javed 'Ustaad' Pasha** (58). Leader of the Old City Runners. Raced Iqbal and lost, many times.
- **Inspector Naidu** (50). A policeman who rides Sameer's taxi off duty. He never closed the 2007 file.
- **Nawab Saab** (80). Retired Urdu poet, a regular passenger, who knew Iqbal.
- **Deepa** (28). Programmer at HITEC City, a regular who keeps missing her shuttle.

---

## scene prologue_1998
bg: rain_night_tankbund
music: memory
place: Tank Bund Road, 2007
> Monsoon, 2007. Rain on the Hussain Sagar. Two cars side by side under the old street lamps.
> One is a black-and-yellow Ambassador. The other is a red imported coupe.
IQBAL: Rafiq, if I win tonight, the garage loan is paid. The kids get new school bags.
RAFIQ: And if you lose?
IQBAL: (Dakhni) Haarne ka sawaal nakko, miyan. // Losing isn't on the menu, my friend.
> The flag drops. The coupe swerves into the Ambassador at the Buddha statue bend.
> Headlights. Water. Silence.
> A young man in the red coupe looks back once, then drives away.

## scene prologue_today
bg: old_city_dawn
music: theme_soft
place: Old City, today
> Nineteen years later. The azaan rises over Charminar. Pigeons lift off the minarets.
AYESHA: Bhaiya, the fee notice came again. Two lakh, by the end of the term.
SAMEER: I'll find it.
AYESHA: You said that last month.
SAMEER: Last month I didn't have a plan.
AYESHA: And now?
SAMEER: Now I have Abba's car and a full tank. Mostly full. Half.
AYESHA: (Hindi) Bas, gaadi dheere chalana. // Just drive slowly.
> She leaves for college. Sameer pats the Badshah's dashboard, where his father's old photo is taped.

## scene rafiq_garage_intro
bg: garage_day
music: garage
place: Ustad Rafiq Motors
RAFIQ: Your father's car still pulls left. Like him. Always towards trouble.
SAMEER: Can you fix it?
RAFIQ: I can fix cars. Trouble is your department.
> A sleek black SUV stops outside. Men in white shirts nail a notice on the garage door.
IMRAN: Ustad... Rao Infra. "Redevelopment of the heritage zone." They're buying the whole lane.
RAFIQ: Let them buy. I'm not selling.
SAMEER: Vikram Rao. Every billboard in the city has his face on it.
RAFIQ: (quietly) Every billboard, and one old file at the police station.
> Rafiq turns back to the engine before Sameer can ask.
RAFIQ: Go. Earn. Fill the tank before it fills your head. Then take a fare.

## scene tutorial_first_fare
bg: old_city_street
music: theme_soft
place: First fare
> Tutorial. A hand waves from the kerb near Gulzar Houz.
SAMEER: Meter down. Where to, chacha?
NAWAB: Mecca Masjid, beta. And slowly. My poems bruise easily.
NAWAB: You drive like Iqbal. Same lean on the corners.
SAMEER: You knew my father?
NAWAB: Everyone in these lanes knew Iqbal. Most of us still owe him a ride.

## scene tutorial_fuel_food
bg: irani_cafe
music: cafe
place: Nimrah-style Irani Café
> Driver energy keeps your hands steady. Fuel keeps the Badshah alive. Both cost money.
IMRAN: Chai, Osmania biscuits, and a man with a plan. Perfect breakfast.
SAMEER: The plan is fares. Lots of fares.
IMRAN: Fares pay petrol, bhai. Races pay fees.
SAMEER: I'm not racing.
IMRAN: Your father raced.
SAMEER: That's why I'm not racing.

## scene ch1_intro
bg: charminar_night
music: race_tension
place: Chapter 1 – The Lanes
> Night. The Old City Runners gather under Charminar. Autos with neon wheels, scooters, one rusted Fiat.
PAPPU: Arre, the Badshah is back on the streets? I thought it was in a museum.
JAVED: Let him be, Pappu. (to Sameer) Your father used to park right there. Hood up, music on, beating all of us.
SAMEER: I'm here to earn, not to race.
JAVED: In these lanes, racing is earning. Beat my boys, then beat me. Win, and Rafiq's garage has friends in the Old City.
JAVED: (Dakhni) Kya bolte, aate kya? // So what do you say, are you in?
> Chapter goal: beat the five Old City Runners.

## scene ch1_javed_beaten
bg: charminar_night
music: victory_soft
place: Three laps around Charminar
JAVED: Hmm. You brake late, like him. Too late, sometimes.
SAMEER: You raced my father.
JAVED: Forty-one times. I won twice. Both times he let me.
JAVED: The night he died, he wasn't racing me. He was racing a rich boy from Banjara Hills. Red car. Foreign plates.
SAMEER: Who?
JAVED: Ask the hills. They remember who drove up from the lake that night.
> The Old City Runners salute with their horns. Tank Bund, Secunderabad, Golconda and Banjara Hills open up.

## scene golconda_story
bg: golconda_dusk
music: fort
place: Golconda Fort
> Story mission: Rafiq asks for a ride to Golconda. On the walls, a guide claps and the echo carries to the top.
RAFIQ: The kings built this so a clap at the gate reaches the top. A warning system. Sound travels faster than an army.
RAFIQ: Rumours travel faster than both. Vikram's people know you're asking about 2007.
SAMEER: Then tell me what happened.
RAFIQ: Win more. Then you'll be ready to hear it.

## scene ch2_intro
bg: cable_bridge_night
music: tech_pulse
place: Chapter 2 – Glass and Code
> Madhapur. LED lights pulse along the cable bridge over Durgam Cheruvu.
ANANYA: An Ambassador? In my city? Cute.
KIRAN: Telemetry says it weighs as much as a small temple.
SAMEER: It also weighs as much as your excuses after you lose.
ANANYA: The Syndicate races on data. You race on feelings. Let's see which one wins.
DEEPA: (on the phone) Sameer! Don't race Arjun in office hours, the traffic algorithm hates him.
> Chapter goal: beat the Madhapur Syndicate. Tuning matters here. Visit the garage for upgrades.

## scene ch2_ananya_beaten
bg: hitec_city_night
music: victory_soft
place: HITEC City
ANANYA: Fine. Feelings win. This time.
ANANYA: Free advice from a CEO: Rao Infra's tenders for the Old City were approved in one night. Nobody gets anything approved in one night.
DEEPA: I can find out who signed. Give me a week and a lot of filter coffee.
> HITEC City and Jubilee Hills open up.

## scene ch3_intro
bg: banjara_sunset
music: upscale
place: Chapter 3 – Sunset on the Hills
> Banjara Hills. Villas, cafés, cars worth more than the whole Old City lane.
ROHAN: Is this the taxi from the viral video? Can I get a selfie with it before you lose?
RAJA: Silence, Rohan. (to Sameer) I knew your father, boy. He drove my mother to hospital in the floods of '89. He wouldn't take a rupee.
RAJA: That is why I will not let you win easily.
> Chapter goal: beat the Banjara Elite.

## scene ch3_raja_beaten
bg: tank_bund_sunset
music: memory
place: Tank Bund at sunset
RAJA: The red coupe in 2007. It belonged to a friend's son. His name was Vikram.
SAMEER: Vikram Rao.
RAJA: He was nineteen. His father paid, and the file went to sleep. I am not proud of my silence.
RAJA: Beat the Outlaws in Jubilee Hills. Vikram owns them now. When they fall, he will come out himself.
> Gachibowli opens up.

## scene ch4_intro
bg: underground_garage
music: outlaws
place: Chapter 4 – Underground
> Jubilee Hills, below the street. A concrete garage, neon, smoke, the smell of burnt clutch.
SHERA: No rules down here. No police. No mercy.
BHAI: Taxi wala, Mr Rao sends his regards. He says go home. He says your garage has a weak roof.
SAMEER: Tell Mr Rao I'm parked right here.
> Chapter goal: beat the Jubilee Outlaws. Their races are rough. Reinforced bumpers help.

## scene ch4_garage_fire
bg: garage_night_fire
music: tense
place: Ustad Rafiq Motors, night
> Story beat. Smoke over the Old City. The garage roof is burning.
IMRAN: Everyone's out! Ustad is fine, only his moustache is angry.
RAFIQ: Tools burn. Hands don't. We work from Imran's place now.
AYESHA: Bhaiya, this is because of the races, isn't it?
SAMEER: It's because of 2007. The races are how it ends.
> The safe house is now the main base. Repairs cost more until the garage is rebuilt.

## scene ch4_mustafa_beaten
bg: golconda_night
music: victory_soft
place: Golconda Fort
BHAI: I just drive for money, taxi wala. Same as you.
SAMEER: Then tell me who paid for the fire.
BHAI: You know who. But proof? Proof lives in the Financial District, on the fortieth floor.
RANI: (stepping from the shadows) And I have the keys to the fortieth floor. I used to drive for him.

## scene ch5_intro
bg: gachibowli_stadium
music: circuit
place: Chapter 5 – Clean Lines
> Gachibowli. Wide roads, a stadium, real racing lines painted on the asphalt.
COACH: Street racers. Always fast, never clean. Here we race with respect.
CAPTAIN: Win my circuit and you'll be invited to the Legends. Lose, and go back to your meter.
NAIDU: (in the back seat) I reopened the 2007 file this morning. If you can make Vikram race you, in public, in front of the city... people talk when they lose.
> Chapter goal: beat the Gachibowli Circuit. Clean driving earns bonus street cred.

## scene ch5_captain_beaten
bg: financial_district_night
music: legend_rise
place: Financial District
CAPTAIN: Clean. Fast. Respectful. You're ready.
CAPTAIN: The Legends meet at the top of the city. Vikram Rao will be there. He always is.
DEEPA: I found it. The tender approvals were signed with the same pen that signed the 2007 hospital bills. Rao money.
> The Financial District opens up. Chapter 6 begins.

## scene ch6_intro
bg: fd_towers_night
music: legend
place: Chapter 6 – Legend
> The tallest towers in the city. A private launch party on a rooftop helipad. Vikram Rao steps out of the lift.
VIKRAM: Iqbal's son. You have his chin and his bad taste in cars.
SAMEER: You left him in the lake.
VIKRAM: I left a race. He chose to follow me. Every driver chooses.
VIKRAM: Beat my Legends and I will race you myself. Whole city. If you win, I drop the Old City project. If you lose, Rafiq signs.
SAMEER: Deal.
> Chapter goal: beat the Hyderabad Legends, then Vikram Rao.

## scene ch6_rafiq_ghost
bg: tank_bund_rain
music: memory
place: Rafiq's 2007 lap
RAFIQ: Before the end, you must beat one more driver. Me. The me of 2007.
RAFIQ: That night I was in the passenger seat. I told Iqbal to let Vikram go. He wouldn't.
RAFIQ: I've carried that for twenty-six years. Beat my old lap record and I'll put it down.
> A ghost car appears on the road: Rafiq's legendary lap, recorded in the old way, by memory.

## scene ch6_rafiq_beaten
bg: tank_bund_rain
music: theme_soft
place: Tank Bund
RAFIQ: (laughing through tears) Faster than me. Faster than him, maybe.
RAFIQ: Your father didn't follow Vikram that night. He was trying to stop him before he hit a family on the bund. He swerved for them.
SAMEER: He was a hero?
RAFIQ: He was a taxi driver. Same thing, on a good day.

## scene final_race_intro
bg: charminar_night_crowd
music: final
place: The whole city
> Every crew is here. Autos, scooters, supercars, buses with people on the roof. Inspector Naidu watches from a jeep.
VIKRAM: Charminar to the Outer Ring Road and back. No rules.
SAMEER: One rule. Nobody gets hurt.
VIKRAM: (smiling) You sound like him.
SAMEER: Good.

## scene ending
bg: charminar_dawn
music: ending
place: Dawn
> Sameer crosses the line under Charminar. The whole Old City erupts.
VIKRAM: (stepping out, shaking) I... I saw the family on the bund. I saw him swerve. I kept driving.
NAIDU: Say that again, Mr Rao. Slowly. For the recording.
> Rao Infra's Old City project is cancelled. Rafiq's garage is rebuilt, with a new sign: Iqbal & Rafiq Motors.
AYESHA: Fees paid. Bhaiya, you're on the front page.
SAMEER: Abba's car is on the front page. I'm just the driver.
IMRAN: Hyderabad Legend. Can I have your autograph? On this repair bill?
> Epilogue. Weeks later the Badshah climbs a quiet road into the Ananthagiri Hills.
> A small house among the trees. Rafiq on the porch, Ayesha with her textbooks, a kettle on.
SAMEER: Meter off.
> The city keeps going without him, for a while. The free roam continues. Rematches and new fares await.

## scene totalled_breakdown
bg: garage_day
music: garage
place: Towed to the garage
IMRAN: The Badshah came in on a tow truck, bhai. Again. I'm naming the truck after you.
RAFIQ: Engine is tired, not dead. Pay for parts, and drive like you have a sister.

## scene totalled_hospital
bg: hospital_ward
music: theme_soft
place: General hospital
AYESHA: Bhaiya! I'm studying to be a doctor, not to be YOUR doctor.
SAMEER: Just a scratch.
AYESHA: The bill says it's an expensive scratch.

## scene totalled_safehouse
bg: safehouse_night
music: tense
place: Imran's place
IMRAN: We lost them in the lanes. Car's hidden under the tarpaul. Lie low tonight.
SAMEER: And tomorrow?
IMRAN: Tomorrow we fix it and pretend this never happened. Standard Hyderabadi procedure.
