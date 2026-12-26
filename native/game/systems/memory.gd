extends RefCounted
## One profile per household. Pending animation states are intentionally transient.
const SLOT := "user://household_v1.cfg"
const STORE_GROUP := "household"
var isolated := OS.get_cmdline_user_args().has("--qa") or OS.get_cmdline_args().has("--qa")

func defaults() -> Dictionary:
	return {
		"name":"小满", "coat":0, "trait":0, "fun":true, "likes":0, "visits":0,
		"trust":48., "play":63., "hunger":32., "sleep":21., "toilet":16.,
		"thirst":18., "food":1., "clears":0, "preferred_paw":-1,
		"journal":[], "days":0., "music":true, "quality":1, "hour":9.5,
		"familiarity":[0., 0., 0., 0.], "moments":{}, "profile_version":2,
		"places":[[0.,0.,0.],[0.,0.,0.],[0.,0.,0.],[0.,0.,0.]],
		"bond":12., "auto_feed":true, "feeder_slot":-2, "ask_after":0.,
		"play_seconds":0., "last_seen":0
	}

func read_profile() -> Dictionary:
	var data := defaults()
	if isolated:
		return data
	for path in [SLOT, SLOT+".bak"]:
		if not FileAccess.file_exists(path):
			continue
		var cfg := ConfigFile.new()
		if cfg.load(path) != OK or not cfg.has_section(STORE_GROUP):
			continue
		if not cfg.has_section_key(STORE_GROUP,"bond"):
			data.bond=clampf(12.+float(cfg.get_value(STORE_GROUP,"likes",0))*.8,12.,72.)
		for k in cfg.get_section_keys(STORE_GROUP):
			var value = cfg.get_value(STORE_GROUP,k)
			if data.has(k):
				match typeof(data[k]):
					TYPE_FLOAT, TYPE_INT:
						if typeof(value) not in [TYPE_INT,TYPE_FLOAT] or not is_finite(float(value)):
							continue
						value = type_convert(value,typeof(data[k]))
					_:
						if typeof(value) != typeof(data[k]):
							continue
			data[k] = value
		break
	data.coat = clampi(data.coat,0,8)
	data.trait = clampi(data.trait,0,2)
	data.food = clampf(data.food,0.,1.)
	data.bond = clampf(data.bond,0.,100.)
	data.profile_version=2
	if data.places.size()!=4:
		data.places=defaults().places
	for slot in range(4):
		if not data.places[slot] is Array or data.places[slot].size()!=3:
			data.places[slot]=[0.,0.,0.]
		for k in range(3):
			var v=data.places[slot][k]
			data.places[slot][k]=clampf(float(v),0.,1.) if typeof(v) in [TYPE_FLOAT,TYPE_INT] and is_finite(v) else 0.
	data.hour = fposmod(data.hour,24.)
	if data.name.strip_edges().is_empty():
		data.name = "小满"
	if data.preferred_paw not in [-1,1]:
		data.preferred_paw = -1
	if data.familiarity.size()!=4:
		data.familiarity = [0.,0.,0.,0.]
	for i in 4:
		data.familiarity[i] = clampf(float(data.familiarity[i]),0.,1.)
	# Time away softens acute needs rather than punishing the player for leaving.
	var away := maxf(0.,Time.get_unix_time_from_system()-float(data.last_seen))
	if data.last_seen>0:
		var rest := 1.-exp(-away/14400.)
		for key in ["hunger","sleep","thirst","play","toilet"]:
			var neutral = {"hunger":35.,"sleep":18.,"thirst":20.,"play":72.,"toilet":22.}
			data[key] = lerpf(float(data[key]),neutral[key],rest)
		# Food stock changes only on a successful bite, a manual refill or
		# a scheduled dispenser event, never simply by reloading the game.
	return data

func store(data: Dictionary) -> Error:
	if isolated:
		return OK
	data.last_seen = int(Time.get_unix_time_from_system())
	var cfg := ConfigFile.new()
	for key in data:
		cfg.set_value(STORE_GROUP,key,data[key])
	var path := ProjectSettings.globalize_path(SLOT)
	var err := cfg.save(path+".part")
	if err!=OK:
		return err
	if FileAccess.file_exists(path):
		err = DirAccess.copy_absolute(path,path+".bak")
		if err!=OK:
			return err
	return DirAccess.rename_absolute(path+".part",path)
