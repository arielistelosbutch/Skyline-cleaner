class_name Pedestrians
extends Node3D
## Etapa 9 – Živý svět: chodci, pejskaři a cyklisté.
## Čistě dekorace bez kolize (hráče ani okna nijak neblokují). Chodci chodí po chodníku
## ve dvou stopách, překážkám (stromy, lavičky, žebříky, hráč) se vyhnou přechodem
## do druhé stopy, jinak se otočí. Na konci ulice se otočí. Pejskaři mají psa na vodítku.
## V zimě nosí kabáty a čepice, v dešti deštníky, v noci je venku jen pár lidí.
## Cyklisté jezdí u kraje silnice a před hráčem zastaví (jako auta v Traffic).
##
## Chodník: {"z": [stopa_a, stopa_b], "y": výška chodníku, "x0", "x1", "count", "dogs": podíl pejskařů}
## Cyklostezka: {"z", "dir", "y", "x0", "x1", "count", "speed"}

const SKIN := [Color(0.96, 0.8, 0.68), Color(0.9, 0.72, 0.58), Color(0.78, 0.58, 0.44), Color(0.58, 0.4, 0.3), Color(0.42, 0.29, 0.21)]
const HAIR := [Color(0.12, 0.09, 0.07), Color(0.35, 0.22, 0.12), Color(0.62, 0.45, 0.25), Color(0.85, 0.72, 0.45), Color(0.6, 0.6, 0.6), Color(0.55, 0.2, 0.1)]
const SHIRT := [Color(0.85, 0.3, 0.28), Color(0.25, 0.45, 0.75), Color(0.95, 0.85, 0.4), Color(0.35, 0.65, 0.4), Color(0.92, 0.92, 0.9),
		Color(0.55, 0.35, 0.65), Color(0.95, 0.6, 0.3), Color(0.3, 0.7, 0.75), Color(0.2, 0.22, 0.25)]
const PANTS := [Color(0.2, 0.25, 0.4), Color(0.15, 0.15, 0.17), Color(0.45, 0.38, 0.3), Color(0.35, 0.4, 0.45), Color(0.55, 0.5, 0.4)]
## Lehké bundy (jaro, podzim).
const JACKET := [Color(0.62, 0.5, 0.3), Color(0.3, 0.4, 0.3), Color(0.25, 0.35, 0.55), Color(0.6, 0.3, 0.2), Color(0.45, 0.45, 0.48), Color(0.75, 0.6, 0.35)]
const SCARF := [Color(0.75, 0.2, 0.2), Color(0.9, 0.7, 0.3), Color(0.3, 0.5, 0.35), Color(0.85, 0.85, 0.8), Color(0.5, 0.3, 0.5)]
const COAT := [Color(0.3, 0.2, 0.15), Color(0.2, 0.25, 0.35), Color(0.55, 0.15, 0.15), Color(0.25, 0.32, 0.25), Color(0.75, 0.7, 0.6), Color(0.15, 0.15, 0.17)]
const DOG := [Color(0.55, 0.36, 0.2), Color(0.9, 0.88, 0.82), Color(0.15, 0.13, 0.12), Color(0.85, 0.65, 0.35), Color(0.5, 0.5, 0.52)]
const UMBRELLA := [Color(0.15, 0.25, 0.55), Color(0.75, 0.15, 0.2), Color(0.15, 0.15, 0.17), Color(0.95, 0.75, 0.2), Color(0.3, 0.55, 0.35)]
const HIP_Y := 0.9
## Délka stehna (kyčel → koleno) a paže (rameno → loket).
const KNEE := 0.46
const ELBOW := 0.27
const SHOULDER := Vector3(0.26, 1.46, 0.0)
const PROBE_EVERY := 0.22

static var _leash_mesh: ArrayMesh

var lanes: Array = []
var bikes: Array = []
var walkers: Array = []
var riders: Array = []
var atmosphere: Atmosphere
var active := false
var _rng := RandomNumberGenerator.new()
var _season := -1
var _rain := false
var _night := false
var _season_t := 0.0


static func create(parent: Node3D, walk_lanes: Array, bike_lanes: Array, seed_value: int, atmo: Atmosphere) -> Pedestrians:
	var p := Pedestrians.new()
	p.name = "Pedestrians"
	p.lanes = walk_lanes
	p.bikes = bike_lanes
	p.atmosphere = atmo
	p._rng.seed = seed_value
	parent.add_child(p)
	return p


