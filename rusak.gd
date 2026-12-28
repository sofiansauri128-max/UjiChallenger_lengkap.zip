extends Node
# Penyok, bagian bengkok lalu lepas, dan kaca retak lalu pecah.
# Mesh asli disimpan supaya bisa diperbaiki.

const MAKS_PENYOK := 0.35     # satu titik tidak bisa masuk lebih dari ini (meter)
const BENGKOK := 5.0          # luka (m/s) sampai bagian mulai melengkung
const LEPAS := 13.0           # luka sampai bagian copot
const MAKS_PUING := 12
# Pusat roda di ruang model (depan = -Z). Pelat tidak boleh masuk ke dalam ban.
const RODA := [Vector3(-0.8, 0.31, -1.55), Vector3(0.8, 0.31, -1.55),
	Vector3(-0.77, 0.31, 1.39), Vector3(0.77, 0.31, 1.39)]
const NAMA_LEPAS := ["bonnet", "boot", "door_", "bumper", "mirror", "spoiler", "exhaust"]

var mobil: RigidBody3D
var shader_cat: Array = []
var total := 0.0             # 0..1
var mesin := 0.0             # 0..1, hanya dari benturan depan
var tarik := 0.0             # setir menarik ke sisi roda depan yang terbentur
var riwayat: Array = []      # supaya kerusakan tetap ada saat ganti model
var _data := {}              # MeshInstance3D -> data mesh yang sudah disentuh
var _retak: StandardMaterial3D
var _akar: Node3D
var _bagian := {}            # nama -> Node3D yang bisa lepas
var _luka := {}              # nama -> jumlah benturan
var _lepas := {}             # nama -> true
var _puing: Array = []


# titik dan arah dalam ruang model; keras = perubahan kecepatan (m/s)
func bentur(akar: Node3D, titik: Vector3, arah: Vector3, keras: float, catat := true) -> void:
	_kenali(akar)
	if catat:
		riwayat.append([titik, arah, keras])
		total = minf(1.0, total + keras / 60.0)
		if titik.z < -1.4:
			mesin = minf(1.0, mesin + keras / 35.0)
			if absf(titik.x) > 0.4:
				tarik = clampf(tarik - signf(titik.x) * keras * 0.002, -0.05, 0.05)
	var s := clampf((keras - 2.0) / 14.0, 0.0, 1.0)
	var radius := lerpf(0.55, 1.15, s)
	var dalam := lerpf(0.06, 0.3, s)    # jauh di bawah radius, supaya pelat tidak terlipat menembus dirinya
	for mi: MeshInstance3D in akar.find_children("*", "MeshInstance3D", true, false):
		if not mi.is_visible_in_tree():
			continue
		var xf := _ke_akar(mi)
		if (xf * mi.mesh.get_aabb()).grow(radius).has_point(titik):
			_penyok(mi, xf, titik, arah, radius, dalam, keras if catat else 0.0)
	if catat:
		_lukai(titik, arah, radius, keras)


func _ke_akar(n: Node3D) -> Transform3D:
	return _akar.global_transform.affine_inverse() * n.global_transform


# Bagian yang bisa lepas: yang punya animasi buka, ditambah yang namanya cocok.
func _kenali(akar: Node3D) -> void:
	if akar == _akar:
		return
	_akar = akar
	_bagian.clear()
	var pemutar := akar.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if pemutar:
		var dasar := pemutar.get_node(pemutar.root_node)
		for nama in ["pintu_kiri", "pintu_kanan", "kap", "bagasi"]:
			if not pemutar.has_animation(nama):
				continue
			var a := pemutar.get_animation(nama)
			for i in a.get_track_count():
				if a.track_get_key_count(i) < 2:
					continue
				var n := dasar.get_node_or_null(NodePath(String(a.track_get_path(i).get_concatenated_names()))) as Node3D
				if n:
					_bagian[String(n.name)] = n
	for n: Node3D in akar.find_children("*", "Node3D", true, false):
		var nama := String(n.name).to_lower()
		for pola in NAMA_LEPAS:
			if nama.contains(pola) and not _di_dalam_bagian(n):
				_bagian[String(n.name)] = n
				break
	print("Bagian yang bisa lepas: ", _bagian.keys())


