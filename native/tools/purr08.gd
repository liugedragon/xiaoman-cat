extends SceneTree
# Non-musical Foley, a slowly breathing train of irregular, damped air pulses.
# Generate once and load the PCM stream at runtime without an audio thread job.
func _initialize():
	if "--bake-purr" not in OS.get_cmdline_user_args():quit(1);return
	var rate=24000
	var count=rate*12
	var rng=RandomNumberGenerator.new()
	rng.seed=3701
	var pcm=PackedByteArray()
	pcm.resize(count*2)
	var hiss=0.
	var body=0.
	var slow=0.
	var wander=0.
	var strength=1.
	var phase=0.
	var peak=0.
	var energy=0.
	for i in count:
		var t=i/float(rate)
		var breath=sin(TAU*5.*t/12.+.146*sin(TAU*t/6.))
		var puff=.33+.67*pow(absf(breath),.61)
		var noise=rng.randf_range(-1.,1.)
		hiss+=.16*(noise-hiss)
		body+=.048*(hiss-body)
		slow+=.018*(body-slow)
		phase+=(24.75+2.21*breath+.57*sin(t*2.54)+wander)/rate
		if phase>=1.:
			phase-=1.
			wander=rng.randf_range(-.71,.71)
			strength=rng.randf_range(.76,1.)
		var burst=exp(-phase*5.7)
		var pulse=burst*(sin(phase*TAU*3.94)*.48+sin(phase*TAU*6.34)*.157)
		var air=(body-slow)*(.92+.6*burst)+.18*(hiss-body)
		var val=(pulse*strength+air)*puff*(.91+.076*breath)
		val*=smoothstep(.0,.036,minf(t,12.-t))
		val=clampf(val,-.96,.96)
		pcm.encode_s16(2*i,roundi(val*32767.))
		energy+=val*val
		peak=maxf(peak,absf(val))
	var sample=AudioStreamWAV.new()
	sample.data=pcm
	sample.mix_rate=rate
	sample.format=AudioStreamWAV.FORMAT_16_BITS
	sample.loop_mode=AudioStreamWAV.LOOP_FORWARD
	sample.loop_end=count
	print("Purr RMS ",sqrt(energy/count)," peak ",peak)
	quit(ResourceSaver.save(sample,"res://fx/soft_purr.res",ResourceSaver.FLAG_COMPRESS))
