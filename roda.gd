extends Node3D
# Satu roda: suspensi raycast dan ban dengan slip (memanjang + menyamping).

const TITIK_Y := 0.31        # pangkal suspensi di ruang mobil
const INERSIA := 1.6         # kg m2
const BEBAN_NORMAL := 4650.0
const SUB := 10              # langkah kecil putaran roda per langkah fisika

var use_as_steering := false
var use_as_traction := false
var wheel_radius := 0.368
var wheel_rest_length := 0.19
var suspension_travel := 0.15
var wheel_friction_slip := 2.5    # 2,5 = ban utuh
var brake := 0.0             # torsi rem (Nm)
var torsi := 0.0             # torsi mesin (Nm)
var abs_aktif := false

var omega := 0.0             # putaran roda (rad/s)
var putar := 0.0             # sudut untuk tampilan
var tekan := 0.0             # pegas tertekan (m)
var beban := 0.0             # gaya tegak (N)
var slip := 0.0              # slip memanjang
var gabung := 0.0            # slip gabungan, 1 = puncak cengkeraman
var v_maju := 0.0
var abs_kerja := false
var kena := false
var _titik := Vector3.ZERO
var _normal := Vector3.UP
var _benda: RigidBody3D    # benda lepas yang sedang diinjak


func is_in_contact() -> bool:
	return kena


func get_contact_point() -> Vector3:
	return _titik


func get_contact_normal() -> Vector3:
	return _normal


func reset() -> void:
	omega = 0.0
	tekan = 0.0
	kena = false


# Tahap 1: cari jalan dan tekanan pegas.
func raba(mobil: RigidBody3D) -> void:
	var atas := mobil.global_basis.y
	var asal := mobil.global_transform * Vector3(position.x, TITIK_Y, position.z)
	var sinar := PhysicsRayQueryParameters3D.create(asal,
		asal - atas * (wheel_rest_length + wheel_radius), 1, [mobil.get_rid()])
	var hasil := mobil.get_world_3d().direct_space_state.intersect_ray(sinar)
	# Sisi tegak bukan jalan.
	kena = not hasil.is_empty() and hasil.normal.dot(atas) > 0.6
	_benda = hasil.collider as RigidBody3D if kena else null
	var panjang := wheel_rest_length
	if kena:
		_titik = hasil.position
		_normal = hasil.normal
		panjang = clampf(asal.distance_to(_titik) - wheel_radius,
			wheel_rest_length - suspension_travel, wheel_rest_length)
	tekan = wheel_rest_length - panjang
	position.y = TITIK_Y - panjang


# Tahap 2: gaya pegas dan ban. penahan = gaya batang anti-guling.
func dorong(mobil: RigidBody3D, delta: float, penahan: float) -> void:
	abs_kerja = false
	if not kena:
		beban = 0.0
		slip = 0.0
		gabung = 0.0
		_putar_bebas(delta)
		return
	var lengan := _titik - mobil.global_position
	var pusat := mobil.global_transform * mobil.center_of_mass
	var v := mobil.linear_velocity + mobil.angular_velocity.cross(_titik - pusat)
	var tegak := v.dot(_normal)
	var redam := 6840.0 if tegak < 0.0 else 8200.0
	beban = clampf(95000.0 * tekan - redam * tegak + penahan, 0.0, 30000.0)
	if _benda:    # benda ringan tidak boleh mengungkit mobil, dan ikut tertekan
		beban = minf(beban, _benda.mass * 30.0)
		_benda.apply_force(-_normal * beban, _titik - _benda.global_position)
	mobil.apply_force(_normal * beban, lengan)

	var maju := mobil.global_basis.z.rotated(mobil.global_basis.y.normalized(), rotation.y)
	maju = (maju - _normal * maju.dot(_normal)).normalized()
	var samping := _normal.cross(maju)
	v_maju = v.dot(maju)
	var sudut := atan2(v.dot(samping), maxf(absf(v_maju), 4.0))
	# Ban berbeban berat sedikit kurang efisien.
	var mu := 1.08 * wheel_friction_slip / 2.5 * clampf(1.0 - 0.07 * (beban / BEBAN_NORMAL - 1.0), 0.8, 1.1)
	var maks := mu * beban
	var h := delta / SUB
	var jumlah := Vector2.ZERO
	for i in SUB:
		var f := _ban(omega, sudut, maks)
		var lereng := maxf((_ban(omega + 0.05, sudut, maks).x - f.x) / 0.05, 0.0)
		omega += h * (torsi - wheel_radius * f.x) / (INERSIA + h * wheel_radius * lereng)
		var rem := brake
		if abs_aktif and slip < -0.11 and absf(v_maju) > 3.0:
			rem = 0.0
			abs_kerja = true
		omega = move_toward(omega, 0.0, h * rem / INERSIA)
		jumlah += f
	jumlah /= SUB
	# Hambatan gelinding.
	jumlah.x -= 0.015 * beban * clampf(v_maju, -1.0, 1.0)
	# Gaya samping diberikan sedikit di atas jalan (pusat guling) supaya guling wajar.
	mobil.apply_force(maju * jumlah.x, lengan)
	mobil.apply_force(samping * jumlah.y, lengan + mobil.global_basis.y * 0.12)


# Kurva ban: puncak di slip 10% / sudut 7,5 derajat, lalu turun saat meluncur.
func _ban(w: float, sudut: float, maks: float) -> Vector2:
	slip = (w * wheel_radius - v_maju) / maxf(absf(v_maju), 4.0)
	var s := Vector2(slip / 0.1, sudut / 0.13)
	gabung = s.length()
	if gabung < 0.0001:
		return Vector2.ZERO
	var f := maks * sin(1.5 * atan(1.732 * gabung)) / gabung
	return Vector2(f * s.x, -f * s.y)


func _putar_bebas(delta: float) -> void:
	omega += delta * torsi / INERSIA
	omega = clampf(move_toward(omega, 0.0, delta * brake / INERSIA), -250.0, 250.0)
