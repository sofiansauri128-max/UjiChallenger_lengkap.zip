extends Node3D

# Angka dari handling.meta (16CHALLENGER), disesuaikan untuk fisika Godot.
const MASSA := 1900.0
const SUDUT_SETIR := deg_to_rad(40.0)           # fSteeringLock
const CENGKERAM := 2.5                          # fTractionCurveMax
const RADIUS := 0.368                           # dari mesh roda
const MODEL := ["res://model/16challenger_hi_anim.glb", "res://model/16challenger_anim.glb"]

var mobil := VehicleBody3D.new()
var roda := {}
var dasar_roda := {}
var bentuk_bodi: Array[CollisionShape3D] = []    # bodi dipotong-potong supaya pas
var atap := {}    # tinggi pusat roda tertinggi sebelum menembus spatbor, per sudut setir
const SUDUT_UKUR := [0.0, 0.25, 0.5, 0.7]
const BAGIAN_LUAR := ["bodyshell", "bonnet", "boot", "bumper_f", "bumper_r", "door_dside_f", "door_pside_f"]
const POTONG_Z := [-3.0, -1.8, -0.9, 0.0, 0.9, 1.8, 3.0]
const POTONG_Y := [-1.0, 0.95, 3.0]
var tampilan: Node3D
var lepas: Node3D = preload("res://lepas.gd").new()
var indeks := 0
var kamera := Camera3D.new()
var kejar := preload("res://kamera.gd").new()
var bahan_nyata := preload("res://bahan.gd").new()
var kamera_sopir := false
var ui: CanvasLayer
var arena: Node3D
var zona := 0

const Roda := preload("res://roda.gd")
# Mesin V8 dan transmisi otomatis 6 gigi.
const TORSI := [[800, 380.0], [2000, 480.0], [3000, 520.0], [4200, 545.0], [5200, 505.0], [6000, 445.0], [6600, 370.0]]
const RASIO := [3.59, 2.19, 1.41, 1.0, 0.83, 0.63]
const GARDAN := 3.7
const EFISIEN := 0.85
const JEDA_GIGI := 0.22    # detik tanpa dorongan saat pindah gigi
const RPM_DIAM := 800.0
const RPM_MAKS := 6500.0
# Batang anti-guling depan dan belakang (N per meter beda pegas).
const BATANG_DEPAN := 14000.0
const BATANG_BELAKANG := 8000.0
const PUSAT_MIRING := Vector3(0, 0.55, 0)

var gigi := 1
var jeda := 0.0
var pedal := 0.0    # bukaan gas 0..1
var arah_gigi := 1
var potong_tcs := 1.0
var rpm := RPM_DIAM
var abs_aktif := true
var tcs_aktif := true
var abs_kerja := false
var tcs_kerja := false
var terkunci := false    # roda mengunci (ABS mati)
var berputar := false    # ban belakang selip (TCS mati)
var laju_lama := Vector3.ZERO
var badan := Node3D.new()    # hanya tampilan bodi yang miring; roda dan fisika tidak
var efek: Node3D
var visual: Node3D
var mengerem := false
var memundur := false
var selisih_kamera := Vector3(0, 2.0, -5.2)    # posisi kamera terhadap mobil
var rusak: Node
var asap := CPUParticles3D.new()
var jeda_bentur := 0.0
# Geser layar untuk memutar kamera.
var putar_kamera := 0.0     # kiri/kanan (radian)
var angkat_kamera := 0.0    # atas/bawah (radian)
var jari_kamera := -1       # nomor jari yang sedang menggeser
var diam_kamera := 0.0
# Bantuan lepas kalau nyangkut ringan.
const MAKS_LONCAT := 4
var waktu_nyangkut := 0.0
var loncatan := 0
var titik_nyangkut := Vector3.ZERO
var warna := 2

# Warna utama dari carvariations.meta (nomor warna GTA; nilai RGB perkiraan).
const WARNA := [
	["Perak", Color("999da0")], ["Biru Surf", Color("4463a8")], ["Merah Formula", Color("b5121b")],
	["Hitam", Color("0d1116")], ["Putih Frost", Color("e6e6e6")], ["Ungu Malam", Color("26154a")],
	["Biru Tua Doff", Color("132447")]]
# [nama, metallic, roughness]
const KILAP := [["Metalik", 0.75, 0.3], ["Mengkilap", 0.15, 0.06], ["Doff", 0.1, 0.75]]
const PINTU := ["pintu_kiri", "pintu_kanan", "kap", "bagasi"]
var kilap := 0
var terbuka := {}
var pemutar := {}
var setir: Node3D
var setir_awal: Basis
const SPEC := "608799c6"
const SHADER_CAT := ["f9fb7331", "2327939b", "ede85b0b", "0fe76347", "e029bf8e", "ec8e929d", "c0cb80d2", "aba4513d", "b305e547", "e498076b", "a17c4234", "c30069b8", "953229a0", "6e94ccc6", "86598bef", "d69ba7fc", "77f6ef2a", "d1d3e34a"]


