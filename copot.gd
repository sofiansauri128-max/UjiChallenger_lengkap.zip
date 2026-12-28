extends Node3D
# Bagian longgar/terlepas dan kaca pecah. titik dan arah memakai ruang model (depan = -Z).

# nama simpul: [nilai longgar, nilai lepas]
const BATAS := {"bonnet": [11.0, 27.0], "boot": [13.0, 30.0], "bumper_f": [11.0, 26.0],
	"bumper_r": [11.0, 26.0], "door_dside_f": [14.0, 32.0], "door_pside_f": [14.0, 32.0],
	"headlight_l": [99.0, 11.0], "headlight_r": [99.0, 11.0], "taillight_l": [99.0, 11.0],
	"taillight_r": [99.0, 11.0]}
const ANIM := {"bonnet": "kap", "boot": "bagasi", "door_dside_f": "pintu_kiri", "door_pside_f": "pintu_kanan"}
const KACA := ["windscreen", "windscreen_r", "window_lf", "window_rf", "window_lr", "window_rr"]
const MAKS_SERPIH := 600

var m: Node3D          # main.gd
var nilai := {}
var tingkat := {}      # 1 longgar/pecah, 2 lepas
var lubang := {}       # titik benturan tiap kaca yang pecah
var _sembunyi: Array = []
var _miring := {}
var _puing: Array = []
var _serpih := [[], []]    # 0 = ikut mobil, 1 = jatuh ke dunia
var _mm: Array = []
var _ke := [0, 0]
var _tinggi := {}


func siapkan(utama: Node3D) -> void:
	m = utama
	var bahan := StandardMaterial3D.new()
	bahan.albedo_color = Color(0.65, 0.82, 0.86, 0.8)
	bahan.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bahan.cull_mode = BaseMaterial3D.CULL_DISABLED
	bahan.metallic = 0.6
	bahan.roughness = 0.05
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3(-0.022, 0, -0.012), Vector3(0.026, 0, -0.004), Vector3(-0.004, 0, 0.024)])
	a[Mesh.ARRAY_NORMAL] = PackedVector3Array([Vector3.UP, Vector3.UP, Vector3.UP])
	var keping := ArrayMesh.new()
	keping.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	keping.surface_set_material(0, bahan)
	for i in 2:
		var n := MultiMeshInstance3D.new()
		n.multimesh = MultiMesh.new()
		n.multimesh.transform_format = MultiMesh.TRANSFORM_3D
		n.multimesh.mesh = keping
		n.multimesh.instance_count = MAKS_SERPIH
		n.multimesh.visible_instance_count = 0
		n.custom_aabb = AABB(Vector3(-500, -5, -500), Vector3(1000, 50, 1000))
		_mm.append(n)
	m.badan.add_child(_mm[0])
	_mm[0].position = -m.PUSAT_MIRING
	_mm[0].rotation.y = PI
	add_child(_mm[1])


func _simpul(nama: String) -> Node3D:
	return m.tampilan.find_child(nama, true, false) as Node3D


# kotak bagian dalam ruang model
func _kotak(n: Node3D) -> AABB:
	var hasil := AABB()
	var ada := false
	var balik: Transform3D = m.tampilan.global_transform.affine_inverse()
	for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		if not mi.visible:
			continue
		var k: AABB = balik * mi.global_transform * mi.mesh.get_aabb()
		hasil = hasil.merge(k) if ada else k
		ada = true
	return hasil


func _jarak(k: AABB, p: Vector3) -> float:
	return p.distance_to(p.clamp(k.position, k.end))


