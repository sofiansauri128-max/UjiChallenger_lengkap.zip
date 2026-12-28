extends RefCounted
# Bahan yang lebih mirip mobil asli: serpihan cat metalik, ban karet, velg logam.
# Model dan tekstur asli tidak diubah.

const SHADER_RODA := "1d5f09ce"
var _serpih: ImageTexture


# Serpihan logam halus di bawah pernis: arah permukaan diacak sedikit.
func serpih(b: BaseMaterial3D, pakai: bool) -> void:
	if b.normal_texture != null and b.normal_texture != _serpih:
		return    # jangan timpa peta normal asli
	if _serpih == null:
		var acak := RandomNumberGenerator.new()
		acak.seed = 3
		var g := Image.create_empty(256, 256, false, Image.FORMAT_RGB8)
		for y in 256:
			for x in 256:
				g.set_pixel(x, y, Color(0.5 + acak.randf_range(-0.22, 0.22),
					0.5 + acak.randf_range(-0.22, 0.22), 1.0))
		g.generate_mipmaps()    # supaya tidak berkelip dari jauh
		_serpih = ImageTexture.create_from_image(g)
	b.normal_enabled = pakai
	b.normal_texture = _serpih
	b.normal_scale = 0.35
	b.uv1_triplanar = true
	b.uv1_scale = Vector3.ONE * 9.0


func roda(b: BaseMaterial3D) -> void:
	var n := b.resource_name
	if n.begins_with("Gomma") or n.begins_with("MKCTFT1"):    # ban: karet kusam
		b.albedo_color = Color(0.55, 0.55, 0.55)
		b.metallic = 0.0
		b.metallic_specular = 0.25
		b.roughness = 0.88
		b.roughness_texture = null
	elif n.begins_with("rgba8c8d8d"):    # velg perak
		b.albedo_color = Color(0.72, 0.73, 0.75)
		b.metallic = 0.9
		b.roughness = 0.27
	elif n.begins_with("vehicle_generic_smallspecmap") or n.begins_with("sliver"):    # palang velg
		b.albedo_color = Color(0.66, 0.67, 0.69)
		b.metallic = 0.85
		b.roughness = 0.36
	elif n.begins_with("rgba111111"):    # velg hitam
		b.metallic = 0.5
		b.roughness = 0.3
	elif n.begins_with("disc"):    # piringan rem
		b.metallic = 0.85
		b.roughness = 0.38


# Speedometer dan layar tengah menyala.
func layar(mobil: Node) -> void:
	for mi: MeshInstance3D in mobil.find_children("*", "MeshInstance3D", true, false):
		for i in mi.mesh.get_surface_count():
			var b := mi.mesh.surface_get_material(i) as BaseMaterial3D
			if b == null or b.albedo_texture == null:
				continue
			var n := b.resource_name
			if n == "screen" or n == "digitalgaugecapture" or n.begins_with("script_rt_dials") or "gauges" in n:
				b.emission_enabled = true
				b.emission_texture = b.albedo_texture
				b.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
				b.emission = Color.WHITE
				b.emission_energy_multiplier = 1.2


# Pelat: latar plate01 + huruf dari lembar font (6 kolom x 6 baris).
const TULISAN := "B 1970 UJI"
const HURUF := "0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZ"
var _pelat: StandardMaterial3D


func _gambar(nama: String) -> Image:
	var g := (load("res://tekstur/%s.png" % nama) as Texture2D).get_image()
	if g.is_compressed():
		g.decompress()
	g.convert(Image.FORMAT_RGBA8)
	g.clear_mipmaps()
	return g


func _susun(latar: String, font: String, pakai_topeng: Image) -> ImageTexture:
	var g := _gambar(latar)
	var f := _gambar(font)
	for i in TULISAN.length():
		var k := HURUF.find(TULISAN[i])
		if k < 0:
			continue
		var kotak := Rect2i(k % 6 * 512 / 6, k / 6 * 512 / 6, 85, 85)
		var huruf := f.get_region(kotak)
		var topeng := pakai_topeng.get_region(kotak)
		huruf.resize(84, 108)
		topeng.resize(84, 108)
		g.blend_rect_mask(huruf, topeng, Rect2i(0, 0, 84, 108), Vector2i(36 + i * 44 - 20, 98))
	g.generate_mipmaps()
	return ImageTexture.create_from_image(g)