func _di_dalam_bagian(n: Node) -> bool:
	while n and n != _akar:
		if n in _bagian.values():
			return true
		n = n.get_parent()
	return false


func _mesh_milik(n: Node3D) -> Array:
	var daftar := n.find_children("*", "MeshInstance3D", true, false)
	if n is MeshInstance3D:
		daftar.append(n)
	return daftar.filter(func(m): return m.is_visible_in_tree())


func _kotak_bagian(n: Node3D) -> AABB:
	var kotak := AABB()
	var ada := false
	for mi: MeshInstance3D in _mesh_milik(n):
		var k := _ke_akar(mi) * mi.mesh.get_aabb()
		kotak = kotak.merge(k) if ada else k
		ada = true
	return kotak


func _siapkan(mi: MeshInstance3D) -> Dictionary:
	if _data.has(mi):
		return _data[mi]
	var asli := mi.mesh
	var permukaan: Array = []
	for i in asli.get_surface_count():
		var a := asli.surface_get_arrays(i)
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var indeks := PackedInt32Array()
		if a[Mesh.ARRAY_INDEX] != null:
			indeks = a[Mesh.ARRAY_INDEX]
		else:
			indeks.resize(v.size())
			for k in v.size():
				indeks[k] = k
		a[Mesh.ARRAY_INDEX] = indeks
		var bahan := asli.surface_get_material(i)
		permukaan.append({"a": a, "awal": v.duplicate(), "normal": a[Mesh.ARRAY_NORMAL].duplicate(),
			"format": (asli as ArrayMesh).surface_get_format(i) if asli is ArrayMesh else 0,
			"bahan": bahan,
			"kaca": bahan != null and bahan.resource_name.begins_with("vehicle_generic_glasswindows"),
			"retak": false})
	_data[mi] = {"asli": asli, "s": permukaan}
	return _data[mi]


func _penyok(mi: MeshInstance3D, xf: Transform3D, c: Vector3, arah: Vector3,
		radius: float, dalam: float, keras: float) -> void:
	var d := _siapkan(mi)
	var balik := xf.affine_inverse()
	var r2 := radius * radius
	var berubah := false
	for s: Dictionary in d.s:
		var a: Array = s.a
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		if a[Mesh.ARRAY_INDEX].is_empty():
			continue
		var geser := PackedByteArray()
		geser.resize(v.size())
		var kena := false
		for i in v.size():
			var p := xf * v[i]
			var jarak2 := p.distance_squared_to(c)
			if jarak2 >= r2:
				continue
			var t := 1.0 - jarak2 / r2
			# Lipatan halus: cukup terlihat tanpa membuat duri atau lembaran melar.
			var lipat := 0.92 + 0.08 * sin(p.x * 9.7 + p.y * 3.1 + p.z * 5.3) * sin(p.x * 4.1 - p.y * 8.3 + p.z * 7.9)
			var awal: Vector3 = xf * (s.awal as PackedVector3Array)[i]
			var baru := awal + (p + arah * (dalam * t * t * lipat) - awal).limit_length(MAKS_PENYOK)
			baru = _tahan(awal, baru)
			v[i] = balik * baru
			geser[i] = 1
			kena = true
		if not kena:
			continue
		berubah = true
		a[Mesh.ARRAY_VERTEX] = v
		_normal_ulang(s, geser)
		if s.kaca and keras >= 6.0:
			_kena_kaca(s, xf, c, radius, arah, keras)
	if berubah:
		_bangun(mi, d)