## Rozmístí chodce a cyklisty do všech oblastí (volá main.gd, až stojí kolize).
static func populate(world: Countryside) -> Array[Pedestrians]:
	var out: Array[Pedestrians] = []
	out.append(create(world, [
		{"z": [-3.6, -4.95], "y": 0.06, "x0": -84.0, "x1": 84.0, "count": 4, "dogs": 0.4},
		{"z": [3.7, 4.6], "y": 0.06, "x0": -84.0, "x1": 84.0, "count": 4, "dogs": 0.4},
	], [
		{"z": 2.3, "dir": 1.0, "y": 0.03, "x0": -140.0, "x1": 140.0, "count": 1, "speed": 4.5},
		{"z": -2.3, "dir": -1.0, "y": 0.03, "x0": -140.0, "x1": 140.0, "count": 1, "speed": 4.2},
	], 901, world.atmosphere))
	if world.suburb:
		out.append(create(world.suburb, [
			{"z": [-4.85, -6.3], "y": 0.07, "x0": -104.0, "x1": 104.0, "count": 7, "dogs": 0.35},
			{"z": [4.85, 6.3], "y": 0.07, "x0": -104.0, "x1": 104.0, "count": 7, "dogs": 0.35},
		], [
			{"z": 1.0, "dir": 1.0, "y": 0.03, "x0": -115.0, "x1": 115.0, "count": 1, "speed": 4.5},
			{"z": -1.0, "dir": -1.0, "y": 0.03, "x0": -115.0, "x1": 115.0, "count": 1, "speed": 4.0},
		], 902, world.atmosphere))
	if world.city:
		out.append(create(world.city, [
			{"z": [-7.55, -8.95], "y": 0.08, "x0": -108.0, "x1": 108.0, "count": 11, "dogs": 0.2},
			{"z": [7.55, 8.95], "y": 0.08, "x0": -108.0, "x1": 108.0, "count": 11, "dogs": 0.2},
		], [], 903, world.atmosphere))
	if world.metropolis:
		out.append(create(world.metropolis, [
			{"z": [-8.7, -10.2], "y": 0.08, "x0": -108.0, "x1": 108.0, "count": 13, "dogs": 0.12},
			{"z": [8.7, 10.2], "y": 0.08, "x0": -108.0, "x1": 108.0, "count": 13, "dogs": 0.12},
		], [], 904, world.atmosphere))
	if world.spa:
		out.append(create(world.spa, [
			{"z": [-4.85, -5.95], "y": 0.07, "x0": -84.0, "x1": 84.0, "count": 6, "dogs": 0.3},
			{"z": [4.85, 5.95], "y": 0.07, "x0": -84.0, "x1": 84.0, "count": 6, "dogs": 0.3},
		], [], 905, world.atmosphere))
	return out


func _ready() -> void:
	add_to_group("pedestrians")
	for li in lanes.size():
		var ln: Dictionary = lanes[li]
		var n: int = ln["count"]
		var span: float = float(ln["x1"]) - float(ln["x0"])
		for k in n:
			var dir := 1.0 if k % 2 == 0 else -1.0
			var sub := 0 if dir > 0.0 else 1
			var w := _make_walker(_rng.randf() < float(ln.get("dogs", 0.0)))
			w["lane"] = li
			w["x"] = float(ln["x0"]) + span * (k + _rng.randf_range(0.1, 0.9)) / n
			w["dir"] = dir
			w["sub"] = sub
			w["off"] = float(ln["z"][sub])
			w["probe"] = _rng.randf() * PROBE_EVERY
			w["night_out"] = k % 3 == 0
			walkers.append(w)
			_place_walker(w, 0.0)
	for bi in bikes.size():
		var bl: Dictionary = bikes[bi]
		for k in int(bl["count"]):
			var r := _make_rider()
			r["lane"] = bi
			r["x"] = lerpf(float(bl["x0"]), float(bl["x1"]), _rng.randf())
			r["speed"] = float(bl["speed"]) * _rng.randf_range(0.85, 1.15)
			riders.append(r)
			_place_rider(r, 0.0)
	_update_outfits(true)


func _process(delta: float) -> void:
	var player := get_tree().get_first_node_in_group("player") as Node3D
	var pl := to_local(player.global_position) if player else Vector3(1e9, 0, 1e9)
	var on := Settings.pedestrians and _near(pl)
	if on != active:
		active = on
		visible = on
	if not active:
		return
	_season_t -= delta
	if _season_t <= 0.0:
		_season_t = 1.0
		_update_outfits(false)
	var space := get_world_3d().direct_space_state
	for w in walkers:
		step_walker(w, delta, pl, space)
	var bus := not get_tree().get_nodes_in_group("bus_ride").is_empty()
	for r in riders:
		step_rider(r, delta, pl, bus)


func _near(pl: Vector3) -> bool:
	var xmax := 0.0
	for ln in lanes:
		xmax = maxf(xmax, absf(float(ln["x0"])))
		xmax = maxf(xmax, absf(float(ln["x1"])))
	for bl in bikes:
		xmax = maxf(xmax, absf(float(bl["x1"])))
	return absf(pl.x) < xmax + 90.0 and absf(pl.z) < 160.0


# ------------------------------------------------------------------ chodci

