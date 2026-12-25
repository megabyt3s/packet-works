extends Node
## All sound goes through here. Names on the left are used in code, files on the right can be swapped.

const FILES := {
	"hover": "ui/tick_001.ogg", "click": "ui/click_003.ogg", "back": "ui/back_001.ogg", "open": "ui/maximize_006.ogg",
	"close": "ui/minimize_006.ogg", "toggle": "ui/toggle_001.ogg", "slide": "ui/scroll_001.ogg", "note": "ui/open_001.ogg",
	"pickup": "ui/pluck_001.ogg", "plug": "ui/switch_002.ogg", "plug_thunk": "ui/drop_003.ogg", "unplug": "ui/pluck_002.ogg",
	"mount": "machine/impactMetal_000.ogg", "unmount": "machine/impactMetal_002.ogg", "power": "ui/switch_005.ogg",
	"error": "ui/error_006.ogg", "hint": "ui/question_001.ogg", "ticket": "ui/bong_001.ogg", "good": "ui/confirmation_002.ogg",
	"buzz": "synth/buzz.wav", "spark": "synth/spark.wav", "hop": "synth/hop.wav", "hop_reply": "synth/hop_reply.wav",
	"fail": "synth/fail.wav", "win": "synth/jingle_ok.wav", "star": "synth/jingle_star.wav", "pay": "synth/coin.wav",
	"unlock": "synth/unlock.wav", "type": "synth/type.wav", "modem": "synth/modem.wav", "lights": "machine/forceField_002.ogg",
	"glitch": "ui/glitch_001.ogg", "launch": "machine/laserRetro_000.ogg", "door": "machine/doorOpen_001.ogg",
	"step0": "synth/step_0.wav", "step1": "synth/step_1.wav", "step2": "synth/step_2.wav", "step3": "synth/step_3.wav",
}
const LOUD := {"hover": -14.0, "type": -16.0, "hop": -9.0, "hop_reply": -10.0, "modem": -12.0, "buzz": -6.0, "lights": -8.0,
	"step0": -13.0, "step1": -13.0, "step2": -13.0, "step3": -13.0, "mount": -8.0, "unmount": -9.0, "launch": -12.0, "door": -8.0}

var _cache := {}
var _voices: Array[AudioStreamPlayer] = []
var _music := AudioStreamPlayer.new()
var _track := ""
var _fade: Tween


func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	for b in ["Music", "Effects"]:
		AudioServer.add_bus()
		AudioServer.set_bus_name(AudioServer.bus_count - 1, b)
	for i in 10:
		var v := AudioStreamPlayer.new()
		v.bus = "Effects"
		add_child(v)
		_voices.append(v)
	_music.bus = "Music"
	add_child(_music)


func stream(name: String) -> AudioStream:
	if not _cache.has(name):
		_cache[name] = load("res://assets/audio/" + FILES[name])
	return _cache[name]


func play(name: String, pitch := 1.0, vary := 0.0) -> void:
	for v in _voices:
		if not v.playing:
			v.stream = stream(name)
			v.volume_db = LOUD.get(name, -5.0)
			v.pitch_scale = pitch + randf_range(-vary, vary)
			v.play()
			return


## Crossfades to a looping track: title, airy, sector, pulse, urgent, transmission.
func music(track: String, loud := -14.0) -> void:
	if track == _track:
		return
	_track = track
	if _fade:
		_fade.kill()
	_fade = create_tween()
	if _music.playing:
		_fade.tween_property(_music, "volume_db", -50.0, 0.5)
	_fade.tween_callback(func() -> void:
		if track == "":
			_music.stop()
			return
		var s: AudioStream = load("res://assets/audio/music/%s.ogg" % track)
		s.loop = true
		_music.stream = s
		_music.volume_db = -40.0
		_music.play())
	if track != "":
		_fade.tween_property(_music, "volume_db", loud, 1.2)


## A looping machine sound that lives at a place in the room.
func hum(parent: Node3D, file: String, loud := -20.0, reach := 5.0) -> void:
	var p := AudioStreamPlayer3D.new()
	var s: AudioStream = load("res://assets/audio/machine/%s.ogg" % file)
	s.loop = true
	p.stream = s
	p.volume_db = loud
	p.max_distance = reach
	p.bus = "Effects"
	p.autoplay = true
	parent.add_child(p)


func set_volume(bus: String, v: float) -> void:
	var i := AudioServer.get_bus_index(bus)
	AudioServer.set_bus_volume_db(i, linear_to_db(maxf(v, 0.0001)))
	AudioServer.set_bus_mute(i, v <= 0.001)
