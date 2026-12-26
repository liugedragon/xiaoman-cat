extends Node
## Procedural, non-musical object Foley. Short damped resonances and filtered
## transient noise are baked once into foley.res. No runtime synthesis on a normal start.

const RATE=32000
const KEYS=["step","ball","food","nibble","drink","splash","sand","hiss","paper","lick","peel","swish","catch_lure","rain","bird","land","chirrup"]
const SEC=[.136,.188,.715,.209,.211,.385,.32,.81,.187,.168,.295,.244,.298,14.,.274,.352,.399]
const DB=[-26.,-19.,-12.,-21.,-21.,-15.,-17.,-16.,-17.,-22.,-16.,-21.,-16.,-18.5,-25.,-18.,-22.5]
const BAKE_FILE="res://fx/foley.res"
var _bank:Dictionary={}
var _channels:Array[AudioStreamPlayer]=[]
var _rng:=RandomNumberGenerator.new()
var _pointer:=0
var _last:Dictionary={}

# Window rain remains on a separate voice. All gain changes start at the
# current envelope value, including a reversal during a toggle or a mute.
var _rain_player=AudioStreamPlayer.new()
var _wet=0.
var _target=0.

func set_rain(active:bool):
	_target=1. if active else 0.
	if not is_node_ready():return
	if active and not _rain_player.playing:
		_rain_player.volume_db=-80.
		_rain_player.play()
	set_process(_target!=_wet)

func _process(delta:float):
	_wet=move_toward(_wet,_target,delta/(.93 if _target>_wet else .51))
	var gain=_wet*_wet*(3.-2.*_wet)
	_rain_player.volume_db=linear_to_db(maxf(.0001,gain))
	if _wet==_target:
		if _wet==0.:_rain_player.stop()
		set_process(false)

# Steady rain through a closed pane. A shared signal models the garden;
# separate channels add independent droplets on the sill and window glass.
func _rain_bed(p:PackedFloat32Array,wet:float):
	var low=0.
	var soft=0.
	var rumble=0.
	var air=0.
	var wind=.94
	var step=0.
	for k in p.size():
		if k%16000==0:
			step=(_f(.77,1.22)-wind)/16000.
		wind+=step
		var noise=_f(-1.,1.)
		soft+=.314*(noise-soft)
		low+=.100*(soft-low)
		rumble+=.016*(low-rumble)
		air+=.646*(noise-air)
		p[k]=wet*wind*(.089*(air-soft)+.363*(soft-low)+.68*(low-rumble))
	for i in int(49.*p.size()/RATE):
		var time=_f(.0,p.size()/float(RATE)-.011)
		var strength=wet*_f(.021,.205)
		_rustle(p,time,.0011,_f(.0024,.008),_f(510.,1560.),_f(3070.,8670.),strength)
	for i in int(9.*p.size()/RATE):
		var time=_f(.002,p.size()/float(RATE)-.015)
		var strength=wet*pow(_rng.randf(),2.1)
		var frequency=_f(427.,1876.)
		_rustle(p,time,.00088,.0065,295.,5310.,strength*.70)
		_ring(p,time,frequency,_f(1200.,7000.),.0037,.225*strength)
		_ring(p,time+.003,frequency*.614,_f(-310.,890.),.0083,.123*strength)
		_rustle(p,time+.006,.0013,.021,300.,1830.,strength*.22)
	# Sparse close impacts on the hollow sill. Their envelope is longer and
	# darker than the thin glass clicks so the player can hear two distances.
	for k in int(1.46*p.size()/RATE):
		var onset=_f(.04,p.size()/float(RATE)-.06)
		var force=wet*_f(.39,.91)
		var pitch=_f(234.,462.)
		_ring(p,onset,pitch,-1330.,.010,.38*force)
		_ring(p,onset+.0009,pitch*2.63,1640.,.0046,.167*force)
		_rustle(p,onset,.00091,.0075,330.,2800.,.52*force)
		_rustle(p,onset+.009,.00091,.0126,1160.,8600.,.29*force)