func _make_walker(with_dog: bool) -> Dictionary:
	var root := Node3D.new()
	add_child(root)
	var skin: Color = SKIN[_rng.randi() % SKIN.size()]
	var hair: Color = HAIR[_rng.randi() % HAIR.size()]
	var shirt: Color = SHIRT[_rng.randi() % SHIRT.size()]
	var pants: Color = PANTS[_rng.randi() % PANTS.size()]
	var coat: Color = COAT[_rng.randi() % COAT.size()]
	var long_hair := _rng.randf() < 0.4
	var hat: Color = SHIRT[_rng.randi() % SHIRT.size()]
	var h := _rng.randf_range(0.92, 1.06)
	root.scale = Vector3.ONE * h
	var jacket: Color = JACKET[_rng.randi() % JACKET.size()]
	# léto: tričko s krátkým rukávem (někdo kšiltovku), jaro/podzim: lehká bunda
	# (na podzim někdo šálu), zima: kabát s kulichem
	var body := _mi(root, _body_mesh(skin, hair, shirt, pants, long_hair, 0, coat, hat))
	var body_m := _mi(root, _body_mesh(skin, hair, jacket, pants, long_hair, 1, coat, hat))
	body_m.visible = false
	var body_w := _mi(root, _body_mesh(skin, hair, shirt, pants, long_hair, 2, coat, hat))
	body_w.visible = false
	var scarf := _mi(root, _scarf_mesh(SCARF[_rng.randi() % SCARF.size()]))
	scarf.visible = false
	var cap := _mi(root, _cap_mesh(SHIRT[_rng.randi() % SHIRT.size()]))
	cap.visible = false
	var legs: Array[Node3D] = []
	for s: float in [-1.0, 1.0]:
		var piv := Node3D.new()
		piv.position = Vector3(s * 0.1, HIP_Y, 0)
		root.add_child(piv)
		var lm := _leg_meshes(pants, Color(0.12, 0.1, 0.09) if _rng.randf() < 0.6 else Color(0.9, 0.9, 0.88))
		_mi(piv, lm[0])
		# koleno: lýtko s botou na vlastním kloubu
		var knee := Node3D.new()
		knee.name = "Knee"
		knee.position = Vector3(0, -KNEE, 0)
		piv.add_child(knee)
		_mi(knee, lm[1])
		legs.append(piv)
	var arms: Array[Node3D] = []
	var arm_m := _arm_meshes(shirt, skin, true)
	var arm_j := _arm_meshes(jacket, skin)
	var arm_w := _arm_meshes(coat, skin)
	for s: float in [-1.0, 1.0]:
		var piv := Node3D.new()
		piv.position = Vector3(s * SHOULDER.x, SHOULDER.y, 0)
		root.add_child(piv)
		# loket: předloktí s dlaní na vlastním kloubu
		var elbow := Node3D.new()
		elbow.name = "Elbow"
		elbow.position = Vector3(0, -ELBOW, 0)
		piv.add_child(elbow)
		for v: Array in [["Summer", arm_m], ["Mid", arm_j], ["Winter", arm_w]]:
			var up := _mi(piv, v[1][0])
			up.name = v[0]
			var lo := _mi(elbow, v[1][1])
			lo.name = v[0]
			up.visible = v[0] == "Summer"
			lo.visible = up.visible
		arms.append(piv)
	# deštník (v dešti) drží pravá ruka
	var umb := _mi(root, _umbrella_mesh(UMBRELLA[_rng.randi() % UMBRELLA.size()]))
	umb.position = Vector3(SHOULDER.x, SHOULDER.y - 0.36, 0.42)
	umb.visible = false
	var w := {"node": root, "body": body, "body_m": body_m, "body_w": body_w, "scarf": scarf, "cap": cap, "legs": legs, "arms": arms, "umb": umb,
		"speed": _rng.randf_range(1.05, 1.45) * (0.9 if with_dog else 1.0), "phase": _rng.randf() * TAU,
		"wait": 0.0, "blocked": 0.0, "dog": null, "h": h}
	if with_dog:
		w["dog"] = _make_dog(root.get_parent(), DOG[_rng.randi() % DOG.size()], _rng.randf_range(0.7, 1.15))
	return w


func _mi(parent: Node3D, m: Mesh) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	parent.add_child(mi)
	return mi


## Jeden krok chodce (veřejné kvůli testu).
func step_walker(w: Dictionary, delta: float, pl: Vector3, space: PhysicsDirectSpaceState3D) -> void:
	var root: Node3D = w["node"]
	if _night and not bool(w["night_out"]):
		root.visible = false
		if w["dog"]:
			(w["dog"]["node"] as Node3D).visible = false
		return
	root.visible = true
	var ln: Dictionary = lanes[w["lane"]]
	var dir: float = w["dir"]
	var x: float = w["x"]
	w["probe"] = float(w["probe"]) - delta
	if float(w["probe"]) <= 0.0:
		w["probe"] = PROBE_EVERY
		_probe(w, ln, pl, space)
	if float(w["wait"]) > 0.0:
		w["wait"] = float(w["wait"]) - delta
		_animate(w, 0.0, delta)
		return
	var speed: float = w["speed"]
	var nx := x + dir * speed * delta
	if nx > float(ln["x1"]) or nx < float(ln["x0"]):
		_turn(w, ln)
		nx = x
	w["x"] = nx
	# plynulý přechod do cílové stopy
	var target: float = ln["z"][w["sub"]]
	w["off"] = move_toward(float(w["off"]), target, delta * 0.9)
	_animate(w, speed, delta)
	_place_walker(w, delta)


func _turn(w: Dictionary, ln: Dictionary) -> void:
	w["dir"] = -float(w["dir"])
	# pravidlo chůze vpravo: směr +X jde stopou a, -X stopou b
	w["sub"] = 0 if float(w["dir"]) > 0.0 else 1
	w["blocked"] = 0.0
	w["wait"] = _rng.randf_range(0.2, 0.8)


func _probe(w: Dictionary, ln: Dictionary, pl: Vector3, space: PhysicsDirectSpaceState3D) -> void:
	var dir: float = w["dir"]
	var x: float = w["x"]
	var sub: int = w["sub"]
	var y: float = ln["y"]
	var free_cur := _lane_free(ln, x, dir, float(ln["z"][sub]), y, pl, space, w)
	if free_cur:
		w["blocked"] = 0.0
		return
	var other := 1 - sub
	if _lane_free(ln, x, dir, float(ln["z"][other]), y, pl, space, w):
		w["sub"] = other
		w["blocked"] = 0.0
		return
	# obě stopy zablokované: chvíli počkat, pak se otočit
	w["blocked"] = float(w["blocked"]) + PROBE_EVERY
	w["wait"] = PROBE_EVERY
	if float(w["blocked"]) > 2.0:
		_turn(w, ln)


## Je stopa před chodcem volná? Hráč, ostatní chodci a překážky s kolizí.
func _lane_free(ln: Dictionary, x: float, dir: float, z: float, y: float, pl: Vector3, space: PhysicsDirectSpaceState3D, me: Dictionary) -> bool:
	var ahead := x + dir * 1.0
	if absf(pl.z - z) < 0.7 and (pl.x - x) * dir > -0.2 and (pl.x - x) * dir < 1.8 and pl.y < y + 2.5:
		return false
	for o in walkers:
		if o == me or o["lane"] != me["lane"] or not (o["node"] as Node3D).visible:
			continue
		var dz := absf(float(o["off"]) - z)
		var dx := (float(o["x"]) - x) * dir
		if dz < 0.6 and dx > 0.1 and dx < 1.6:
			return false
	if space == null:
		return true
	var q := PhysicsShapeQueryParameters3D.new()
	var sh := SphereShape3D.new()
	sh.radius = 0.32
	q.shape = sh
	q.collision_mask = 1
	q.transform = Transform3D(Basis.IDENTITY, to_global(Vector3(ahead, y + 0.62, z)))
	for hit in space.intersect_shape(q, 4):
		var c: Object = hit["collider"]
		return false
	return true


