extends Node3D

# Angka dari handling.meta (16CHALLENGER), disesuaikan untuk fisika Godot.
const MASSA := 1900.0
const GAYA_GAS := 0.45 * MASSA * 9.8 / 2.0      # fInitialDriveForce, roda belakang
const KECEPATAN_MAKS := 145.0 / 3.6             # fInitialDriveMaxFlatVel
const REM_TOTAL := 0.9 * MASSA * 9.8 / 60.0     # fBrakeForce, impuls per langkah
const REM_DEPAN := 0.425                        # fBrakeBiasFront
const SUDUT_SETIR := deg_to_rad(40.0)           # fSteeringLock
const CENGKERAM := 2.5                          # fTractionCurveMax
const RADIUS := 0.368                           # dari mesh roda
const MODEL := ["res://model/16challenger_hi_anim.glb", "res://model/16challenger_anim.glb"]

var mobil := VehicleBody3D.new()
var roda := {}
var dasar_roda := {}
var putar_ekstra := 0.0    # putaran tambahan ban belakang saat selip
var bentuk_bodi := CollisionShape3D.new()
var tampilan: Node3D
var indeks := 0
var kamera := Camera3D.new()
var kamera_sopir := false
var ui: CanvasLayer
var arena: Node3D
var zona := 0

# Transmisi otomatis 5 gigi: dorongan, kecepatan saat RPM penuh, dan titik naik gigi (km/jam).
const DORONG := [1.0, 0.85, 0.7, 0.58, 0.48]
const PUNCAK := [42.0, 72.0, 102.0, 130.0, 150.0]
const NAIK := [38.0, 66.0, 94.0, 120.0]
const JEDA_GIGI := 0.3    # detik tanpa dorongan saat pindah gigi
const RPM_DIAM := 800.0
const RPM_MAKS := 6500.0
# Penahan supaya mobil tidak mudah terbalik.
const ANTI_GULING := 15000.0
const REDAM_GULING := 2500.0
const PUSAT_MIRING := Vector3(0, 0.55, 0)

var gigi := 1
var jeda := 0.0
var rpm := RPM_DIAM
var abs_aktif := true
var tcs_aktif := true
var abs_kerja := false
var tcs_kerja := false
var terkunci := false    # roda mengunci (ABS mati)
var berputar := false    # ban belakang selip (TCS mati)
var waktu_rem := 0.0
var laju_lama := Vector3.ZERO
var badan := Node3D.new()    # hanya tampilan bodi yang miring; roda dan fisika tidak
var efek: Node3D
const JARAK_KAMERA := 5.36    # 20% lebih dekat dari sebelumnya (6.7)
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
var warna := 0

# Warna utama dari carvariations.meta (nomor warna GTA; nilai RGB perkiraan).
const WARNA := [
	["Perak", Color("999da0")], ["Biru Surf", Color("4463a8")], ["Merah Formula", Color("b5121b")],
	["Hitam", Color("0d1116")], ["Putih Frost", Color("e6e6e6")], ["Ungu Malam", Color("26154a")],
	["Biru Tua Doff", Color("132447")]]
# [nama, metallic, roughness]
const KILAP := [["Metalik", 0.65, 0.22], ["Mengkilap", 0.15, 0.06], ["Doff", 0.1, 0.75]]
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
		"abs": [KEY_B], "tcs": [KEY_T],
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
	env.sky.sky_material = ProceduralSkyMaterial.new()
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.6
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var matahari := DirectionalLight3D.new()
	matahari.rotation_degrees = Vector3(-50, 35, 0)
	matahari.light_energy = 0.8
	matahari.shadow_enabled = true
	add_child(matahari)
	_kotak(Vector3(600, 1, 600), Vector3(0, -0.5, 0), Color(0.22, 0.23, 0.25))
	# Garis dan rintangan supaya gerak mobil terasa.
	for i in range(-30, 31):
		_kotak(Vector3(0.2, 0.01, 4), Vector3(0, 0.0, i * 9), Color.WHITE)
		for x in [-9.0, 9.0]:
			_kotak(Vector3(0.6, 1.0, 0.6), Vector3(x, 0.5, i * 9), Color(0.9, 0.45, 0.1))