func _ready() -> void:
	_buat_input()
	_buat_dunia()
	_buat_mobil()
	arena = preload("res://rintangan.gd").new()
	add_child(arena)
	efek = preload("res://efek.gd").new()
	add_child(efek)
	rusak = preload("res://rusak.gd").new()
	rusak.shader_cat = SHADER_CAT
	rusak.mobil = mobil
	add_child(rusak)
	mobil.contact_monitor = true
	mobil.max_contacts_reported = 16
	_buat_asap()
	visual = preload("res://visual.gd").new()
	add_child(visual)
	visual.siapkan(self)
	visual.pasang(tampilan)
	add_child(kamera)
	kamera.current = true
	kamera.near = 0.05
	kamera.position = selisih_kamera
	_buat_ui()


func _buat_input() -> void:
	var peta := {
		"gas": [KEY_W, KEY_UP], "mundur": [KEY_S, KEY_DOWN],
		"kiri": [KEY_A, KEY_LEFT], "kanan": [KEY_D, KEY_RIGHT],
		"rem_tangan": [KEY_SPACE], "kamera": [KEY_C], "ulang": [KEY_R], "model": [KEY_M], "warna": [KEY_V], "zona": [KEY_Z], "kilap": [KEY_F],
		"abs": [KEY_B], "tcs": [KEY_T], "lampu": [KEY_L], "kotor": [KEY_K],
		"pintu_kiri": [KEY_1], "pintu_kanan": [KEY_2], "kap": [KEY_3], "bagasi": [KEY_4]}
	for nama in peta:
		if InputMap.has_action(nama):
			continue
		InputMap.add_action(nama)
		for k in peta[nama]:
			var e := InputEventKey.new()
			e.physical_keycode = k
			InputMap.action_add_event(nama, e)


func _kotak(ukuran: Vector3, posisi: Vector3, warna: Color) -> void:
	var badan := StaticBody3D.new()
	badan.position = posisi
	var bentuk := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = ukuran
	bentuk.shape = b
	badan.add_child(bentuk)
	var mesh := MeshInstance3D.new()
	var m := BoxMesh.new()
	m.size = ukuran
	var bahan := StandardMaterial3D.new()
	bahan.albedo_color = warna
	m.material = bahan
	mesh.mesh = m
	badan.add_child(mesh)
	add_child(badan)


func _buat_dunia() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	env.sky.sky_material = preload("res://gaya.gd").langit()
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.6
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 1.15
	env.glow_enabled = true
	env.glow_intensity = 0.5
	env.glow_bloom = 0.03
	env.glow_hdr_threshold = 1.1
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.12
	env.adjustment_saturation = 1.12
	env.fog_enabled = true    # kabut tipis memberi kesan jauh
	env.fog_light_color = Color(0.68, 0.74, 0.82)
	env.fog_density = 0.0008
	env.fog_sky_affect = 0.0
	get_viewport().msaa_3d = Viewport.MSAA_2X
	add_child(preload("res://sinema.gd").new())
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var matahari := DirectionalLight3D.new()
	matahari.rotation_degrees = Vector3(-34, 40, 0)    # sore: bayangan panjang
	matahari.light_energy = 1.5
	matahari.light_color = Color(1.0, 0.91, 0.76)
	matahari.shadow_enabled = true
	matahari.directional_shadow_max_distance = 70.0
	matahari.directional_shadow_blend_splits = true
	add_child(matahari)
	_kotak(Vector3(600, 1, 600), Vector3(0, -0.5, 0), Color(0.17, 0.155, 0.14))
	# Garis dan rintangan supaya gerak mobil terasa.
	for i in range(-30, 31):
		_kotak(Vector3(0.2, 0.01, 4), Vector3(0, 0.0, i * 9), Color.WHITE)
	var gaya := preload("res://gaya.gd").new()
	gaya.m = self
	add_child.call_deferred(gaya)


func _buat_mobil() -> void:
	mobil.mass = MASSA
	mobil.position.y = 0.2
	mobil.center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	mobil.center_of_mass = Vector3(0, 0.3, 0.27)    # 57% bobot di depan
	mobil.inertia = Vector3(3300, 3600, 950)
	mobil.angular_damp = 0.2
	# Redaman bawaan Godot menumpuk dengan hambatan udara; tanpa ini mentok 90 km/jam.
	mobil.linear_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	mobil.linear_damp = 0.0
	for data in [["wheel_lf", 0.8, 1.55], ["wheel_rf", -0.8, 1.55],
			["wheel_lr", 0.77, -1.39], ["wheel_rr", -0.77, -1.39]]:
		var r := Roda.new()
		r.position = Vector3(data[1], 0.31, data[2])
		r.wheel_radius = RADIUS
		r.wheel_friction_slip = CENGKERAM
		r.use_as_steering = data[2] > 0
		r.use_as_traction = data[2] < 0
		mobil.add_child(r)
		roda[data[0]] = r
	badan.position = PUSAT_MIRING
	mobil.add_child(badan)
	add_child(mobil)
	lepas.m = self
	add_child(lepas)
	_pasang_model()