func _make_rain()->AudioStreamWAV:
	var n=14*RATE
	var overlap=RATE
	var common=PackedFloat32Array()
	var two=PackedFloat32Array()
	var layer=PackedFloat32Array()
	common.resize(n+overlap)
	two.resize(n*2)
	layer.resize(n+overlap)
	_rain_bed(common,.75)
	var peak=.0001
	for k in 2:
		_rain_bed(layer,.645)
		for j in n:
			var y=layer[j]+common[j]
			if j<overlap:
				var angle=j*PI*.5/overlap
				y=sin(angle)*y+cos(angle)*(layer[j+n]+common[j+n])
			two[j*2+k]=y
			peak=maxf(peak,absf(y))
	var bytes=PackedByteArray()
	bytes.resize(n*4)
	var norm=32760.*db_to_linear(-18.5)/peak
	for k in n*2:bytes.encode_s16(2*k,roundi(two[k]*norm))
	var snd=AudioStreamWAV.new()
	snd.format=AudioStreamWAV.FORMAT_16_BITS
	snd.mix_rate=RATE
	snd.stereo=true
	snd.data=bytes
	snd.loop_mode=AudioStreamWAV.LOOP_FORWARD
	snd.loop_begin=0
	snd.loop_end=n
	return snd

func _ready():
	_rng.seed=7488
	if ResourceLoader.exists(BAKE_FILE) and not "--bake-foley" in OS.get_cmdline_user_args():
		var resource=load(BAKE_FILE)
		for key in KEYS:
			if resource.has_meta(key):_bank[key]=resource.get_meta(key)
	if _bank.size()!=KEYS.size(): _generate()
	add_child(_rain_player)
	_rain_player.stream=_bank["rain"][0]
	_rain_player.volume_db=-80.
	set_process(_target>0.)
	if _target>0.:_rain_player.play()
	for k in 10:
		var voice=AudioStreamPlayer.new()
		add_child(voice)
		_channels.append(voice)

func _exit_tree():
	for voice in _channels:
		if is_instance_valid(voice):
			voice.stop()
			voice.stream=null
	if is_instance_valid(_rain_player):
		_rain_player.stop()
		_rain_player.stream=null

func _generate():
	for key in KEYS.size():
		if KEYS[key]=="rain":
			_bank["rain"]=[_make_rain()]
			continue
		_bank[KEYS[key]]=[]
		for i in (1 if key in [2,7] else 3):
			var pcm:=PackedFloat32Array()
			pcm.resize(ceili(SEC[key]*RATE))
			_synthesize(KEYS[key],pcm)
			_bank[KEYS[key]].append(_pack(pcm,db_to_linear(DB[key])))

func _f(a:float,b:float) -> float:
	return _rng.randf_range(a,b)

## A short attack and a series of non-harmonic, exponentially damped modes.
func _ring(p:PackedFloat32Array,start:float,hz:float,drift:float,decay:float,gain:float):
	var phase=0.
	var start_i=roundi(start*RATE)
	var level=gain
	var loss=exp(-1./(decay*RATE))
	for i in mini(p.size()-start_i,ceili(decay*RATE*7.)):
		var t=i/float(RATE)
		phase+=TAU*(hz+drift*t)/RATE
		p[i+start_i]+=sin(phase)*level*minf(1.,i*.12)
		level*=loss