func pelat(tampilan: Node3D, _lapis: int) -> void:
	var n := tampilan.find_child("misc_g", true, false) as Node3D
	if n == null:
		return
	if _pelat == null:
		var topeng := _gambar("vehicle_generic_plate_font")
		_pelat = StandardMaterial3D.new()
		_pelat.albedo_texture = _susun("plate01", "vehicle_generic_plate_font", topeng)
		_pelat.normal_enabled = true
		_pelat.normal_texture = _susun("plate01_n", "vehicle_generic_plate_font_n", topeng)
		_pelat.roughness = 0.35
	var daftar: Array = n.find_children("*", "MeshInstance3D", true, false)
	if n is MeshInstance3D:
		daftar.append(n)
	for mi: MeshInstance3D in daftar:
		mi.material_override = _pelat


# Mobil kotor: lumpur di bodi bawah, debu di kaca dan ban. Bisa dinyalakan/dimatikan.
const KEPALA := "shader_type spatial;\nrender_mode blend_mix, depth_draw_never, specular_disabled;\n"
const BODI := """uniform sampler2D peta : source_color, filter_linear_mipmap, repeat_enable;
uniform mat4 ke_mobil;
varying vec3 p;
void vertex(){ p=(ke_mobil*vec4(VERTEX,1.0)).xyz; }
void fragment(){
 float t=clamp((p.y-0.15)/0.95,0.0,1.0);
 vec4 k=texture(peta,vec2(p.z*0.45+p.x*0.3,1.0-t));
 float kabin=step(abs(p.x),0.72)*step(abs(p.z),1.0)*step(0.35,p.y);
 ALBEDO=k.rgb; ROUGHNESS=1.0;
 ALPHA=clamp(k.a*1.1+0.1*(1.0-t),0.0,0.9)*(1.0-kabin);}"""
const BAN := """uniform sampler2D peta : source_color, filter_linear_mipmap, repeat_disable;
uniform mat4 ke_mobil;
uniform vec3 pusat;
uniform float diameter;
uniform int sumbu;
varying vec3 p;
void vertex(){ p=VERTEX-pusat; }
void fragment(){
 vec2 q=sumbu==0?p.zy:(sumbu==1?p.xz:p.xy);
 vec4 k=texture(peta,q/diameter+0.5);
 ALBEDO=k.rgb; ROUGHNESS=1.0; ALPHA=k.a*0.85;}"""
const KACA := """uniform sampler2D peta : source_color, filter_linear_mipmap, repeat_enable;
uniform float kotor = 0.0;
varying vec3 p;
void vertex(){ p=VERTEX; }
void fragment(){
 vec4 k=texture(peta,vec2(p.x+p.z*0.7,p.y+p.z*0.4)*0.8);
 ALBEDO=k.rgb; ROUGHNESS=1.0; ALPHA=k.a*0.6*kotor;}"""

var kotor := false
var _lapis := {}    # MeshInstance3D -> bahan lumpur
var _kaca: ShaderMaterial


func _buat(kode: String, gambar: String) -> ShaderMaterial:
	var s := Shader.new()
	s.code = KEPALA + kode
	var bahan := ShaderMaterial.new()
	bahan.shader = s
	bahan.set_shader_parameter("peta", load("res://tekstur/%s.png" % gambar))
	return bahan


func debu_kaca() -> ShaderMaterial:
	if _kaca == null:
		_kaca = _buat(KACA, "vehicle_generic_glassdirt")
		_kaca.set_shader_parameter("kotor", 1.0 if kotor else 0.0)
	return _kaca


func siapkan_kotor(mobil: Node, tampilan: Node3D) -> void:
	_lapis.clear()
	var balik := tampilan.global_transform.affine_inverse()
	for mi: MeshInstance3D in mobil.find_children("*", "MeshInstance3D", true, false):
		var roda := false
		for i in mi.mesh.get_surface_count():
			var b := mi.mesh.surface_get_material(i) as BaseMaterial3D
			if b and b.get_meta("extras", {}).get("shaderHash", "") == SHADER_RODA:
				roda = true
		var bahan := _buat(BAN, "vehicle_generic_tyrewall_dirt") if roda else _buat(BODI, "vehicle_genericmud_car")
		if roda:
			var k := mi.get_aabb()
			var u := k.size
			bahan.set_shader_parameter("pusat", k.get_center())
			bahan.set_shader_parameter("diameter", maxf(u.x, maxf(u.y, u.z)))
			bahan.set_shader_parameter("sumbu", int(u.min_axis_index()))
		else:
			bahan.set_shader_parameter("ke_mobil", Projection(balik * mi.global_transform))
		_lapis[mi] = bahan
	atur_kotor(kotor)


func atur_kotor(nyala: bool) -> void:
	kotor = nyala
	for mi in _lapis:
		if is_instance_valid(mi):
			mi.material_overlay = _lapis[mi] if nyala else null
	debu_kaca().set_shader_parameter("kotor", 1.0 if nyala else 0.0)