func bentur(titik: Vector3, arah: Vector3, keras: float) -> void:
	if keras < 6.0:
		return
	keras = keras * keras / 14.0    # tenaga benturan naik sesuai kuadrat kecepatan
	for nama in KACA:
		var n := _simpul(nama)
		if n == null or tingkat.has(nama):
			continue
		var k := _kotak(n)
		if k.size == Vector3.ZERO:
			continue
		nilai[nama] = nilai.get(nama, 0.0) + keras * maxf(1.0 - _jarak(k, titik) / 1.3, 0.0)
		if nilai[nama] >= (19.0 if nama == "windscreen" else 8.0):
			tingkat[nama] = 1
			lubang[nama] = titik.clamp(k.position, k.end)
			_pecah(nama, true)
	for nama in BATAS:
		var n := _simpul(nama)
		if n == null or tingkat.get(nama, 0) == 2:
			continue
		var k := _kotak(n)
		if k.size == Vector3.ZERO:
			continue
		# sedikit acak supaya hasil tabrakan tidak selalu sama
		nilai[nama] = nilai.get(nama, 0.0) + keras * maxf(1.0 - _jarak(k, titik) / 1.1, 0.0) * randf_range(0.8, 1.25)
		if nilai[nama] >= BATAS[nama][1]:
			_lepas(nama, arah)
		elif nilai[nama] >= BATAS[nama][0] and not tingkat.has(nama):
			tingkat[nama] = 1
			_longgar(nama)


func _longgar(nama: String) -> void:
	if ANIM.has(nama):
		if m.pemutar.has(ANIM[nama]):
			var p: AnimationPlayer = m.pemutar[ANIM[nama]]
			p.play(ANIM[nama])
			p.seek(0.3 if nama == "bonnet" else 0.18, true)
			p.pause()
		return
	var n := _simpul(nama)    # bumper menggantung di satu sisi
	var k := _kotak(n)
	_miring[n] = n.transform
	var induk: Transform3D = (n.get_parent() as Node3D).global_transform.affine_inverse() * m.tampilan.global_transform
	var sisi := 1.0 if hash(nama + str(nilai[nama])) % 2 == 0 else -1.0
	var poros := induk * (k.get_center() + Vector3(sisi * k.size.x * 0.45, k.size.y * 0.2, 0))
	var putar := Basis((induk.basis * Vector3.BACK).normalized(), sisi * 0.06)
	n.transform = Transform3D(putar, poros - putar * poros) * n.transform


func _lepas(nama: String, arah: Vector3) -> void:
	var n := _simpul(nama)
	if n == null:
		return
	tingkat[nama] = 2
	var daftar: Array = n.find_children("*", "MeshInstance3D", true, false).filter(func(x): return x.visible)
	if daftar.is_empty():
		return
	var k: AABB = m.tampilan.global_transform * _kotak(n)
	var b := RigidBody3D.new()
	b.mass = 6.0 if nama.ends_with("light_l") or nama.ends_with("light_r") else 18.0
	b.collision_layer = 2    # mobil tidak terdorong oleh puing
	b.collision_mask = 3
	b.continuous_cd = true
	var bentuk := CollisionShape3D.new()
	var lambung := ConvexPolygonShape3D.new()
	var titik := PackedVector3Array()
	for mi: MeshInstance3D in daftar:
		for t in mi.mesh.create_convex_shape().points:
			titik.append(mi.global_transform * t - k.get_center())
	lambung.points = titik
	bentuk.shape = lambung
	b.add_child(bentuk)
	add_child(b)
	b.global_position = k.get_center()
	for mi: MeshInstance3D in daftar:
		var salin := MeshInstance3D.new()
		salin.mesh = mi.mesh
		b.add_child(salin)
		salin.global_transform = mi.global_transform
		mi.visible = false
		_sembunyi.append(mi)
	var luar: Vector3 = k.get_center() - m.mobil.global_position
	luar.y = 0.0
	var lempar := randf() < 0.65    # sisanya hanya lepas lalu jatuh berputar
	b.linear_velocity = m.laju_lama * 0.8 + luar.normalized() * randf_range(1.0, 4.0) \
		+ Vector3.UP * (randf_range(3.0, 6.0) if lempar else 1.0)
	b.angular_velocity = Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * (10.0 if lempar else 3.5)
	b.add_collision_exception_with(m.mobil)
	get_tree().create_timer(0.8).timeout.connect(func():
		if is_instance_valid(b):
			b.remove_collision_exception_with(m.mobil))
	_puing.append(b)
	if _puing.size() > 20:
		_puing.pop_front().queue_free()
	_tinggi.clear()


