class_name CompanionPet
extends CharacterBody3D
## Etapa 9 – firemní pes Flíček. Bydlí v pelíšku u garáže, a když má firma dodávku,
## jezdí s ní a čeká vedle ní. Když je hráč poblíž, běhá za ním; při mytí si sedne
## pod okno a kouká. [E] = pohladit. Nemá kolizi s hráčem (vrstva 0) – nikdy nepřekáží,
## jen ho hráč může zaměřit (interakce na vlastní vrstvě PET_LAYER).

const PET_LAYER := 8
const NAME := "Flíček"
## Do jaké vzdálenosti od domova (pelíšek / dodávka) pes za hráčem chodí.
const FOLLOW_R := 45.0
const BASKET := Vector3(-30.2, 0.0, -9.2)
const GRAVITY := 18.0

## Vypínač pro automatické testy (pes jinak běhá za hráčem po celém testu).
static var enabled := true

var base: CompanyBase
var state := "home"
var parts: Dictionary
var _player: Player
var _sit := 0.0
var _wag := 1.0
var _stuck := 0.0
var _last_pos := Vector3.ZERO
var _hearts: CPUParticles3D
var _basket: Node3D
var pets_today := 0


static func create(parent: Node3D, cb: CompanyBase) -> CompanionPet:
	var p := CompanionPet.new()
	p.name = "CompanionPet"
	p.base = cb
	parent.add_child(p)
	return p


func _ready() -> void:
	add_to_group("pet")
	collision_layer = 0
	collision_mask = 1
	floor_snap_length = 0.4
	var cs := CollisionShape3D.new()
	var sh := CapsuleShape3D.new()
	sh.radius = 0.18
	sh.height = 0.5
	cs.shape = sh
	cs.position = Vector3(0, 0.3, 0)
	add_child(cs)
	parts = Pedestrians.dog_parts(self, Color(0.92, 0.9, 0.84), 1.15, true)
	# tmavé fleky na bílém kožichu
	var spots := MeshBuilder.new(91)
	for s in [[Vector3(0.1, 0.44, -0.08), 0.14], [Vector3(-0.1, 0.4, 0.12), 0.11], [Vector3(0.06, 0.6, 0.31), 0.08]]:
		spots.add("sphere", Transform3D(Basis.from_scale(Vector3(0.06, float(s[1]), float(s[1]))), s[0]), Color(0.18, 0.14, 0.12), 0.0)
	var sp := MeshInstance3D.new()
	sp.mesh = spots.commit()
	(parts["node"] as Node3D).add_child(sp)
	var it := SimpleInteractable.create("[E] Pohladit psa %s" % NAME, pet, Vector3(0.5, 0.7, 0.8), Vector3(0, 0.4, 0))
	it.collision_layer = PET_LAYER
	add_child(it)
	_hearts = CPUParticles3D.new()
	_hearts.emitting = false
	_hearts.one_shot = true
	_hearts.amount = 6
	_hearts.lifetime = 1.2
	_hearts.explosiveness = 0.6
	_hearts.direction = Vector3.UP
	_hearts.spread = 30.0
	_hearts.gravity = Vector3(0, 0.6, 0)
	_hearts.initial_velocity_min = 0.4
	_hearts.initial_velocity_max = 0.8
	var hm := SphereMesh.new()
	hm.radius = 0.04
	hm.height = 0.08
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(1.0, 0.35, 0.5)
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.3, 0.45)
	hm.material = mat
	_hearts.mesh = hm
	_hearts.position = Vector3(0, 0.9, 0.2)
	add_child(_hearts)
	_build_basket()
	go_home()


func _build_basket() -> void:
	_basket = Node3D.new()
	_basket.name = "PetBasket"
	get_parent().add_child.call_deferred(_basket)
	_basket.position = BASKET
	var b := MeshBuilder.new(92)
	var wicker := Color(0.62, 0.45, 0.26)
	b.add("cyl16", Transform3D(Basis.from_scale(Vector3(0.95, 0.08, 0.75)), Vector3(0, 0.04, 0)), wicker.darkened(0.1), 0.0)
	for k in 12:
		var a := TAU * k / 12.0
		b.add_box(Vector3(0.24, 0.2, 0.06), Vector3(cos(a) * 0.45, 0.12, sin(a) * 0.35), wicker, Basis(Vector3.UP, -a + PI * 0.5), 0.0)
	b.add("cyl16", Transform3D(Basis.from_scale(Vector3(0.82, 0.06, 0.62)), Vector3(0, 0.1, 0)), Color(0.7, 0.25, 0.25), 0.0)
	# miska s vodou
	b.add("cyl10", Transform3D(Basis.from_scale(Vector3(0.22, 0.07, 0.22)), Vector3(0.75, 0.035, 0.1)), Color(0.25, 0.45, 0.75), 0.0)
	b.add("cyl10", Transform3D(Basis.from_scale(Vector3(0.17, 0.01, 0.17)), Vector3(0.75, 0.068, 0.1)), Color(0.55, 0.75, 0.9), 0.0)
	var mi := MeshInstance3D.new()
	mi.mesh = b.commit()
	_basket.add_child(mi)


