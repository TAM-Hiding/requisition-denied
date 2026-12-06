class_name MaintenanceSound
extends AudioStreamPlayer

enum Contact { STRIKE, RELEASE, SNAP }
var sounds: Array[AudioStreamWAV] = []

func _ready() -> void:
	volume_db = -13
	for contact in [Contact.STRIKE, Contact.RELEASE, Contact.SNAP]:
		sounds.append(make_contact(contact))

func play_contact(contact: Contact) -> void:
	stream = sounds[contact]
	play()

# Short, original damped resonances. The snap has a higher initial transient.
static func make_contact(contact: Contact) -> AudioStreamWAV:
	var sample_rate := 22050
	var frequency: float = [310.0, 590.0, 1220.0][contact]
	var duration: float = [0.16, 0.10, 0.075][contact]
	var data := PackedByteArray()
	data.resize(2 * int(sample_rate * duration))
	for i in range(data.size() / 2):
		var t := float(i) / sample_rate
		var rings := sin(TAU * frequency * t) + 0.36 * sin(TAU * frequency * 2.71 * t)
		data.encode_s16(2 * i, int(21000 * rings * exp(-6 * t / duration)))
	var sound := AudioStreamWAV.new()
	sound.format = AudioStreamWAV.FORMAT_16_BITS
	sound.mix_rate = sample_rate
	sound.data = data
	return sound