# Pelat tidak boleh menembus lantai mobil atau masuk ke dalam ban.
func _tahan(awal: Vector3, baru: Vector3) -> Vector3:
	if awal.y >= 0.12:
		baru.y = maxf(baru.y, 0.12)
	for r in RODA:
		if absf(baru.x - r.x) > 0.2:
			continue
		var beda := Vector2(baru.z - r.z, baru.y - r.y)
		if beda.length() < 0.4 and Vector2(awal.z - r.z, awal.y - r.y).length() >= 0.4:
			beda = beda.normalized() * 0.4
			baru.z = r.z + beda.x
			baru.y = r.y + beda.y
	return baru


# Normal asli diputar sebesar perubahan arah segitiganya, jadi penyok terlihat tanpa bercak hitam.
func _normal_ulang(s: Dictionary, geser: PackedByteArray) -> void:
	var v: PackedVector3Array = s.a[Mesh.ARRAY_VERTEX]
	var awal: PackedVector3Array = s.awal
	var idx: PackedInt32Array = s.a[Mesh.ARRAY_INDEX]
	var lama := PackedVector3Array()
	var baru := PackedVector3Array()
	lama.resize(v.size())
	baru.resize(v.size())
	for t in range(0, idx.size(), 3):
		var i := idx[t]
		var j := idx[t + 1]
		var k := idx[t + 2]
		if geser[i] + geser[j] + geser[k] == 0:
			continue
		var fl := (awal[k] - awal[i]).cross(awal[j] - awal[i])
		var fb := (v[k] - v[i]).cross(v[j] - v[i])
		for x in [i, j, k]:
			lama[x] += fl
			baru[x] += fb
	var n: PackedVector3Array = s.a[Mesh.ARRAY_NORMAL]
	var asli: PackedVector3Array = s.normal
	for i in v.size():
		if geser[i] == 1:
			n[i] = (asli[i] + baru[i].normalized() - lama[i].normalized()).normalized()
	s.a[Mesh.ARRAY_NORMAL] = n


# Benturan pertama meretakkan; benturan keras atau kedua memecahkan seluruh lembar kaca itu.
func _kena_kaca(s: Dictionary, xf: Transform3D, c: Vector3, radius: float, arah: Vector3, keras: float) -> void:
	var v: PackedVector3Array = s.a[Mesh.ARRAY_VERTEX]
	var idx: PackedInt32Array = s.a[Mesh.ARRAY_INDEX]
	if not s.retak and keras < 10.0:
		s.retak = true
		s.bahan = _bahan_retak()
		return
	# Satu lembar = segitiga yang saling menempel.
	var induk := {}
	var cari := func(k: Vector3i) -> Vector3i:
		while induk.get_or_add(k, k) != k:
			induk[k] = induk.get(induk[k], induk[k])
			k = induk[k]
		return k
	var kunci: Array[Vector3i] = []
	for p in v:
		kunci.append(Vector3i((p * 500.0).round()))
	for t in range(0, idx.size(), 3):
		var akar_a: Vector3i = cari.call(kunci[idx[t]])
		for k in [1, 2]:
			induk[cari.call(kunci[idx[t + k]])] = akar_a
	var kena := {}
	for i in idx:
		if (xf * v[i]).distance_to(c) < radius:
			kena[cari.call(kunci[i])] = true
	var sisa := PackedInt32Array()
	var pecahan: Array[Vector3] = []
	for t in range(0, idx.size(), 3):
		if kena.has(cari.call(kunci[idx[t]])):
			pecahan.append(xf * ((v[idx[t]] + v[idx[t + 1]] + v[idx[t + 2]]) / 3.0))
		else:
			sisa.append_array([idx[t], idx[t + 1], idx[t + 2]])
	if pecahan.is_empty():
		return
	s.a[Mesh.ARRAY_INDEX] = sisa
	_serpihan(pecahan, arah)


