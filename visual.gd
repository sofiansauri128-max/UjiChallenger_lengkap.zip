extends Node3D
# Pantulan lingkungan, lampu mobil, peta normal, dan bayangan di kolong.

const LAPIS_MOBIL := 2    # supaya mobil tidak ikut terekam di pantulannya sendiri
const LAMPU := {    # simpul: [jenis, warna]
	"headlight_l": ["depan", Color(1.0, 0.96, 0.85)], "headlight_r": ["depan", Color(1.0, 0.96, 0.85)],
	"taillight_l": ["belakang", Color(1.0, 0.04, 0.02)], "taillight_r": ["belakang", Color(1.0, 0.04, 0.02)],
	"taillight_l2": ["belakang", Color(1.0, 0.04, 0.02)], "taillight_r2": ["belakang", Color(1.0, 0.04, 0.02)],
	"brakelight_l": ["rem", Color(1.0, 0.04, 0.02)], "brakelight_r": ["rem", Color(1.0, 0.04, 0.02)],
	"brakelight_m": ["rem", Color(1.0, 0.04, 0.02)],
	"reversinglight_l": ["mundur", Color(1, 1, 1)], "reversinglight_r": ["mundur", Color(1, 1, 1)]}

var m: Node3D    # main.gd
var lampu_depan := false
var pantul := ReflectionProbe.new()
var bayang := MeshInstance3D.new()
var kabin := OmniLight3D.new()
var sorot: Array[SpotLight3D] = []
var bahan_lampu := {"depan": [], "belakang": [], "rem": [], "mundur": []}
var _normal := {}    # tekstur asli -> tekstur dengan hijau dibalik
var _bening := StandardMaterial3D.new()    # lapisan pernis di atas cat
var _bening_kaca: StandardMaterial3D    # pernis kaca + debu


func siapkan(utama: Node3D) -> void:
	m = utama
	# Clearcoat bawaan tidak tampak di renderer Compatibility, jadi dibuat lapisan
	# kedua yang hanya menambah kilau dan pantulan.
	_bening.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_bening.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_bening.albedo_color = Color(0, 0, 0, 1)
	_bening.roughness = 0.04
	_bening.metallic_specular = 0.13
	_bening.disable_receive_shadows = true    # tanpa ini pernis berbercak
	pantul.size = Vector3(30, 12, 30)
	pantul.cull_mask = 0xFFFFF & ~LAPIS_MOBIL
	pantul.max_distance = 400.0
	pantul.update_mode = ReflectionProbe.UPDATE_ONCE
	add_child(pantul)
	pantul.global_position = m.mobil.global_position + Vector3.UP * 1.2
	for x in [0.67, -0.67]:
		var s := SpotLight3D.new()
		s.position = Vector3(x, 0.75, 2.3)
		s.rotation = Vector3(deg_to_rad(-7), PI, 0)
		s.spot_range = 28.0
		s.spot_angle = 28.0
		s.light_energy = 4.0
		s.light_color = Color(1.0, 0.95, 0.85)
		s.visible = false
		m.mobil.add_child(s)
		sorot.append(s)
	kabin.position = Vector3(0, 1.12, -0.25) - m.PUSAT_MIRING    # cahaya lembut di kabin
	kabin.omni_range = 1.5
	kabin.light_energy = 0.3
	kabin.light_color = Color(1.0, 0.93, 0.82)
	m.badan.add_child(kabin)
	_buat_bayang()


func _buat_bayang() -> void:
	var g := Image.create_empty(64, 128, false, Image.FORMAT_RGBA8)
	for y in 128:
		for x in 64:
			# kotak membulat: pekat di tengah, pudar di tepi
			var d := Vector2(maxf(absf(x - 31.5) - 16.0, 0.0), maxf(absf(y - 63.5) - 44.0, 0.0)).length()
			g.set_pixel(x, y, Color(0, 0, 0, 0.6 * (1.0 - smoothstep(0.0, 17.0, d))))
	var bahan := StandardMaterial3D.new()
	bahan.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bahan.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bahan.albedo_texture = ImageTexture.create_from_image(g)
	bahan.render_priority = -1
	var bidang := PlaneMesh.new()
	bidang.size = Vector2(2.5, 5.6)
	bidang.material = bahan
	bayang.mesh = bidang
	bayang.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	bayang.layers = LAPIS_MOBIL
	add_child(bayang)