func _buat_mobil() -> void:
	mobil.mass = MASSA
	mobil.position.y = 0.2
	mobil.center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	mobil.center_of_mass = Vector3(0, 0.2, 0.05)
	mobil.angular_damp = 0.2
	# Redaman bawaan Godot menumpuk dengan hambatan udara; tanpa ini mentok 90 km/jam.
	mobil.linear_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	mobil.linear_damp = 0.0
	mobil.add_child(bentuk_bodi)
	for data in [["wheel_lf", 0.8, 1.55], ["wheel_rf", -0.8, 1.55],
			["wheel_lr", 0.77, -1.39], ["wheel_rr", -0.77, -1.39]]:
		var r := VehicleWheel3D.new()
		r.position = Vector3(data[1], 0.31, data[2])
		r.wheel_radius = RADIUS
		r.wheel_rest_length = 0.15
		r.suspension_travel = 0.15
		r.suspension_stiffness = 40.0
		r.suspension_max_force = 30000.0
		r.damping_compression = 3.2
		r.damping_relaxation = 3.8
		r.wheel_friction_slip = CENGKERAM
		r.wheel_roll_influence = 0.1
		r.use_as_steering = data[2] > 0
		r.use_as_traction = data[2] < 0
		mobil.add_child(r)
		roda[data[0]] = r
	badan.position = PUSAT_MIRING
	mobil.add_child(badan)
	add_child(mobil)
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
		var r: VehicleWheel3D = roda[nama]
		for anak in r.get_children():
			anak.free()
		var salinan := MeshInstance3D.new()
		salinan.mesh = asli.mesh
		salinan.basis = Basis(Vector3.UP, PI) * dasar if r.position.x < 0 else dasar
		r.add_child(salinan)
		dasar_roda[nama] = salinan.basis
	asli.visible = false
	_atur_bahan()
	if bentuk_bodi.shape == null:
		_buat_bentuk()


# Bentuk tabrakan mengikuti bodi yang terlihat, supaya sentuhan pas di permukaannya.
func _buat_bentuk() -> void:
	var arah: Array[Vector3] = [Vector3.UP, Vector3.DOWN]
	for i in 16:
		for y in [-0.6, 0.0, 0.6]:
			arah.append(Vector3(cos(i * TAU / 16), y, sin(i * TAU / 16)).normalized())
	var jauh := PackedFloat32Array()
	jauh.resize(arah.size())
	jauh.fill(-INF)
	var titik := PackedVector3Array()
	titik.resize(arah.size())
	var ke_mobil := Transform3D(Basis(Vector3.UP, PI))
	for mi: MeshInstance3D in tampilan.find_children("*", "MeshInstance3D", true, false):
		if not mi.is_visible_in_tree():
			continue
		var xf := ke_mobil * (tampilan.global_transform.affine_inverse() * mi.global_transform)
		for s in mi.mesh.get_surface_count():
			var v: PackedVector3Array = mi.mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]
			for i in range(0, v.size(), 4):
				var p := xf * v[i]
				p.x = clampf(p.x, -0.98, 0.98)    # spion tidak ikut menahan bodi
				# Kolong tetap tinggi dan serong supaya tidak tersangkut di tanjakan.
				p.y = maxf(p.y, 0.12 + maxf(absf(p.z) - 1.8, 0.0) * 0.45)
				for k in arah.size():
					var d := arah[k].dot(p)
					if d > jauh[k]:
						jauh[k] = d
						titik[k] = p
	var b := ConvexPolygonShape3D.new()
	b.points = titik
	bentuk_bodi.shape = b


# Ban digambar tepat menempel di permukaan; ban belakang berputar lebih kencang saat selip.
func _rapikan_roda(delta: float) -> void:
	var bakar := Input.is_action_pressed("gas") and Input.is_action_pressed("rem_tangan") \
		and mobil.linear_velocity.length() < 2.0
	if berputar or bakar:
		putar_ekstra = fmod(putar_ekstra + 30.0 * delta, TAU)
	for nama in roda:
		var r: VehicleWheel3D = roda[nama]
		if r.get_child_count() == 0:
			continue
		var ban: Node3D = r.get_child(0)
		ban.position = Vector3.ZERO
		if r.is_in_contact():
			ban.global_position = r.get_contact_point() + r.get_contact_normal() * RADIUS
		if r.use_as_traction:
			ban.basis = Basis(Vector3.RIGHT, putar_ekstra) * (dasar_roda[nama] as Basis)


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
				b.metallic = 0.7
				b.metallic_specular = 1.0
				b.roughness = 0.02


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
	rusak.bentur(tampilan, tampilan.global_transform.affine_inverse() * (titik / jumlah),
		(tampilan.global_basis.inverse() * arah).normalized(), keras)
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
	asap.color = Color(0.3, 0.3, 0.32, 0.4)
	mobil.add_child(asap)