func _pasang_model() -> void:
	if tampilan:
		tampilan.free()
	tampilan = (load(MODEL[indeks]) as PackedScene).instantiate()
	tampilan.rotation.y = PI    # depan mobil menghadap +Z
	tampilan.position = -PUSAT_MIRING
	badan.add_child(tampilan)
	_siapkan_animasi()
	if rusak:
		rusak.ulangi.call_deferred(tampilan)
	var asli := tampilan.find_child("*wheel_lf_0", true, false) as MeshInstance3D
	if asli == null:
		push_warning("Mesh roda tidak ditemukan")
		return
	var dasar := Basis(Vector3.UP, PI) * Basis(Vector3.RIGHT, -PI / 2)
	for nama in roda:
		var r: Roda = roda[nama]
		for anak in r.get_children():
			anak.free()
		var salinan := MeshInstance3D.new()
		salinan.mesh = asli.mesh
		salinan.basis = Basis(Vector3.UP, PI) * dasar if r.position.x < 0 else dasar
		r.add_child(salinan)
		dasar_roda[nama] = salinan.basis
	asli.visible = false
	lepas.pasang_spion()
	_atur_bahan()
	if visual:
		visual.pasang(tampilan)
	if bentuk_bodi.is_empty():
		_buat_bentuk()


# Bentuk tabrakan mengikuti bodi yang terlihat, supaya sentuhan pas di permukaannya.
func _buat_bentuk() -> void:
	var arah: Array[Vector3] = [Vector3.UP, Vector3.DOWN]
	for i in 16:
		for y in [-1.5, -0.6, 0.0, 0.6, 1.5]:
			arah.append(Vector3(cos(i * TAU / 16), y, sin(i * TAU / 16)).normalized())
	var potong := {}    # nomor potongan -> [jarak, titik]
	atap.clear()
	for nama in roda:
		atap[nama] = [INF, INF, INF, INF]
	var ke_mobil := Transform3D(Basis(Vector3.UP, PI))
	for mi: MeshInstance3D in tampilan.find_children("*", "MeshInstance3D", true, false):
		if not mi.is_visible_in_tree():
			continue
		var luar := BAGIAN_LUAR.has(str(mi.get_parent().name))
		var xf := ke_mobil * (tampilan.global_transform.affine_inverse() * mi.global_transform)
		for s in mi.mesh.get_surface_count():
			var v: PackedVector3Array = mi.mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]
			for i in range(0, v.size(), 2):
				var p := xf * v[i]
				if luar and p.y > 0.3:
					_ukur_spatbor(p)
				p.x = clampf(p.x, -0.98, 0.98)    # spion tidak ikut menahan bodi
				# Kolong tetap tinggi dan serong supaya tidak tersangkut di tanjakan.
				p.y = maxf(p.y, 0.12 + maxf(absf(p.z) - 1.8, 0.0) * 0.45)
				for iz in POTONG_Z.size() - 1:
					if p.z < POTONG_Z[iz] - 0.06 or p.z > POTONG_Z[iz + 1] + 0.06:
						continue
					for iy in POTONG_Y.size() - 1:
						if p.y < POTONG_Y[iy] - 0.06 or p.y > POTONG_Y[iy + 1] + 0.06:
							continue
						var kunci := Vector2i(iz, iy)
						if not potong.has(kunci):
							var j := PackedFloat32Array()
							j.resize(arah.size())
							j.fill(-INF)
							var t := PackedVector3Array()
							t.resize(arah.size())
							t.fill(p)
							potong[kunci] = [j, t]
						var data: Array = potong[kunci]
						var jauh: PackedFloat32Array = data[0]
						var titik: PackedVector3Array = data[1]
						for k in arah.size():
							var d := arah[k].dot(p)
							if d > jauh[k]:
								jauh[k] = d
								titik[k] = p
						data[0] = jauh
						data[1] = titik
	for c in bentuk_bodi:
		c.free()
	bentuk_bodi.clear()
	for kunci in potong:
		var b := ConvexPolygonShape3D.new()
		b.points = potong[kunci][1]
		var c := CollisionShape3D.new()
		c.shape = b
		mobil.add_child(c)
		bentuk_bodi.append(c)
	_ikutkan_bentuk()


# Catat batas spatbor di atas tiap roda, untuk beberapa sudut setir.
func _ukur_spatbor(p: Vector3) -> void:
	for nama in roda:
		var r: Roda = roda[nama]
		var d := Vector2(p.x - r.position.x, p.z - r.position.z)
		if d.length_squared() > 0.17:
			continue
		for i in SUDUT_UKUR.size():
			var sudut: float = SUDUT_UKUR[i] if r.use_as_steering else 0.0
			var samping := 0.0
			var muka := 0.0
			# setir ke dua arah
			for tanda in [-1.0, 1.0]:
				var q := d.rotated(sudut * tanda)
				samping = q.x
				muka = q.y
				if absf(samping) <= 0.153 and absf(muka) < RADIUS:
					atap[nama][i] = minf(atap[nama][i], p.y - sqrt(RADIUS * RADIUS - muka * muka))


# Bentuk tabrakan ikut miring dan terangkat bersama bodi yang terlihat.
func _ikutkan_bentuk() -> void:
	var t := badan.transform * Transform3D(Basis.IDENTITY, -PUSAT_MIRING)
	for c in bentuk_bodi:
		c.transform = t