## Broadband excitation through two one-pole filters. Attack and decay model
## contact time independently from the sound's upper and lower cutoffs.
func _rustle(p:PackedFloat32Array,start:float,attack:float,decay:float,lo:float,hi:float,amt:float):
	var start_i=roundi(start*RATE)
	var soft=0.
	var mid=0.
	var a=1.-exp(-TAU*hi/RATE)
	var b=1.-exp(-TAU*lo/RATE)
	var level=amt
	var loss=exp(-1./(decay*RATE))
	for i in mini(p.size()-start_i,ceili((attack+decay*6.)*RATE)):
		var white=_rng.randf()*2.-1.
		soft+=(white-soft)*a
		mid+=(soft-mid)*b
		var t=i/float(RATE)
		p[start_i+i]+=(soft-mid)*minf(1.,t/attack)*level
		if t>attack:level*=loss

## Brief broadband chirps in a sparrow's two independent air columns.
## A burst is noisy at the onset, gains a rough whistle and drops away.
func _tree_call(p:PackedFloat32Array,at:float,span:float,weight:float):
	var i0=roundi(at*RATE)
	var count=mini(roundi(span*RATE),p.size()-i0)
	var a=.0
	var b=.0
	var noise=.0
	var f=_f(2100.,2630.)
	var sweep=_f(1190.,1750.)
	var fall=_f(1170.,2020.)
	var buzz=_f(56.,97.)
	for j in count:
		var u=j/float(count)
		var t=j/float(RATE)
		noise+=(_f(-1.,1.)-noise)*.31
		var contour=sweep*smoothstep(.013,.47,u)-fall*smoothstep(.42,.91,u)
		var frequency=f+contour+52.*sin(TAU*29.*t)+.026*f*noise
		a+=TAU*frequency/RATE
		b+=TAU*(frequency*.81+198.*sin(114.*t)+118.*noise)/RATE
		var envelope=pow(maxf(0.,sin(PI*u)),1.18)*(.65+.35*sin(TAU*buzz*t))
		var rasp=.19*sin(1.98*a+.19*sin(b))+.43*sin(b)
		p[i0+j]+=weight*envelope*(.56*sin(a)+rasp+.32*noise)
	_rustle(p,at,.014,.018,1360.,7140.,.45*weight)
	_rustle(p,at+.053,.016,.009,1310.,4850.,.167*weight)

func _jaw_clicks(p:PackedFloat32Array):
	# Very small contact impulses inside a soft, breathy, irregular trill.
	var time=.007
	var length=_rng.randi_range(4,6)
	var depth=_f(.56,.87)
	for k in length:
		var u=(k+.4)/length
		var gain=(.48+.52*sin(PI*u))*_f(.72,.93)
		_ring(p,time,_f(925.,1280.),_f(1480.,8600.),.0024,.17*gain)
		_ring(p,time,_f(1720.,2340.),_f(-1860.,320.),.0018,.097*gain)
		_rustle(p,time,.00057,.0032,760.,5220.,.46*gain)
		_rustle(p,time+.003,.0032,.0133,285.,2260.,.33*gain)
		var phi=.0
		var start=roundi(time*RATE)
		var len=roundi(_f(.031,.044)*RATE)
		var f=_f(423.,539.)+u*95.
		for i in mini(len,p.size()-start):
			var a=i/float(len)
			var x=sin(PI*a)
			phi+=TAU*(f+113.*x+_f(-26.,26.))/RATE
			var throat=.358*sin(phi)+.219*sin(2.05*phi+.28*sin(phi))+.173*sin(2.83*phi)
			p[start+i]+=gain*depth*throat*pow(maxf(x,0.),1.7)*.44
		time+=_f(.0451,.0657)
	_rustle(p,.012,.071,.048,660.,3380.,.094)

