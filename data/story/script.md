# Hyderabad Taxi – From Driver to Legend
## Story script

A Q Dynamics game. This file is both the readable script and the data the game plays.
The game reads every `## scene <id>` block below. Inside a block:

- `bg:` is the painted backdrop, `music:` the cue, `place:` the caption.
- `> text` is narration or a stage direction, shown as a caption.
- `NAME: text` is a spoken line. Names map to characters in `data/story/story.json`.
- `NAME [mood]: text` also sets the face: smile, laugh, sad, angry, worried or surprised. Without a tag, a stage direction such as `(laughing)` sets it.
- Keep lines short and everyday: mostly English, with the Hyderabadi words people really use (bhai, miyan, nakko, hau, kya bolte, ek dum).
- `(Dakhni)`, `(Telugu)` and `(Hindi)` lines are shown with an English subtitle after ` // `.

Keep the scene ids stable. `data/story/story.json` decides when each scene plays.

---

## The people

- **Sameer Khan** (24). Taxi driver from the Old City. Quiet, stubborn, funny when he forgets to be serious. Drives his late father's Ambassador-style cab, the *Badshah*.
- **Ayesha Khan** (19). His sister, born five months after the crash, a first-year medical student at Osmania. The only person who can make him slow down.
- **Ustad Rafiq** (63). Mechanic, mentor, once the fastest driver in the twin cities. Runs Ustad Rafiq Motors in a lane behind Charminar.
- **Imran** (25). Sameer's best friend and Rafiq's apprentice. Talks too much, fixes anything. His flat is the safe house. Dreams of his own workshop.
- **Iqbal Khan** (late). Sameer's father. A taxi driver and street racer who died in a crash in 2007 on the old Tank Bund road.
- **Vikram Rao** (39). Property tycoon, Rao Infra. Buying up the Old City lane by lane. In 2007 he was a young racer with rich friends. He still dreams of the lake.
- **Javed 'Ustaad' Pasha** (58). Leader of the Old City Runners. Raced Iqbal and lost, many times.
- **Inspector Naidu** (50). A policeman who rides Sameer's taxi off duty. In 2007 he was the young constable who wrote the first report, and was told to rewrite it.
- **Nawab Saab** (80). Retired Urdu poet, a regular passenger, who knew Iqbal.
- **Deepa** (28). Programmer at HITEC City from Vijayawada, a regular who keeps missing her shuttle.
- **Pappu** (24). Old City Runner. Lost every race to Sameer when they were kids and never got over it.
- **Rani Begum** (52). Once a getaway driver. Now drives for nobody.

---

## scene prologue_1998
bg: rain_night_tankbund
music: memory
place: Tank Bund Road, 2007
> Monsoon, 2007. Rain on the Hussain Sagar. Two cars side by side under the old street lamps.
> One is a black-and-yellow Ambassador. The other is a red imported coupe.
IQBAL [smile]: Rafiq, win tonight and the garage loan is paid. New school bags for the kids.
RAFIQ [worried]: And if you lose?
IQBAL [laugh]: (Dakhni) Haarne ka sawaal nakko, miyan. // Don't even talk about losing, my friend.
> The flag drops. The coupe swerves into the Ambassador at the Buddha statue bend.
> Headlights. Water. Silence.
> A young man in the red coupe looks back once, then drives away.

## scene prologue_today
bg: old_city_dawn
music: theme_soft
place: Old City, today
> Nineteen years later. The azaan rises over Charminar. Pigeons lift off the minarets.
AYESHA [worried]: Bhaiya, the fee notice came again. Two lakh, by end of term.
SAMEER: I'll arrange it.
AYESHA: You said that last month also.
SAMEER [smile]: Last month I had no plan.
AYESHA: And now?
SAMEER [smile]: Now I have Abba's car and a full tank. Mostly full. Half.
AYESHA [laugh]: (Hindi) Bas, gaadi dheere chalana. // Just drive slowly, okay.
> She leaves for college. Sameer pats the dashboard, where his father's old photo is taped.

## scene rafiq_garage_intro
bg: garage_day
music: garage
place: Ustad Rafiq Motors
RAFIQ: Your father's car still pulls left. Like him. Always towards trouble.
SAMEER: Can you fix it?
RAFIQ [smile]: Cars I can fix. Trouble is your department.
> A black SUV stops outside. Men in white shirts nail a notice on the garage door.
IMRAN [worried]: Ustad... Rao Infra. "Heritage zone redevelopment." They're buying the whole lane.
RAFIQ [angry]: Let them buy. I'm not selling.
SAMEER: Vikram Rao. His face is on every hoarding in the city.
RAFIQ [sad]: (quietly) Every hoarding. And one old file at the police station.
> Rafiq turns back to the engine before Sameer can ask.
RAFIQ: Go. Earn. Fill the tank before worry fills your head. Then take a fare.