func _pecah(nama: String, serpih: bool) -> void:
	var balik: Transform3D = m.tampilan.global_transform.affine_inverse()
	for mi: MeshInstance3D in _simpul(nama).find_children("*", "MeshInstance3D", true, false):
		if not mi.visible:
			continue
		var d: Dictionary = m.rusak._siapkan(mi)
		var xf := balik * mi.global_transform
		var acak := RandomNumberGenerator.new()
		acak.seed = hash(nama)
		for s: Dictionary in d.s:
			var bahan := s.bahan as Material
			if bahan == null or not (bahan.resource_name.contains("glass") or bahan.resource_name == "retak"):
				continue
			var v: PackedVector3Array = s.a[Mesh.ARRAY_VERTEX]
			var idx = s.a[Mesh.ARRAY_INDEX]
			var tri := PackedVector3Array()
			if idx == null:
				tri = v
			else:
				for i in idx:
					tri.append(v[i])
			# tepi = sisi yang hanya dipakai satu segitiga (menempel di bingkai)
			var sisi := {}
			for i in range(0, tri.size(), 3):
				for j in 3:
					var p := tri[i + j].snappedf(0.002)
					var q := tri[i + (j + 1) % 3].snappedf(0.002)
					var kunci := [p, q] if p < q else [q, p]
					sisi[kunci] = sisi.get(kunci, 0) + 1
			var tepi := sisi.keys().filter(func(x): return sisi[x] == 1)
			var sisa := PackedVector3Array()
			var antre: Array = []
			for i in range(0, tri.size(), 3):
				antre.append([tri[i], tri[i + 1], tri[i + 2]])
			while not antre.is_empty():
				var t: Array = antre.pop_back()
				var p: Vector3 = t[0]
				var q: Vector3 = t[1]
				var r: Vector3 = t[2]
				var a := p.distance_to(q)
				var b := q.distance_to(r)
				var c := r.distance_to(p)
				var panjang := maxf(a, maxf(b, c))
				if panjang > 0.09:    # potong kecil-kecil supaya pecahannya bergerigi
					if a == panjang:
						antre.append_array([[p, (p + q) / 2, r], [(p + q) / 2, q, r]])
					elif b == panjang:
						antre.append_array([[q, (q + r) / 2, p], [(q + r) / 2, r, p]])
					else:
						antre.append_array([[r, (r + p) / 2, q], [(r + p) / 2, p, q]])
					continue
				var tengah := (p + q + r) / 3.0
				var tinggal := false
				if nama == "windscreen":    # kaca depan berlapis: hanya berlubang
					tinggal = (xf * tengah).distance_to(lubang[nama]) > 0.22 + acak.randf() * 0.2
				else:
					var batas := 0.015 + pow(acak.randf(), 3.0) * 0.14
					for e in tepi:
						if Geometry3D.get_closest_point_to_segment(tengah, e[0], e[1]).distance_to(tengah) < batas:
							tinggal = true
							break
				if tinggal:
					sisa.append_array([p, q, r])
				elif serpih and acak.randf() < 0.6:
					_tabur(xf * tengah)
			var baru := []
			baru.resize(Mesh.ARRAY_MAX)
			var normal := PackedVector3Array()
			for i in range(0, sisa.size(), 3):
				var nn := (sisa[i + 2] - sisa[i]).cross(sisa[i + 1] - sisa[i]).normalized()
				normal.append_array([nn, nn, nn])
			baru[Mesh.ARRAY_VERTEX] = sisa
			baru[Mesh.ARRAY_NORMAL] = normal
			s.a = baru
			s.awal = sisa.duplicate()
			s.format = 0
		m.rusak.bangun(mi)


# tinggi permukaan mobil per petak 10 cm, untuk tempat serpihan mendarat
func _lantai(p: Vector3) -> float:
	if _tinggi.is_empty():
		var balik: Transform3D = m.tampilan.global_transform.affine_inverse()
		for mi: MeshInstance3D in m.tampilan.find_children("*", "MeshInstance3D", true, false):
			if not mi.visible or KACA.has(str(mi.get_parent().name)):
				continue
			var xf := balik * mi.global_transform
			for s in mi.mesh.get_surface_count():
				var v: PackedVector3Array = mi.mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]
				for i in range(0, v.size(), 3):
					var q := xf * v[i]
					var kunci := Vector2i(floori(q.x * 10), floori(q.z * 10))
					if not _tinggi.has(kunci):
						_tinggi[kunci] = {}
					_tinggi[kunci][snappedf(q.y, 0.03)] = true
	var hasil := -INF
	for y in _tinggi.get(Vector2i(floori(p.x * 10), floori(p.z * 10)), {}):
		if y < p.y - 0.04 and y > hasil:
			hasil = y
	return hasil


