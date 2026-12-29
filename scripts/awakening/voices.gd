extends RefCounted
## The fixed cue sheet drives captions, audio and the warning deadline.
## Audio is prepared before play. Missing or overlong takes stay captioned.
const PREFS := "user://opening.cfg"
const LINES := {
	"where":["Otis","Where am I?",2.25],
	"charge":["Aurora","Oh, good. There was still some charge in that one.",4.05],
	"gravity":["Aurora","Try to grab something. There's going to be some gravity.",4.9],
	"move":["Aurora","Can you move?",2.6],
	"some":["Otis","Some of me.",2.55],
	"cradle":["Aurora","There's a service cradle by the wall.",3.65],
	"stock":["Aurora","There's some other stuff lying around.",3.35],
	"ankle":["Aurora","Your left ankle servo sounded weird when the frame ran through its boot-up sequence.",6.45]
}
const TYPES := {"Otis":["Low register","Compact"],"Aurora":["Dry","Warm"]}
var banks := {}
var options := {"Otis":0,"Aurora":0,"reduced":false}
var speaker := AudioStreamPlayer.new()
var current := ""

func install(host:Node, location:="res://data/wake") -> void:
	host.add_child(speaker)
	speaker.bus = &"Dialogue"
	reload()
	for id: String in LINES:
		for n in 2:
			var key := id+"_"+str(n)
			var path := location.path_join(key+".ogg")
			if not FileAccess.file_exists(path): continue
			var stream := AudioStreamOggVorbis.load_from_file(path)
			if stream and stream.get_length()<=LINES[id][2]: banks[key]=stream

func reload() -> void:
	var file := ConfigFile.new()
	if file.load(PREFS)!=OK: return
	for key in options:
		var value: Variant = file.get_value("opening",key,options[key])
		if key=="reduced" and value is bool: options[key]=value
		elif key!="reduced" and value is int and value in [0,1,2]: options[key]=value

func set_option(key:String,value:Variant) -> void:
	if key==current: speaker.stop()
	options[key]=value
	var file := ConfigFile.new()
	for k in options: file.set_value("opening",k,options[k])
	file.save(PREFS)

func say(id:String) -> bool:
	speaker.stop()
	current = LINES[id][0]
	var key := id+"_"+str(options[current])
	if not banks.has(key): return false
	speaker.stream=banks[key]
	speaker.play()
	return true