## scene tutorial_first_fare
bg: old_city_street
music: theme_soft
place: First fare
> A hand waves from the kerb near Gulzar Houz.
SAMEER [smile]: Meter down. Where to, chacha?
NAWAB: Mecca Masjid, beta. Slowly. My poems bruise easily.
NAWAB [smile]: You drive like Iqbal. Same lean on the corners.
SAMEER [surprised]: You knew my father?
NAWAB: Everyone in these lanes knew Iqbal. Half of us still owe him a ride.

## scene tutorial_fuel_food
bg: irani_cafe
music: cafe
place: Irani café
> Driver energy keeps your hands steady. Fuel keeps the Badshah alive. Both cost money.
IMRAN [laugh]: Chai, Osmania biscuits and a man with a plan. Perfect breakfast.
SAMEER: The plan is fares. Lots of fares.
IMRAN: Fares pay for petrol, bhai. Races pay the fees.
SAMEER: I'm not racing.
IMRAN: Your father raced.
SAMEER [sad]: That's why I'm not racing.

## scene ch1_intro
bg: charminar_night
music: race_tension
place: Chapter 1 – The Lanes
> Night. The Old City Runners gather under Charminar. Autos with neon wheels, scooters, one rusted Fiat.
PAPPU [laugh]: Arre, the Badshah is back on the road? I thought it went to a museum.
JAVED: Chhod, Pappu. (to Sameer) Your father parked right there. Bonnet up, music on, beating all of us.
SAMEER: I'm here to earn, not to race.
JAVED [smile]: In these lanes, racing is earning. Beat my boys, then beat me. Win, and Rafiq's garage has friends.
JAVED: (Dakhni) Kya bolte, aate kya? // So, are you in?
> Chapter goal: beat the five Old City Runners.

## scene pappu_chai
bg: old_city_night
music: cafe
place: A chai stall behind Charminar
> After the race. Pappu pays for two chais without being asked.
PAPPU [sad]: Fourteen years I waited to beat you. Still waiting.
SAMEER [smile]: You were close today.
PAPPU: Close doesn't pay my sister's wedding, bhai.
SAMEER: When is it?
PAPPU: Next month. Dad drives an auto, I drive an auto. Racing is the only thing I'm better at than him.
SAMEER: Then race. Just don't race the wedding car.
PAPPU [laugh]: (Dakhni) Hau, hau. Tum bhi aana. // Yes, yes. You come too.

## scene imran_rooftop
bg: rooftop_dusk
music: theme_soft
place: Imran's rooftop, Kite season
> Kites over the Old City. Imran flies one with a broken spool.
IMRAN [smile]: One day I'll have my own shop. Electric conversions. Old Ambassadors, new batteries.
SAMEER: You hate electric cars.
IMRAN: I hate being poor more.
IMRAN [sad]: My father left when I was nine. Ustad gave me a spanner instead of asking questions.
SAMEER: He did the same to me.
IMRAN [laugh]: So we're brothers. You owe me a battery.
> The kite string snaps. The kite drifts off towards Charminar. Neither of them chases it.

## scene ch1_javed_beaten
bg: charminar_night
music: victory_soft
place: Three laps around Charminar
JAVED: Hmm. You brake late, like him. Too late, sometimes.
SAMEER: You raced my father.
JAVED [smile]: Forty-one times. I won twice. Both times he let me.
JAVED [sad]: The night he died, he wasn't racing me. He was racing a rich boy from Banjara Hills. Red car. Foreign plates.
SAMEER [angry]: Who?
JAVED: Ask the hills. They remember who drove up from the lake that night.
> The Old City Runners salute with their horns. Tank Bund, Secunderabad, Golconda and Banjara Hills open up.

## scene golconda_story
bg: golconda_dusk
music: fort
place: Golconda Fort
> Rafiq asks for a ride to Golconda. On the walls, a guide claps and the echo carries to the top.
RAFIQ: The kings built it so a clap at the gate reaches the top. A warning. Sound travels faster than an army.
RAFIQ [worried]: Rumours travel faster than both. Vikram's people know you're asking about 2007.
SAMEER: Then tell me what happened.
RAFIQ [sad]: Win more. Then you'll be ready to hear it.