func _animate(w: Dictionary, speed: float, delta: float) -> void:
	var rate := TAU * speed / 1.35
	w["phase"] = fmod(float(w["phase"]) + rate * delta, TAU)
	var ph: float = w["phase"]
	var amp := 0.45 if speed > 0.0 else 0.0
	var legs: Array = w["legs"]
	var arms: Array = w["arms"]
	(legs[0] as Node3D).rotation.x = sin(ph) * amp
	(legs[1] as Node3D).rotation.x = -sin(ph) * amp
	# koleno se ohne, když noha jde dopředu (švih), a trochu při došlapu
	var kb := 1.1 * amp
	(legs[0].get_node("Knee") as Node3D).rotation.x = 0.06 + kb * maxf(0.0, -cos(ph))
	(legs[1].get_node("Knee") as Node3D).rotation.x = 0.06 + kb * maxf(0.0, cos(ph))
	(arms[0] as Node3D).rotation.x = -sin(ph) * amp * 0.6
	_elbow(arms[0], -0.25 - 0.5 * maxf(0.0, sin(ph)) * amp)
	if (w["umb"] as Node3D).visible:
		(arms[1] as Node3D).rotation.x = -0.45
		_elbow(arms[1], -0.75)
	elif w["dog"]:
		(arms[1] as Node3D).rotation.x = -0.25 + sin(ph) * 0.06
		_elbow(arms[1], -0.35)
	else:
		(arms[1] as Node3D).rotation.x = sin(ph) * amp * 0.6
		_elbow(arms[1], -0.25 - 0.5 * maxf(0.0, -sin(ph)) * amp)
	# lehké pohupování těla
	(w["node"] as Node3D).position.y = float(lanes[w["lane"]]["y"]) + absf(sin(ph)) * 0.025 * (1.0 if speed > 0.0 else 0.0)


static func _elbow(arm: Node3D, a: float) -> void:
	(arm.get_node("Elbow") as Node3D).rotation.x = a


## Kde je dlaň paže (v souřadnicích chodce) – pro vodítko.
static func hand_local(arm: Node3D) -> Vector3:
	var e := arm.get_node("Elbow") as Node3D
	return arm.position + Basis(Vector3.RIGHT, arm.rotation.x) * (Vector3(0, -ELBOW, 0) + Basis(Vector3.RIGHT, e.rotation.x) * Vector3(0, -0.3, 0))


func _place_walker(w: Dictionary, delta: float) -> void:
	var root: Node3D = w["node"]
	var ln: Dictionary = lanes[w["lane"]]
	var dir: float = w["dir"]
	root.position = Vector3(float(w["x"]), root.position.y if delta > 0.0 else float(ln["y"]), float(w["off"]))
	# předek modelu je v +Z → natočit podle směru po X (lehce stočit při přechodu stopy)
	var target: float = ln["z"][w["sub"]]
	var drift := clampf((target - float(w["off"])) * 0.8, -0.35, 0.35) * dir
	root.rotation.y = (PI * 0.5 if dir > 0.0 else -PI * 0.5) - drift
	var dog = w["dog"]
	if dog:
		_place_dog(dog, w, delta)


# ------------------------------------------------------------------ psi

func _make_dog(parent: Node3D, c: Color, size: float) -> Dictionary:
	var d := dog_parts(parent, c, size, false)
	var leash := MeshInstance3D.new()
	leash.mesh = _leash()
	parent.add_child(leash)
	d["leash"] = leash
	d["phase"] = 0.0
	return d