func _serpihan(titik: Array[Vector3], arah: Vector3) -> void:
	var keping := PrismMesh.new()
	keping.size = Vector3(0.04, 0.035, 0.006)
	var bahan := StandardMaterial3D.new()
	bahan.albedo_color = Color(0.75, 0.9, 0.95, 0.8)
	bahan.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bahan.metallic = 0.8
	bahan.roughness = 0.05
	keping.material = bahan
	var p := CPUParticles3D.new()
	p.mesh = keping
	p.one_shot = true
	p.explosiveness = 1.0
	p.amount = 90
	p.lifetime = 0.55    # hilang sebelum menembus lantai
	p.local_coords = false
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_POINTS
	var dunia := PackedVector3Array()
	for t in titik:
		dunia.append(_akar.global_transform * t)
	p.emission_points = dunia
	p.direction = (_akar.global_basis * -arah + Vector3.UP).normalized()
	p.spread = 60.0
	p.initial_velocity_min = 0.5
	p.initial_velocity_max = 3.0
	p.angle_min = 0.0
	p.angle_max = 360.0
	p.finished.connect(p.queue_free)
	add_child(p)
	p.emitting = true


func _bangun(mi: MeshInstance3D, d: Dictionary) -> void:
	var mesh := ArrayMesh.new()
	for s: Dictionary in d.s:
		if s.a[Mesh.ARRAY_INDEX].is_empty():    # kaca sudah habis pecah
			continue
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, s.a, [], {}, s.format)
		mesh.surface_set_material(mesh.get_surface_count() - 1, s.bahan)
	mi.mesh = mesh


func _lukai(titik: Vector3, arah: Vector3, radius: float, keras: float) -> void:
	for nama: String in _bagian:
		var n: Node3D = _bagian[nama]
		if _lepas.has(nama) or not n.is_visible_in_tree():
			continue
		var k := _kotak_bagian(n)
		var jarak := titik.distance_to(titik.clamp(k.position, k.end))
		if jarak >= radius:
			continue
		var dulu: float = _luka.get(nama, 0.0)
		_luka[nama] = dulu + keras * (1.0 - jarak / radius)
		if _luka[nama] >= LEPAS:
			_copot(nama, arah, keras)
		elif _luka[nama] >= BENGKOK:
			_lengkungkan(n, k, clampf((_luka[nama] - maxf(dulu, BENGKOK)) / (LEPAS - BENGKOK), 0.0, 1.0))


# Panel mendatar (kap, bagasi) melengkung ke atas di tengah, seperti pelat terjepit.
func _lengkungkan(n: Node3D, k: AABB, porsi: float) -> void:
	if k.size.y > k.size.z or porsi <= 0.0:
		return
	for mi: MeshInstance3D in _mesh_milik(n):
		var d := _siapkan(mi)
		var xf := _ke_akar(mi)
		var balik := xf.affine_inverse()
		for s: Dictionary in d.s:
			var v: PackedVector3Array = s.a[Mesh.ARRAY_VERTEX]
			var geser := PackedByteArray()
			geser.resize(v.size())
			for i in v.size():
				var p := xf * v[i]
				var u := clampf((p.z - k.position.z) / maxf(k.size.z, 0.01), 0.0, 1.0)
				p.y += 0.22 * porsi * (1.0 - absf(u * 2.0 - 1.0))
				v[i] = balik * p
				geser[i] = 1
			s.a[Mesh.ARRAY_VERTEX] = v
			_normal_ulang(s, geser)
		_bangun(mi, d)