## scene ch2_intro
bg: cable_bridge_night
music: tech_pulse
place: Chapter 2 – Glass and Code
> Madhapur. LED lights pulse along the cable bridge over Durgam Cheruvu.
ANANYA [smile]: An Ambassador? In my city? Cute.
KIRAN [laugh]: Telemetry says it weighs as much as a small temple.
SAMEER [smile]: Same as your excuses after you lose.
ANANYA: We race on data. You race on feelings. Let's see.
DEEPA: (on the phone) Sameer! Don't race them in office hours, the traffic app hates them.
> Chapter goal: beat the Madhapur Syndicate. Tuning matters here. Visit the garage for upgrades.

## scene deepa_shuttle
bg: hitec_city_day
music: tech_pulse
place: Cyber Towers
> Deepa makes her meeting with two minutes to spare. She doesn't get out.
DEEPA [smile]: Two minutes early. My manager will think I'm a new person.
DEEPA [sad]: Amma called again. "Come back to Vijayawada, find a nice boy, why this big city."
SAMEER: What did you say?
DEEPA: That this city is a nice boy. Bad at time, good at biryani.
DEEPA [smile]: You know why I always take your taxi? You never ask me when I'm getting married.
SAMEER [laugh]: I only ask where you're going.
DEEPA: Good question. Still working on the answer.

## scene ch2_ananya_beaten
bg: hitec_city_night
music: victory_soft
place: HITEC City
ANANYA [surprised]: Fine. Feelings win. This time.
ANANYA: Free advice from a CEO. Rao Infra's Old City tenders were approved in one night. Nothing gets approved in one night.
DEEPA [smile]: I can find out who signed. Give me a week and a lot of filter coffee.
> HITEC City and Jubilee Hills open up.

## scene ayesha_shift
bg: hospital_night
music: theme_soft
place: Osmania General, night shift
> Sameer brings dinner. Ayesha eats standing up, still in her coat.
AYESHA [sad]: A bike crash came in tonight. Twenty years old. Racing on the flyover.
SAMEER: Is he okay?
AYESHA: He'll walk. His mother won't stop crying.
AYESHA [worried]: Bhaiya, I read Abba's logbook. The pages you keep finding.
SAMEER: I didn't want you to...
AYESHA: He wrote about me. Before I was born. "If it's a girl, she'll be smarter than both of us."
SAMEER [smile]: He was right.
AYESHA [smile]: Obviously. Now go. And drive like you have a sister.

## scene nawab_poem
bg: tank_bund_dusk
music: memory
place: Tank Bund, evening
> Nawab Saab asks to stop by the lake. He doesn't get out. He just looks.
NAWAB: My wife's last ride was in your father's taxi. To the hospital, in the '96 rains.
NAWAB [sad]: The streets were rivers. He drove through them like they owed him money.
SAMEER: I never knew.
NAWAB [smile]: He never told anyone. That kind of man.
NAWAB: (Urdu) Sheher badal gaya, par raaste wahi hain. // The city has changed, but the roads are the same.
NAWAB [smile]: Drive on, beta. Meter running is the best poem I know.

## scene ch3_intro
bg: banjara_sunset
music: upscale
place: Chapter 3 – Sunset on the Hills
> Banjara Hills. Villas, cafés, cars that cost more than the whole Old City lane.
ROHAN [laugh]: Is this the taxi from the viral reel? Selfie before you lose?
RAJA [angry]: Quiet, Rohan. (to Sameer) I knew your father, boy. He drove my mother to hospital in the '89 floods. Didn't take a rupee.
RAJA: That is why I won't let you win easily.
> Chapter goal: beat the Banjara Elite.

## scene ch3_raja_beaten
bg: tank_bund_sunset
music: memory
place: Tank Bund at sunset
RAJA [sad]: The red coupe in 2007. It belonged to a friend's son. His name was Vikram.
SAMEER [angry]: Vikram Rao.
RAJA [sad]: He was nineteen. His father paid, and the file went to sleep. I'm not proud of my silence.
RAJA: Beat the Outlaws in Jubilee Hills. Vikram owns them now. When they fall, he'll come out himself.
> Gachibowli opens up.

## scene ch4_intro
bg: underground_garage
music: outlaws
place: Chapter 4 – Underground
> Jubilee Hills, below the street. Concrete, neon, smoke, the smell of burnt clutch.
SHERA [angry]: No rules down here. No police. No mercy.
BHAI [smile]: Taxi wala, Mr Rao sends regards. He says go home. He says your garage has a weak roof.
SAMEER [angry]: Tell Mr Rao I'm parked right here.
> Chapter goal: beat the Jubilee Outlaws. Their races are rough. Reinforced bumpers help.

