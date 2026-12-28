extends Node3D
# Suasana jalan gurun: langit berawan, bukit, pagar, tiang listrik, asap ban.

const LANGIT := """shader_type sky;
float acak(vec2 p){return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453);}
float halus(vec2 p){vec2 i=floor(p),f=fract(p);f=f*f*(3.0-2.0*f);
return mix(mix(acak(i),acak(i+vec2(1,0)),f.x),mix(acak(i+vec2(0,1)),acak(i+vec2(1,1)),f.x),f.y);}
void sky(){
 float t=max(EYEDIR.y,0.0);
 vec3 w=mix(vec3(0.66,0.76,0.86),vec3(0.16,0.36,0.68),pow(t,0.45));
 if(EYEDIR.y>0.0){vec2 p=EYEDIR.xz/(t+0.18)*2.2;
  float a=halus(p)*0.55+halus(p*2.3)*0.3+halus(p*5.1)*0.15;
  w=mix(w,vec3(0.96),smoothstep(0.52,0.72,a)*smoothstep(0.0,0.12,t));}
 else{w=mix(vec3(0.5,0.42,0.3),vec3(0.2,0.17,0.13),smoothstep(0.0,0.35,-EYEDIR.y));}
 w+=vec3(0.22,0.2,0.17)*exp(-abs(EYEDIR.y)*28.0);
 if(LIGHT0_ENABLED){float s=max(dot(EYEDIR,LIGHT0_DIRECTION),0.0);
  w+=LIGHT0_COLOR*(pow(s,900.0)*6.0+pow(s,12.0)*0.18);}
 COLOR=w;}"""

const Roda := preload("res://roda.gd")
var m: Node3D
var _asap: Array = []


func _ready() -> void:
	var acak := RandomNumberGenerator.new()
	acak.seed = 7
	var pasir := Color(0.55, 0.43, 0.27)
	for x in [-13.5, 13.5]:
		_datar(Vector2(7, 600), Vector3(x, 0.006, 0), pasir)
		_datar(Vector2(0.25, 600), Vector3(signf(x) * 8.6, 0.012, 0), Color(0.85, 0.85, 0.8))
	for x in [-183.0, 183.0]:
		_datar(Vector2(234, 600), Vector3(x, 0.008, 0), pasir)
	var tiang := BoxMesh.new()
	tiang.size = Vector3(0.14, 1.1, 0.14)
	var semak := SphereMesh.new()
	semak.radius = 0.6
	semak.height = 0.9
	semak.radial_segments = 7
	semak.rings = 4
	var bukit := SphereMesh.new()
	bukit.radius = 1.0
	bukit.height = 2.0
	bukit.is_hemisphere = false
	bukit.radial_segments = 14
	bukit.rings = 7
	var pagar := []
	var rumpun := []
	var gunung := []
	var listrik := []
	for z in range(-300, 301, 4):
		for x in [-11.0, 11.0]:
			pagar.append(Transform3D(Basis(), Vector3(x, 0.55, z)))
	for i in 420:
		var x := (1.0 if i % 2 else -1.0) * acak.randf_range(12.0, 16.0) if i < 160 \
			else (1.0 if i % 2 else -1.0) * acak.randf_range(70.0, 130.0)
		var s := acak.randf_range(0.4, 1.3)
		rumpun.append(Transform3D(Basis().scaled(Vector3(s, s, s)), Vector3(x, s * 0.3, acak.randf_range(-300, 300))))
	for i in 34:
		var a := i * TAU / 34.0
		var r := acak.randf_range(260.0, 340.0)
		gunung.append(Transform3D(Basis().scaled(Vector3(acak.randf_range(45, 90), acak.randf_range(14, 55), acak.randf_range(45, 90))),
			Vector3(cos(a) * r, -4, sin(a) * r)))
	for z in range(-300, 301, 45):
		listrik.append(Transform3D(Basis().scaled(Vector3(1.6, 9, 1.6)), Vector3(14.5, 5, z)))
	_banyak(tiang, pagar, Color(0.25, 0.18, 0.11))
	_banyak(tiang, listrik, Color(0.3, 0.3, 0.32))
	_banyak(semak, rumpun, Color(0.2, 0.28, 0.12))
	_banyak(bukit, gunung, Color(0.47, 0.37, 0.26))
	_buat_asap()