# Bodi diangkat secukupnya supaya spatbor tidak pernah masuk ke dalam ban.
func _jaga_celah(delta: float) -> void:
	var perlu := 0.0
	for nama in roda:
		var r: Roda = roda[nama]
		if r.get_child_count() == 0 or not (r.get_child(0) as Node3D).visible or not atap.has(nama):
			continue
		var i := 0
		var sudut := absf(mobil.steering) if r.use_as_steering else 0.0
		while i < SUDUT_UKUR.size() - 1 and sudut > SUDUT_UKUR[i] + 0.02:
			i += 1
		var batas: float = atap[nama].slice(0, i + 1).min()
		if batas == INF:
			continue
		var pusat: Vector3 = r.position + (r.get_child(0) as Node3D).position
		var q := Vector3(r.position.x, batas + RADIUS, r.position.z) - PUSAT_MIRING
		var miring := (badan.basis * q - q).y
		perlu = maxf(perlu, pusat.y + 0.014 - batas - miring)
	perlu = minf(perlu, 0.22)
	var kini := badan.position.y - PUSAT_MIRING.y
	# Naik seketika (tidak boleh tembus), turun pelan supaya tidak bergetar.
	kini = perlu if perlu > kini else lerpf(kini, perlu, 1.0 - exp(-6.0 * delta))
	badan.position.y = PUSAT_MIRING.y + kini
	_ikutkan_bentuk()


# Ban digambar tepat menempel di permukaan; ban belakang berputar lebih kencang saat selip.
func _rapikan_roda(delta: float) -> void:
	for nama in roda:
		var r: Roda = roda[nama]
		if r.get_child_count() == 0:
			continue
		var ban: Node3D = r.get_child(0)
		# Dibatasi 0,22 rad per frame supaya velg tidak terlihat berputar terbalik.
		r.putar = fmod(r.putar + clampf(r.omega * delta, -0.22, 0.22), TAU)
		ban.position = Vector3.ZERO
		ban.basis = Basis(Vector3.RIGHT, r.putar) * (dasar_roda[nama] as Basis)


# Mengganti bahan hanya saat proyek berjalan; file GLB tetap utuh.
func _atur_bahan() -> void:
	for mi: MeshInstance3D in mobil.find_children("*", "MeshInstance3D", true, false):
		for i in mi.mesh.get_surface_count():
			var b := mi.mesh.surface_get_material(i) as BaseMaterial3D
			if b == null:
				continue
			var extra: Dictionary = b.get_meta("extras", {})
			var peta: String = extra.get("textures", {}).get(SPEC, "").to_lower()
			if extra.get("shaderHash", "") in SHADER_CAT:
				b.albedo_color = WARNA[warna][1]
				b.metallic = KILAP[kilap][1]
				b.roughness = KILAP[kilap][2]
				b.metallic_specular = 0.6
				bahan_nyata.serpih(b, kilap == 0)
				continue
			if peta != "" and ResourceLoader.exists("res://peta/%s.png" % peta):
				b.roughness = 1.0
				b.roughness_texture = load("res://peta/%s.png" % peta)
				b.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
			if b.albedo_texture == null and b.resource_name.begins_with("dinghyblack"):
				b.albedo_color = Color(0.02, 0.02, 0.022)    # plastik hitam
				b.roughness = 0.45
				b.metallic_specular = 0.35
			elif b.albedo_texture == null and b.resource_name.begins_with("black"):
				b.albedo_color = Color(0.006, 0.006, 0.006)  # hitam pekat mengkilap
				b.roughness = 0.2
			elif b.resource_name.begins_with("vehicle_generic_glasswindows"):
				b.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				b.albedo_color = Color(0.015, 0.025, 0.03, 0.5)
				b.albedo_texture = load("res://tekstur/vehicle_generic_glasswindows2.png")
				b.albedo_color = Color(1, 1, 1, 0.8)
				b.metallic = 0.25
				b.metallic_specular = 0.9
				b.roughness = 0.03
			if extra.get("shaderHash", "") == bahan_nyata.SHADER_RODA:
				bahan_nyata.roda(b)


func _siapkan_animasi() -> void:
	terbuka.clear()
	pemutar.clear()
	var asal := tampilan.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if asal:
		# Satu pemutar per bagian supaya bisa dibuka bersamaan.
		for nama in PINTU:
			# Pustaka berisi satu animasi saja, agar tidak saling menimpa.
			var p := AnimationPlayer.new()
			var pustaka := AnimationLibrary.new()
			# Importer menambah jalur diam untuk bagian lain; buang jalur itu.
			var anim := asal.get_animation(nama).duplicate() as Animation
			for i in range(anim.get_track_count() - 1, -1, -1):
				if anim.track_get_key_count(i) < 2:
					anim.remove_track(i)
			pustaka.add_animation(nama, anim)
			p.add_animation_library("", pustaka)
			asal.get_parent().add_child(p)
			p.root_node = asal.root_node
			pemutar[nama] = p
			terbuka[nama] = false
	setir = tampilan.find_child("steeringwheel", true, false) as Node3D
	if setir:
		setir_awal = setir.basis