## scene ch4_garage_fire
bg: garage_night_fire
music: tense
place: Ustad Rafiq Motors, night
> Smoke over the Old City. The garage roof is burning.
IMRAN [worried]: Everyone's out! Ustad is fine, only his moustache is angry.
RAFIQ: Tools burn. Hands don't. We work from Imran's place now.
AYESHA [worried]: Bhaiya, this is because of the races, na?
SAMEER [angry]: It's because of 2007. The races are how it ends.
> The safe house is now the main base. Repairs cost more until the garage is rebuilt.

## scene rafiq_photo
bg: safehouse_night
music: memory
place: Imran's place, after the fire
> Rafiq sorts through a tin box the fire didn't reach. Old photos, curled at the edges.
RAFIQ [smile]: Look. Your father and me, 1991. Same car. More hair.
SAMEER [laugh]: You had a moustache like a broom.
RAFIQ [smile]: Still do. It survived the fire, so it survives you.
RAFIQ [sad]: He wanted to open a garage with me. Iqbal and Rafiq Motors. He even painted the board.
SAMEER: Where is it?
RAFIQ [sad]: Burnt tonight. Twenty years in the back room, and tonight it burns.
SAMEER: Then we paint a new one.

## scene ch4_mustafa_beaten
bg: golconda_night
music: victory_soft
place: Golconda Fort
BHAI: I just drive for money, taxi wala. Same as you.
SAMEER [angry]: Then tell me who paid for the fire.
BHAI: You know who. But proof? Proof lives in the Financial District. Fortieth floor.
RANI [smile]: (stepping out of the shadows) And I have the keys to the fortieth floor. I used to drive for him.

## scene rani_road
bg: orr_night
music: outlaws
place: Outer Ring Road, 2 AM
> Rani asks to ride along. She sits in front, window down, hair everywhere.
RANI: I drove getaway cars for twelve years. Never caught. Not once.
SAMEER: Why did you stop?
RANI [sad]: One night a kid stepped onto the road. I braked. The men in the back didn't forgive me.
RANI: I lost the job. Kept the kid's face. Fair trade.
RANI [smile]: Your father would've braked too. That's why Vikram hates you both.
SAMEER: You knew him?
RANI [smile]: Everyone fast in this city knew him. Some of us wanted to be him.

## scene ch5_intro
bg: gachibowli_stadium
music: circuit
place: Chapter 5 – Clean Lines
> Gachibowli. Wide roads, a stadium, real racing lines painted on the asphalt.
COACH: Street racers. Always fast, never clean. Here we race with respect.
CAPTAIN: Win my circuit and the Legends will call you. Lose, and go back to your meter.
NAIDU [worried]: (in the back seat) I reopened the 2007 file this morning. Make Vikram race you, in public. People talk when they lose.
> Chapter goal: beat the Gachibowli Circuit. Clean driving earns bonus street cred.

## scene naidu_bend
bg: tank_bund_night
music: memory
place: The Buddha statue bend
> Naidu gets out at the bend. For a long time he says nothing. The lake slaps against the stones.
NAIDU [sad]: I was twenty-eight. A constable. First one here that night.
NAIDU: I wrote what I saw. Two cars. One swerved for a family on the footpath. One drove away.
SAMEER [surprised]: Then why...
NAIDU [angry]: My inspector tore it up. Told me to write "driver lost control in rain." I wrote it.
NAIDU [sad]: Nineteen years I've signed my name under that lie.
NAIDU: The family on the footpath. A man, his wife and a baby girl. They're alive because of your father.
SAMEER: Do they know?
NAIDU: Not yet. When this is done, we'll tell them together.

## scene ch5_captain_beaten
bg: financial_district_night
music: legend_rise
place: Financial District
CAPTAIN [smile]: Clean. Fast. Respectful. You're ready.
CAPTAIN: The Legends meet at the top of the city. Vikram Rao will be there. He always is.
DEEPA [surprised]: I found it. The tender approvals were signed by the same man who paid the 2007 hospital bills. Rao money.
> The Financial District opens up. Chapter 6 begins.

