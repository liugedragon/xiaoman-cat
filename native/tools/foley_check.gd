extends SceneTree
func _initialize():
	verify.call_deferred()
func verify():
	var start=Time.get_ticks_msec()
	var f=load("res://fx/foley.gd").new()
	root.add_child(f)
	if "--bake-foley" in OS.get_cmdline_user_args():
		var res=Resource.new()
		for k in f.KEYS:
			res.set_meta(k,f._bank[k])
		assert(ResourceSaver.save(res,f.BAKE_FILE,ResourceSaver.FLAG_COMPRESS)==OK)
	print("Procedural Foley generation time in ms ",Time.get_ticks_msec()-start)
	var pcm=PackedByteArray()
	for k in f.KEYS:
		f.react(k)
		var snd:AudioStreamWAV=f._bank[k][0]
		assert(snd.data.size()>0)
		var peak=0.
		var rms=0.
		var n=snd.data.size()/2
		var data=snd.data
		for j in n:
			var level=data.decode_s16(2*j)/32768.
			peak=maxf(peak,absf(level))
			rms+=level*level
		print(k," peak dB ",linear_to_db(peak)," RMS dB ",linear_to_db(sqrt(rms/n)))
		var gap=PackedByteArray()
		gap.resize(16000)
		pcm.append_array(data)
		pcm.append_array(gap)
	var out=AudioStreamWAV.new()
	out.mix_rate=f.RATE
	out.format=AudioStreamWAV.FORMAT_16_BITS
	out.data=pcm
	assert(out.save_to_wav("E:/cat/native/checks/foley-montage.wav")==OK)
	for player in f._channels:
		player.stop()
		player.stream=null
	f.queue_free()
	await create_timer(.25).timeout
	quit()
