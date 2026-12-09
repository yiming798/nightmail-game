extends AudioStreamPlayer
## Shortwave tuning is audible. The noise floor falls as the carrier locks.
var generator := AudioStreamGenerator.new()
var playback: AudioStreamGeneratorPlayback
var phase := 0.0
var clock := 0.0
var filtered := 0.0
var signal_level := 0.0
var noise_level := 1.0
var band := ''
var pulse := false
var filter_mode := 'off'
var rng := RandomNumberGenerator.new()
const RATE := 16000.0

func _ready() -> void:
	rng.seed=317
	generator.mix_rate=RATE
	generator.buffer_length=.22
	stream=generator
	volume_db=-16

func dial(data: Dictionary, enabled: bool) -> void:
	if not enabled or data.is_empty():
		if playing: stop()
		playback=null
		return
	band=data.id
	signal_level=data.strength
	noise_level=data.noise
	pulse=data.pulse_open
	filter_mode=data.filter
	if not playing:
		play()
		playback=get_stream_playback()

func _process(_delta: float) -> void:
	if not playing or playback==null: return
	var count:=mini(4096,playback.get_frames_available())
	if count<=0: return
	var buffer:=PackedVector2Array()
	buffer.resize(count)
	var scale: Array=[0,7,4,2,7,9,4,0] if band=='roof' else [0,2,4,9,7,2,4,0]
	for i in count:
		clock+=1.0/RATE
		var note:=int(clock/.48)%scale.size()
		var pitch:=206.0*pow(2,float(scale[note])/12)
		if filter_mode=='high': pitch*=1.5
		var beat:=fmod(clock,.48)
		phase=fmod(phase+TAU*pitch/RATE,TAU)
		var envelope:=minf(1,beat*24)*exp(-beat*7)
		var motif:=sin(phase)*.25*envelope*signal_level
		if band=='aerial': motif=sin(phase)*.26 if pulse else .0
		var n:=rng.randf_range(-1,1)
		filtered=lerpf(filtered,n,.16 if filter_mode=='low' else .34)
		var sample:=filtered*(.10+.36*noise_level)+motif
		buffer[i]=Vector2(sample,sample)
	playback.push_buffer(buffer)
