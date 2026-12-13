class_name Voice
## Spoken lines through the device's own text-to-speech (free, nothing to
## download). Prefers Indian English voices so names and Hyderabadi phrases
## sound native, picks a female or male voice where the device has both, and
## shapes pitch and pace by age, so a college student, an office manager and a
## grandmother each sound like themselves.

static var _list := []
static var _scanned := false
static var _scan_ms := 0
const QUALITY_HINTS := ["natural", "neural", "enhanced", "premium", "wavenet", "studio"]

# Voice names that tell their gender on common devices (Windows, Android, macOS).
const FEMALE_HINTS := ["female", "heera", "kalpana", "zira", "hazel", "susan", "veena", "lekha", "neerja", "swara", "aditi", "raveena", "samantha", "karen", "tessa", "-ena-", "-enc-", "-end-"]
const MALE_HINTS := ["male", "ravi", "hemant", "david", "mark", "george", "rishi", "prabhat", "madhur", "daniel", "alex", "-ahp-", "-enx-"]


static func available() -> bool:
	return DisplayServer.has_feature(DisplayServer.FEATURE_TEXT_TO_SPEECH)


## {female, age, pitch, rate}: how a person sounds. mood_rate speeds up a
## hurried person or slows a storyteller; seed adds a small personal wobble.
static func profile(female: bool, age: int, mood_rate := 1.0, seed := 0) -> Dictionary:
	var r := RandomNumberGenerator.new()
	r.seed = seed
	# small nudges only: big pitch and speed shifts are what make a device
	# voice sound robotic, so people differ by voice first and tone second
	var pitch := 1.0
	var rate := 0.96
	if age < 25:
		pitch += 0.03
		rate += 0.04
	elif age >= 60:
		pitch -= 0.04
		rate -= 0.08
	elif age >= 45:
		pitch -= 0.02
		rate -= 0.03
	pitch += r.randf_range(-0.02, 0.02)
	return {"female": female, "age": age, "pitch": pitch, "rate": clampf(rate * mood_rate, 0.82, 1.15)}


## The voices worth using, best first: Indian English, then Hindi, then any English.
static func _voices() -> Array:
	if _scanned:
		return _list
	if not available() or Time.get_ticks_msec() < _scan_ms:
		return _list
	_scan_ms = Time.get_ticks_msec() + 5000
	var all: Array = DisplayServer.tts_get_voices()
	if all.is_empty():
		return _list   # the voice engine may still be starting: ask again later
	_scanned = true
	# Indian English reads Hinglish best; within a language the neural or
	# "natural" voices (Windows Natural, Android enhanced) sound most human
	var rank := func(v: Dictionary) -> int:
		var lang := String(v.get("language", "")).to_lower().replace("_", "-")
		var base := 9
		if lang.begins_with("en-in"):
			base = 0
		elif lang.begins_with("en-gb"):
			base = 1
		elif lang.begins_with("hi"):
			base = 2
		elif lang.begins_with("en"):
			base = 3
		if base == 9:
			return 99
		var n := (String(v.get("name", "")) + " " + String(v.get("id", ""))).to_lower()
		var q := 0
		for h in QUALITY_HINTS:
			if h in n:
				q = -1
		return base * 10 + 5 + q
	for v in all:
		if rank.call(v) < 99:
			_list.append(v)
	_list.sort_custom(func(a, b): return rank.call(a) < rank.call(b))
	return _list


static func gender_of(v: Dictionary) -> int:
	var n := (String(v.get("name", "")) + " " + String(v.get("id", ""))).to_lower()
	for h in FEMALE_HINTS:
		if h in n:
			return 1
	for h in MALE_HINTS:
		if h in n:
			return -1
	return 0


## Pick the device voice for a profile. Returns {id, matched} where matched
## says the voice already has the right gender (so pitch needn't fake it).
static func pick(p: Dictionary) -> Dictionary:
	var vs := _voices()
	if vs.is_empty():
		return {}
	var best_lang := String(vs[0].get("language", "")).left(5)
	var want := 1 if p.female else -1
	for v in vs:
		if String(v.get("language", "")).left(5) == best_lang and gender_of(v) == want:
			return {"id": v.id, "matched": true}
	for v in vs:
		if gender_of(v) == want:
			return {"id": v.id, "matched": true}
	return {"id": vs[0].id, "matched": false}


