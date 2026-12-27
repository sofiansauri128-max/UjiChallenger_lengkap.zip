extends Node3D
# Suara mesin buatan dan jejak ban.

const LAJU_SAMPEL := 22050
const RPM_DASAR := 3000.0      # putaran yang diwakili rekaman buatan
const MAKS_JEJAK := 1500       # jejak tertua ditimpa

var mesin := AudioStreamPlayer.new()
var jejak := MultiMesh.new()
var _berikut := 0
var benturan := AudioStreamPlayer.new()
var _lama := {}


func _ready() -> void:
	mesin.stream = _buat_suara()
	mesin.volume_db = linear_to_db(0.2)
	add_child(mesin)
	mesin.play()
	benturan.stream = _buat_benturan()
	add_child(benturan)
	var bidang := PlaneMesh.new()
	bidang.size = Vector2(0.24, 1.0)
	var bahan := StandardMaterial3D.new()
	bahan.albedo_color = Color(0, 0, 0, 0.65)
	bahan.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bahan.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bidang.material = bahan
	jejak.transform_format = MultiMesh.TRANSFORM_3D
	jejak.mesh = bidang
	jejak.instance_count = MAKS_JEJAK
	jejak.visible_instance_count = 0
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = jejak
	add_child(mi)


# Ulangan 1 detik bergaya V8. Semua frekuensi bulat supaya sambungannya mulus.
func _buat_suara() -> AudioStreamWAV:
	var data := PackedByteArray()
	data.resize(LAJU_SAMPEL * 2)
	var acak := RandomNumberGenerator.new()
	acak.seed = 3
	for i in LAJU_SAMPEL:
		var f := TAU * i / LAJU_SAMPEL
		var s := 0.42 * sin(200 * f) + 0.24 * sin(400 * f + 1.0) + 0.22 * sin(100 * f + 0.5)
		s += 0.12 * sin(600 * f + 2.0) + 0.10 * sin(50 * f)
		s *= 1.0 + 0.25 * sin(25 * f)
		s += acak.randf_range(-0.18, 0.18) * maxf(0.0, sin(200 * f))
		data.encode_s16(i * 2, int(clampf(s * 0.6, -1.0, 1.0) * 32767))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = LAJU_SAMPEL
	w.data = data
	w.loop_mode = AudioStreamWAV.LOOP_FORWARD
	w.loop_end = LAJU_SAMPEL
	return w


# Bunyi "brak": dentum rendah dan gemerisik yang cepat hilang.
func _buat_benturan() -> AudioStreamWAV:
	var data := PackedByteArray()
	data.resize(LAJU_SAMPEL)    # 0,5 detik
	var acak := RandomNumberGenerator.new()
	acak.seed = 5
	for i in LAJU_SAMPEL / 2:
		var t := float(i) / LAJU_SAMPEL
		var s := acak.randf_range(-1.0, 1.0) * exp(-14.0 * t) + 0.8 * sin(TAU * 70.0 * t) * exp(-9.0 * t)
		data.encode_s16(i * 2, int(clampf(s * 0.7, -1.0, 1.0) * 32767))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = LAJU_SAMPEL
	w.data = data
	return w


func tabrak(keras: float) -> void:
	benturan.volume_db = linear_to_db(clampf(keras / 15.0, 0.15, 1.0))
	benturan.play()


func suara(rpm: float, gas: bool, delta: float) -> void:
	mesin.pitch_scale = rpm / RPM_DASAR
	var keras := 0.45 if gas else 0.2
	mesin.volume_db = linear_to_db(move_toward(db_to_linear(mesin.volume_db), keras, delta * 2.0))


func catat(roda: String, titik: Vector3, normal: Vector3, selip: bool) -> void:
	if not selip:
		_lama.erase(roda)
		return
	var p := titik + normal * 0.015
	if _lama.has(roda):
		var a: Vector3 = _lama[roda]
		var panjang := a.distance_to(p)
		if panjang < 0.15:
			return
		if panjang < 2.0:
			var z := (p - a) / panjang
			var x := normal.cross(z).normalized()
			jejak.set_instance_transform(_berikut, Transform3D(Basis(x, z.cross(x), z * panjang), (a + p) / 2))
			jejak.visible_instance_count = maxi(jejak.visible_instance_count, _berikut + 1)
			_berikut = (_berikut + 1) % MAKS_JEJAK
	_lama[roda] = p


func hapus_jejak() -> void:
	_lama.clear()
	_berikut = 0
	jejak.visible_instance_count = 0