static func langit() -> ShaderMaterial:
	var s := Shader.new()
	s.code = LANGIT
	var b := ShaderMaterial.new()
	b.shader = s
	return b


func _bahan(w: Color) -> StandardMaterial3D:
	var b := StandardMaterial3D.new()
	b.albedo_color = w
	b.roughness = 1.0
	return b


func _datar(u: Vector2, p: Vector3, w: Color) -> void:
	var mi := MeshInstance3D.new()
	var bidang := PlaneMesh.new()
	bidang.size = u
	bidang.material = _bahan(w)
	mi.mesh = bidang
	mi.position = p
	add_child(mi)


func _banyak(mesh: Mesh, daftar: Array, w: Color) -> void:
	var n := MultiMeshInstance3D.new()
	n.multimesh = MultiMesh.new()
	n.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	n.multimesh.mesh = mesh
	n.multimesh.instance_count = daftar.size()
	for i in daftar.size():
		n.multimesh.set_instance_transform(i, daftar[i])
	n.material_override = _bahan(w)
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(n)


func _buat_asap() -> void:
	var tekstur := GradientTexture2D.new()
	tekstur.fill = GradientTexture2D.FILL_RADIAL
	tekstur.fill_from = Vector2(0.5, 0.5)
	tekstur.fill_to = Vector2(1.0, 0.5)
	tekstur.gradient = Gradient.new()
	tekstur.gradient.set_color(0, Color(1, 1, 1, 0.8))
	tekstur.gradient.set_color(1, Color(1, 1, 1, 0))
	var bahan := StandardMaterial3D.new()
	bahan.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bahan.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bahan.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	bahan.vertex_color_use_as_albedo = true
	bahan.albedo_texture = tekstur
	var petak := QuadMesh.new()
	petak.material = bahan
	var besar := Curve.new()
	besar.add_point(Vector2(0, 0.25))
	besar.add_point(Vector2(1, 1))
	var pudar := Gradient.new()
	pudar.set_color(0, Color(0.85, 0.85, 0.86, 0.55))
	pudar.set_color(1, Color(0.8, 0.8, 0.8, 0))
	for i in 2:
		var p := CPUParticles3D.new()
		p.mesh = petak
		p.amount = 40
		p.lifetime = 1.8
		p.local_coords = false
		p.emitting = false
		p.spread = 30.0
		p.initial_velocity_min = 1.0
		p.initial_velocity_max = 3.0
		p.gravity = Vector3(0, 0.7, 0)
		p.damping_min = 0.8
		p.damping_max = 1.5
		p.scale_amount_min = 1.2
		p.scale_amount_max = 2.4
		p.scale_amount_curve = besar
		p.color_ramp = pudar
		add_child(p)
		_asap.append(p)


func _process(_d: float) -> void:
	var bakar: bool = Input.is_action_pressed("gas") and Input.is_action_pressed("rem_tangan") \
		and m.mobil.linear_velocity.length() < 8.0
	var i := 0
	for nama in ["wheel_lr", "wheel_rr"]:
		var r: Roda = m.roda[nama]
		var p: CPUParticles3D = _asap[i]
		p.emitting = (bakar or bool(m.berputar)) and r.is_in_contact() and not m.lepas.roda_lepas.has(nama)
		if p.emitting:
			p.global_position = r.get_contact_point() + Vector3.UP * 0.15
			p.direction = -m.mobil.global_basis.z + Vector3.UP * 0.3
		i += 1
