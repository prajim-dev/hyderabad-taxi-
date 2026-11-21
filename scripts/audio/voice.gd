class_name Voice
## Spoken lines through the device's own text-to-speech (free, nothing to
## download). Prefers Indian English voices so names and Hyderabadi phrases
## sound native, picks a female or male voice where the device has both, and
## shapes pitch and pace by age, so a college student, an office manager and a
## grandmother each sound like themselves.

static var _list := []
static var _scanned := false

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
	var pitch := 1.0
	var rate := 1.0
	if age < 25:
		pitch += 0.06
		rate += 0.06
	elif age >= 60:
		pitch -= 0.08
		rate -= 0.14
	elif age >= 45:
		pitch -= 0.04
		rate -= 0.05
	pitch += r.randf_range(-0.04, 0.04)
	return {"female": female, "age": age, "pitch": pitch, "rate": clampf(rate * mood_rate, 0.7, 1.4)}


## The voices worth using, best first: Indian English, then Hindi, then any English.
static func _voices() -> Array:
	if _scanned:
		return _list
	_scanned = true
	if not available():
		return _list
	var all: Array = DisplayServer.tts_get_voices()
	var rank := func(v: Dictionary) -> int:
		var lang := String(v.get("language", "")).to_lower().replace("_", "-")
		if lang.begins_with("en-in"):
			return 0
		if lang.begins_with("hi"):
			return 2
		if lang.begins_with("en"):
			return 1 if lang.begins_with("en-gb") else 3
		return 9
	for v in all:
		if rank.call(v) < 9:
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
		base *= 1.18 if p.female else 0.88
	return clampf(base, 0.5, 2.0)


static func speak(text: String, p: Dictionary, volume := 62) -> void:
	if not available() or not bool(Settings.data.get("voice", true)) or text.strip_edges() == "":
		return
	var v := pick(p)
	if v.is_empty():
		return
	var clean := text.replace("||", " ").replace("(", "").replace(")", "").replace("“", "").replace("”", "")
	DisplayServer.tts_speak(clean, v.id, volume, pitch_for(p, v.matched), float(p.rate), 0, true)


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