## Pes z dílů (tělo, 4 nohy, ocas) – použije ho i parťák na základně.
## Předek v +Z, nohy a ocas mají pivot nahoře (rotace kolem X = krok / vrtění).
static func dog_parts(parent: Node3D, c: Color, size: float, collar: bool) -> Dictionary:
	var root := Node3D.new()
	root.scale = Vector3.ONE * size
	parent.add_child(root)
	var b := MeshBuilder.new(77)
	var dark := c.darkened(0.35)
	b.add_box(Vector3(0.22, 0.2, 0.5), Vector3(0, 0.38, 0), c, Basis.IDENTITY, 0.02)
	b.add_box(Vector3(0.2, 0.18, 0.2), Vector3(0, 0.4, 0.2), c.lightened(0.05), Basis.IDENTITY, 0.0)
	# hlava s čenichem a ušima
	b.add_box(Vector3(0.18, 0.17, 0.19), Vector3(0, 0.55, 0.3), c, Basis.IDENTITY, 0.0)
	b.add_box(Vector3(0.11, 0.09, 0.13), Vector3(0, 0.5, 0.43), c.lightened(0.12), Basis.IDENTITY, 0.0)
	b.add_box(Vector3(0.05, 0.04, 0.03), Vector3(0, 0.535, 0.495), Color(0.08, 0.07, 0.07), Basis.IDENTITY, 0.0)
	for s: float in [-1.0, 1.0]:
		b.add_box(Vector3(0.05, 0.12, 0.08), Vector3(s * 0.1, 0.56, 0.27), dark, Basis(Vector3.FORWARD, s * 0.25), 0.0)
		b.add_box(Vector3(0.025, 0.025, 0.01), Vector3(s * 0.045, 0.58, 0.396), Color(0.06, 0.05, 0.05), Basis.IDENTITY, 0.0)
	if collar:
		b.add_box(Vector3(0.2, 0.04, 0.2), Vector3(0, 0.47, 0.25), Color(0.85, 0.15, 0.15), Basis(Vector3.RIGHT, -0.3), 0.0)
		b.add("sphere", Transform3D(Basis.from_scale(Vector3.ONE * 0.035), Vector3(0, 0.42, 0.34)), Color(0.95, 0.8, 0.2), 0.0)
	var body := MeshInstance3D.new()
	body.mesh = b.commit()
	root.add_child(body)
	var legs: Array[Node3D] = []
	var lb := MeshBuilder.new(78)
	lb.add_box(Vector3(0.06, 0.3, 0.06), Vector3(0, -0.15, 0), c.darkened(0.08), Basis.IDENTITY, 0.0)
	lb.add_box(Vector3(0.07, 0.03, 0.08), Vector3(0, -0.29, 0.01), dark, Basis.IDENTITY, 0.0)
	var leg_m := lb.commit()
	for p: Vector3 in [Vector3(-0.07, 0.3, 0.18), Vector3(0.07, 0.3, 0.18), Vector3(-0.07, 0.3, -0.18), Vector3(0.07, 0.3, -0.18)]:
		var piv := Node3D.new()
		piv.position = p
		root.add_child(piv)
		var mi := MeshInstance3D.new()
		mi.mesh = leg_m
		piv.add_child(mi)
		legs.append(piv)
	var tail := Node3D.new()
	tail.position = Vector3(0, 0.45, -0.24)
	root.add_child(tail)
	var tb := MeshBuilder.new(79)
	tb.add_box(Vector3(0.04, 0.04, 0.2), Vector3(0, 0.05, -0.09), c, Basis(Vector3.RIGHT, 0.6), 0.0)
	var tmi := MeshInstance3D.new()
	tmi.mesh = tb.commit()
	tail.add_child(tmi)
	return {"node": root, "legs": legs, "tail": tail, "size": size}


## Kroky a vrtění ocasem. speed v m/s (0 = stojí).
static func animate_dog(d: Dictionary, speed: float, delta: float, wag: float = 1.0) -> void:
	var ph := fmod(float(d.get("phase", 0.0)) + delta * (TAU * speed / 0.55), TAU)
	d["phase"] = ph
	var legs: Array = d["legs"]
	var amp := 0.6 if speed > 0.05 else 0.0
	for i in legs.size():
		var s := 1.0 if i == 0 or i == 3 else -1.0
		(legs[i] as Node3D).rotation.x = sin(ph) * amp * s
	var t := Time.get_ticks_msec() * 0.001
	(d["tail"] as Node3D).rotation.y = sin(t * (9.0 + wag * 6.0)) * 0.35 * wag


func _place_dog(d: Dictionary, w: Dictionary, delta: float) -> void:
	var node: Node3D = d["node"]
	var root: Node3D = w["node"]
	node.visible = root.visible
	var dir: float = w["dir"]
	var ln: Dictionary = lanes[w["lane"]]
	var zs: Array = ln["z"]
	# pes běží kousek před pánem, na straně dál od silnice (uvnitř chodníku)
	var outer := 1.0 if absf(float(zs[1])) > absf(float(zs[0])) else -1.0
	var side := signf(float(zs[0])) * outer * 0.35
	var z := clampf(float(w["off"]) + side, minf(zs[0], zs[1]), maxf(zs[0], zs[1]))
	node.position = Vector3(float(w["x"]) + dir * 0.85, float(ln["y"]), z)
	node.rotation.y = PI * 0.5 if dir > 0.0 else -PI * 0.5
	animate_dog(d, float(w["speed"]) if float(w["wait"]) <= 0.0 else 0.0, delta)
	# vodítko od ruky ke krku
	var hand := root.transform * hand_local(w["arms"][1])
	var neck := node.transform * Vector3(0, 0.47, 0.25)
	var leash: MeshInstance3D = d["leash"]
	leash.visible = node.visible
	var dv := neck - hand
	if dv.length() > 0.01:
		leash.transform = Transform3D(MeshBuilder.basis_y(dv) * Basis.from_scale(Vector3(1, dv.length(), 1)), hand)


static func _leash() -> ArrayMesh:
	if _leash_mesh == null:
		var b := MeshBuilder.new(80)
		b.add("cyl6", Transform3D(Basis.from_scale(Vector3(0.012, 1.0, 0.012)), Vector3(0, 0.5, 0)), Color(0.75, 0.15, 0.15), 0.0)
		_leash_mesh = b.commit()
	return _leash_mesh


# ------------------------------------------------------------------ oblečení podle počasí

func _update_outfits(force: bool) -> void:
	var s := atmosphere.season_index() if atmosphere else 1
	var rain := Weather.rain_now > 0.05
	var night := false
	if atmosphere:
		night = GameState.clock >= 23.0 or GameState.clock < 5.0
	if not force and s == _season and rain == _rain and night == _night:
		return
	_season = s
	_rain = rain
	_night = night
	var cold := s == 3
	for i in walkers.size():
		var w: Dictionary = walkers[i]
		# 0 = léto (tričko), 1 = jaro/podzim (bunda), 2 = zima (kabát a kulich).
		# Na jaře chodí třetina už v tričku, v létě nikdo v bundě.
		var outfit := 2 if cold else (0 if s == 1 or (s == 0 and i % 3 == 2) else 1)
		(w["body"] as Node3D).visible = outfit == 0
		(w["body_m"] as Node3D).visible = outfit == 1
		(w["body_w"] as Node3D).visible = outfit == 2
		(w["scarf"] as Node3D).visible = outfit == 1 and s == 2 and i % 2 == 0
		(w["cap"] as Node3D).visible = s == 1 and i % 3 == 0 and not rain
		for a in w["arms"]:
			for part: Node3D in [a, (a as Node3D).get_node("Elbow")]:
				part.get_node("Summer").visible = outfit == 0
				part.get_node("Mid").visible = outfit == 1
				part.get_node("Winter").visible = outfit == 2
		(w["umb"] as Node3D).visible = rain and w["dog"] == null and i % 4 != 3
	for r in riders:
		(r["node"] as Node3D).visible = not night


