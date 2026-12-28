extends MeshInstance3D
# Goresan cat: garis tipis yang menempel di bodi, tanpa mengubah bentuk. Ruang model.
const SEL := 0.05
var m: Node3D
var _titik := {}    # petak -> [posisi, normal, mesh] di permukaan cat
var _garis: Array = []


func _petakan() -> void:
	var balik: Transform3D = m.tampilan.global_transform.affine_inverse()
	for mi: MeshInstance3D in m.tampilan.find_children("*", "MeshInstance3D", true, false):
		if not mi.visible:
			continue
		var xf := balik * mi.global_transform
		for s in mi.mesh.get_surface_count():
			var b := mi.mesh.surface_get_material(s) as Material
			if b == null or not b.get_meta("extras", {}).get("shaderHash", "") in m.SHADER_CAT:
				continue
			var a := mi.mesh.surface_get_arrays(s)
			var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
			for i in range(0, v.size(), 2):
				var p := xf * v[i]
				_titik[Vector3i((p / SEL).floor())] = [p, (xf.basis * n[i]).normalized(), mi]


func _cari(p: Vector3, jangkau: int) -> Array:
	var tengah := Vector3i((p / SEL).floor())
	var hasil: Array = []
	var dekat := INF
	for x in range(-jangkau, jangkau + 1):
		for y in range(-jangkau, jangkau + 1):
			for z in range(-jangkau, jangkau + 1):
				var t = _titik.get(tengah + Vector3i(x, y, z))
				if t != null and p.distance_squared_to(t[0]) < dekat:
					dekat = p.distance_squared_to(t[0])
					hasil = t
	return hasil


func gores(titik: Vector3, geser: Vector3, normal: Vector3) -> void:
	if _titik.is_empty():
		_petakan()
	var awal := _cari(titik, 6)
	if awal.is_empty():
		return
	var arah := geser.slide(normal).normalized()
	var samping := arah.cross(awal[1]).normalized()
	for k in randi_range(2, 5):
		var a := _cari(awal[0] + samping * randf_range(-0.1, 0.1) + arah * randf_range(-0.06, 0.06), 2)
		var warna := Color(0.62, 0.6, 0.56) if randf() < 0.6 else Color(0.09, 0.09, 0.1)
		var lebar := randf_range(0.004, 0.011)
		for i in randi_range(3, 8):
			if a.is_empty():
				break
			var b := _cari(a[0] + arah * 0.06, 1)
			if b.is_empty() or (b[0] as Vector3).distance_to(a[0]) < 0.01:
				break
			var p: Vector3 = a[0] + (a[1] as Vector3) * 0.004
			var q: Vector3 = b[0] + (b[1] as Vector3) * 0.004
			var l := (q - p).cross(a[1]).normalized() * lebar
			_garis.append([a[2], PackedVector3Array([p - l, p + l, q, q, p + l, p - l]), a[1], warna])
			a = b
	while _garis.size() > 900:
		_garis.pop_front()
	_gambar()


# setelah penyok, goresan lama di titik itu dibuang supaya tidak melayang
func penyok(titik: Vector3, radius: float) -> void:
	_titik.clear()
	_garis = _garis.filter(func(g): return (g[1][0] as Vector3).distance_to(titik) > radius)
	_gambar()


func perbaiki() -> void:
	_titik.clear()
	_garis.clear()
	mesh = null


func _gambar() -> void:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	for g in _garis:
		if not is_instance_valid(g[0]) or not g[0].visible:
			continue
		v.append_array(g[1])
		for i in 6:
			n.append(g[2])
			c.append(g[3])
	if v.is_empty():
		mesh = null
		return
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_NORMAL] = n
	a[Mesh.ARRAY_COLOR] = c
	var hasil := ArrayMesh.new()
	hasil.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	var bahan := StandardMaterial3D.new()
	bahan.vertex_color_use_as_albedo = true
	bahan.cull_mode = BaseMaterial3D.CULL_DISABLED
	bahan.roughness = 0.6
	hasil.surface_set_material(0, bahan)
	mesh = hasil