## Final pitch for a profile: if no voice of the right gender exists, lift or
## drop the pitch so women and men still sound different.
static func pitch_for(p: Dictionary, matched: bool) -> float:
	var base: float = p.pitch
	if not matched:
		base *= 1.12 if p.female else 0.92
	return clampf(base, 0.5, 2.0)


## Lines are never cut off or stopped, on any device. Both the Windows voice
## (OneCore) and the Android voice answer "line finished" on their own thread
## while the game thread may be starting the next line, and the engine does
## not guard that hand-over. Cutting in (interrupt or tts_stop) right as a
## line ended froze the game window on Windows after a few minutes of bumps
## and shouts (music still playing), and can corrupt memory on Android. So a
## new line waits until the voice has been quiet for QUIET_MS; a line that
## comes sooner is not spoken (its subtitle still shows).
const QUIET_MS := 350
static var _busy := false
static var _quiet_since := 0
static var _poll_ms := 0


## Called every frame by Audio: notes when the device voice last went quiet.
static func tick() -> void:
	var now := Time.get_ticks_msec()
	if now - _poll_ms < 100 or not available():
		return
	_poll_ms = now
	var busy := DisplayServer.tts_is_speaking()
	if _busy and not busy:
		_quiet_since = now
	_busy = busy


static func ready_to_speak() -> bool:
	return not _busy and Time.get_ticks_msec() - _quiet_since >= QUIET_MS


## `story` is kept for callers; story and street lines follow the same rule.
static func speak(text: String, p: Dictionary, volume := 62, _story := false) -> void:
	if not available() or not bool(Settings.data.get("voice", true)) or text.strip_edges() == "":
		return
	if not ready_to_speak() or DisplayServer.tts_is_speaking():
		return
	var v := pick(p)
	if v.is_empty():
		return
	_busy = true
	_poll_ms = Time.get_ticks_msec()
	DisplayServer.tts_speak(speakable(text), v.id, volume, pitch_for(p, v.matched), float(p.rate), 0, false)


## Kept for callers: the current line simply ends by itself (see above).
static func stop() -> void:
	pass


## Text as a person would say it: rupees and units spelled out, initialisms
## spaced so they're read letter by letter, ellipses as pauses, no symbols.
static func speakable(text: String) -> String:
	var t := text.replace("||", ", ").replace("(", "").replace(")", "").replace("“", "").replace("”", "").replace("\"", "")
	t = t.replace("…", ", ").replace("...", ", ").replace(" · ", ", ").replace("—", ", ").replace(" - ", ", ")
	var re := RegEx.new()
	re.compile("₹\\s?([0-9][0-9,]*)")
	t = re.sub(t, "$1 rupees", true)
	t = t.replace("km/h", "kilometres an hour").replace("e-challan", "e challan")
	for ab in ["UPI", "RC", "GPS", "SI", "VIP", "IT", "TS"]:
		var w := RegEx.new()
		w.compile("\\b" + ab + "\\b")
		var spaced := ""
		for ch in ab:
			spaced += ch + " "
		t = w.sub(t, spaced.strip_edges(), true)
	var gaps := RegEx.new()
	gaps.compile(" +")
	t = gaps.sub(t.replace(" ,", ","), " ", true)
	var bang := RegEx.new()
	bang.compile("([!?]){2,}")
	t = bang.sub(t, "$1", true)
	return t.strip_edges()


## Sameer, the driver: a calm man of thirty.
static func sameer() -> Dictionary:
	return profile(false, 30, 0.98, 7)


## Story characters carry a tag like "female_young" or "male_old".
static func from_tag(tag: String, seed := 0) -> Dictionary:
	var female := tag.begins_with("female")
	var age := 26
	if tag.ends_with("_mid"):
		age = 42
	elif tag.ends_with("_old"):
		age = 66
	elif tag.ends_with("_child"):
		age = 11
	return profile(female, age, 1.0, seed)