func _gerakkan(nama: String) -> void:
	if not pemutar.has(nama):
		return
	var p: AnimationPlayer = pemutar[nama]
	terbuka[nama] = not terbuka[nama]
	# Lanjutkan dari posisi sekarang kalau tombol ditekan di tengah gerakan.
	var posisi: float = p.current_animation_position if p.is_playing() else (0.0 if terbuka[nama] else 1.0)
	p.play(nama, -1, 1.2 if terbuka[nama] else -1.2, false)
	p.seek(posisi, true)


func _buat_ui() -> void:
	ui = preload("res://ui.gd").new()
	add_child(ui)


# Sentuhan di luar tombol menggeser kamera, jadi bisa sambil menekan GAS.
func _input(e: InputEvent) -> void:
	if e is InputEventScreenTouch:
		if e.pressed and jari_kamera == -1 and not ui.kena(e.position):
			jari_kamera = e.index
		elif not e.pressed and e.index == jari_kamera:
			jari_kamera = -1
	elif e is InputEventScreenDrag and e.index == jari_kamera:
		diam_kamera = 0.0
		if kamera_sopir:
			putar_kamera = clampf(putar_kamera - e.relative.x * 0.005, -2.6, 2.6)
			angkat_kamera = clampf(angkat_kamera + e.relative.y * 0.003, -0.6, 0.6)
		else:
			putar_kamera = wrapf(putar_kamera - e.relative.x * 0.007, -PI, PI)
			angkat_kamera = clampf(angkat_kamera + e.relative.y * 0.004, -0.28, 0.98)


# Nyangkut = pedal ditekan tapi mobil diam. Diberi loncatan kecil, paling banyak 4 kali.
func _bantu_lepas(delta: float) -> void:
	var arah := 0.0
	if Input.is_action_pressed("gas"):
		arah = 1.0
	elif Input.is_action_pressed("mundur"):
		arah = -1.0
	if arah == 0.0 or Input.is_action_pressed("rem_tangan"):
		waktu_nyangkut = 0.0
		loncatan = 0
		return
	if loncatan > 0 and mobil.position.distance_to(titik_nyangkut) > 2.5:
		loncatan = 0
	var tegak := mobil.global_basis.y.y
	if mobil.linear_velocity.length() > 0.8:
		waktu_nyangkut = 0.0
		return
	waktu_nyangkut += delta
	# Terbalik total dianggap parah: pakai tombol ULANG.
	if waktu_nyangkut < 1.2 or loncatan >= MAKS_LONCAT or tegak < -0.2:
		return
	if loncatan == 0:
		titik_nyangkut = mobil.position
	loncatan += 1
	waktu_nyangkut = 0.0
	var maju := mobil.global_basis.z
	maju.y = 0.0
	mobil.sleeping = false
	mobil.linear_velocity += Vector3.UP * 2.0 + maju.normalized() * arah * 2.0
	mobil.angular_velocity.y += Input.get_axis("kanan", "kiri") * 0.8
	if tegak < 0.8:    # miring di sisinya: bantu berdiri lagi
		var sumbu := mobil.global_basis.y.cross(Vector3.UP).normalized()
		mobil.linear_velocity += Vector3.UP * 1.5
		mobil.angular_velocity += sumbu * 3.0


# Benturan = kecepatan berubah mendadak sambil ada badan yang menyentuh.
func _cek_tabrakan(delta: float) -> void:
	jeda_bentur = maxf(jeda_bentur - delta, 0.0)
	var ubah := mobil.linear_velocity - laju_lama
	var keras := ubah.length()
	var keadaan := PhysicsServer3D.body_get_direct_state(mobil.get_rid())
	if jeda_bentur > 0.0 or keras < 2.0 or keadaan.get_contact_count() == 0:
		return
	var arah := ubah / keras
	# Mendarat dengan roda bukan tabrakan bodi.
	if arah.y > 0.75 and mobil.global_basis.y.y > 0.3:
		return
	# Pakai titik sentuh di sisi asal benturan.
	var kontak: Array = []
	var utama := Vector3.ZERO
	var terkuat := 0.0
	for i in keadaan.get_contact_count():
		var bobot := maxf(keadaan.get_contact_local_normal(i).dot(arah), 0.0) \
			* (keadaan.get_contact_impulse(i).length() + 1.0)
		var p := keadaan.get_contact_local_position(i)
		kontak.append([p, bobot])
		if bobot > terkuat:
			terkuat = bobot
			utama = p
	if terkuat <= 0.0:
		return
	var titik := Vector3.ZERO
	var jumlah := 0.0
	for k in kontak:
		if utama.distance_to(k[0]) < 0.6:
			titik += k[0] * k[1]
			jumlah += k[1]
	var ke_mobil := mobil.global_transform.affine_inverse()
	jeda_bentur = 0.2
	kejar.bentur(keras)
	rusak.bentur(tampilan, tampilan.global_transform.affine_inverse() * (titik / jumlah),
		(tampilan.global_basis.inverse() * arah).normalized(), keras)
	lepas.bentur(titik / jumlah, keras)
	_buat_bentuk.call_deferred()    # bentuk tabrakan ikut menyusut
	efek.tabrak(keras)


