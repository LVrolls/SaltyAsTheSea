class_name VoyageSound
extends Node
var muted := false
var ambience: AudioStreamPlayer
var voices: Array[AudioStreamPlayer] = []
func _ready() -> void:
	ambience=AudioStreamPlayer.new()
	add_child(ambience)
	var stream:=AudioStreamWAV.new()
	stream.format=AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate=22050
	stream.loop_mode=AudioStreamWAV.LOOP_FORWARD
	stream.loop_end=22050*4
	var bytes:=PackedByteArray()
	bytes.resize(22050*4*2)
	var random:=RandomNumberGenerator.new()
	random.seed=91
	var smooth:=0.0
	for i in range(22050*4):
		var t:=float(i)/22050
		smooth=lerpf(smooth,random.randf_range(-1,1),0.06)
		var sample:=smooth*(0.24+0.12*sin(TAU*t/4))
		bytes.encode_s16(i*2,int(sample*18000))
	stream.data=bytes
	ambience.stream=stream
	ambience.volume_db=-20
	ambience.play()
func play(kind: String) -> void:
	if muted: return
	var player:=AudioStreamPlayer.new()
	add_child(player)
	var stream:=AudioStreamWAV.new()
	stream.format=AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate=22050
	var duration:=0.5 if kind in ["cannon","danger","damage"] else 0.22
	var count:=int(duration*22050)
	var bytes:=PackedByteArray()
	bytes.resize(count*2)
	var random:=RandomNumberGenerator.new()
	random.seed=12
	for i in range(count):
		var t:=float(i)/22050
		var env:=pow(1.0-float(i)/count,2)
		var frequency:=440.0 if kind in ["card","measure"] else (660.0 if kind in ["victory","discovery","harbor"] else 90.0)
		var sample:=sin(TAU*frequency*t)*env*0.23
		if kind in ["cannon","damage"]: sample+=random.randf_range(-0.45,0.45)*env
		bytes.encode_s16(i*2,int(sample*22000))
	stream.data=bytes
	player.stream=stream
	player.volume_db=-12
	player.finished.connect(player.queue_free)
	player.play()
func toggle() -> bool:
	muted=not muted
	ambience.volume_db=-80 if muted else -20
	return muted

func stop_all() -> void:
	for child in get_children():
		if child is AudioStreamPlayer:
			child.stop()
			child.stream=null

func _exit_tree() -> void:
	stop_all()