func _tabur(p: Vector3) -> void:
	var luar := Vector3(p.x, p.y - 0.8, 0).normalized()
	var goyang := Vector3(randf_range(-1, 1), randf_range(-0.5, 1), randf_range(-1, 1))
	var s := {"r": Vector3(randf() * TAU, randf() * TAU, randf() * TAU),
		"w": Vector3(randf_range(-12, 12), randf_range(-12, 12), randf_range(-12, 12)),
		"diam": false, "besar": randf_range(0.5, 1.5)}
	var jenis := 0
	var masuk := p - luar * 0.12    # sebagian jatuh ke kabin, kap, dan bagasi
	var y := _lantai(masuk) if randf() < 0.5 else -INF
	if y > -INF:
		s.p = masuk
		s.v = goyang * 0.35
		s.lantai = y + 0.008
	else:
		jenis = 1
		var g: Transform3D = m.tampilan.global_transform
		s.p = g * p
		s.v = m.laju_lama * 0.7 + g.basis * (luar * randf_range(0.5, 3.0) + goyang)
		s.lantai = 0.012
	var i: int = _ke[jenis] % MAKS_SERPIH
	_ke[jenis] += 1
	if i < _serpih[jenis].size():
		_serpih[jenis][i] = s
	else:
		_serpih[jenis].append(s)
	_mm[jenis].multimesh.visible_instance_count = _serpih[jenis].size()
	_gambar(jenis, i, s)


func _gambar(jenis: int, i: int, s: Dictionary) -> void:
	var dasar := Basis.from_euler(s.r).scaled(Vector3.ONE * s.besar)
	_mm[jenis].multimesh.set_instance_transform(i, Transform3D(dasar, s.p))


func _process(delta: float) -> void:
	for jenis in 2:
		for i in _serpih[jenis].size():
			var s: Dictionary = _serpih[jenis][i]
			if s.diam:
				continue
			s.v.y -= 9.8 * delta
			s.p += s.v * delta
			s.r += s.w * delta
			if s.p.y <= s.lantai:
				s.p.y = s.lantai
				s.r = Vector3(0, s.r.y, 0)    # rebah
				s.diam = true
			_gambar(jenis, i, s)


func _physics_process(_delta: float) -> void:
	# kap atau pintu yang longgar bisa diterbangkan angin saat ngebut
	var laju: float = m.mobil.linear_velocity.length()
	for nama in ["bonnet", "boot", "door_dside_f", "door_pside_f"]:
		if tingkat.get(nama, 0) == 1 and laju > (22.0 if nama == "bonnet" else 28.0):
			_lepas(nama, Vector3.UP)


# setelah ganti model
func ulang() -> void:
	_sembunyi.clear()
	_miring.clear()
	_tinggi.clear()
	for nama in tingkat:
		var n := _simpul(nama)
		if n == null:
			continue
		if KACA.has(nama):
			_pecah(nama, false)
		elif tingkat[nama] == 1:
			_longgar(nama)
		else:
			for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
				mi.visible = false
				_sembunyi.append(mi)


func perbaiki() -> void:
	for mi in _sembunyi:
		if is_instance_valid(mi):
			mi.visible = true
	for n in _miring:
		if is_instance_valid(n):
			n.transform = _miring[n]
	for nama in ANIM:
		if tingkat.has(nama) and m.pemutar.has(ANIM[nama]):
			var p: AnimationPlayer = m.pemutar[ANIM[nama]]
			p.play(ANIM[nama])
			p.seek(0.0, true)
			p.pause()
			m.terbuka[ANIM[nama]] = false
	for b in _puing:
		b.queue_free()
	for c in [_sembunyi, _puing, _serpih[0], _serpih[1]]:
		c.clear()
	for c in [_miring, nilai, tingkat, lubang, _tinggi]:
		c.clear()
	for n in _mm:
		n.multimesh.visible_instance_count = 0
	_ke = [0, 0]