func _buat_asap() -> void:
	var bahan := StandardMaterial3D.new()
	bahan.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bahan.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bahan.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	bahan.vertex_color_use_as_albedo = true
	var gradasi := GradientTexture2D.new()
	gradasi.fill = GradientTexture2D.FILL_RADIAL
	gradasi.fill_from = Vector2(0.5, 0.5)
	gradasi.fill_to = Vector2(1.0, 0.5)
	gradasi.gradient = Gradient.new()
	gradasi.gradient.set_color(0, Color(1, 1, 1, 1))
	gradasi.gradient.set_color(1, Color(1, 1, 1, 0))
	bahan.albedo_texture = gradasi
	var lembar := QuadMesh.new()
	lembar.size = Vector2(0.7, 0.7)
	lembar.material = bahan
	asap.mesh = lembar
	asap.amount = 40
	asap.lifetime = 1.8
	asap.emitting = false
	asap.local_coords = false
	asap.position = Vector3(0, 0.95, 1.7)
	asap.direction = Vector3.UP
	asap.spread = 25.0
	asap.initial_velocity_min = 0.5
	asap.initial_velocity_max = 1.2
	asap.gravity = Vector3(0, 0.6, 0)
	asap.scale_amount_min = 0.5
	asap.scale_amount_max = 1.4
	asap.color = Color(0.62, 0.62, 0.65, 0.22)
	mobil.add_child(asap)


func _physics_process(delta: float) -> void:
	var depan := mobil.global_basis.z
	var laju := mobil.linear_velocity.dot(depan)    # m/s, negatif = mundur
	var tangan := Input.is_action_pressed("rem_tangan")
	var gas := Input.is_action_pressed("gas")
	var mundur := Input.is_action_pressed("mundur")
	var rem := 0.0
	var tekan := 0.0    # permintaan gas
	if gas:
		if laju < -1.0:
			rem = 1.0
		else:
			arah_gigi = 1
			tekan = 1.0
	elif mundur:
		if laju > 1.0:
			rem = 1.0
		else:
			arah_gigi = -1
			tekan = 0.5 * clampf((11.0 + laju) / 3.0, 0.0, 1.0)
	pedal = move_toward(pedal, tekan, delta * (4.0 if tekan > pedal else 10.0))
	_transmisi(laju, delta)
	var rasio: float = (RASIO[gigi - 1] if arah_gigi > 0 else -3.2) * GARDAN
	var putaran_roda: float = (roda.wheel_lr.omega + roda.wheel_rr.omega) / 2.0
	var rpm_roda: float = absf(putaran_roda * rasio) * 60.0 / TAU
	# Kopling masih selip saat mulai jalan.
	var rpm_mesin := maxf(rpm_roda, lerpf(RPM_DIAM, 2400.0, pedal))
	var torsi := 0.0    # total di poros roda belakang
	if jeda == 0.0 and rpm_mesin < RPM_MAKS:
		torsi = _torsi(rpm_mesin) * pedal * rasio * EFISIEN * (1.0 - 0.6 * rusak.mesin)
	if pedal < 0.05 and absf(laju) > 2.0:    # rem mesin
		torsi = -55.0 * rpm_roda / 6000.0 * rasio * signf(putaran_roda * rasio)
	if tangan:
		torsi = 0.0
	# Kontrol traksi: kurangi tenaga begitu ban belakang selip.
	var selip_belakang: float = maxf(roda.wheel_lr.slip * arah_gigi, roda.wheel_rr.slip * arah_gigi)
	# Batas torsi = cengkeraman ban belakang saat ini; sisanya dikoreksi dari slip.
	var batas_torsi: float = (roda.wheel_lr.beban + roda.wheel_rr.beban) * RADIUS * 1.05
	potong_tcs = move_toward(potong_tcs, clampf(1.0 - (selip_belakang - 0.14) * 4.0, 0.3, 1.0), delta * 10.0)
	tcs_kerja = false
	if tcs_aktif and pedal > 0.1:
		var baru := signf(torsi) * minf(absf(torsi), batas_torsi) * potong_tcs
		tcs_kerja = absf(baru) < absf(torsi) * 0.95
		torsi = baru
	# Gardan selip terbatas: roda yang lebih lambat diberi torsi lebih.
	var kunci: float = clampf((roda.wheel_lr.omega - roda.wheel_rr.omega) * 120.0, -900.0, 900.0)
	var lepas_belakang: bool = lepas.roda_lepas.has("wheel_lr") or lepas.roda_lepas.has("wheel_rr")
	for nama in roda:
		var r: Roda = roda[nama]
		var belakang := r.use_as_traction
		r.brake = rem * (1350.0 if r.position.z < 0 else 2250.0)
		r.torsi = 0.0
		if belakang and not lepas_belakang:
			r.torsi = torsi / 2.0 + (-kunci if nama == "wheel_lr" else kunci)
		r.abs_aktif = abs_aktif and not (tangan and r.position.z < 0)
		if tangan and r.position.z < 0:
			r.brake = 2600.0
		r.wheel_friction_slip = CENGKERAM
	lepas.atur_roda()
	# Hambatan udara.
	var v := mobil.linear_velocity
	mobil.apply_central_force(-v * v.length() * 0.43 - v * 4.0)
	for nama in roda:
		roda[nama].raba(mobil)
	for pasangan in [["wheel_lf", "wheel_rf", BATANG_DEPAN], ["wheel_lr", "wheel_rr", BATANG_BELAKANG]]:
		var kiri: Roda = roda[pasangan[0]]
		var kanan: Roda = roda[pasangan[1]]
		var beda: float = (kiri.tekan - kanan.tekan) * pasangan[2]
		kiri.dorong(mobil, delta, beda)
		kanan.dorong(mobil, delta, -beda)
	abs_kerja = false
	terkunci = false
	berputar = false
	for nama in roda:
		var r: Roda = roda[nama]
		abs_kerja = abs_kerja or r.abs_kerja
		terkunci = terkunci or (rem > 0.0 and r.kena and absf(r.v_maju) > 3.0 and absf(r.omega) < 1.0)
		berputar = berputar or (r.use_as_traction and r.kena and r.slip * arah_gigi > 0.25)
		# Jejak ban saat ban meluncur.
		efek.catat(nama, r.get_contact_point(), r.get_contact_normal(),
			r.kena and v.length() > 1.0 and r.gabung > 1.4)
	mengerem = rem >= 1.0 or tangan
	memundur = arah_gigi < 0 and (mundur or laju < -0.5)
	# Setir: sudut mengecil saat ngebut, plus sedikit bantuan counter-steer saat meluncur.
	var arah := Input.get_axis("kanan", "kiri")
	var batas: float = maxf(SUDUT_SETIR / (1.0 + absf(laju) / 11.0), deg_to_rad(5.0))
	var bantu := 0.0
	if laju > 6.0:
		var geser := atan2(mobil.linear_velocity.dot(mobil.global_basis.x), laju)
		bantu = clampf(signf(geser) * maxf(absf(geser) - 0.07, 0.0) * 0.8, -0.35, 0.35)
	var tujuan_setir: float = clampf(arah * batas + bantu, -SUDUT_SETIR, SUDUT_SETIR) + rusak.tarik
	mobil.steering = move_toward(mobil.steering, tujuan_setir, delta * (1.6 if arah != 0.0 else 3.0))
	for nama in roda:
		if roda[nama].use_as_steering:
			roda[nama].rotation.y = mobil.steering
	# Putaran mesin untuk suara dan speedometer.
	var tujuan_rpm := 4000.0 if tangan and gas else rpm_mesin
	rpm = move_toward(rpm, clampf(tujuan_rpm, RPM_DIAM, RPM_MAKS), 12000.0 * delta)
	_cek_tabrakan(delta)
	_jaga_celah(delta)
	_bantu_lepas(delta)
	_miringkan(delta)


