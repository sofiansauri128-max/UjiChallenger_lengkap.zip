extends Node3D
# Roda dan spion lepas. Spion dipisah dari mesh pintu saat model dimuat.

const Roda := preload("res://roda.gd")
const BATAS_RODA := 11.0     # perubahan laju (m/s), kira-kira 40 km/jam
const BATAS_SPION := 3.0     # spion rapuh, kira-kira 11 km/jam

var m: Node3D
var roda_lepas := {}
var spion_lepas := {}
var _spion := {}             # nama -> MeshInstance3D
var _puing: Array = []


func pasang_spion() -> void:
	_spion.clear()
	for data in [["spion_kiri", "bagian_door_dside_f", -1.0], ["spion_kanan", "bagian_door_pside_f", 1.0]]:
		var pintu := m.tampilan.find_child(data[1], true, false) as MeshInstance3D
		if pintu == null:
			continue
		var s := _pisah(pintu, data[2])
		if s == null:
			continue
		s.name = data[0]
		s.visible = not spion_lepas.has(data[0])
		_spion[data[0]] = s
	for nama in roda_lepas:
		_buntung(nama)


func _pisah(mi: MeshInstance3D, sisi: float) -> MeshInstance3D:
	var xf: Transform3D = m.tampilan.global_transform.affine_inverse() * mi.global_transform
	var daerah := AABB(Vector3(0.85 if sisi > 0 else -1.10, 0.76, -0.59), Vector3(0.25, 0.23, 0.26))
	var induk := {}
	var cari := func(k):
		while induk[k] != k:
			induk[k] = induk[induk[k]]
			k = induk[k]
		return k
	var data := []
	for s in mi.mesh.get_surface_count():
		var a: Array = mi.mesh.surface_get_arrays(s)
		var kunci := []
		for p: Vector3 in a[Mesh.ARRAY_VERTEX]:
			var k := Vector3i(((xf * p) * 1000.0).round())
			kunci.append(k)
			if not induk.has(k):
				induk[k] = k
		var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		for i in range(0, idx.size(), 3):
			var u = cari.call(kunci[idx[i]])
			induk[cari.call(kunci[idx[i + 1]])] = u
			induk[cari.call(kunci[idx[i + 2]])] = u
		data.append([a, kunci])
	var luar := {}
	for k in induk:
		if not daerah.has_point(Vector3(k) / 1000.0):
			luar[cari.call(k)] = true
	var pintu := ArrayMesh.new()
	var spion := ArrayMesh.new()
	var bahan_pintu := []
	var bahan_spion := []
	for s in data.size():
		var a: Array = data[s][0]
		var bagi := [PackedInt32Array(), PackedInt32Array()]
		var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		for i in range(0, idx.size(), 3):
			var t := 0 if luar.has(cari.call(data[s][1][idx[i]])) else 1
			bagi[t].append_array(idx.slice(i, i + 3))
		for t in 2:
			if bagi[t].is_empty():
				continue
			var hasil: ArrayMesh = pintu if t == 0 else spion
			hasil.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _ringkas(a, bagi[t]))
			hasil.surface_set_material(hasil.get_surface_count() - 1, mi.mesh.surface_get_material(s))
			(bahan_pintu if t == 0 else bahan_spion).append(mi.get_surface_override_material(s))
	if spion.get_surface_count() == 0:
		return null
	var baru := MeshInstance3D.new()
	baru.mesh = spion
	mi.mesh = pintu
	mi.get_parent().add_child(baru)
	baru.transform = mi.transform
	for i in bahan_pintu.size():
		mi.set_surface_override_material(i, bahan_pintu[i])
	for i in bahan_spion.size():
		baru.set_surface_override_material(i, bahan_spion[i])
	return baru


# Buang titik yang tidak dipakai supaya kotak batas mesh tetap pas.
func _ringkas(a: Array, idx: PackedInt32Array) -> Array:
	var peta := {}
	var lama := PackedInt32Array()
	var baru_idx := PackedInt32Array()
	for i in idx:
		if not peta.has(i):
			peta[i] = lama.size()
			lama.append(i)
		baru_idx.append(peta[i])
	var hasil := []
	hasil.resize(Mesh.ARRAY_MAX)
	var jumlah: int = a[Mesh.ARRAY_VERTEX].size()
	for j in Mesh.ARRAY_INDEX:
		if a[j] == null or a[j].size() == 0:
			continue
		var per: int = a[j].size() / jumlah
		var isi = a[j].duplicate()
		isi.resize(lama.size() * per)
		for n in lama.size():
			for c in per:
				isi[n * per + c] = a[j][lama[n] * per + c]
		hasil[j] = isi
	hasil[Mesh.ARRAY_INDEX] = baru_idx
	return hasil