func _physics_process(delta: float) -> void:
	var depan := mobil.global_basis.z
	var laju := mobil.linear_velocity.dot(depan)    # m/s, negatif = mundur
	var gaya := 0.0
	var rem := 0.0
	var tangan := Input.is_action_pressed("rem_tangan")
	_transmisi(maxf(laju, 0.0) * 3.6, delta)
	if Input.is_action_pressed("gas"):
		if laju < -1.0:
			rem = 1.0
		elif jeda == 0.0:
			gaya = GAYA_GAS * DORONG[gigi - 1] * clampf((KECEPATAN_MAKS - laju) / 8.0, 0.0, 1.0)
	elif Input.is_action_pressed("mundur"):
		if laju > 1.0:
			rem = 1.0
		else:
			gaya = -GAYA_GAS * 0.4 * clampf((11.0 + laju) / 3.0, 0.0, 1.0)
	else:
		rem = 0.04    # engine brake
	if tangan:
		gaya = 0.0
	gaya *= 1.0 - 0.6 * rusak.mesin    # mesin rusak, tenaga turun
	# Kontrol traksi: tenaga besar di kecepatan rendah atau saat belok membuat ban selip.
	var rawan := gaya > 0.0 and (laju * 3.6 < 45.0 or (absf(mobil.steering) > 0.12 and laju * 3.6 < 90.0))
	tcs_kerja = rawan and tcs_aktif
	berputar = rawan and not tcs_aktif
	if tcs_kerja:
		gaya *= 0.9
	elif berputar:
		gaya *= 0.8
	# ABS: tanpa ABS, rem penuh membuat roda mengunci.
	var rem_keras := rem >= 1.0 and absf(laju) > 3.0
	waktu_rem = waktu_rem + delta if rem_keras else 0.0
	abs_kerja = rem_keras and abs_aktif
	terkunci = rem_keras and not abs_aktif and waktu_rem > 0.15
	if terkunci:
		rem = 0.75
	# Hambatan udara dan gelinding.
	var v := mobil.linear_velocity
	mobil.apply_central_force(-v * v.length() * 0.5 - v * 25.0)
	# Penahan guling (hanya sumbu memanjang, tanjakan tidak terpengaruh).
	var koreksi := mobil.global_basis.y.cross(Vector3.UP).dot(depan)
	mobil.apply_torque(depan * (koreksi * ANTI_GULING - mobil.angular_velocity.dot(depan) * REDAM_GULING))
	mobil.engine_force = gaya
	for nama in roda:
		var r: VehicleWheel3D = roda[nama]
		var belakang := r.use_as_traction
		var bagian := (1.0 - REM_DEPAN if belakang else REM_DEPAN) / 2.0
		r.brake = REM_TOTAL * bagian * rem
		var cengkeram := 1.0
		if terkunci:
			cengkeram = 0.5 if belakang else 0.12
		if berputar and belakang:
			cengkeram = 0.35    # ban selip
		if tangan and belakang:
			r.brake = REM_TOTAL * 0.6 / 2.0
			cengkeram = minf(cengkeram, 0.55)
		r.wheel_friction_slip = CENGKERAM * cengkeram
		# Jejak ban: roda terkunci, berputar, rem tangan, atau bergeser ke samping.
		var selip := false
		if r.is_in_contact() and v.length() > 1.0:
			var v_roda := v + mobil.angular_velocity.cross(r.global_position - mobil.global_position)
			selip = terkunci or (belakang and (berputar or tangan)) \
				or absf(v_roda.dot(r.global_basis.x.normalized())) > 2.5
		efek.catat(nama, r.get_contact_point(), r.get_contact_normal(), selip)
	var arah := Input.get_axis("kanan", "kiri")
	var batas := SUDUT_SETIR / (1.0 + absf(laju) / 12.0)
	mobil.steering = move_toward(mobil.steering, arah * batas + rusak.tarik, delta * 1.8)
	_cek_tabrakan(delta)
	_bantu_lepas(delta)
	_putaran(laju, delta)
	_miringkan(delta)