func _torsi(putaran: float) -> float:
	for i in range(1, TORSI.size()):
		if putaran <= TORSI[i][0]:
			return remap(maxf(putaran, TORSI[0][0]), TORSI[i - 1][0], TORSI[i][0], TORSI[i - 1][1], TORSI[i][1])
	return TORSI[-1][1]


# Gigi dipilih dari laju mobil, bukan putaran roda, supaya ban selip tidak membuat naik gigi.
func _transmisi(laju: float, delta: float) -> void:
	jeda = maxf(jeda - delta, 0.0)
	if arah_gigi < 0 or laju < 0.5:
		gigi = 1
		return
	if jeda > 0.0:
		return
	var rpm_jalan: float = laju / RADIUS * GARDAN * 60.0 / TAU
	if gigi < RASIO.size() and rpm_jalan * RASIO[gigi - 1] > lerpf(2600.0, 6100.0, pedal):
		gigi += 1
		jeda = JEDA_GIGI
	elif gigi > 1 and rpm_jalan * RASIO[gigi - 2] < lerpf(2000.0, 4600.0, pedal):
		gigi -= 1
		jeda = JEDA_GIGI


# Bodi miring ke luar saat belok, menunduk saat rem, mendongak saat gas.
func _miringkan(delta: float) -> void:
	var percepatan := (mobil.linear_velocity - laju_lama) / delta
	laju_lama = mobil.linear_velocity
	var lokal := mobil.global_basis.inverse() * percepatan
	var halus := 1.0 - exp(-7.0 * delta)
	badan.rotation.z = lerpf(badan.rotation.z, clampf(lokal.x * 0.002, -0.012, 0.012), halus)
	badan.rotation.x = lerpf(badan.rotation.x, clampf(-lokal.z * 0.002, -0.012, 0.012), halus)


func _pindah(posisi: Vector3) -> void:
	mobil.linear_velocity = Vector3.ZERO
	mobil.angular_velocity = Vector3.ZERO
	mobil.global_transform = Transform3D(Basis.IDENTITY, posisi)
	selisih_kamera = Vector3(0, 2.0, -5.2)
	kamera.position = posisi + selisih_kamera
	gigi = 1
	jeda = 0.0
	pedal = 0.0
	arah_gigi = 1
	for r in roda.values():
		r.reset()
	rpm = RPM_DIAM
	laju_lama = Vector3.ZERO
	badan.rotation = Vector3.ZERO
	efek.hapus_jejak()
	putar_kamera = 0.0
	angkat_kamera = 0.0
	kejar.reset()
	waktu_nyangkut = 0.0
	loncatan = 0