## Kde má pes domov: vedle dodávky (když ji firma má), jinak pelíšek u garáže.
func home_spot() -> Vector3:
	if base and base.has_van():
		var vp := base.van_position()
		var spot: Array = CompanyBase.VAN_SPOTS.get(base.van_spot, CompanyBase.VAN_SPOTS["zakladna"])
		if base.van_spot == "zakladna" or base.van_spot == "venkov":
			return BASKET + Vector3(0, 0.05, 0)
		var side := Basis(Vector3.UP, float(spot[1])) * Vector3(1.6, 0, 0.8)
		return vp + side + Vector3(0, 0.1, 0)
	return BASKET + Vector3(0, 0.05, 0)


func go_home() -> void:
	global_position = home_spot()
	velocity = Vector3.ZERO
	reset_physics_interpolation()
	state = "home"


## Pohladit (E).
func pet(_p = null) -> void:
	_wag = 3.0
	_hearts.restart()
	_hearts.emitting = true
	pets_today += 1
	Company.on_pet()
	Audio.play("click", -10.0, 1.6)
	if pets_today == 1 or pets_today % 5 == 0:
		Events.toast("%s nadšeně vrtí ocasem." % NAME, "success")


func _physics_process(delta: float) -> void:
	visible = enabled
	if not enabled:
		return
	if _player == null:
		_player = get_tree().get_first_node_in_group("player") as Player
		if _player == null:
			return
	_wag = move_toward(_wag, 1.0, delta * 0.8)
	var home := home_spot()
	var pp := _player.global_position
	var near_home := _flat(pp - home).length() < FOLLOW_R
	var dist := _flat(pp - global_position).length()
	var target := home
	var mode := "home"
	if near_home or (state != "home" and dist < FOLLOW_R + 15.0):
		mode = "follow" if _player.mode == Player.Mode.WALK else "watch"
		var back := Vector3(sin(_player.yaw), 0, cos(_player.yaw))
		target = pp + back * 1.6 + Vector3(back.z, 0, -back.x) * 0.7
		if mode == "watch":
			# hráč na žebříku / laně / plošině: sednout si dole a koukat
			target = Vector3(pp.x, minf(pp.y, global_position.y + 0.5), pp.z) + back * 1.4
		target.y = _ground(target)
	state = mode
	# daleko nebo zaseknutý → přeskočit (hráč se dívá jinam nebo je pes z dohledu)
	var to := _flat(target - global_position)
	if to.length() > 25.0 or _stuck > 3.0 or absf(target.y - global_position.y) > 3.0:
		global_position = target + Vector3(0, 0.05, 0)
		velocity = Vector3.ZERO
		reset_physics_interpolation()
		_stuck = 0.0
		to = Vector3.ZERO
	var speed := 0.0
	var arrive := 0.35 if mode == "home" else 0.9
	if to.length() > arrive:
		speed = clampf(to.length() * 1.3, 1.2, 6.5)
		var v := to.normalized() * speed
		velocity.x = v.x
		velocity.z = v.z
		rotation.y = lerp_angle(rotation.y, atan2(v.x, v.z), clampf(delta * 8.0, 0.0, 1.0))
		_sit = move_toward(_sit, 0.0, delta * 4.0)
	else:
		velocity.x = 0.0
		velocity.z = 0.0
		var face := pp - global_position if mode != "home" else Vector3(0, 0, 1)
		if face.length() > 0.1:
			rotation.y = lerp_angle(rotation.y, atan2(face.x, face.z), clampf(delta * 3.0, 0.0, 1.0))
		_sit = move_toward(_sit, 1.0, delta * 2.0)
	if not is_on_floor():
		velocity.y -= GRAVITY * delta
	else:
		velocity.y = -0.5
	move_and_slide()
	if speed > 0.0 and global_position.distance_to(_last_pos) < speed * delta * 0.2:
		_stuck += delta
	else:
		_stuck = maxf(0.0, _stuck - delta)
	_last_pos = global_position
	var dog_node: Node3D = parts["node"]
	# sed / ležení: zadek k zemi, doma v pelíšku leží
	var lie := 1.0 if mode == "home" and _flat(global_position - home).length() < 0.5 and home.distance_to(BASKET) < 1.0 else 0.0
	dog_node.rotation.x = -0.22 * _sit * (1.0 - lie)
	dog_node.position.y = -0.1 * _sit * (1.0 - lie) - 0.12 * lie * _sit + (0.1 if lie > 0.0 else 0.0) * _sit
	Pedestrians.animate_dog(parts, speed, delta, _wag * (0.4 if lie > 0.0 else 1.0))


func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0.0, v.z)


func _ground(p: Vector3) -> float:
	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(p + Vector3(0, 1.5, 0), p + Vector3(0, -40.0, 0), 1)
	if _player:
		q.exclude = [_player.get_rid()]
	var hit := space.intersect_ray(q)
	return float(hit["position"].y) if not hit.is_empty() else p.y