func _physics_process(_d: float) -> void:
	# Spion menonjol di luar bentuk tabrakan bodi, jadi diperiksa sendiri.
	if m.mobil.linear_velocity.length() < BATAS_SPION:
		return
	for nama in _spion:
		var s: MeshInstance3D = _spion[nama]
		if spion_lepas.has(nama) or not s.is_visible_in_tree():
			continue
		var k := s.mesh.get_aabb()
		var tanya := PhysicsShapeQueryParameters3D.new()
		var kotak := BoxShape3D.new()
		kotak.size = (s.global_transform.basis * k.size).abs()
		tanya.shape = kotak
		tanya.transform = Transform3D(Basis(), s.global_transform * k.get_center())
		tanya.exclude = [m.mobil.get_rid()]
		if not get_world_3d().direct_space_state.intersect_shape(tanya, 1).is_empty():
			_lepas_spion(nama)


func bentur(titik: Vector3, keras: float) -> void:
	for nama in _spion:
		var s: MeshInstance3D = _spion[nama]
		if keras > BATAS_SPION and not spion_lepas.has(nama) and s.is_visible_in_tree() \
				and titik.distance_to(s.global_transform * s.mesh.get_aabb().get_center()) < 0.6:
			_lepas_spion(nama)
	for nama in m.roda:
		var r: Roda = m.roda[nama]
		var d := titik - r.global_position
		d.y = 0.0
		if keras >= BATAS_RODA and not roda_lepas.has(nama) and d.length() < 0.75:
			_lepas_roda(nama)


func _puing_baru(mi: MeshInstance3D, massa: float, bentuk: Shape3D, putar: Basis) -> RigidBody3D:
	var pusat: Vector3 = mi.global_transform * mi.mesh.get_aabb().get_center()
	var b := RigidBody3D.new()
	b.mass = massa
	b.continuous_cd = true
	var bahan := PhysicsMaterial.new()
	bahan.bounce = 0.35
	bahan.friction = 0.9
	b.physics_material_override = bahan
	var c := CollisionShape3D.new()
	c.shape = bentuk
	c.basis = putar
	b.add_child(c)
	b.position = pusat
	add_child(b)
	var salin := MeshInstance3D.new()
	salin.mesh = mi.mesh
	for i in mi.get_surface_override_material_count():
		salin.set_surface_override_material(i, mi.get_surface_override_material(i))
	b.add_child(salin)
	salin.global_transform = mi.global_transform
	# Kecepatan titik itu pada mobil sesaat sebelum lepas.
	b.linear_velocity = m.laju_lama + m.mobil.angular_velocity.cross(pusat - m.mobil.global_position)
	b.add_collision_exception_with(m.mobil)
	get_tree().create_timer(0.6).timeout.connect(b.remove_collision_exception_with.bind(m.mobil))
	_puing.append(b)
	return b


func _lepas_spion(nama: String) -> void:
	var s: MeshInstance3D = _spion[nama]
	var kotak := s.mesh.create_convex_shape()
	var b := _puing_baru(s, 1.2, kotak, s.global_basis.orthonormalized())
	var keluar: Vector3 = b.position - m.mobil.global_position
	b.linear_velocity = b.linear_velocity * 0.7 + keluar.normalized() * 1.5 + Vector3.UP
	b.angular_velocity = Vector3(randf_range(-9, 9), randf_range(-9, 9), randf_range(-9, 9))
	s.visible = false
	spion_lepas[nama] = true


func _lepas_roda(nama: String) -> void:
	var r: Roda = m.roda[nama]
	var ban: MeshInstance3D = r.get_child(0)
	var silinder := CylinderShape3D.new()
	silinder.radius = m.RADIUS
	silinder.height = 0.27
	var sumbu: Vector3 = r.global_basis.x.normalized()
	var b := _puing_baru(ban, 30.0, silinder, Basis(Quaternion(Vector3.UP, sumbu)))
	# Roda tetap berputar sesuai lajunya, jadi menggelinding menjauh.
	b.angular_velocity = Vector3.UP.cross(b.linear_velocity) / m.RADIUS
	var keluar: Vector3 = b.position - m.mobil.global_position
	keluar.y = 0.0
	b.linear_velocity += keluar.normalized() * 1.5 + Vector3.UP * 1.5
	roda_lepas[nama] = true
	_buntung(nama)


# Sudut tanpa roda turun dan menyeret di cakram rem.
func _buntung(nama: String) -> void:
	var r: Roda = m.roda[nama]
	r.wheel_radius = 0.17
	r.use_as_traction = false
	if r.get_child_count() > 0:
		r.get_child(0).visible = false


func atur_roda() -> void:
	for nama in roda_lepas:
		var r: Roda = m.roda[nama]
		r.brake = 260.0     # gesekan logam di aspal
		r.wheel_friction_slip = m.CENGKERAM * 0.3


func perbaiki() -> void:
	for nama in roda_lepas:
		var r: Roda = m.roda[nama]
		r.wheel_radius = m.RADIUS
		r.use_as_traction = r.position.z < 0
		r.get_child(0).visible = true
	for nama in spion_lepas:
		if _spion.has(nama):
			_spion[nama].visible = true
	for b in _puing:
		b.queue_free()
	_puing.clear()
	roda_lepas.clear()
	spion_lepas.clear()