func _process(delta: float) -> void:
	if Input.is_action_just_pressed("kamera"):
		kamera_sopir = not kamera_sopir
		putar_kamera = 0.0
		angkat_kamera = 0.0
	if Input.is_action_just_pressed("warna"):
		warna = (warna + 1) % WARNA.size()
		_atur_bahan()
		ui.tampilkan(WARNA[warna][0])
	if Input.is_action_just_pressed("kilap"):
		kilap = (kilap + 1) % KILAP.size()
		_atur_bahan()
		ui.tampilkan(KILAP[kilap][0])
	for nama in PINTU:
		if Input.is_action_just_pressed(nama):
			_gerakkan(nama)
	if Input.is_action_just_pressed("kotor"):
		bahan_nyata.atur_kotor(not bahan_nyata.kotor)
		ui.tampilkan("Mobil " + ("kotor" if bahan_nyata.kotor else "bersih"))
	if Input.is_action_just_pressed("lampu"):
		visual.lampu_depan = not visual.lampu_depan
		ui.tampilkan("Lampu " + ("nyala" if visual.lampu_depan else "mati"))
	if Input.is_action_just_pressed("abs"):
		abs_aktif = not abs_aktif
		ui.tampilkan("ABS " + ("aktif" if abs_aktif else "mati"))
	if Input.is_action_just_pressed("tcs"):
		tcs_aktif = not tcs_aktif
		ui.tampilkan("TCS " + ("aktif" if tcs_aktif else "mati"))
	asap.emitting = rusak.mesin >= 0.5    # asap hanya kalau mesin (depan) rusak
	_rapikan_roda(delta)
	efek.suara(rpm, Input.is_action_pressed("gas"), delta)
	if setir:
		setir.basis = setir_awal * Basis(Vector3.UP, -mobil.steering * 4.0)
	if Input.is_action_just_pressed("model"):
		indeks = 1 - indeks
		_pasang_model()
	if Input.is_action_just_pressed("zona"):
		zona = (zona + 1) % arena.ZONA.size()
		_pindah(arena.ZONA[zona][1])
		ui.tampilkan(arena.ZONA[zona][0])
	if Input.is_action_just_pressed("ulang") or mobil.position.y < -5:
		arena.buat()
		rusak.perbaiki()
		lepas.perbaiki()
		_buat_bentuk.call_deferred()
		_atur_bahan()
		_pindah(arena.ZONA[zona][1])
	var t := mobil.global_transform
	if kamera_sopir:
		kamera.fov = 80
		# Mata sopir ikut miring bersama bodi.
		var k := badan.global_transform
		kamera.global_position = k * (Vector3(0.38, 0.99, -0.3) - PUSAT_MIRING)
		var pandang := Basis(Vector3.UP, putar_kamera) * Basis(Vector3.RIGHT, angkat_kamera) * Vector3(0, -0.17, 4.3)
		kamera.look_at(kamera.global_position + k.basis * pandang, k.basis.y)
	else:
		# Saat jalan dan layar tidak disentuh, kamera kembali ke belakang mobil.
		diam_kamera += delta
		if jari_kamera == -1 and diam_kamera > 2.5 and mobil.linear_velocity.length() > 3.0:
			putar_kamera = lerp_angle(putar_kamera, 0.0, 1.0 - exp(-2.0 * delta))
		var hasil := kejar.hitung(mobil, mobil.linear_velocity, putar_kamera, angkat_kamera, delta)
		kamera.fov = kejar.fov
		var tujuan: Vector3 = t.origin + hasil[0]
		# Yang dihaluskan hanya selisihnya, supaya kamera tidak tertinggal saat ngebut.
		selisih_kamera = selisih_kamera.lerp(tujuan - t.origin, 1.0 - exp(-10.0 * delta))
		kamera.global_position = t.origin + selisih_kamera
		var sinar := PhysicsRayQueryParameters3D.create(t.origin + Vector3.UP * 1.2,
			kamera.global_position, 1, [mobil.get_rid()])
		var kena := get_world_3d().direct_space_state.intersect_ray(sinar)
		if kena and kena.collider is StaticBody3D:
			kamera.global_position = kena.position + kena.normal * 0.2
		kamera.look_at(t.origin + hasil[1])
		kejar.goyang(kamera, mobil.linear_velocity.length(), delta)
	var kmj := mobil.linear_velocity.length() * 3.6
	var tulisan_gigi := "R" if mobil.linear_velocity.dot(t.basis.z) < -0.5 else str(gigi)
	ui.perbarui(roundi(kmj), tulisan_gigi, rpm, rusak.total, abs_aktif, tcs_aktif, delta)
	if loncatan >= MAKS_LONCAT:
		ui.tampilkan("Masih nyangkut: tekan ulang")