# Bagian asli disembunyikan, salinannya jadi benda fisik sendiri.
func _copot(nama: String, arah: Vector3, keras: float) -> void:
	var n: Node3D = _bagian[nama]
	var daftar := _mesh_milik(n)
	_lepas[nama] = true
	if daftar.is_empty():
		return
	var kotak := _kotak_bagian(n)
	var pusat := _akar.global_transform * kotak.get_center()
	var b := RigidBody3D.new()
	b.mass = 18.0
	b.continuous_cd = true    # pelat tipis tidak menembus lantai
	b.position = pusat
	var titik := PackedVector3Array()
	for mi: MeshInstance3D in daftar:
		var salinan := MeshInstance3D.new()
		salinan.mesh = mi.mesh
		for i in mi.get_surface_override_material_count():
			salinan.set_surface_override_material(i, mi.get_surface_override_material(i))
		var xf := mi.global_transform
		xf.origin -= pusat
		salinan.transform = xf
		b.add_child(salinan)
		for i in mi.mesh.get_surface_count():
			for p: Vector3 in mi.mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]:
				titik.append(xf * p)
	var bentuk := CollisionShape3D.new()
	var lambung := ConvexPolygonShape3D.new()
	lambung.points = titik
	bentuk.shape = lambung
	b.add_child(bentuk)
	add_child(b)
	n.visible = false
	_puing.append(b)
	if mobil:
		# Terlempar menjauhi mobil, meneruskan gerak sebelum benturan.
		var keluar := pusat - mobil.global_transform * Vector3(0, 0.6, 0)
		b.linear_velocity = mobil.linear_velocity - (_akar.global_basis * arah) * keras * 0.5 \
			+ keluar.normalized() * 2.0 + Vector3.UP * 2.5
		b.angular_velocity = Vector3(randf_range(-4, 4), randf_range(-3, 3), randf_range(-4, 4))
		# Sesaat tanpa tabrakan dengan mobil agar tidak meledak keluar, lalu padat lagi.
		b.add_collision_exception_with(mobil)
		get_tree().create_timer(0.5).timeout.connect(b.remove_collision_exception_with.bind(mobil))
	while _puing.size() > MAKS_PUING:
		_puing.pop_front().queue_free()


func _bahan_retak() -> StandardMaterial3D:
	if _retak:
		return _retak
	var gambar := Image.create_empty(256, 256, false, Image.FORMAT_RGBA8)
	gambar.fill(Color(0.05, 0.07, 0.08, 0.55))
	var acak := RandomNumberGenerator.new()
	acak.seed = 11
	for pusat in [Vector2(70, 80), Vector2(190, 170), Vector2(200, 40)]:
		for garis in 13:
			var p: Vector2 = pusat
			var sudut := acak.randf() * TAU
			for potong in 14:
				sudut += acak.randf_range(-0.35, 0.35)
				var q := p + Vector2.from_angle(sudut) * 7.0
				for k in 8:
					var t := p.lerp(q, k / 7.0)
					gambar.set_pixel(posmod(int(t.x), 256), posmod(int(t.y), 256), Color(0.85, 0.9, 0.92, 0.9))
				p = q
	_retak = StandardMaterial3D.new()
	_retak.resource_name = "retak"
	_retak.albedo_texture = ImageTexture.create_from_image(gambar)
	_retak.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_retak.uv1_triplanar = true
	_retak.uv1_scale = Vector3(1.6, 1.6, 1.6)
	_retak.roughness = 0.05
	return _retak


# Dipanggil setelah model diganti: kerusakan lama diterapkan ke model baru.
func ulangi(akar: Node3D) -> void:
	_data.clear()
	_akar = null
	_kenali(akar)
	for r in riwayat:
		bentur(akar, r[0], r[1], r[2], false)
	for nama in _lepas:
		if _bagian.has(nama):
			_bagian[nama].visible = false


func perbaiki() -> void:
	for mi in _data:
		if is_instance_valid(mi):
			mi.mesh = _data[mi].asli
	for nama in _lepas:
		if _bagian.has(nama) and is_instance_valid(_bagian[nama]):
			_bagian[nama].visible = true
	for b in _puing:
		b.queue_free()
	_puing.clear()
	_data.clear()
	_luka.clear()
	_lepas.clear()
	riwayat.clear()
	total = 0.0
	mesin = 0.0
	tarik = 0.0