# ------------------------------------------------------------------ cyklisté

func _make_rider() -> Dictionary:
	var root := Node3D.new()
	add_child(root)
	var frame: Color = SHIRT[_rng.randi() % SHIRT.size()]
	var shirt: Color = SHIRT[_rng.randi() % SHIRT.size()]
	var pants: Color = PANTS[_rng.randi() % PANTS.size()]
	var skin: Color = SKIN[_rng.randi() % SKIN.size()]
	var helmet: Color = UMBRELLA[_rng.randi() % UMBRELLA.size()]
	var b := MeshBuilder.new(81)
	var dark := Color(0.1, 0.1, 0.11)
	var alu := Color(0.7, 0.72, 0.75)
	# kola s ráfkem a nábojem (osa kola = X)
	for z: float in [-0.52, 0.52]:
		b.add("cyl16", Transform3D(Basis(Vector3.FORWARD, PI * 0.5) * Basis.from_scale(Vector3(0.68, 0.04, 0.68)), Vector3(0, 0.34, z)), dark, 0.0)
		b.add("cyl16", Transform3D(Basis(Vector3.FORWARD, PI * 0.5) * Basis.from_scale(Vector3(0.56, 0.045, 0.56)), Vector3(0, 0.34, z)), alu, 0.0)
		b.add("cyl16", Transform3D(Basis(Vector3.FORWARD, PI * 0.5) * Basis.from_scale(Vector3(0.5, 0.05, 0.5)), Vector3(0, 0.34, z)), Color(0.55, 0.58, 0.6), 0.0)
		b.add("cyl10", Transform3D(Basis(Vector3.FORWARD, PI * 0.5) * Basis.from_scale(Vector3(0.07, 0.09, 0.07)), Vector3(0, 0.34, z)), dark, 0.0)
	# rám (diamant), sedlo, řídítka
	_bar(b, Vector3(0, 0.34, -0.52), Vector3(0, 0.42, -0.02), 0.035, frame)
	_bar(b, Vector3(0, 0.42, -0.02), Vector3(0, 0.88, -0.16), 0.04, frame)
	_bar(b, Vector3(0, 0.88, -0.16), Vector3(0, 0.86, 0.36), 0.04, frame)
	_bar(b, Vector3(0, 0.42, -0.02), Vector3(0, 0.8, 0.38), 0.04, frame)
	_bar(b, Vector3(0, 0.34, -0.52), Vector3(0, 0.88, -0.16), 0.03, frame)
	_bar(b, Vector3(0, 0.34, 0.52), Vector3(0, 1.0, 0.4), 0.035, alu)
	b.add_box(Vector3(0.5, 0.03, 0.03), Vector3(0, 1.02, 0.38), dark, Basis.IDENTITY, 0.0)
	b.add_box(Vector3(0.12, 0.05, 0.24), Vector3(0, 0.95, -0.2), dark, Basis.IDENTITY, 0.0)
	_bar(b, Vector3(0, 0.88, -0.17), Vector3(0, 0.94, -0.2), 0.03, alu)
	# jezdec: předkloněný trup, hlava s helmou, ruce na řídítkách
	var lean := Basis(Vector3.RIGHT, 0.45)
	b.add_box(Vector3(0.38, 0.55, 0.24), Vector3(0, 1.25, -0.06), shirt, lean, 0.0)
	b.add("sphere", Transform3D(Basis.from_scale(Vector3.ONE * 0.22), Vector3(0, 1.6, 0.1)), skin, 0.0)
	b.add("sphere", Transform3D(Basis.from_scale(Vector3(0.25, 0.16, 0.29)), Vector3(0, 1.68, 0.08)), helmet, 0.0)
	b.add_box(Vector3(0.32, 0.14, 0.22), Vector3(0, 0.98, -0.2), pants, Basis.IDENTITY, 0.0)
	for s: float in [-1.0, 1.0]:
		_bar(b, Vector3(s * 0.21, 1.45, 0.04), Vector3(s * 0.22, 1.05, 0.36), 0.075, shirt)
		b.add("sphere", Transform3D(Basis.from_scale(Vector3.ONE * 0.08), Vector3(s * 0.22, 1.03, 0.38)), skin, 0.0)
	_mi(root, b.commit())
	var legs: Array[Node3D] = []
	var lb := MeshBuilder.new(82)
	lb.add_box(Vector3(0.14, 0.32, 0.15), Vector3(0, -0.15, 0.0), pants, Basis.IDENTITY, 0.0)
	var lm := lb.commit()
	var sb := MeshBuilder.new(83)
	sb.add("sphere", Transform3D(Basis.from_scale(Vector3.ONE * 0.14), Vector3.ZERO), pants, 0.0)
	sb.add_box(Vector3(0.13, 0.3, 0.14), Vector3(0, -0.15, 0.0), pants.darkened(0.06), Basis.IDENTITY, 0.0)
	sb.add_box(Vector3(0.13, 0.1, 0.24), Vector3(0, -0.32, 0.05), dark, Basis.IDENTITY, 0.0)
	var sm := sb.commit()
	for s: float in [-1.0, 1.0]:
		var piv := Node3D.new()
		piv.position = Vector3(s * 0.1, 0.95, -0.15)
		root.add_child(piv)
		_mi(piv, lm)
		var knee := Node3D.new()
		knee.name = "Knee"
		knee.position = Vector3(0, -0.3, 0)
		piv.add_child(knee)
		_mi(knee, sm)
		legs.append(piv)
	return {"node": root, "legs": legs, "phase": _rng.randf() * TAU, "x": 0.0, "speed": 4.0}