func _synthesize(key:String,p:PackedFloat32Array):
	match key:
		"step":
			_rustle(p,0.,.005,.016,80.,1300.,.89)
			_ring(p,.002,_f(103.,138.),-260.,.015,.22)
			_rustle(p,.018,.004,.013,900.,3980.,.133)
			_rustle(p,.055,.008,.011,430.,1840.,.1)
		"ball":
			_ring(p,.001,_f(120.,156.),-640.,.019,.6)
			_rustle(p,.001,.003,.011,77.,2820.,1.42)
			_rustle(p,.016,.026,.022,310.,2710.,.32)
			_ring(p,.064,213.,-410.,.013,.091)
		"food":
			# A small pour of kibble. The last few pellets bounce in the bowl.
			_rustle(p,.0,.069,.08,1710.,6390.,.29)
			for i in 43:
				var offset=.065+pow(_rng.randf(),1.49)*.38
				var force=_f(.25,1.)
				_rustle(p,offset,.00043,.0047,720.,6380.,force*.64)
				_ring(p,offset,_f(615.,1200.),-600.,.004,.22*force)
				_ring(p,offset,2256.,0.,.014,.054*force)
				_ring(p,offset,3921.,0.,.006,.034*force)
				_rustle(p,offset+_f(.012,.058),.0007,.0028,910.,5230.,force*.34)
			_ring(p,.496,2256.,0.,.011,.044)
			_rustle(p,.496,.001,.009,780.,7860.,.24)
		"nibble":
			for i in 10:
				var t=.006+pow(_rng.randf(),2.)*.105
				_rustle(p,t,.00065,_f(.002,.006),461.,_f(3500.,6600.),_f(.1,.4))
				_ring(p,t,_f(490.,1300.),-1000.,.003,.126)
			_rustle(p,.085,.007,.016,125.,1230.,.19)
		"drink","splash":
			var lift=key=="splash"
			var duration=.225 if lift else .083
			_rustle(p,.003,.008,.03,175.,2400.,1.04)
			_rustle(p,.017,.006,.026,1090.,8600.,.37)
			for i in (66 if lift else 23):
				var t=_rng.randf()*duration
				var freq=_f(510.,3500.)
				var force=_f(.084,.29)*(.98-.44*t/duration)
				_ring(p,t,freq,freq*_f(2.,7.),_f(.0011,.0041),force*.73)
				_rustle(p,t,.0007,.006,1330.,9200.,force*.91)
			if lift:
				_rustle(p,.096,.014,.047,610.,7850.,.48)
				_ring(p,.248,1320.,4840.,.004,.062)
		"sand":
			_rustle(p,0.,.057,.054,280.,3650.,.54)
			for i in 66:
				var off=_rng.randf()*.197
				var amp=sin(PI*off/.198)*_f(.2,.56)
				_rustle(p,off,.00045,_f(.0018,.0064),_f(650.,1660.),_f(2700.,9000.),amp)
				_ring(p,off,_f(870.,3850.),0.,.002,.054*amp)
		"paper":
			# Air under the note, finger tap and uneven edges settling.
			_rustle(p,.0,.016,.018,870.,7730.,.245)
			_rustle(p,.041,.0018,.014,165.,3530.,.84)
			_ring(p,.042,_f(297.,430.),-910.,.008,.28)
			for j in 11:
				var t=_f(.039,.112)
				_rustle(p,t,.0004,_f(.0009,.0032),1740.,9600.,_f(.14,.49))
		"lick":
			# A single damp brush and the brief receding meniscus.
			_rustle(p,.0007,.009,.031,306.,1970.,.54)
			_rustle(p,.017,.025,.023,1580.,5790.,.23)
			for j in 11:
				var start=_f(.015,.078)
				_ring(p,start,_f(480.,2100.),_f(8900.,24600.),_f(.0015,.0034),_f(.043,.138))
			_ring(p,.075,_f(415.,560.),19700.,.0055,.297)
			_rustle(p,.078,.0018,.008,512.,4930.,.46)
		"peel":
			# Adhesive crackle accelerates and releases into a soft landing.
			_rustle(p,.005,.105,.025,960.,5980.,.22)
			for j in 32:
				var x=j/32.
				var off=.011+.133*(1.-pow(1.-x,1.57))+_f(.0,.002)
				_rustle(p,off,.00033,_f(.0011,.0041),650.+1280.*x,9800.,_f(.16,.51))
				_ring(p,off,_f(564.,917.)+540.*x,5800.,.0015,.104)
			_rustle(p,.149,.006,.019,150.,2150.,.75)
			_ring(p,.154,209.,-760.,.009,.14)
			_rustle(p,.213,.005,.014,1260.,6190.,.218)
		"swish":
			_rustle(p,.001,.072,.036,105.,1120.,.57)
			_rustle(p,.024,.061,.034,744.,2350.,.21)
			_rustle(p,.051,.049,.022,1880.,6170.,.076)
		"catch_lure":
			_rustle(p,0.,.025,.020,1110.,4760.,.31)
			_rustle(p,.036,.0021,.019,86.,1500.,.96)
			_ring(p,.036,_f(109.,154.),-681.,.017,.29)
			for j in 23:
				_rustle(p,.032+_f(.0,.123),.00085,_f(.0025,.008),1765.,9450.,_f(.042,.187))
			_rustle(p,.108,.038,.028,740.,3830.,.18)
		"land":
			# Staggered forelimb then hindlimb weight transfer on solid timber.
			var back=_f(.072,.108)
			for hit_time in [.0,.019,back,back+.014]:
				var w=.48 if hit_time>.0 and hit_time!=back else 1.
				var force=w*_f(.78,1.08)*(.63 if hit_time>=back else 1.)
				_rustle(p,hit_time,.0066,.023,54.,991.,.738*force)
				_rustle(p,hit_time+.006,.009,.023,680.,2770.,.121*force)
				_ring(p,hit_time,_f(84.,106.),-311.,.031,.278*force)
				_ring(p,hit_time,_f(196.,245.),-960.,.017,.093*force)
				_ring(p,hit_time+.003,_f(434.,543.),-465.,.015,.044*force)
			_rustle(p,back+.038,.011,.04,126.,1760.,.164)
		"bird":
			var span=_f(.078,.127)
			_tree_call(p,.003,span,1.)
			if _rng.randf()<.51:_tree_call(p,span+.016,span*.56,.38)
			# A very early reflection off the window jamb.
			for j in range(p.size()-1,443,-1):
				p[j]+=(p[j-441]+p[j-443])*.072
		"chirrup":
			_jaw_clicks(p)
		"hiss":
			_rustle(p,0.,.070,.194,2380.,11910.,.79)
			_rustle(p,.021,.133,.127,1380.,6700.,.875)
			_rustle(p,.043,.106,.098,490.,2300.,.51)
			for i in p.size():
				p[i]*=.93+.044*sin(i*.0043)+.034*sin(i*.0091)

