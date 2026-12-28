extends Node3D

# [nama zona, posisi awal mobil]
const ZONA := [["Start", Vector3(0, 0.3, 0)], ["Polisi tidur", Vector3(22, 0.3, 0)],
	["Lompatan", Vector3(38, 0.3, -30)], ["Jalan rusak", Vector3(54, 0.3, 0)],
	["Slalom", Vector3(-22, 0.3, 0)], ["Tabrakan", Vector3(-38, 0.3, 0)],
	["Jembatan", Vector3(-56, 0.3, 0)]]

var _bahan := {}


func _ready() -> void:
	buat()


func buat() -> void:
	for anak in get_children():
		anak.free()
	for i in range(1, ZONA.size()):
		var tulisan := Label3D.new()
		tulisan.text = ZONA[i][0]
		tulisan.position = Vector3(ZONA[i][1].x, 3.2, 14)
		tulisan.pixel_size = 0.02
		tulisan.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		tulisan.outline_size = 12
		add_child(tulisan)
	_polisi_tidur(22.0)
	_lompatan(38.0)
	_jalan_rusak(54.0)
	_slalom(-22.0)
	_tabrakan(-38.0)
	_jembatan(-56.0)


func _warna(w: Color) -> StandardMaterial3D:
	if not _bahan.has(w):
		var m := StandardMaterial3D.new()
		m.albedo_color = w
		m.roughness = 0.8
		_bahan[w] = m
	return _bahan[w]


# massa 0 = benda diam
func _benda(bentuk: Shape3D, mesh: PrimitiveMesh, posisi: Vector3, w: Color,
		massa := 0.0, putar := Vector3.ZERO) -> void:
	var b: PhysicsBody3D
	if massa > 0.0:
		var r := RigidBody3D.new()
		r.mass = massa
		b = r
	else:
		b = StaticBody3D.new()
	b.position = posisi
	b.rotation = putar
	var c := CollisionShape3D.new()
	c.shape = bentuk
	b.add_child(c)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = _warna(w)
	b.add_child(mi)
	add_child(b)


func _balok(u: Vector3, p: Vector3, w: Color, massa := 0.0, putar := Vector3.ZERO) -> void:
	var s := BoxShape3D.new()
	s.size = u
	var m := BoxMesh.new()
	m.size = u
	_benda(s, m, p, w, massa, putar)


func _silinder(radius: float, tinggi: float, p: Vector3, w: Color, massa := 0.0,
		putar := Vector3.ZERO, atas := -1.0) -> void:
	var s := CylinderShape3D.new()
	s.radius = radius
	s.height = tinggi
	var m := CylinderMesh.new()
	m.bottom_radius = radius
	m.top_radius = radius if atas < 0 else atas
	m.height = tinggi
	# Kerucut: bentuk dibuat dari mesh, supaya tidak ada jarak saat disentuh.
	_benda(s if atas < 0 else m.create_convex_shape(), m, p, w, massa, putar)


# Bidang miring; permukaan atas mulai dari (x, y0, z0) menuju +Z.
func _miring(x: float, z0: float, panjang: float, derajat: float, y0 := 0.0, lebar := 6.0) -> void:
	var a := deg_to_rad(derajat)
	var tengah := Vector3(x, y0 + panjang / 2 * sin(a) - 0.15 * cos(a),
		z0 + panjang / 2 * cos(a) + 0.15 * sin(a))
	_balok(Vector3(lebar, 0.3, panjang), tengah, Color(0.55, 0.42, 0.2), 0.0, Vector3(-a, 0, 0))


func _polisi_tidur(x: float) -> void:
	for i in 8:
		_silinder(0.3, 6.0, Vector3(x, -0.22, 20 + i * 7), Color(0.95, 0.75, 0.05), 0.0,
			Vector3(0, 0, PI / 2))


func _lompatan(x: float) -> void:
	_miring(x, 25, 9, 9)                                    # naik
	_miring(x, 25 + 9 * cos(deg_to_rad(9)) + 9, 12, -6, 12 * sin(deg_to_rad(6)))    # mendarat


func _jalan_rusak(x: float) -> void:
	var acak := RandomNumberGenerator.new()
	acak.seed = 7
	for i in 110:
		var u := Vector3(acak.randf_range(0.6, 2.0), 0.2, acak.randf_range(0.3, 0.9))
		var p := Vector3(x + acak.randf_range(-2.5, 2.5), acak.randf_range(-0.07, -0.03), 18 + i * 0.5)
		_balok(u, p, Color(0.35, 0.28, 0.2))


func _slalom(x: float) -> void:
	for i in 12:
		var z := 20.0 + i * 11
		_silinder(0.22, 0.75, Vector3(x + (1.2 if i % 2 else -1.2), 0.38, z),
			Color(1, 0.35, 0.02), 4.0, Vector3.ZERO, 0.04)


func _tabrakan(x: float) -> void:
	for tingkat in 4:
		for i in 5 - tingkat:
			_balok(Vector3(0.8, 0.8, 0.8), Vector3(x + (i - (4 - tingkat) / 2.0) * 0.85,
				0.4 + tingkat * 0.81, 30), Color(0.6, 0.4, 0.2), 20.0)
	for i in 6:
		_silinder(0.32, 0.9, Vector3(x - 2.5 + i, 0.46, 48 + (i % 2) * 2.0),
			Color(0.1, 0.3, 0.7), 35.0)
	_balok(Vector3(10, 1.2, 1), Vector3(x, 0.6, 75), Color(0.5, 0.5, 0.52))    # tembok


func _jembatan(x: float) -> void:
	var a := deg_to_rad(8)
	var tinggi := 15 * sin(a)
	var datar := 15 * cos(a)
	_miring(x, 20, 15, 8)
	_balok(Vector3(6, 0.3, 14), Vector3(x, tinggi - 0.15, 20 + datar + 7), Color(0.45, 0.45, 0.47))
	_miring(x, 20 + datar + 14, 15, -8, tinggi)