static func _bar(b: MeshBuilder, from: Vector3, to: Vector3, r: float, c: Color) -> void:
	var d := to - from
	b.add("cyl6", Transform3D(MeshBuilder.basis_y(d) * Basis.from_scale(Vector3(r, d.length(), r)), (from + to) * 0.5), c, 0.0)


## Jeden krok cyklisty (veřejné kvůli testu).
func step_rider(r: Dictionary, delta: float, pl: Vector3, bus: bool) -> void:
	var bl: Dictionary = bikes[r["lane"]]
	var node: Node3D = r["node"]
	if _night:
		node.visible = false
		return
	# autobus u zastávky jede stejným pruhem – cyklisté na chvíli zmizí
	node.visible = not bus
	if bus:
		return
	var dir: float = bl["dir"]
	var x: float = r["x"]
	var speed: float = r["speed"]
	if absf(pl.z - float(bl["z"])) < 1.4 and pl.y < 3.0:
		var ahead := (pl.x - x) * dir
		if ahead > -0.5 and ahead < 5.0:
			speed = 0.0
	var nx := x + dir * speed * delta
	if (dir > 0.0 and nx > float(bl["x1"])) or (dir < 0.0 and nx < float(bl["x0"])):
		nx = float(bl["x0"]) if dir > 0.0 else float(bl["x1"])
	r["x"] = nx
	r["phase"] = fmod(float(r["phase"]) + delta * speed * 1.6, TAU)
	var legs: Array = r["legs"]
	var rp := float(r["phase"])
	(legs[0] as Node3D).rotation.x = -1.0 + sin(rp) * 0.4
	(legs[1] as Node3D).rotation.x = -1.0 - sin(rp) * 0.4
	# koleno šlape: stehno nahoře = víc ohnuté
	(legs[0].get_node("Knee") as Node3D).rotation.x = 1.15 - sin(rp) * 0.45
	(legs[1].get_node("Knee") as Node3D).rotation.x = 1.15 + sin(rp) * 0.45
	_place_rider(r, delta)


func _place_rider(r: Dictionary, _delta: float) -> void:
	var bl: Dictionary = bikes[r["lane"]]
	var node: Node3D = r["node"]
	node.position = Vector3(float(r["x"]), float(bl["y"]), float(bl["z"]))
	node.rotation.y = PI * 0.5 if float(bl["dir"]) > 0.0 else -PI * 0.5


# ------------------------------------------------------------------ modely

## outfit: 0 = tričko, 1 = lehká bunda (barva v shirt), 2 = zimní kabát s kulichem.
func _body_mesh(skin: Color, hair: Color, shirt: Color, pants: Color, long_hair: bool, outfit: int, coat: Color, hat: Color) -> ArrayMesh:
	var b := MeshBuilder.new(70)
	var winter := outfit == 2
	b.add_box(Vector3(0.36, 0.16, 0.22), Vector3(0, 0.95, 0), pants, Basis.IDENTITY, 0.0)
	if winter:
		b.add_box(Vector3(0.44, 0.78, 0.28), Vector3(0, 1.1, 0), coat, Basis.IDENTITY, 0.0)
		b.add_box(Vector3(0.012, 0.6, 0.01), Vector3(0, 1.12, 0.143), coat.darkened(0.3), Basis.IDENTITY, 0.0)
		b.add_box(Vector3(0.26, 0.1, 0.24), Vector3(0, 1.52, 0), hat, Basis.IDENTITY, 0.0)
	elif outfit == 1:
		# bunda: o kousek širší než tričko, zip a límec
		b.add_box(Vector3(0.42, 0.62, 0.26), Vector3(0, 1.19, 0), shirt, Basis.IDENTITY, 0.0)
		b.add_box(Vector3(0.012, 0.5, 0.01), Vector3(0, 1.2, 0.133), shirt.darkened(0.35), Basis.IDENTITY, 0.0)
		b.add_box(Vector3(0.24, 0.07, 0.2), Vector3(0, 1.52, 0), shirt.darkened(0.12), Basis.IDENTITY, 0.0)
		b.add("cyl10", Transform3D(Basis.from_scale(Vector3(0.1, 0.06, 0.1)), Vector3(0, 1.56, 0)), skin, 0.0)
	else:
		b.add_box(Vector3(0.4, 0.58, 0.24), Vector3(0, 1.2, 0), shirt, Basis.IDENTITY, 0.0)
		b.add("cyl10", Transform3D(Basis.from_scale(Vector3(0.1, 0.08, 0.1)), Vector3(0, 1.53, 0)), skin, 0.0)
	b.add("sphere_hi", Transform3D(Basis.from_scale(Vector3(0.22, 0.25, 0.23)), Vector3(0, 1.67, 0)), skin, 0.0)
	b.add_box(Vector3(0.04, 0.05, 0.04), Vector3(0, 1.66, 0.115), skin.darkened(0.08), Basis.IDENTITY, 0.0)
	for s: float in [-1.0, 1.0]:
		b.add_box(Vector3(0.03, 0.03, 0.01), Vector3(s * 0.05, 1.7, 0.108), Color(0.1, 0.08, 0.08), Basis.IDENTITY, 0.0)
	if winter:
		# kulich s bambulí: zřetelně větší než hlava, aby se s ní neprolínal
		b.add("sphere_hi", Transform3D(Basis.from_scale(Vector3(0.26, 0.19, 0.265)), Vector3(0, 1.775, -0.03)), hat, 0.0)
		b.add_box(Vector3(0.27, 0.05, 0.28), Vector3(0, 1.745, -0.03), hat.darkened(0.15), Basis.IDENTITY, 0.0)
		b.add("sphere", Transform3D(Basis.from_scale(Vector3.ONE * 0.08), Vector3(0, 1.88, -0.03)), Color(0.95, 0.95, 0.92), 0.0)
	else:
		# vlasy: čepička posazená níž a dozadu, všude o kus nad povrchem hlavy
		# (dřív kopírovala hlavu a na stranách z ní hlava probleskovala)
		b.add("sphere_hi", Transform3D(Basis.from_scale(Vector3(0.25, 0.21, 0.26)), Vector3(0, 1.725, -0.035)), hair, 0.0)
		if long_hair:
			b.add_box(Vector3(0.235, 0.28, 0.08), Vector3(0, 1.6, -0.115), hair, Basis.IDENTITY, 0.0)
	return b.commit()