func _pack(p:PackedFloat32Array,peak:float) -> AudioStreamWAV:
	var maximum=.00001
	for f in p:maximum=maxf(maximum,absf(f))
	var bytes:=PackedByteArray()
	bytes.resize(2*p.size())
	var gain=32760.*peak/maximum
	for i in p.size():
		var fade=minf(1.,minf(i/18.,(p.size()-i-1)/318.))
		bytes.encode_s16(i*2,roundi(p[i]*gain*fade))
	var snd:=AudioStreamWAV.new()
	snd.format=AudioStreamWAV.FORMAT_16_BITS
	snd.mix_rate=RATE
	snd.stereo=false
	snd.data=bytes
	return snd

func react(sound:String):
	if sound=="rain":return
	if sound=="water":sound="drink"
	if not _bank.has(sound):return
	var stamp=Time.get_ticks_msec()
	if stamp-int(_last.get(sound,-10000))<65:return
	_last[sound]=stamp
	var player=_channels[_pointer]
	_pointer=(_pointer+1)%_channels.size()
	var sounds:Array=_bank[sound]
	player.stream=sounds[_rng.randi_range(0,sounds.size()-1)]
	player.pitch_scale=_f(.936,1.073)
	player.volume_db=_f(-1.1,0.)
	player.play()
