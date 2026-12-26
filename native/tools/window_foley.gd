extends SceneTree
func _initialize():
	run.call_deferred()

func run():
	var snd=load("res://fx/foley.gd").new()
	var at=Time.get_ticks_msec()
	root.add_child(snd)
	print("Loaded: ", Time.get_ticks_msec()-at," ms")
	assert(snd._bank.size()==snd.KEYS.size())
	if "--bake-foley" in OS.get_cmdline_user_args():
		var bank=Resource.new()
		for key in snd.KEYS:bank.set_meta(key,snd._bank[key])
		assert(ResourceSaver.save(bank,snd.BAKE_FILE,ResourceSaver.FLAG_COMPRESS)==OK)
	var joined=PackedByteArray()
	var gap=PackedByteArray()
	gap.resize(roundi(.198*snd.RATE)*2)
	var channels=snd._bank["rain"][0].data
	var mix=PackedFloat32Array()
	mix.resize(snd.RATE*2)
	for k in snd.KEYS:
		if k=="rain":continue
		for v in snd._bank[k].size():
			var data=snd._bank[k][v].data
			var n=data.size()/2
			var rms=0.
			var peak=0.
			for i in n:
				var sample=data.decode_s16(i*2)/32768.
				assert(absf(sample)<.993)
				if v==0:mix[i]+=sample
				peak=maxf(absf(sample),peak)
				rms+=sample*sample
			assert(rms>0.)
			if k not in ["land","bird","chirrup"]:continue
			print(k," ",v," peak=",snappedf(linear_to_db(peak),.1)," RMS=",snappedf(linear_to_db(sqrt(rms/n)),.1))
			joined.append_array(data)
			joined.append_array(gap)
		snd.react(k)
	var high=.0
	for j in mix.size():
		for k in 2:
			high=maxf(high,absf(mix[j]+channels.decode_s16(4*j+k*2)/32768.))
	print("All categories layered peak: ",snappedf(linear_to_db(high),.1))
	assert(high<.98)
	var w=AudioStreamWAV.new()
	w.mix_rate=snd.RATE
	w.format=AudioStreamWAV.FORMAT_16_BITS
	w.data=joined
	assert(w.save_to_wav("E:/cat/native/checks/window-audition.wav")==OK)
	snd.queue_free()
	await create_timer(.45).timeout
	quit()