# Dipanggil setiap model dipasang.
func pasang(tampilan: Node3D) -> void:
	for daftar in bahan_lampu.values():
		daftar.clear()
	for mi: MeshInstance3D in m.mobil.find_children("*", "MeshInstance3D", true, false):
		mi.layers = LAPIS_MOBIL
		for i in mi.mesh.get_surface_count():
			var b := mi.mesh.surface_get_material(i) as BaseMaterial3D
			if b and b.normal_texture and not b.has_meta("hijau"):
				b.set_meta("hijau", true)
				b.normal_texture = _balik(b.normal_texture)
			# tekstur vehshare kiriman pengguna: timbul logo dan permukaan halus
			var timbul: String = b.get_meta("extras", {}).get("textures", {}).get("46b7c64f", "") if b else ""
			if timbul != "" and not b.has_meta("vehshare") and ResourceLoader.exists("res://tekstur/%s.png" % timbul):
				b.set_meta("vehshare", true)
				b.normal_enabled = true
				b.normal_texture = _balik(load("res://tekstur/%s.png" % timbul))
			if b and b.get_meta("extras", {}).get("shaderHash", "") in m.SHADER_CAT:
				b.next_pass = _bening
			elif b and b.resource_name.begins_with("vehicle_generic_glasswindows"):
				if _bening_kaca == null:
					_bening_kaca = _bening.duplicate()
					_bening_kaca.next_pass = m.bahan_nyata.debu_kaca()
				b.next_pass = _bening_kaca    # kaca dan lensa ikut memantulkan
	m.bahan_nyata.layar(m.mobil)
	m.bahan_nyata.pelat(tampilan, LAPIS_MOBIL)
	m.bahan_nyata.siapkan_kotor(m.mobil, tampilan)
	for nama in LAMPU:
		var n := tampilan.find_child(nama, true, false)
		if n == null:
			continue
		for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
			for i in mi.mesh.get_surface_count():
				var asal := mi.mesh.surface_get_material(i) as BaseMaterial3D
				if asal == null:
					continue
				if nama.begins_with("headlight") and asal.resource_name.begins_with("vehicle_generic_glass"):
					var lensa := asal.duplicate() as BaseMaterial3D    # lensa bening
					lensa.albedo_color.a = 0.15
					mi.set_surface_override_material(i, lensa)
					continue
				if not asal.resource_name.begins_with("lights"):
					continue
				var b := asal.duplicate() as BaseMaterial3D
				b.emission_enabled = true
				b.emission = LAMPU[nama][1]
				b.emission_energy_multiplier = 0.0
				mi.set_surface_override_material(i, b)
				bahan_lampu[LAMPU[nama][0]].append(b)


# Peta normal GTA memakai arah DirectX; Godot memakai OpenGL.
func _balik(t: Texture2D) -> Texture2D:
	if not _normal.has(t):
		var g := t.get_image()
		if g.is_compressed():
			g.decompress()
		g.convert(Image.FORMAT_RGBA8)
		var data := g.get_data()
		for i in range(1, data.size(), 4):
			data[i] = 255 - data[i]
		var baru := Image.create_from_data(g.get_width(), g.get_height(), g.has_mipmaps(), Image.FORMAT_RGBA8, data)
		if not baru.has_mipmaps():
			baru.generate_mipmaps(true)    # tanpa ini kabin penuh bintik
		_normal[t] = ImageTexture.create_from_image(baru)
	return _normal[t]


func _process(_d: float) -> void:
	if m == null:
		return
	var mobil: VehicleBody3D = m.mobil
	# Pantulan direkam ulang setiap mobil pindah 6 m (hemat untuk HP).
	var tuju := mobil.global_position + Vector3.UP * 1.2
	if pantul.global_position.distance_to(tuju) > 6.0:
		pantul.global_position = tuju
	for s in sorot:
		s.visible = lampu_depan and m.rusak.mesin < 0.7
	kabin.visible = m.kamera_sopir
	var terang := {"depan": 8.0 if lampu_depan else 0.7, "belakang": 0.8 if lampu_depan else 0.0,
		"rem": 4.0 if m.mengerem else 0.0, "mundur": 2.5 if m.memundur else 0.0}
	for jenis in bahan_lampu:
		for b: BaseMaterial3D in bahan_lampu[jenis]:
			b.emission_energy_multiplier = terang[jenis]
	var sinar := PhysicsRayQueryParameters3D.create(mobil.global_position + Vector3.UP * 0.6,
		mobil.global_position + Vector3.DOWN * 1.5, 1, [mobil.get_rid()])
	var kena := get_world_3d().direct_space_state.intersect_ray(sinar)
	bayang.visible = not kena.is_empty() and mobil.global_basis.y.y > 0.6
	if bayang.visible:
		var atas: Vector3 = kena.normal
		var samping := atas.cross(mobil.global_basis.z).normalized()
		bayang.global_transform = Transform3D(Basis(samping, atas, samping.cross(atas)), kena.position + atas * 0.015)