func _transmisi(kmj: float, delta: float) -> void:
	jeda = maxf(jeda - delta, 0.0)
	if jeda > 0.0:
		return
	if gigi <= NAIK.size() and kmj >= NAIK[gigi - 1]:
		gigi += 1
		jeda = JEDA_GIGI
	elif gigi > 1 and kmj < NAIK[gigi - 2] - 12.0:
		gigi -= 1
		jeda = JEDA_GIGI


func _putaran(laju: float, delta: float) -> void:
	var gas := Input.is_action_pressed("gas")
	var tujuan: float = absf(laju) * 3.6 / PUNCAK[gigi - 1] * RPM_MAKS
	if gas and gigi == 1:
		tujuan = maxf(tujuan, 2600.0)    # kopling masih selip saat mulai jalan
	if berputar:
		tujuan = maxf(tujuan + 1800.0, 4500.0)
	if gas and Input.is_action_pressed("rem_tangan"):
		tujuan = 4000.0
	rpm = move_toward(rpm, clampf(tujuan, RPM_DIAM, RPM_MAKS), 12000.0 * delta)


# Bodi miring ke luar saat belok, menunduk saat rem, mendongak saat gas.
func _miringkan(delta: float) -> void:
	var percepatan := (mobil.linear_velocity - laju_lama) / delta
	laju_lama = mobil.linear_velocity
	var lokal := mobil.global_basis.inverse() * percepatan
	var halus := 1.0 - exp(-7.0 * delta)
	badan.rotation.z = lerpf(badan.rotation.z, clampf(lokal.x * 0.007, -0.07, 0.07), halus)
	badan.rotation.x = lerpf(badan.rotation.x, clampf(-lokal.z * 0.005, -0.045, 0.045), halus)


func _pindah(posisi: Vector3) -> void:
	mobil.linear_velocity = Vector3.ZERO
	mobil.angular_velocity = Vector3.ZERO
	mobil.global_transform = Transform3D(Basis.IDENTITY, posisi)
	selisih_kamera = Vector3(0, 2.0, -5.2)
	kamera.position = posisi + selisih_kamera
	gigi = 1
	jeda = 0.0
	rpm = RPM_DIAM
	laju_lama = Vector3.ZERO
	badan.rotation = Vector3.ZERO
	efek.hapus_jejak()
	putar_kamera = 0.0
	angkat_kamera = 0.0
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
		kamera.fov = 65
		var datar := Vector3(t.basis.z.x, 0, t.basis.z.z).normalized()
		# Saat jalan dan layar tidak disentuh, kamera kembali ke belakang mobil.
		diam_kamera += delta
		if jari_kamera == -1 and diam_kamera > 2.5 and mobil.linear_velocity.length() > 3.0:
			putar_kamera = lerp_angle(putar_kamera, 0.0, 1.0 - exp(-2.0 * delta))
		var sudut := deg_to_rad(13.8) + angkat_kamera
		var belakang := -datar.rotated(Vector3.UP, putar_kamera) * cos(sudut) + Vector3.UP * sin(sudut)
		var tujuan := t.origin + Vector3.UP * 0.7 + belakang * JARAK_KAMERA
		# Yang dihaluskan hanya selisihnya, supaya kamera tidak tertinggal saat ngebut.
		selisih_kamera = selisih_kamera.lerp(tujuan - t.origin, 1.0 - exp(-8.0 * delta))
		kamera.global_position = t.origin + selisih_kamera
		kamera.look_at(t.origin + Vector3.UP * 0.7)
	var kmj := mobil.linear_velocity.length() * 3.6
	var tulisan_gigi := "R" if mobil.linear_velocity.dot(t.basis.z) < -0.5 else str(gigi)
	ui.perbarui(roundi(kmj), tulisan_gigi, rpm, rusak.total, abs_aktif, tcs_aktif, delta)
	if loncatan >= MAKS_LONCAT:
		ui.tampilkan("Masih nyangkut: tekan ulang")