## scene vikram_call
bg: fd_towers_night
music: tense
place: A call from an unknown number
> The phone rings. A calm voice, the sound of a big empty office behind it.
VIKRAM: You're good. Better than my drivers. Better than my lawyers, almost.
SAMEER [angry]: What do you want?
VIKRAM: To make you an offer. Your sister's fees, Rafiq's new garage, a car that isn't held together with prayer.
SAMEER: And?
VIKRAM [sad]: And you stop. Some nights I still hear rain on a roof that isn't there. I'd like that to stop too.
SAMEER: Then tell the truth.
VIKRAM [angry]: Truth is for people who can afford to lose. I'll see you at the top.

## scene ch6_intro
bg: fd_towers_night
music: legend
place: Chapter 6 – Legend
> The tallest towers in the city. A private party on a rooftop helipad. Vikram Rao steps out of the lift.
VIKRAM [smile]: Iqbal's son. You have his chin and his bad taste in cars.
SAMEER [angry]: You left him in the lake.
VIKRAM: I left a race. He chose to follow. Every driver chooses.
VIKRAM: Beat my Legends and I'll race you myself. Whole city. You win, I drop the Old City project. You lose, Rafiq signs.
SAMEER: Deal.
> Chapter goal: beat the Hyderabad Legends, then Vikram Rao.

## scene ch6_rafiq_ghost
bg: tank_bund_rain
music: memory
place: Rafiq's 2007 lap
RAFIQ: Before the end, you must beat one more driver. Me. The me of 2007.
RAFIQ [sad]: That night I was in the passenger seat. I told Iqbal to let Vikram go. He didn't listen.
RAFIQ [sad]: Nineteen years I've carried that. Beat my old lap and I'll put it down.
> A ghost car appears on the road: Rafiq's legendary lap, recorded the old way, from memory.

## scene ch6_rafiq_beaten
bg: tank_bund_rain
music: theme_soft
place: Tank Bund
RAFIQ [laugh]: (laughing through tears) Faster than me. Faster than him, maybe.
RAFIQ [sad]: Your father didn't follow Vikram that night. He was trying to stop him before he hit a family on the bund. He swerved for them.
SAMEER [surprised]: He was a hero?
RAFIQ [smile]: He was a taxi driver. Same thing, on a good day.

## scene final_race_intro
bg: charminar_night_crowd
music: final
place: The whole city
> Every crew is here. Autos, scooters, supercars, buses with people on the roof. Inspector Naidu watches from a jeep.
VIKRAM: Charminar to the Outer Ring Road and back. No rules.
SAMEER: One rule. Nobody gets hurt.
VIKRAM [smile]: You sound like him.
SAMEER [smile]: Good.

## scene ending
bg: charminar_dawn
music: ending
place: Dawn
> Sameer crosses the line under Charminar. The whole Old City erupts.
VIKRAM [worried]: (stepping out, shaking) I... I saw the family on the bund. I saw him swerve. I kept driving.
NAIDU: Say that again, Mr Rao. Slowly. For the recording.
> Rao Infra's Old City project is cancelled. Rafiq's garage is rebuilt, with a new board: Iqbal & Rafiq Motors.
AYESHA [laugh]: Fees paid. Bhaiya, you're on the front page!
SAMEER [smile]: Abba's car is on the front page. I'm just the driver.
IMRAN [laugh]: Hyderabad Legend. Autograph, please? On this repair bill?
> Weeks later, a small family knocks on the garage door: a man, his wife, and a girl of nineteen. They've brought sweets.
> Later still, the Badshah climbs a quiet road into the Ananthagiri Hills. Rafiq on the porch, Ayesha with her books, a kettle on.
SAMEER [smile]: Meter off.
> The city keeps going without him, for a while. Free roam continues. Rematches and new fares are waiting.

## scene totalled_breakdown
bg: garage_day
music: garage
place: Towed to the garage
IMRAN [laugh]: The Badshah came in on a tow truck, bhai. Again. I'm naming the truck after you.
RAFIQ: Engine is tired, not dead. Pay for parts, and drive like you have a sister.

## scene totalled_hospital
bg: hospital_ward
music: theme_soft
place: General hospital
AYESHA [angry]: Bhaiya! I'm studying to be a doctor, not YOUR doctor.
SAMEER [smile]: Just a scratch.
AYESHA: The bill says it's an expensive scratch.

## scene totalled_safehouse
bg: safehouse_night
music: tense
place: Imran's place
IMRAN [worried]: We lost them in the lanes. Car's under the tarpaulin. Lie low tonight.
SAMEER: And tomorrow?
IMRAN [smile]: Tomorrow we fix it and pretend nothing happened. Standard Hyderabadi procedure.