## Šála na podzim (samostatný díl, zapíná se podle počasí).
func _scarf_mesh(c: Color) -> ArrayMesh:
	var b := MeshBuilder.new(73)
	b.add("cyl10", Transform3D(Basis.from_scale(Vector3(0.21, 0.08, 0.2)), Vector3(0, 1.53, 0)), c, 0.0)
	b.add_box(Vector3(0.07, 0.3, 0.03), Vector3(0.06, 1.37, 0.145), c, Basis(Vector3.FORWARD, 0.12), 0.0)
	return b.commit()


## Kšiltovka v létě (sedí přes vlasy).
func _cap_mesh(c: Color) -> ArrayMesh:
	var b := MeshBuilder.new(74)
	b.add("sphere", Transform3D(Basis.from_scale(Vector3(0.27, 0.17, 0.28)), Vector3(0, 1.775, -0.02)), c, 0.0)
	b.add_box(Vector3(0.2, 0.025, 0.12), Vector3(0, 1.75, 0.16), c.darkened(0.1), Basis.IDENTITY, 0.0)
	return b.commit()


## [stehno, lýtko s botou]; lýtko visí na kolenním kloubu (KNEE pod kyčlí).
func _leg_meshes(pants: Color, shoe: Color) -> Array[ArrayMesh]:
	var b := MeshBuilder.new(71)
	b.add_box(Vector3(0.15, KNEE + 0.04, 0.16), Vector3(0, -KNEE * 0.5 - 0.01, 0), pants, Basis.IDENTITY, 0.0)
	var t := b.commit()
	var c := MeshBuilder.new(75)
	c.add("cyl10", Transform3D(Basis(Vector3.FORWARD, PI * 0.5) * Basis.from_scale(Vector3(0.145, 0.14, 0.145)), Vector3.ZERO), pants.darkened(0.03), 0.0)
	c.add_box(Vector3(0.13, 0.38, 0.14), Vector3(0, -0.2, 0), pants.darkened(0.06), Basis.IDENTITY, 0.0)
	c.add_box(Vector3(0.13, 0.08, 0.25), Vector3(0, -0.4, 0.045), shoe, Basis.IDENTITY, 0.0)
	return [t, c.commit()]


## [nadloktí, předloktí s dlaní]; předloktí visí na loketním kloubu (ELBOW pod ramenem).
func _arm_meshes(sleeve: Color, skin: Color, short: bool = false) -> Array[ArrayMesh]:
	var b := MeshBuilder.new(72)
	if short:
		b.add_box(Vector3(0.12, 0.2, 0.13), Vector3(0, -0.1, 0), sleeve, Basis.IDENTITY, 0.0)
		b.add_box(Vector3(0.09, ELBOW - 0.18, 0.1), Vector3(0, -(ELBOW + 0.2) * 0.5 - 0.01, 0), skin, Basis.IDENTITY, 0.0)
	else:
		b.add_box(Vector3(0.11, ELBOW + 0.03, 0.12), Vector3(0, -ELBOW * 0.5 - 0.01, 0), sleeve, Basis.IDENTITY, 0.0)
	var up := b.commit()
	var f := MeshBuilder.new(76)
	var fc := skin if short else sleeve
	f.add("sphere", Transform3D(Basis.from_scale(Vector3(0.11 if not short else 0.095, 0.11, 0.12 if not short else 0.1)), Vector3.ZERO), fc, 0.0)
	f.add_box(Vector3(0.1 if not short else 0.085, 0.24, 0.11 if not short else 0.095), Vector3(0, -0.12, 0), fc, Basis.IDENTITY, 0.0)
	f.add("sphere", Transform3D(Basis.from_scale(Vector3(0.09, 0.1, 0.09)), Vector3(0, -0.3, 0)), skin, 0.0)
	return [up, f.commit()]


func _umbrella_mesh(c: Color) -> ArrayMesh:
	var b := MeshBuilder.new(73)
	var dark := Color(0.12, 0.12, 0.13)
	b.add("cyl6", Transform3D(Basis.from_scale(Vector3(0.02, 1.0, 0.02)), Vector3(0, 0.45, 0)), dark, 0.0)
	b.add("cone7", Transform3D(Basis.from_scale(Vector3(1.05, 0.28, 1.05)), Vector3(0, 0.98, 0)), c, 0.0)
	b.add("sphere", Transform3D(Basis.from_scale(Vector3.ONE * 0.04), Vector3(0, 1.14, 0)), dark, 0.0)
	b.add_box(Vector3(0.03, 0.12, 0.03), Vector3(0, -0.05, 0.03), dark, Basis(Vector3.RIGHT, 0.6), 0.0)
	return b.commit()
