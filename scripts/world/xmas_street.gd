class_name XmasStreet
extends Node3D
## Vánoční obsah: Cesmínová ulice s velkou cihlovou vilou v koloniálním stylu.
## Samostatné místo, kam se jezdí autobusem z návsi, s jedinou zakázkou (15 oken
## na průčelí). Dovnitř se nechodí, ale za okny jsou vánoční pokoje: obývák se
## stromkem a krbem, hala s červeným kobercem na schodech, jídelna s lustrem,
## pracovna se zelenými stěnami, zimní zahrada a ložnice v patře.
## Lokálně: ulice vede podél X v pásu z ∈ [-4, 4], vila stojí na severu (−Z) čelem k ulici.

const ORIGIN := Vector3(0, 0, -2400)
const AREA_ID := "cesminova"
const AREA_NAME := "Vánoční výlet · Cesmínová ulice"
const UNLOCK_LEVEL := 5
const ARRIVE := Vector3(-30.0, 0.0, -5.3)
const ARRIVE_YAW := -PI * 0.5
const LADDER_SPOT := Vector3(-24.0, 0.0, -11.0)
const VAN_SPOT := Vector3(-20.0, 0.0, -3.0)
const CONTRACT := "vd_vila"

## Vila: střed hlavní části a rozměry.
const HOUSE := Vector3(0, 0, -24)
const MAIN_W := 16.0
const MAIN_D := 10.0
const WING_W := 4.8
const WING_D := 8.6
const FH := 0.6
const STOREY := 3.0
const T := 0.22

const BRICK := Color(0.6, 0.27, 0.22)
const TRIM := Color(0.97, 0.96, 0.93)
const SHUTTER := Color(0.1, 0.11, 0.12)
const ROOF := Color(0.36, 0.37, 0.39)
const CREAM := Color(0.93, 0.87, 0.76)
const XMAS_GREEN := Color(0.12, 0.38, 0.2)
const XMAS_RED := Color(0.75, 0.1, 0.12)
const WOOD := Color(0.45, 0.27, 0.15)
const FLOOR := Color(0.5, 0.32, 0.18)

static var _brick_mat: ShaderMaterial
static var _paper_mat: ShaderMaterial
static var _bulb_mat: StandardMaterial3D

var _static: StaticBody3D
var _b: MeshBuilder      # zahrada, ulice, střechy (vc_snow)
var _i: MeshBuilder      # nábytek a vnitřní vybavení (vc)
var _w: MeshBuilder      # tapety (wallpaper shader)
var _bulbs: MeshBuilder  # svítící žárovky a světýlka
var _rng := RandomNumberGenerator.new()
var _room_lights: Array[OmniLight3D] = []
var house_root: Node3D
var window_ids: Array[String] = []


static func brick_mat() -> ShaderMaterial:
	if _brick_mat == null:
		_brick_mat = ShaderMaterial.new()
		_brick_mat.shader = preload("res://shaders/brick.gdshader")
	return _brick_mat


static func paper_mat() -> ShaderMaterial:
	if _paper_mat == null:
		_paper_mat = ShaderMaterial.new()
		_paper_mat.shader = preload("res://shaders/wallpaper.gdshader")
	return _paper_mat


static func bulb_mat() -> StandardMaterial3D:
	if _bulb_mat == null:
		_bulb_mat = StandardMaterial3D.new()
		_bulb_mat.vertex_color_use_as_albedo = true
		_bulb_mat.emission_enabled = true
		_bulb_mat.emission = Color(1.0, 0.85, 0.55)
		_bulb_mat.emission_energy_multiplier = 1.4
		_bulb_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return _bulb_mat


func _ready() -> void:
	add_to_group("xmas_street")
	_rng.seed = 2412
	position = ORIGIN
	_static = StaticBody3D.new()
	_static.name = "StaticCollision"
	add_child(_static)
	_b = MeshBuilder.new(2401)
	_i = MeshBuilder.new(2402)
	_w = MeshBuilder.new(2403)
	_bulbs = MeshBuilder.new(2404)
	WorldMap.add_area(AREA_ID, AREA_NAME, Rect2(ORIGIN.x - 80, ORIGIN.z - 60, 160, 110))
	_ground()
	_street()
	_villa()
	_interiors()
	_garden()
	_backyard()
	_neighbours()
	_trees()
	_hills()
	_bounds()
	var mi := MeshInstance3D.new()
	mi.name = "Decor"
	mi.mesh = _b.commit(Mats.vc_snow())
	add_child(mi)
	var ii := MeshInstance3D.new()
	ii.name = "Interior"
	ii.mesh = _i.commit(Mats.vc())
	ii.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ii)
	var wi := MeshInstance3D.new()
	wi.name = "Wallpaper"
	wi.mesh = _w.commit(paper_mat())
	wi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(wi)
	var bi := MeshInstance3D.new()
	bi.name = "Bulbs"
	bi.mesh = _bulbs.commit(bulb_mat())
	bi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(bi)
	var c := ContractManager.get_contract(CONTRACT)
	if c:
		c.map_position = Vector2(ORIGIN.x + HOUSE.x, ORIGIN.z + HOUSE.z + 6.0)
	WorldMap.add_marker("bus_vd", Vector2(ORIGIN.x + ARRIVE.x, ORIGIN.z - 8.0), "Autobus – Lipová Lhota", Color(0.95, 0.8, 0.2))


func _process(_delta: float) -> void:
	# světla v pokojích jen v noci a jen když je hráč blízko
	var cam := get_viewport().get_camera_3d()
	var near := cam != null and cam.global_position.distance_to(global_position + HOUSE) < 90.0
	var night := 0.0
	var atmo := get_tree().get_first_node_in_group("atmosphere")
	if atmo and atmo.has_method("night_level"):
		night = atmo.night_level()
	else:
		night = 1.0 if GameState.clock >= 19.0 or GameState.clock < 6.5 else 0.0
	for l in _room_lights:
		l.visible = near and night > 0.05
		l.light_energy = 1.1 * night


func _col_box(size: Vector3, xf: Transform3D) -> void:
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	cs.transform = xf
	_static.add_child(cs)


func _strip(b: MeshBuilder, x0: float, z0: float, x1: float, z1: float, y: float, color: Color, thick: float = 0.04) -> void:
	b.add_box(Vector3(absf(x1 - x0), thick, absf(z1 - z0)), Vector3((x0 + x1) * 0.5, y - thick * 0.5, (z0 + z1) * 0.5), color, Basis.IDENTITY, 0.0)


# ------------------------------------------------------------------ terén a ulice

## Šachta sklepních schodů za přístavbou (lokálně, x/z): v zemi je tu díra.
const CELLAR_DEPTH := 2.0


static func cellar_rect() -> Rect2:
	var bz := HOUSE.z - MAIN_D * 0.5
	var fz := bz - 4.4 + 0.05     # zadní líc přístavby
	return Rect2(-5.7, fz - 3.6, 1.4, 3.6)


func _ground() -> void:
	var plane := PlaneMesh.new()
	plane.size = Vector2(700, 700)
	plane.subdivide_width = 8
	plane.subdivide_depth = 8
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/ground.gdshader")
	var mi := MeshInstance3D.new()
	mi.name = "Ground"
	mi.mesh = plane
	# díra pro sklepní schody (shader zahodí pixely, kolize kolem ní)
	var r := cellar_rect()
	mat.set_shader_parameter("hole_min", Vector2(ORIGIN.x + r.position.x, ORIGIN.z + r.position.y))
	mat.set_shader_parameter("hole_max", Vector2(ORIGIN.x + r.end.x, ORIGIN.z + r.end.y))
	mi.material_override = mat
	add_child(mi)
	var e := 250.0
	_col_box(Vector3(r.position.x + e, 2, 2 * e), Transform3D(Basis.IDENTITY, Vector3((r.position.x - e) * 0.5, -1, 0)))
	_col_box(Vector3(e - r.end.x, 2, 2 * e), Transform3D(Basis.IDENTITY, Vector3((r.end.x + e) * 0.5, -1, 0)))
	_col_box(Vector3(r.size.x, 2, r.position.y + e), Transform3D(Basis.IDENTITY, Vector3(r.get_center().x, -1, (r.position.y - e) * 0.5)))
	_col_box(Vector3(r.size.x, 2, e - r.end.y), Transform3D(Basis.IDENTITY, Vector3(r.get_center().x, -1, (r.end.y + e) * 0.5)))


func _street() -> void:
	var b := _b
	var asphalt := Color(0.3, 0.31, 0.33)
	var walk := Color(0.72, 0.71, 0.68)
	var curb := Color(0.8, 0.79, 0.76)
	_strip(b, -90, -4, 90, 4, 0.03, asphalt)
	for x in range(-88, 88, 6):
		_strip(b, x, -0.07, x + 3.0, 0.07, 0.035, Color(0.95, 0.95, 0.92), 0.01)
	for s: float in [-1.0, 1.0]:
		_strip(b, -90, s * 4.0, 90, s * 4.2, 0.08, curb, 0.09)
		_strip(b, -88, s * 4.2, 88, s * 6.4, 0.07, walk, 0.07)
	var lamps := []
	# lampy mimo osu vily, ať nestojí přímo před průčelím
	for x in range(-87, 80, 25):
		Props.lamp_post(b, Vector3(x, 0, -5.8), -PI * 0.5, lamps)
		Props.lamp_post(b, Vector3(x + 12.0, 0, 5.8), PI * 0.5, lamps)
	Props.lamp_lights(self, lamps)
	# zastávka autobusu (sever, na západ od vily)
	var sx := ARRIVE.x - 3.0
	var shelter := Color(0.2, 0.36, 0.28)
	b.add_box(Vector3(3.4, 0.1, 1.6), Vector3(sx, 2.45, -7.6), shelter)
	for px: float in [sx - 1.6, sx + 1.6]:
		for pz: float in [-8.2, -7.0]:
			b.add_box(Vector3(0.08, 2.45, 0.08), Vector3(px, 1.22, pz), shelter)
	b.add_box(Vector3(3.3, 2.2, 0.04), Vector3(sx, 1.2, -8.3), Color(0.65, 0.8, 0.85), Basis.IDENTITY, 0.0)
	Props.bench(b, Transform3D(Basis.IDENTITY, Vector3(sx, 0, -7.8)))
	_col_box(Vector3(3.4, 2.4, 0.2), Transform3D(Basis.IDENTITY, Vector3(sx, 1.2, -8.3)))
	b.add_box(Vector3(0.08, 2.2, 0.08), Vector3(sx + 3.0, 1.1, -7.0), Color(0.5, 0.5, 0.52))
	b.add_box(Vector3(0.5, 0.65, 0.05), Vector3(sx + 3.0, 1.7, -6.95), Color(0.95, 0.85, 0.2))
	var back := SimpleInteractable.create("[E] Autobus do Lipové Lhoty (náves)", func(p): get_tree().call_group("world", "bus_travel", "venkov", p), Vector3(0.6, 2.2, 0.4), Vector3(sx + 3.0, 1.1, -7.0))
	add_child(back)
	var tl := Label3D.new()
	tl.text = "Lipová Lhota"
	tl.font_size = 22
	tl.pixel_size = 0.006
	tl.modulate = Color(0.1, 0.1, 0.1)
	tl.outline_size = 0
	tl.position = Vector3(sx + 3.0, 2.15, -6.9)
	add_child(tl)
	Props.board_behind(tl, Color(0.96, 0.96, 0.94), Vector2(0.06, 0.03), 0.03)
	var stop := Label3D.new()
	stop.text = "Cesmínová ulice"
	stop.font_size = 36
	stop.pixel_size = 0.004
	stop.outline_size = 0
	stop.modulate = Color(0.95, 0.95, 0.9)
	stop.position = Vector3(sx, 2.75, -7.0)
	add_child(stop)
	Props.board_behind(stop, XMAS_RED.darkened(0.1), Vector2(0.1, 0.05), 0.04, XMAS_GREEN)
	# cedule ulice
	Props.sign_post(self, Vector3(-12.0, 0, -6.6), 0.0, "Cesmínová", true, Color(0.2, 0.36, 0.28), Color(0.95, 0.95, 0.9), 2.2, 34)


# ------------------------------------------------------------------ vila

func _villa() -> void:
	var hz := HOUSE.z
	var up := STOREY + 0.75
	# hlavní část: v patře 7 oken (prostřední menší nad portikem), v přízemí 4 vysoká okna a dveře
	var ops := []
	var k := 1
	for u: float in [-6.3, -4.3, -2.3, 0.0, 2.3, 4.3, 6.3]:
		var centre := absf(u) < 0.1
		ops.append({"side": "front", "u": u, "width": 0.9 if centre else 1.0, "height": 1.35 if centre else 1.6,
			"sill": up + (0.15 if centre else 0.0), "id": "vd_w%d" % k, "shutters": not centre, "shutter_color": SHUTTER})
		k += 1
	for u: float in [-5.5, -2.9, 2.9, 5.5]:
		ops.append({"side": "front", "u": u, "width": 1.1, "height": 2.15, "sill": 0.35, "id": "vd_w%d" % k, "shutters": true, "shutter_color": SHUTTER})
		k += 1
	# vchod: otvor s vlastními dveřmi a prosklenými bočními světlíky (_entrance), ať je
	# z ulice vidět hala se schodištěm a červeným kobercem
	ops.append({"side": "front", "type": "opening", "u": 0.0, "width": 2.0, "height": 2.55, "sill": 0.0})
	# zadní stěna: přízemí z velké části zakrývá cihlová přístavba (kuchyně), okna
	# dole jen mimo ni (u je na zadní stěně zrcadlené: u = −x)
	for u: float in [-5.0, -1.6]:
		ops.append({"side": "back", "u": u, "width": 1.0, "height": 1.5, "sill": 0.9, "cross": true})
		ops.append({"side": "back", "u": u, "width": 1.0, "height": 1.4, "sill": up, "cross": true})
	house_root = HouseBuilder.build(self, {
		"name": "Vila", "position": HOUSE, "width": MAIN_W, "depth": MAIN_D,
		"found_h": FH, "wall_h": STOREY * 2.0, "roof": "none", "seed": 2410, "backdrop": false,
		"wall_color": BRICK, "wall_material": brick_mat(), "found_color": Color(0.62, 0.58, 0.52),
		"trim_color": TRIM, "door_step": false, "dirt_profile": "venkov_bezne", "openings": ops, "decor": false,
	})
	# křídla (vlevo pracovna, vpravo zimní zahrada) – o kus ustoupená
	for side: float in [-1.0, 1.0]:
		var wops := []
		wops.append({"side": "front", "u": 0.0, "width": 2.8, "height": 1.8, "sill": 0.55, "id": "vd_w%d" % k})
		k += 1
		wops.append({"side": "front", "u": 0.0, "width": 2.8, "height": 1.5, "sill": up, "id": "vd_w%d" % k})
		k += 1
		var outer := "left" if side < 0.0 else "right"
		for u: float in [-1.8, 1.8]:
			wops.append({"side": outer, "u": u, "width": 1.0, "height": 1.6, "sill": 0.6, "cross": true})
			wops.append({"side": outer, "u": u, "width": 1.0, "height": 1.4, "sill": up, "cross": true})
		wops.append({"side": "back", "u": 0.0, "width": 1.6, "height": 1.4, "sill": 0.9, "cross": true})
		HouseBuilder.build(self, {
			"name": "Kridlo%s" % ("L" if side < 0.0 else "P"), "position": _wing_c(side), "width": WING_W, "depth": WING_D,
			"found_h": FH, "wall_h": STOREY * 2.0, "roof": "none", "seed": 2411 + int(side), "backdrop": false,
			"wall_color": BRICK, "wall_material": brick_mat(), "found_color": Color(0.62, 0.58, 0.52),
			"trim_color": TRIM, "dirt_profile": "venkov_bezne", "openings": wops, "decor": false,
		})
	for i in range(1, k):
		window_ids.append("vd_w%d" % i)
	_mullions()
	var top := FH + STOREY * 2.0
	# římsa pod střechou (bílá) a okapy
	_b.add_box(Vector3(MAIN_W + 0.3, 0.28, MAIN_D + 0.3), HOUSE + Vector3(0, top - 0.1, 0), TRIM)
	for side: float in [-1.0, 1.0]:
		_b.add_box(Vector3(WING_W + 0.3, 0.28, WING_D + 0.3), _wing_c(side) + Vector3(0, top - 0.1, 0), TRIM)
	_hip_roof(HOUSE, MAIN_W, MAIN_D, top + 0.04, 3.6, 0.55)
	for side: float in [-1.0, 1.0]:
		_hip_roof(_wing_c(side) + Vector3(side * 0.12, 0, 0), WING_W + 0.24, WING_D, top + 0.04, 2.7, 0.5)
	for x: float in [-2.6, 2.6]:
		_dormer(HOUSE + Vector3(x, 0, 0), top + 0.04)
	for x: float in [-6.6, 6.6]:
		_chimney(HOUSE + Vector3(x, 0, -1.2), top, top + 5.0)
	_col_box(Vector3(MAIN_W, 3.0, MAIN_D), Transform3D(Basis.IDENTITY, HOUSE + Vector3(0, top + 1.2, 0)))
	_portico()
	_entrance()
	# svody okapů
	for x: float in [-MAIN_W * 0.5 - 0.1, MAIN_W * 0.5 + 0.1]:
		_b.add_box(Vector3(0.1, top, 0.1), HOUSE + Vector3(x, top * 0.5, MAIN_D * 0.5 + 0.08), TRIM.darkened(0.08))
	# věnce s červenou mašlí za okny v patře a v přízemí
	for o in ops:
		if not o.has("id") or absf(float(o["u"])) < 0.1:
			continue
		# menší věnec v horní tabulce, ať nezakrývá výhled do pokoje
		var wy := FH + float(o["sill"]) + float(o["height"]) * 0.8
		_wreath(HOUSE + Vector3(float(o["u"]), wy, MAIN_D * 0.5 - 0.24), 0.19)
	WorldMap.add_rect(Rect2(ORIGIN.x - 12.6, ORIGIN.z + hz - 5.0, 25.2, 10.0), Color(0.7, 0.4, 0.35), "Vila")


## Černé vchodové dveře a po stranách úzká prosklená okénka s příčkami.
func _entrance() -> void:
	var z := HOUSE.z + MAIN_D * 0.5 - 0.1
	var y0 := FH
	var h := 2.55
	var black := Color(0.07, 0.07, 0.08)
	# dveře
	_b.add_box(Vector3(1.1, h, 0.06), Vector3(HOUSE.x, y0 + h * 0.5, z), black)
	for k in 2:
		_b.add_box(Vector3(0.7, h * 0.3, 0.02), Vector3(HOUSE.x, y0 + h * (0.28 + k * 0.4), z + 0.04), black.lightened(0.08), Basis.IDENTITY, 0.0)
	_b.add_box(Vector3(0.1, 0.03, 0.05), Vector3(HOUSE.x + 0.4, y0 + 1.05, z + 0.06), Color(0.85, 0.72, 0.35), Basis.IDENTITY, 0.0)
	_col_box(Vector3(2.0, h, 0.1), Transform3D(Basis.IDENTITY, Vector3(HOUSE.x, y0 + h * 0.5, z)))
	# rámy a sklo bočních okének
	var gm := MeshBuilder.new(2440)
	for s: float in [-1.0, 1.0]:
		var cx := HOUSE.x + s * 0.775
		_b.add_box(Vector3(0.06, h, 0.1), Vector3(HOUSE.x + s * 0.58, y0 + h * 0.5, z), TRIM)
		_b.add_box(Vector3(0.06, h, 0.1), Vector3(HOUSE.x + s * 0.97, y0 + h * 0.5, z), TRIM)
		_b.add_box(Vector3(0.45, 0.5, 0.1), Vector3(cx, y0 + 0.25, z), TRIM)
		_b.add_box(Vector3(0.45, 0.06, 0.1), Vector3(cx, y0 + h - 0.03, z), TRIM)
		for k in 4:
			_b.add_box(Vector3(0.34, 0.025, 0.05), Vector3(cx, y0 + 0.5 + (k + 1) * (h - 0.56) / 5.0, z + 0.02), TRIM, Basis.IDENTITY, 0.0)
		gm.add_box(Vector3(0.34, h - 0.56, 0.02), Vector3(cx, y0 + 0.5 + (h - 0.56) * 0.5, z), Color.WHITE, Basis.IDENTITY, 0.0)
	var gi := MeshInstance3D.new()
	gi.name = "EntranceGlass"
	gi.mesh = gm.commit(Mats.glass_static())
	add_child(gi)


func _wing_c(side: float) -> Vector3:
	return HOUSE + Vector3(side * (MAIN_W * 0.5 - T + WING_W * 0.5), 0, 0.1)


## Příčky oken (6 tabulek nahoře a 6 dole) – za sklem, aby nepřekážely mytí.
func _mullions() -> void:
	for cw in house_root.get_parent().find_children("Window_vd_*", "CleanableWindow", true, false):
		var w := cw as CleanableWindow
		var gs := w.glass_size
		var xf := w.global_transform
		var lx := to_local(xf.origin)
		var bas := global_transform.basis.inverse() * xf.basis
		var cols := 3 if gs.x < 1.5 else 6
		var rows := 4 if gs.y > 1.8 else 3
		var bar := Color(0.97, 0.97, 0.95)
		for c in range(1, cols):
			var u := -gs.x * 0.5 + gs.x * c / cols
			_i.add_box(Vector3(0.035, gs.y, 0.03), lx + bas * Vector3(u, 0, -0.05), bar, bas, 0.0)
		for r in range(1, rows):
			var v := -gs.y * 0.5 + gs.y * r / rows
			_i.add_box(Vector3(gs.x, 0.035 if r != rows / 2 else 0.06, 0.03), lx + bas * Vector3(0, v, -0.05), bar, bas, 0.0)


func _hip_roof(c: Vector3, w: float, d: float, y: float, h: float, ov: float) -> void:
	var hw := w * 0.5 + ov
	var hd := d * 0.5 + ov
	var e := [c + Vector3(-hw, y, hd), c + Vector3(hw, y, hd), c + Vector3(hw, y, -hd), c + Vector3(-hw, y, -hd)]
	var r0: Vector3
	var r1: Vector3
	if w >= d:
		var rl := (w - d) * 0.5
		r0 = c + Vector3(-rl, y + h, 0)
		r1 = c + Vector3(rl, y + h, 0)
		_b.add_tri(e[0], e[1], r1, ROOF, Vector3(0, 1, 1))
		_b.add_tri(e[0], r1, r0, ROOF, Vector3(0, 1, 1))
		_b.add_tri(e[2], e[3], r0, ROOF, Vector3(0, 1, -1))
		_b.add_tri(e[2], r0, r1, ROOF, Vector3(0, 1, -1))
		_b.add_tri(e[1], e[2], r1, ROOF, Vector3(1, 1, 0))
		_b.add_tri(e[3], e[0], r0, ROOF, Vector3(-1, 1, 0))
	else:
		var rl := (d - w) * 0.5
		r0 = c + Vector3(0, y + h, rl)
		r1 = c + Vector3(0, y + h, -rl)
		_b.add_tri(e[0], e[1], r0, ROOF, Vector3(0, 1, 1))
		_b.add_tri(e[2], e[3], r1, ROOF, Vector3(0, 1, -1))
		_b.add_tri(e[1], e[2], r1, ROOF, Vector3(1, 1, 0))
		_b.add_tri(e[1], r1, r0, ROOF, Vector3(1, 1, 0))
		_b.add_tri(e[3], e[0], r0, ROOF, Vector3(-1, 1, 0))
		_b.add_tri(e[3], r0, r1, ROOF, Vector3(-1, 1, 0))
	# spodní podhled (aby střecha nebyla zespodu průhledná)
	_b.add_box(Vector3(hw * 2.0, 0.06, hd * 2.0), Vector3(c.x, y - 0.02, c.z), TRIM.darkened(0.05), Basis.IDENTITY, 0.0)
	# hřeben a nároží
	var dark := ROOF.darkened(0.25)
	_bar(_b, r0, r1, 0.12, dark)
	for i in 4:
		_bar(_b, e[i], r0 if (i == 0 or i == 3) == (w >= d) else r1, 0.1, dark)
	# řady šindelů na předním a zadním svahu (vodorovné linky)
	if w >= d:
		for s: float in [1.0, -1.0]:
			for r in range(1, 9):
				var t := float(r) / 9.0
				var zz := c.z + s * hd * (1.0 - t)
				var half := lerpf(hw, (w - d) * 0.5, t)
				_b.add_box(Vector3(half * 2.0, 0.03, 0.05), Vector3(c.x, y + h * t + 0.02, zz), dark.lightened(0.1), Basis(Vector3.RIGHT, s * -atan2(h, hd)), 0.0)


func _bar(b: MeshBuilder, from: Vector3, to: Vector3, r: float, c: Color) -> void:
	var d := to - from
	if d.length() < 0.001:
		return
	b.add("cyl6", Transform3D(MeshBuilder.basis_y(d) * Basis.from_scale(Vector3(r, d.length(), r)), (from + to) * 0.5), c, 0.0)


## Vikýř na předním svahu: bílé čelo s oknem a malá sedlová stříška.
## Vikýř s podkrovním pokojíčkem za sklem (postel s kostkovanou dekou, lampička,
## vlaječka, polička s hračkami). Vikýř je dutý: boky, strop a zadní stěna.
func _dormer(c: Vector3, y: float) -> void:
	var front_z := c.z + MAIN_D * 0.5 - 1.3
	var base := y + 3.6 * (1.3 + 0.55) / (MAIN_D * 0.5 + 0.55) - 0.3
	var w := 1.7
	var hgt := 1.5
	var dep := 2.6
	var t := 0.08
	# boky, strop, podlaha a zadní stěna (dovnitř vidět oknem)
	for sx: float in [-1.0, 1.0]:
		_b.add_box(Vector3(t, hgt, dep), Vector3(c.x + sx * (w - t) * 0.5, base + hgt * 0.5, front_z - dep * 0.5), TRIM)
	_b.add_box(Vector3(w, t, dep), Vector3(c.x, base + hgt - t * 0.5, front_z - dep * 0.5), TRIM)
	_b.add_box(Vector3(w, t, dep), Vector3(c.x, base + t * 0.5, front_z - dep * 0.5), FLOOR)
	_w.add_box(Vector3(w - 2 * t, hgt - 2 * t, 0.04), Vector3(c.x, base + hgt * 0.5, front_z - dep + 0.02), Color(0.86, 0.8, 0.68), Basis.IDENTITY, 0.0)
	for sx: float in [-1.0, 1.0]:
		_w.add_box(Vector3(0.02, hgt - 2 * t, dep - 0.1), Vector3(c.x + sx * (w * 0.5 - t - 0.01), base + hgt * 0.5, front_z - dep * 0.5), Color(0.86, 0.8, 0.68), Basis.IDENTITY, 0.0)
	# pod okenní parapet zeď vikýře
	_b.add_box(Vector3(w, 0.3, 0.08), Vector3(c.x, base + 0.15, front_z - 0.04), TRIM)
	_b.add_box(Vector3(w, 0.2, 0.08), Vector3(c.x, base + hgt - 0.1, front_z - 0.04), TRIM)
	for sx: float in [-1.0, 1.0]:
		_b.add_box(Vector3(0.45, hgt, 0.08), Vector3(c.x + sx * (w * 0.5 - 0.225), base + hgt * 0.5, front_z - 0.04), TRIM)
	# okno: rám s příčkami a sklo
	_b.add_box(Vector3(0.04, 0.95, 0.05), Vector3(c.x, base + 0.77, front_z + 0.0), TRIM, Basis.IDENTITY, 0.0)
	_b.add_box(Vector3(0.8, 0.04, 0.05), Vector3(c.x, base + 0.8, front_z + 0.0), TRIM, Basis.IDENTITY, 0.0)
	var gm := MeshBuilder.new(2441 + int(c.x))
	gm.add_box(Vector3(0.8, 0.95, 0.02), Vector3(c.x, base + 0.77, front_z - 0.02), Color.WHITE, Basis.IDENTITY, 0.0)
	var gi := MeshInstance3D.new()
	gi.mesh = gm.commit(Mats.glass_static())
	add_child(gi)
	# pokojíček: postel s kostkovanou dekou, polštář, lampička, vlaječka, polička
	var fy := base + t
	var bc := Vector3(c.x - 0.25, fy, front_z - 1.6)
	_i.add_box(Vector3(1.0, 0.35, 1.7), bc + Vector3(0, 0.17, 0), WOOD, Basis.IDENTITY, 0.0)
	for k in 4:
		for j in 6:
			var cc := XMAS_RED if (k + j) % 2 == 0 else XMAS_GREEN
			_i.add_box(Vector3(0.25, 0.06, 0.28), bc + Vector3(-0.375 + k * 0.25, 0.38, -0.7 + j * 0.28), cc, Basis.IDENTITY, 0.0)
	_i.add_box(Vector3(0.6, 0.12, 0.3), bc + Vector3(0, 0.45, -0.7), Color(0.97, 0.97, 0.95), Basis.IDENTITY, 0.0)
	_i.add_box(Vector3(0.6, 0.04, 0.3), Vector3(c.x + 0.5, fy + 0.9, front_z - dep + 0.2), WOOD, Basis.IDENTITY, 0.0)
	for k in 3:
		_i.add_box(Vector3(0.12, 0.16, 0.1), Vector3(c.x + 0.32 + k * 0.17, fy + 1.0, front_z - dep + 0.2), [Color(0.95, 0.75, 0.2), Color(0.3, 0.5, 0.85), XMAS_RED][k], Basis.IDENTITY, 0.0)
	_i.add_tri(Vector3(c.x - 0.6, fy + 1.15, front_z - dep + 0.05), Vector3(c.x + 0.2, fy + 1.15, front_z - dep + 0.05), Vector3(c.x - 0.6, fy + 0.85, front_z - dep + 0.05), Color(0.2, 0.4, 0.8), Vector3(0, 0, 1))
	_i.add("cyl10", Transform3D(Basis.from_scale(Vector3(0.04, 0.4, 0.04)), Vector3(c.x + 0.55, fy + 0.2, front_z - 0.7)), Color(0.8, 0.65, 0.3), 0.0)
	_bulbs.add("cone7", Transform3D(Basis.from_scale(Vector3(0.25, 0.2, 0.25)), Vector3(c.x + 0.55, fy + 0.48, front_z - 0.7)), Color(1.0, 0.85, 0.55), 0.0)
	var ol := OmniLight3D.new()
	ol.position = Vector3(c.x, fy + 0.9, front_z - 1.2)
	ol.light_color = Color(1.0, 0.8, 0.55)
	ol.omni_range = 2.5
	ol.visible = false
	add_child(ol)
	_room_lights.append(ol)
	# štít a stříška
	var rb := Basis(Vector3.UP, PI * 0.5) * Basis.from_scale(Vector3(dep + 0.2, 0.8, w + 0.3))
	_b.add("prism", Transform3D(rb, Vector3(c.x, base + hgt + 0.4, front_z - dep * 0.5 + 0.1)), ROOF, 0.0)
	_b.add_box(Vector3(w + 0.1, 0.1, 0.08), Vector3(c.x, base + hgt + 0.02, front_z + 0.02), TRIM, Basis.IDENTITY, 0.0)


func _chimney(p: Vector3, y0: float, y1: float) -> void:
	var h := y1 - y0
	var b := MeshBuilder.new(2420)
	b.add_box(Vector3(1.0, h, 0.8), Vector3(p.x, y0 + h * 0.5, p.z), BRICK)
	var cm := MeshInstance3D.new()
	cm.mesh = b.commit(brick_mat())
	add_child(cm)
	_b.add_box(Vector3(1.15, 0.12, 0.95), Vector3(p.x, y1 + 0.06, p.z), Color(0.55, 0.55, 0.55))
	for dx: float in [-0.2, 0.2]:
		_b.add("cyl10", Transform3D(Basis.from_scale(Vector3(0.22, 0.35, 0.22)), Vector3(p.x + dx, y1 + 0.3, p.z)), Color(0.25, 0.25, 0.26))


## Portikus nad vchodem: dva sloupy, oblouk se štítem, schody s kovaným zábradlím,
## věnec na dveřích a girlanda se světýlky.
func _portico() -> void:
	var fz := HOUSE.z + MAIN_D * 0.5
	var x0 := HOUSE.x
	var col_h := 2.9
	var top := FH + col_h
	for s: float in [-1.0, 1.0]:
		for dz: float in [1.2, 0.25]:
			var cp := Vector3(x0 + s * 1.15, FH, fz + dz)
			_b.add("cyl10", Transform3D(Basis.from_scale(Vector3(0.24, col_h, 0.24)), cp + Vector3(0, col_h * 0.5, 0)), TRIM)
			_b.add_box(Vector3(0.36, 0.12, 0.36), cp + Vector3(0, 0.06, 0), TRIM)
			_b.add_box(Vector3(0.34, 0.1, 0.34), cp + Vector3(0, col_h - 0.05, 0), TRIM)
	# kladí a oblouk (polokruh ze segmentů)
	_b.add_box(Vector3(3.0, 0.3, 1.6), Vector3(x0, top + 0.15, fz + 0.75), TRIM)
	var r := 1.45
	for i in 12:
		var a0 := PI * i / 12.0
		var a1 := PI * (i + 1) / 12.0
		var p0 := Vector3(x0 + cos(a0) * r, top + 0.3 + sin(a0) * r * 0.6, fz + 1.5)
		var p1 := Vector3(x0 + cos(a1) * r, top + 0.3 + sin(a1) * r * 0.6, fz + 1.5)
		var mid := (p0 + p1) * 0.5
		var seg := p1 - p0
		_b.add_box(Vector3(seg.length() + 0.04, 0.22, 0.2), mid, TRIM, Basis(Vector3.BACK, atan2(seg.y, seg.x)), 0.0)
		# klenutá stříška za obloukem
		_b.add_box(Vector3(seg.length() + 0.04, 0.08, 1.5), mid + Vector3(0, 0.06, -0.75), ROOF, Basis(Vector3.BACK, atan2(seg.y, seg.x)), 0.0)
	# výplň oblouku (tmavý půlměsíc nad dveřmi – „sluneční" okno)
	_b.add("cyl16", Transform3D(Basis(Vector3.RIGHT, PI * 0.5) * Basis.from_scale(Vector3(2.5, 0.04, 1.5)), Vector3(x0, top + 0.32, fz + 1.48)), TRIM.darkened(0.04), 0.0)
	_b.add_box(Vector3(2.9, 0.45, 0.06), Vector3(x0, top + 0.05, fz + 1.5), TRIM, Basis.IDENTITY, 0.0)
	_col_box(Vector3(3.0, 1.0, 1.6), Transform3D(Basis.IDENTITY, Vector3(x0, top + 0.6, fz + 0.75)))
	# podesta a schody
	var stone := Color(0.7, 0.66, 0.6)
	_b.add_box(Vector3(3.2, FH, 1.8), Vector3(x0, FH * 0.5, fz + 0.9), stone)
	_col_box(Vector3(3.2, FH, 1.8), Transform3D(Basis.IDENTITY, Vector3(x0, FH * 0.5, fz + 0.9)))
	for k in 4:
		var sh := FH * (1.0 - (k + 1) / 5.0)
		var sz := fz + 1.8 + 0.35 * (k + 0.5)
		_b.add_box(Vector3(2.6, sh, 0.35), Vector3(x0, sh * 0.5, sz), stone.lightened(0.04))
		_col_box(Vector3(2.6, sh, 0.35), Transform3D(Basis.IDENTITY, Vector3(x0, sh * 0.5, sz)))
	var iron := Color(0.08, 0.08, 0.09)
	for s: float in [-1.0, 1.0]:
		var a := Vector3(x0 + s * 1.3, FH + 0.9, fz + 1.7)
		var c := Vector3(x0 + s * 1.3, 0.9, fz + 3.3)
		_bar(_b, a, c, 0.04, iron)
		for t in 6:
			var p := a.lerp(c, t / 5.0)
			_bar(_b, p, Vector3(p.x, p.y - 0.85, p.z), 0.025, iron)
	# věnec na dveřích a girlanda kolem portiku se světýlky
	_wreath(Vector3(x0, FH + 1.7, fz + 0.06), 0.36)
	for s: float in [-1.0, 1.0]:
		var bottom := Vector3(x0 + s * 1.15, FH + 0.2, fz + 1.38)
		var upper := Vector3(x0 + s * 1.15, top, fz + 1.38)
		_garland(bottom, upper)
	var prev := Vector3(x0 - r, top + 0.3, fz + 1.62)
	for i in range(1, 13):
		var a := PI - PI * i / 12.0
		var p := Vector3(x0 + cos(a) * r, top + 0.3 + sin(a) * r * 0.6, fz + 1.62)
		_garland(prev, p)
		prev = p


func _garland(a: Vector3, c: Vector3) -> void:
	var n := maxi(2, int(a.distance_to(c) / 0.14))
	for k in n + 1:
		var p := a.lerp(c, float(k) / n)
		_b.add("sphere", Transform3D(Basis.from_scale(Vector3.ONE * _rng.randf_range(0.2, 0.26)), p), XMAS_GREEN.lightened(_rng.randf_range(-0.05, 0.1)), 0.06)
		if k % 2 == 0:
			_bulbs.add("sphere", Transform3D(Basis.from_scale(Vector3.ONE * 0.05), p + Vector3(_rng.randf_range(-0.08, 0.08), _rng.randf_range(-0.08, 0.08), 0.1)), [Color(1, 0.85, 0.5), Color(1, 0.3, 0.3), Color(0.4, 0.9, 0.5)][k % 3], 0.0)


func _wreath(p: Vector3, r: float) -> void:
	for k in 14:
		var a := TAU * k / 14.0
		_i.add("sphere", Transform3D(Basis.from_scale(Vector3.ONE * r * 0.45), p + Vector3(cos(a) * r, sin(a) * r, 0)), XMAS_GREEN.lightened(0.05 * (k % 3)), 0.06)
	for s: float in [-1.0, 1.0]:
		_i.add_box(Vector3(r * 0.45, r * 0.3, 0.05), p + Vector3(s * r * 0.22, -r * 0.85, 0.08), XMAS_RED, Basis(Vector3.BACK, s * 0.4), 0.0)
	_i.add_box(Vector3(r * 0.2, r * 0.2, 0.06), p + Vector3(0, -r * 0.85, 0.09), XMAS_RED.darkened(0.1), Basis.IDENTITY, 0.0)


# ------------------------------------------------------------------ interiéry

func _interiors() -> void:
	var g := FH
	var u := FH + STOREY
	var fz := HOUSE.z + MAIN_D * 0.5 - T
	var bz := HOUSE.z - 0.6
	var wx := MAIN_W * 0.5 - T
	# přízemí hlavní části: obývák | hala | jídelna; patro: ložnice | chodba | pokoj
	_room(-wx, -1.6, bz, fz, g, CREAM, "obyvak")
	_room(-1.6, 1.6, bz, fz, g, CREAM, "hala")
	_room(1.6, wx, bz, fz, g, Color(0.62, 0.12, 0.14), "jidelna")
	_room(-wx, -1.25, bz, fz, u, Color(0.76, 0.8, 0.88), "loznice")
	_room(-1.25, 1.25, bz, fz, u, CREAM, "chodba")
	_room(1.25, wx, bz, fz, u, Color(0.92, 0.78, 0.78), "pokoj")
	# křídla
	for side: float in [-1.0, 1.0]:
		var wc := _wing_c(side)
		var x0 := wc.x - WING_W * 0.5 + T
		var x1 := wc.x + WING_W * 0.5 - T
		var wf := wc.z + WING_D * 0.5 - T
		var wb := wc.z - WING_D * 0.5 + T + 1.0
		if side < 0.0:
			_room(x0, x1, wb, wf, g, Color(0.32, 0.47, 0.36), "pracovna")
			_room(x0, x1, wb, wf, u, Color(0.85, 0.82, 0.62), "detsky")
		else:
			_room(x0, x1, wb, wf, g, Color(0.95, 0.95, 0.92), "zahrada")
			_room(x0, x1, wb, wf, u, Color(0.78, 0.86, 0.8), "host")


func _room(x0: float, x1: float, z0: float, z1: float, y: float, paper: Color, kind: String) -> void:
	var h := STOREY
	var w := x1 - x0
	var d := z1 - z0
	var cx := (x0 + x1) * 0.5
	# podlaha, strop, tapety (zadní a boční stěny), bílá lamperie dole
	_i.add_box(Vector3(w, 0.06, d), Vector3(cx, y + 0.03, (z0 + z1) * 0.5), FLOOR if kind != "zahrada" else Color(0.75, 0.68, 0.58), Basis.IDENTITY, 0.0)
	_i.add_box(Vector3(w, 0.08, d), Vector3(cx, y + h - 0.04, (z0 + z1) * 0.5), Color(0.96, 0.95, 0.92), Basis.IDENTITY, 0.0)
	_w.add_box(Vector3(w, h, 0.02), Vector3(cx, y + h * 0.5, z0 + 0.01), paper, Basis.IDENTITY, 0.0)
	for e: float in [x0 + 0.01, x1 - 0.01]:
		_w.add_box(Vector3(0.02, h, d), Vector3(e, y + h * 0.5, (z0 + z1) * 0.5), paper, Basis.IDENTITY, 0.0)
	_i.add_box(Vector3(w - 0.02, 0.9, 0.03), Vector3(cx, y + 0.45, z0 + 0.025), Color(0.97, 0.96, 0.93), Basis.IDENTITY, 0.0)
	_i.add_box(Vector3(w - 0.02, 0.05, 0.05), Vector3(cx, y + 0.92, z0 + 0.035), Color(0.97, 0.96, 0.93), Basis.IDENTITY, 0.0)
	_i.add_box(Vector3(w - 0.02, 0.1, 0.05), Vector3(cx, y + h - 0.12, z0 + 0.035), Color(0.97, 0.96, 0.93), Basis.IDENTITY, 0.0)
	# stropní světlo (v noci svítí)
	var lamp := Vector3(cx, y + h - 0.35, (z0 + z1) * 0.5 + 0.4)
	_i.add("cyl10", Transform3D(Basis.from_scale(Vector3(0.05, 0.3, 0.05)), lamp + Vector3(0, 0.2, 0)), Color(0.75, 0.6, 0.3), 0.0)
	_bulbs.add("sphere", Transform3D(Basis.from_scale(Vector3(0.32, 0.2, 0.32)), lamp), Color(1.0, 0.9, 0.7), 0.0)
	var ol := OmniLight3D.new()
	ol.position = lamp - Vector3(0, 0.3, 0)
	ol.omni_range = maxf(w, d) * 0.8
	ol.light_color = Color(1.0, 0.82, 0.6)
	ol.light_energy = 0.0
	ol.visible = false
	ol.shadow_enabled = false
	add_child(ol)
	_room_lights.append(ol)
	match kind:
		"obyvak":
			_living(x0, x1, z0, z1, y)
		"hala":
			_foyer(x0, x1, z0, z1, y)
		"jidelna":
			_dining(x0, x1, z0, z1, y)
		"chodba":
			_upper_hall(x0, x1, z0, z1, y)
		"pracovna":
			_den(x0, x1, z0, z1, y)
		"zahrada":
			_sunroom(x0, x1, z0, z1, y)
		_:
			_bedroom(x0, x1, z0, z1, y, kind)
	_curtains(x0, x1, z1, y, kind)


## Závěsy za okny: v obýváku zelené s lambrekýnem, v jídelně krémové s červenou,
## v ložnicích světlé.
func _curtains(x0: float, x1: float, z1: float, y: float, kind: String) -> void:
	var c := Color(0.92, 0.9, 0.84)
	var valance := TRIM
	match kind:
		"obyvak", "pracovna":
			c = Color(0.1, 0.36, 0.2)
			valance = Color(0.08, 0.3, 0.17)
		"jidelna":
			c = Color(0.95, 0.92, 0.85)
			valance = XMAS_RED
		"detsky":
			c = Color(0.55, 0.15, 0.15)
		"zahrada":
			return
	for cw in house_root.get_parent().find_children("Window_vd_*", "CleanableWindow", true, false):
		var p := to_local((cw as Node3D).global_position)
		if p.x < x0 or p.x > x1 or p.y < y or p.y > y + STOREY or absf(p.z - (z1 + T)) > 1.0:
			continue
		var gs := (cw as CleanableWindow).glass_size
		var zz := z1 - 0.1
		for s: float in [-1.0, 1.0]:
			_i.add_box(Vector3(0.32, gs.y + 0.35, 0.05), Vector3(p.x + s * (gs.x * 0.5 + 0.05), p.y + 0.05, zz), c, Basis.IDENTITY, 0.0)
		_i.add_box(Vector3(gs.x + 0.8, 0.32, 0.08), Vector3(p.x, p.y + gs.y * 0.5 + 0.22, zz - 0.02), valance, Basis.IDENTITY, 0.0)


func _sofa(p: Vector3, yaw: float, c: Color, w: float = 2.0) -> void:
	var bas := Basis(Vector3.UP, yaw)
	_i.add_box(Vector3(w, 0.42, 0.85), p + bas * Vector3(0, 0.25, 0), c, bas, 0.0)
	_i.add_box(Vector3(w, 0.5, 0.22), p + bas * Vector3(0, 0.65, -0.32), c.darkened(0.08), bas, 0.0)
	for s: float in [-1.0, 1.0]:
		_i.add_box(Vector3(0.2, 0.62, 0.85), p + bas * Vector3(s * (w * 0.5 - 0.1), 0.32, 0), c.darkened(0.05), bas, 0.0)
	for k in int(w / 0.7):
		_i.add_box(Vector3(0.6, 0.12, 0.6), p + bas * Vector3(-w * 0.5 + 0.45 + k * 0.65, 0.52, 0.05), c.lightened(0.06), bas, 0.0)


func _rug(c: Vector3, size: Vector2, col: Color, border: Color) -> void:
	_i.add_box(Vector3(size.x, 0.015, size.y), c + Vector3(0, 0.065, 0), border, Basis.IDENTITY, 0.0)
	_i.add_box(Vector3(size.x - 0.3, 0.017, size.y - 0.3), c + Vector3(0, 0.068, 0), col, Basis.IDENTITY, 0.0)
	_i.add_box(Vector3(size.x * 0.4, 0.019, size.y * 0.4), c + Vector3(0, 0.07, 0), border.lightened(0.15), Basis(Vector3.UP, PI * 0.25), 0.0)


func _living(x0: float, x1: float, z0: float, z1: float, y: float) -> void:
	var cx := (x0 + x1) * 0.5
	# krb na zadní stěně s punčochami, věncem a girlandou
	var fp := Vector3(cx + 0.3, y, z0 + 0.25)
	_i.add_box(Vector3(2.2, 1.45, 0.45), fp + Vector3(0, 0.72, 0), Color(0.95, 0.94, 0.9), Basis.IDENTITY, 0.0)
	_i.add_box(Vector3(1.1, 0.85, 0.1), fp + Vector3(0, 0.5, 0.2), Color(0.08, 0.07, 0.07), Basis.IDENTITY, 0.0)
	_i.add_box(Vector3(1.05, 0.78, 0.04), fp + Vector3(0, 0.46, 0.28), Color(0.8, 0.65, 0.3), Basis.IDENTITY, 0.0)
	for k in 5:
		_i.add_box(Vector3(0.012, 0.74, 0.02), fp + Vector3(-0.42 + k * 0.21, 0.46, 0.3), Color(0.25, 0.2, 0.12), Basis.IDENTITY, 0.0)
	_i.add_box(Vector3(2.5, 0.09, 0.6), fp + Vector3(0, 1.5, 0.05), Color(0.97, 0.96, 0.93), Basis.IDENTITY, 0.0)
	_bulbs.add_box(Vector3(0.7, 0.25, 0.06), fp + Vector3(0, 0.25, 0.12), Color(1.0, 0.55, 0.2), Basis.IDENTITY, 0.0)
	for k in 6:
		var sp := fp + Vector3(-1.0 + k * 0.4, 1.28, 0.33)
		var sc: Color = XMAS_RED if k % 2 == 0 else Color(0.95, 0.95, 0.9)
		_i.add_box(Vector3(0.18, 0.32, 0.06), sp, sc, Basis.IDENTITY, 0.0)
		_i.add_box(Vector3(0.24, 0.12, 0.07), sp + Vector3(0.04, -0.17, 0), sc, Basis.IDENTITY, 0.0)
		_i.add_box(Vector3(0.2, 0.08, 0.07), sp + Vector3(0, 0.17, 0), Color(0.97, 0.97, 0.95), Basis.IDENTITY, 0.0)
	_garland_in(fp + Vector3(-1.2, 1.58, 0.3), fp + Vector3(1.2, 1.58, 0.3))
	_wreath(fp + Vector3(0, 2.25, 0.08), 0.35)
	for s: float in [-1.0, 1.0]:
		_i.add("cyl10", Transform3D(Basis.from_scale(Vector3(0.07, 0.3, 0.07)), fp + Vector3(s * 0.95, 1.7, 0.1)), Color(0.95, 0.93, 0.85), 0.0)
		_bulbs.add("sphere", Transform3D(Basis.from_scale(Vector3(0.05, 0.08, 0.05)), fp + Vector3(s * 0.95, 1.9, 0.1)), Color(1.0, 0.8, 0.4), 0.0)
	# vánoční stromek v rohu u okna
	_xmas_tree(Vector3(x0 + 1.0, y, z1 - 2.1), 2.6)
	# zelená sedačka u boční stěny, květované křeslo, stolek a koberec
	_sofa(Vector3(x0 + 0.5, y, z0 + 2.4), PI * 0.5, Color(0.16, 0.42, 0.24), 2.2)
	_sofa(Vector3(x1 - 0.9, y, z0 + 2.0), -PI * 0.5, Color(0.7, 0.25, 0.25), 1.0)
	_rug(Vector3(cx + 0.2, y, z0 + 2.3), Vector2(3.0, 2.2), Color(0.55, 0.12, 0.12), Color(0.2, 0.35, 0.25))
	_i.add_box(Vector3(1.1, 0.42, 0.6), Vector3(cx + 0.2, y + 0.21, z0 + 2.3), WOOD, Basis.IDENTITY, 0.0)
	# lampa a louskáčci u okna
	_i.add("cyl10", Transform3D(Basis.from_scale(Vector3(0.04, 1.5, 0.04)), Vector3(x1 - 0.4, y + 0.75, z0 + 0.6)), Color(0.8, 0.65, 0.3), 0.0)
	_i.add("cone7", Transform3D(Basis.from_scale(Vector3(0.45, 0.35, 0.45)), Vector3(x1 - 0.4, y + 1.6, z0 + 0.6)), Color(0.95, 0.9, 0.78), 0.0)
	for k in 2:
		_nutcracker(Vector3(cx - 0.9 + k * 2.6, y, z1 - 0.55))


func _garland_in(a: Vector3, c: Vector3) -> void:
	var n := maxi(2, int(a.distance_to(c) / 0.12))
	for k in n + 1:
		var p := a.lerp(c, float(k) / n)
		_i.add("sphere", Transform3D(Basis.from_scale(Vector3.ONE * 0.17), p), XMAS_GREEN, 0.06)
		if k % 2 == 1:
			_bulbs.add("sphere", Transform3D(Basis.from_scale(Vector3.ONE * 0.045), p + Vector3(0, -0.04, 0.08)), [Color(1, 0.85, 0.5), Color(1, 0.3, 0.3), Color(0.4, 0.9, 0.5)][k % 3], 0.0)


func _xmas_tree(p: Vector3, h: float) -> void:
	_i.add("cyl6", Transform3D(Basis.from_scale(Vector3(0.12, 0.3, 0.12)), p + Vector3(0, 0.15, 0)), Color(0.4, 0.25, 0.12), 0.0)
	var layers := 5
	for k in layers:
		var t := float(k) / layers
		var r := lerpf(1.25, 0.35, t) * h / 2.6
		var cy := 0.3 + t * (h - 0.6)
		_i.add("cone7", Transform3D(Basis(Vector3.UP, k * 0.6) * Basis.from_scale(Vector3(r * 2.0, h * 0.32, r * 2.0)), p + Vector3(0, cy + h * 0.14, 0)), XMAS_GREEN.lightened(0.04 * k), 0.08)
	var cols := [XMAS_RED, Color(0.95, 0.8, 0.25), Color(0.2, 0.4, 0.85), Color(0.9, 0.9, 0.92)]
	for k in 46:
		var t := _rng.randf()
		var a := _rng.randf() * TAU
		var r := lerpf(1.1, 0.15, t) * h / 2.6
		var bp := p + Vector3(cos(a) * r, 0.45 + t * (h - 0.7), sin(a) * r)
		if k % 2 == 0:
			_i.add("sphere", Transform3D(Basis.from_scale(Vector3.ONE * 0.1), bp), cols[k % cols.size()], 0.0)
		else:
			_bulbs.add("sphere", Transform3D(Basis.from_scale(Vector3.ONE * 0.05), bp), [Color(1, 0.85, 0.5), Color(1, 0.4, 0.4), Color(0.5, 0.9, 1.0)][k % 3], 0.0)
	_bulbs.add("sphere", Transform3D(Basis.from_scale(Vector3(0.22, 0.22, 0.08)), p + Vector3(0, h + 0.05, 0)), Color(1.0, 0.85, 0.3), 0.0)
	# dárky pod stromkem
	for k in 6:
		var a := TAU * k / 6.0 + 0.3
		var gp := p + Vector3(cos(a) * 0.75, 0, sin(a) * 0.75)
		var s := _rng.randf_range(0.22, 0.4)
		var gc: Color = [XMAS_RED, Color(0.2, 0.45, 0.8), Color(0.95, 0.85, 0.3), Color(0.3, 0.6, 0.35)][k % 4]
		_i.add_box(Vector3(s, s * 0.8, s), gp + Vector3(0, s * 0.4 + 0.06, 0), gc, Basis(Vector3.UP, a), 0.0)
		_i.add_box(Vector3(s + 0.01, 0.04, 0.05), gp + Vector3(0, s * 0.8 + 0.07, 0), Color(0.95, 0.95, 0.9), Basis(Vector3.UP, a), 0.0)


func _nutcracker(p: Vector3) -> void:
	_i.add_box(Vector3(0.22, 0.12, 0.16), p + Vector3(0, 0.06, 0), Color(0.1, 0.1, 0.1), Basis.IDENTITY, 0.0)
	_i.add_box(Vector3(0.2, 0.35, 0.14), p + Vector3(0, 0.3, 0), Color(0.12, 0.12, 0.14), Basis.IDENTITY, 0.0)
	_i.add_box(Vector3(0.24, 0.32, 0.16), p + Vector3(0, 0.62, 0), XMAS_RED, Basis.IDENTITY, 0.0)
	_i.add("sphere", Transform3D(Basis.from_scale(Vector3.ONE * 0.17), p + Vector3(0, 0.88, 0)), Color(0.95, 0.82, 0.7), 0.0)
	_i.add("cyl10", Transform3D(Basis.from_scale(Vector3(0.18, 0.24, 0.18)), p + Vector3(0, 1.08, 0)), Color(0.1, 0.1, 0.12), 0.0)


func _foyer(x0: float, x1: float, z0: float, z1: float, y: float) -> void:
	# schodiště s červeným kobercem stoupá od dveří dozadu nahoru
	var steps := 16
	var run := (z1 - 1.3 - z0) / steps
	var rise := STOREY / steps
	var sx0 := x0 + 0.15
	var sx1 := x0 + 1.45
	for k in steps:
		var sz := z1 - 1.3 - (k + 0.5) * run
		var sy := y + rise * (k + 1)
		_i.add_box(Vector3(sx1 - sx0, rise, run), Vector3((sx0 + sx1) * 0.5, sy - rise * 0.5, sz), Color(0.97, 0.96, 0.93), Basis.IDENTITY, 0.0)
		_i.add_box(Vector3((sx1 - sx0) * 0.7, rise * 0.4, run + 0.01), Vector3((sx0 + sx1) * 0.5, sy - rise * 0.18, sz), Color(0.62, 0.08, 0.1), Basis.IDENTITY, 0.0)
		_i.add_box(Vector3((sx1 - sx0) * 0.7, 0.03, run), Vector3((sx0 + sx1) * 0.5, sy + 0.005, sz), Color(0.66, 0.1, 0.12), Basis.IDENTITY, 0.0)
		# sloupky zábradlí
		_i.add_box(Vector3(0.04, 0.85, 0.04), Vector3(sx1 - 0.05, sy + 0.42, sz), Color(0.97, 0.97, 0.95), Basis.IDENTITY, 0.0)
	var a := Vector3(sx1 - 0.05, y + rise + 0.88, z1 - 1.3 - run * 0.5)
	var c := Vector3(sx1 - 0.05, y + STOREY + 0.88, z0 + run * 0.5)
	_bar(_i, a, c, 0.06, Color(0.25, 0.14, 0.08))
	_i.add_box(Vector3(0.14, 1.1, 0.14), Vector3(sx1 - 0.05, y + 0.55, z1 - 1.25), Color(0.97, 0.97, 0.95), Basis.IDENTITY, 0.0)
	_i.add("sphere", Transform3D(Basis.from_scale(Vector3.ONE * 0.16), Vector3(sx1 - 0.05, y + 1.15, z1 - 1.25)), Color(0.3, 0.17, 0.09), 0.0)
	# koberec, stolek s vánoční hvězdou, obrázky
	_rug(Vector3((x0 + x1) * 0.5 + 0.4, y, z1 - 0.9), Vector2(1.6, 1.0), Color(0.6, 0.12, 0.12), Color(0.2, 0.38, 0.26))
	_i.add_box(Vector3(0.7, 0.8, 0.4), Vector3(x1 - 0.4, y + 0.4, z0 + 0.6), WOOD, Basis.IDENTITY, 0.0)
	_poinsettia(Vector3(x1 - 0.4, y + 0.8, z0 + 0.6))
	for k in 3:
		_i.add_box(Vector3(0.35, 0.45, 0.03), Vector3(x1 - 0.03, y + 1.6 + (k % 2) * 0.3, z0 + 1.0 + k * 0.6), Color(0.3, 0.2, 0.1), Basis(Vector3.UP, PI * 0.5), 0.0)


func _upper_hall(x0: float, x1: float, z0: float, z1: float, y: float) -> void:
	# zábradlí galerie nad schodištěm a půlkruhové okno na zadní stěně
	_i.add_box(Vector3(x1 - x0 - 0.2, 0.06, 0.08), Vector3((x0 + x1) * 0.5, y + 0.95, z0 + 1.6), Color(0.25, 0.14, 0.08), Basis.IDENTITY, 0.0)
	for k in 12:
		_i.add_box(Vector3(0.04, 0.9, 0.04), Vector3(x0 + 0.2 + k * (x1 - x0 - 0.4) / 11.0, y + 0.47, z0 + 1.6), Color(0.97, 0.97, 0.95), Basis.IDENTITY, 0.0)
	_bulbs.add("cyl16", Transform3D(Basis(Vector3.RIGHT, PI * 0.5) * Basis.from_scale(Vector3(1.4, 0.02, 1.4)), Vector3((x0 + x1) * 0.5, y + 1.6, z0 + 0.03)), Color(0.75, 0.82, 0.95), 0.0)
	for k in 5:
		_i.add_box(Vector3(0.03, 0.7, 0.03), Vector3((x0 + x1) * 0.5, y + 1.6, z0 + 0.05), TRIM, Basis(Vector3.BACK, -PI * 0.5 + PI * k / 4.0), 0.0)
	_poinsettia(Vector3(x1 - 0.4, y + 0.05, z1 - 0.5))


func _poinsettia(p: Vector3) -> void:
	_i.add("cyl10", Transform3D(Basis.from_scale(Vector3(0.25, 0.2, 0.25)), p + Vector3(0, 0.1, 0)), Color(0.85, 0.75, 0.3), 0.0)
	for k in 7:
		var a := TAU * k / 7.0
		_i.add_box(Vector3(0.16, 0.03, 0.08), p + Vector3(cos(a) * 0.12, 0.28, sin(a) * 0.12), XMAS_RED, Basis(Vector3.UP, -a), 0.0)
	_i.add("sphere", Transform3D(Basis.from_scale(Vector3(0.3, 0.12, 0.3)), p + Vector3(0, 0.24, 0)), XMAS_GREEN, 0.0)


func _dining(x0: float, x1: float, z0: float, z1: float, y: float) -> void:
	var c := Vector3((x0 + x1) * 0.5, y, (z0 + z1) * 0.5 - 0.3)
	_rug(c, Vector2(3.4, 2.4), Color(0.2, 0.42, 0.28), Color(0.75, 0.62, 0.45))
	_i.add_box(Vector3(2.2, 0.06, 1.1), c + Vector3(0, 0.76, 0), Color(0.97, 0.96, 0.94), Basis.IDENTITY, 0.0)
	_i.add_box(Vector3(2.24, 0.3, 1.14), c + Vector3(0, 0.62, 0), Color(0.95, 0.94, 0.92), Basis.IDENTITY, 0.0)
	for s: float in [-1.0, 1.0]:
		for k in 3:
			var cp := c + Vector3(-0.7 + k * 0.7, 0, s * 0.85)
			_i.add_box(Vector3(0.45, 0.06, 0.45), cp + Vector3(0, 0.48, 0), XMAS_RED.darkened(0.1), Basis.IDENTITY, 0.0)
			_i.add_box(Vector3(0.45, 0.6, 0.06), cp + Vector3(0, 0.8, s * 0.2), WOOD.darkened(0.2), Basis.IDENTITY, 0.0)
	_poinsettia(c + Vector3(0, 0.8, 0))
	for k in 4:
		_i.add("cyl10", Transform3D(Basis.from_scale(Vector3(0.05, 0.25, 0.05)), c + Vector3(-0.8 + k * 0.53, 0.92, 0.25 * (1 if k % 2 == 0 else -1))), Color(0.95, 0.92, 0.82), 0.0)
	# lustr
	var ch := c + Vector3(0, STOREY - 0.75, 0)
	_i.add("cyl6", Transform3D(Basis.from_scale(Vector3(0.03, 0.6, 0.03)), ch + Vector3(0, 0.4, 0)), Color(0.8, 0.65, 0.3), 0.0)
	for k in 8:
		var a := TAU * k / 8.0
		_bulbs.add("sphere", Transform3D(Basis.from_scale(Vector3(0.08, 0.12, 0.08)), ch + Vector3(cos(a) * 0.4, 0.05, sin(a) * 0.4)), Color(1.0, 0.9, 0.7), 0.0)
	_i.add("sphere", Transform3D(Basis.from_scale(Vector3(0.5, 0.2, 0.5)), ch), Color(0.85, 0.75, 0.45), 0.0)
	# vitrína s porcelánem na zadní stěně
	_i.add_box(Vector3(1.6, 2.0, 0.45), Vector3(c.x, y + 1.0, z0 + 0.25), WOOD.darkened(0.25), Basis.IDENTITY, 0.0)
	for k in 3:
		_i.add_box(Vector3(1.4, 0.03, 0.35), Vector3(c.x, y + 0.9 + k * 0.4, z0 + 0.3), Color(0.9, 0.88, 0.82), Basis.IDENTITY, 0.0)
		for m in 5:
			_i.add("cyl10", Transform3D(Basis(Vector3.RIGHT, PI * 0.5) * Basis.from_scale(Vector3(0.2, 0.02, 0.2)), Vector3(c.x - 0.55 + m * 0.27, y + 1.04 + k * 0.4, z0 + 0.35)), Color(0.95, 0.95, 0.97), 0.0)


func _den(x0: float, x1: float, z0: float, z1: float, y: float) -> void:
	# piano, knihovna, červené křeslo, lampa a malý stromek
	_i.add_box(Vector3(1.5, 1.2, 0.6), Vector3(x0 + 1.2, y + 0.6, z0 + 0.35), Color(0.06, 0.05, 0.05), Basis.IDENTITY, 0.0)
	_i.add_box(Vector3(1.3, 0.05, 0.25), Vector3(x0 + 1.2, y + 0.8, z0 + 0.72), Color(0.95, 0.95, 0.92), Basis.IDENTITY, 0.0)
	_i.add_box(Vector3(1.4, 2.2, 0.4), Vector3(x1 - 1.0, y + 1.1, z0 + 0.22), WOOD, Basis.IDENTITY, 0.0)
	for r in 5:
		for k in 9:
			var bc := Color.from_hsv(_rng.randf(), 0.5, _rng.randf_range(0.35, 0.7))
			_i.add_box(Vector3(0.12, 0.3, 0.25), Vector3(x1 - 1.6 + k * 0.15, y + 0.35 + r * 0.42, z0 + 0.3), bc, Basis.IDENTITY, 0.0)
	_sofa(Vector3(x1 - 0.9, y, z1 - 1.8), -PI * 0.5 - 0.4, Color(0.6, 0.15, 0.15), 1.0)
	_rug(Vector3((x0 + x1) * 0.5, y, (z0 + z1) * 0.5), Vector2(2.4, 2.2), Color(0.55, 0.15, 0.15), Color(0.2, 0.3, 0.25))
	_xmas_tree(Vector3(x0 + 0.7, y, z1 - 1.2), 1.6)
	_nutcracker(Vector3((x0 + x1) * 0.5, y, z1 - 0.45))


func _sunroom(x0: float, x1: float, z0: float, z1: float, y: float) -> void:
	for k in 9:
		var p := Vector3(_rng.randf_range(x0 + 0.4, x1 - 0.4), y, _rng.randf_range(z0 + 0.4, z1 - 1.0))
		if k < 3:
			p = Vector3(x0 + 0.5 + k * 1.6, y, z0 + 0.5)
		var s := _rng.randf_range(0.7, 1.4)
		_i.add("cyl10", Transform3D(Basis.from_scale(Vector3(0.4, 0.4, 0.4) * s), p + Vector3(0, 0.2 * s, 0)), Color(0.72, 0.4, 0.25), 0.0)
		_i.add("sphere", Transform3D(Basis.from_scale(Vector3(0.8, 1.1, 0.8) * s), p + Vector3(0, 0.85 * s, 0)), Color(0.25, 0.5, 0.25).lightened(_rng.randf() * 0.15), 0.08)
	for s: float in [-1.0, 1.0]:
		var cp := Vector3((x0 + x1) * 0.5 + s * 0.7, y, (z0 + z1) * 0.5 + 0.5)
		_i.add_box(Vector3(0.7, 0.4, 0.7), cp + Vector3(0, 0.25, 0), Color(0.82, 0.7, 0.5), Basis.IDENTITY, 0.0)
		_i.add_box(Vector3(0.7, 0.55, 0.12), cp + Vector3(0, 0.6, -0.3), Color(0.82, 0.7, 0.5), Basis.IDENTITY, 0.0)
		_i.add_box(Vector3(0.55, 0.1, 0.55), cp + Vector3(0, 0.5, 0.02), Color(0.85, 0.3, 0.3), Basis.IDENTITY, 0.0)
	_poinsettia(Vector3((x0 + x1) * 0.5, y, z1 - 0.5))


func _bedroom(x0: float, x1: float, z0: float, z1: float, y: float, kind: String) -> void:
	var cx := (x0 + x1) * 0.5
	var quilt := {"loznice": Color(0.6, 0.15, 0.18), "pokoj": Color(0.35, 0.5, 0.75), "detsky": Color(0.25, 0.45, 0.3), "host": Color(0.85, 0.75, 0.55)}.get(kind, XMAS_RED) as Color
	var beds := 2 if kind == "pokoj" else 1
	for k in beds:
		var bx := cx + (k - (beds - 1) * 0.5) * 2.2
		var bw := 1.6 if beds == 1 else 1.0
		_i.add_box(Vector3(bw, 0.45, 2.0), Vector3(bx, y + 0.25, z0 + 1.05), Color(0.95, 0.95, 0.93), Basis.IDENTITY, 0.0)
		_i.add_box(Vector3(bw + 0.04, 0.12, 1.5), Vector3(bx, y + 0.52, z0 + 1.3), quilt, Basis.IDENTITY, 0.0)
		for r in 3:
			_i.add_box(Vector3(bw + 0.05, 0.13, 0.06), Vector3(bx, y + 0.52, z0 + 0.8 + r * 0.45), quilt.darkened(0.25), Basis.IDENTITY, 0.0)
		_i.add_box(Vector3(bw * 0.8, 0.14, 0.35), Vector3(bx, y + 0.55, z0 + 0.3), Color(0.98, 0.98, 0.97), Basis.IDENTITY, 0.0)
		_i.add_box(Vector3(bw + 0.1, 1.0, 0.08), Vector3(bx, y + 0.6, z0 + 0.06), WOOD, Basis.IDENTITY, 0.0)
	_i.add_box(Vector3(0.45, 0.55, 0.4), Vector3(x0 + 0.4, y + 0.28, z0 + 0.3), WOOD, Basis.IDENTITY, 0.0)
	_i.add("cone7", Transform3D(Basis.from_scale(Vector3(0.3, 0.25, 0.3)), Vector3(x0 + 0.4, y + 0.85, z0 + 0.3)), Color(0.95, 0.9, 0.75), 0.0)
	_i.add_box(Vector3(1.2, 1.0, 0.5), Vector3(x1 - 0.8, y + 0.5, z0 + 0.3), WOOD.lightened(0.1), Basis.IDENTITY, 0.0)
	if kind == "detsky":
		# hračky a vláček
		for k in 4:
			_i.add_box(Vector3(0.3, 0.2, 0.2), Vector3(cx - 0.6 + k * 0.35, y + 0.16, z1 - 1.2), [XMAS_RED, Color(0.2, 0.4, 0.8), Color(0.95, 0.8, 0.2), XMAS_GREEN][k], Basis.IDENTITY, 0.0)
	_rug(Vector3(cx, y, z1 - 1.6), Vector2(2.0, 1.4), quilt.lightened(0.2), quilt.darkened(0.2))


# ------------------------------------------------------------------ zahrada a okolí

func _garden() -> void:
	var fz := HOUSE.z + MAIN_D * 0.5
	var stone := Color(0.66, 0.6, 0.52)
	# zvýšená terasa s nízkou kamennou zdí, živé ploty u základů
	var tz := fz + 4.2
	for s: float in [-1.0, 1.0]:
		var a := Vector3(s * 1.4, 0, tz)
		var c := Vector3(s * 12.5, 0, tz)
		_b.add_box(Vector3(absf(c.x - a.x), 0.55, 0.4), (a + c) * 0.5 + Vector3(0, 0.27, 0), stone)
		_b.add_box(Vector3(absf(c.x - a.x) + 0.05, 0.06, 0.48), (a + c) * 0.5 + Vector3(0, 0.57, 0), stone.lightened(0.1))
		_col_box(Vector3(absf(c.x - a.x), 0.55, 0.4), Transform3D(Basis.IDENTITY, (a + c) * 0.5 + Vector3(0, 0.27, 0)))
		Props.hedge(_b, _static, Vector3(s * 2.0, 0, fz + 0.9), Vector3(s * 7.6, 0, fz + 0.9), 0.95, 0.75)
		Props.hedge(_b, _static, Vector3(s * 8.4, 0, fz + 0.3), Vector3(s * 12.3, 0, fz + 0.3), 0.85, 0.7)
		# kulaté keříky a malé stromky na terase
		for k in 4:
			var bp := Vector3(s * (3.0 + k * 2.6), 0, tz - 1.2)
			_b.add("sphere", Transform3D(Basis.from_scale(Vector3(0.9, 0.8, 0.9)), bp + Vector3(0, 0.45, 0)), Color(0.22, 0.42, 0.24), 0.08)
	# chodník od schodů k ulici (oblouk) a široká příjezdová cesta vlevo
	var prev := Vector3(0, 0, fz + 3.3)
	for k in range(1, 15):
		var t := k / 14.0
		# rovně od schodů, plynulý oblouk doleva a kolmo na chodník (ne podél cedule)
		var p := Vector3(-3.0 * smoothstep(0.15, 0.75, t), 0, lerpf(fz + 3.3, -6.3, t))
		var d := p - prev
		_b.add_box(Vector3(1.6, 0.04, d.length() + 0.25), (p + prev) * 0.5 + Vector3(0, 0.02, 0), Color(0.62, 0.64, 0.68), Basis(Vector3.UP, atan2(d.x, d.z)), 0.0)
		prev = p
	_strip(_b, -18.5, HOUSE.z - 6.0, -14.5, -6.4, 0.025, Color(0.28, 0.29, 0.31))
	# garáž za levým křídlem
	var gc := Vector3(-17.0, 0, HOUSE.z - 9.0)
	var gb := MeshBuilder.new(2430)
	gb.add_box(Vector3(6.0, 3.0, 6.5), gc + Vector3(0, 1.5, 0), BRICK)
	var gm := MeshInstance3D.new()
	gm.mesh = gb.commit(brick_mat())
	add_child(gm)
	_b.add_box(Vector3(4.6, 2.3, 0.06), gc + Vector3(0, 1.15, 3.27), Color(0.95, 0.95, 0.93))
	for k in 4:
		_b.add_box(Vector3(4.6, 0.04, 0.08), gc + Vector3(0, 0.5 + k * 0.5, 3.3), Color(0.85, 0.85, 0.82), Basis.IDENTITY, 0.0)
	_hip_roof(gc, 6.0, 6.5, 3.0, 1.6, 0.3)
	_col_box(Vector3(6.0, 3.0, 6.5), Transform3D(Basis.IDENTITY, gc + Vector3(0, 1.5, 0)))
	# lampa u chodníku a poštovní schránka
	Props.mailbox(_b, Vector3(-5.2, 0, -6.8), 0.0, Color(0.1, 0.1, 0.12))
	var lamps := []
	Props.lamp_post(_b, Vector3(2.2, 0, fz + 6.0), 0.0, lamps)
	Props.lamp_lights(self, lamps)
	# číslo domu na cedulce u schránky
	Props.sign_post(self, Vector3(-6.6, 0, -7.0), 0.0, "Cesmínová 24", false, Color(0.15, 0.15, 0.17), Color(0.95, 0.85, 0.5), 1.2, 30)


## Zahrada za domem: dřevěná terasa se zábradlím a světýlky, schody, stříška nad
## zadními dveřmi, plot kolem zahrady, houpačka, kůlna a sněhulák.
## Zadní strana podle fotek: přízemní cihlová přístavba s valbovou střechou, bílé
## dveře s červenými záclonkami a lampou, okno, schody do sklepa s černým zábradlím,
## popelnice a keře. Na zahradě strom s domkem v koruně, houpačka, kůlna a sněhulák.
func _backyard() -> void:
	var bz := HOUSE.z - MAIN_D * 0.5
	var white := Color(0.97, 0.97, 0.94)
	var black := Color(0.08, 0.08, 0.09)
	var concrete := Color(0.7, 0.69, 0.66)
	var wood := Color(0.6, 0.42, 0.27)
	# přístavba (x −7,5 … 1,0 – z ulice vpravo za domem, tj. pod okny u = 1,6 a 5)
	var ex0 := -7.5
	var ex1 := 1.0
	var ed := 4.4
	var eh := 3.0
	var ez := bz - ed * 0.5 + 0.05
	var ec := Vector3((ex0 + ex1) * 0.5, 0, ez)
	var ext := MeshBuilder.new(2431)
	# duté zdi (kuchyň uvnitř je vidět velkým oknem): boky, zadní stěna s otvorem
	var wt := 0.22
	var fz0 := bz - ed + 0.05
	var kw0 := -2.0   # okno kuchyně x
	var kw1 := 0.3
	var ky0 := 1.0
	var ky1 := 2.35
	for sx: float in [ex0 + wt * 0.5, ex1 - wt * 0.5]:
		ext.add_box(Vector3(wt, eh, ed), Vector3(sx, eh * 0.5, ez), BRICK)
	var bzc := fz0 + wt * 0.5
	ext.add_box(Vector3(kw0 - ex0, eh, wt), Vector3((ex0 + kw0) * 0.5, eh * 0.5, bzc), BRICK)
	ext.add_box(Vector3(ex1 - kw1, eh, wt), Vector3((ex1 + kw1) * 0.5, eh * 0.5, bzc), BRICK)
	ext.add_box(Vector3(kw1 - kw0, ky0, wt), Vector3((kw0 + kw1) * 0.5, ky0 * 0.5, bzc), BRICK)
	ext.add_box(Vector3(kw1 - kw0, eh - ky1, wt), Vector3((kw0 + kw1) * 0.5, (eh + ky1) * 0.5, bzc), BRICK)
	var em := MeshInstance3D.new()
	em.name = "Pristavba"
	em.mesh = ext.commit(brick_mat())
	add_child(em)
	_col_box(Vector3(ex1 - ex0, eh, ed), Transform3D(Basis.IDENTITY, ec + Vector3(0, eh * 0.5, 0)))
	_b.add_box(Vector3(ex1 - ex0 + 0.1, FH, ed + 0.1), ec + Vector3(0, FH * 0.5 - 0.01, 0), Color(0.62, 0.58, 0.52))
	# bílá římsa a valbová střecha
	_b.add_box(Vector3(ex1 - ex0 + 0.5, 0.3, ed + 0.5), ec + Vector3(0, eh - 0.05, 0), white)
	_hip_roof(ec, ex1 - ex0, ed, eh + 0.1, 1.0, 0.4)
	var fz := bz - ed + 0.05   # zadní líc přístavby
	# bílé dveře s okénky a červenými záclonkami
	var dx := -3.2
	var dw := 0.95
	var dh := 2.15
	_b.add_box(Vector3(dw + 0.2, dh + 0.12, 0.1), Vector3(dx, FH * 0.0 + 0.3 + dh * 0.5, fz - 0.02), white)
	_b.add_box(Vector3(dw, dh, 0.06), Vector3(dx, 0.3 + dh * 0.5, fz - 0.07), white.darkened(0.03))
	_b.add_box(Vector3(dw * 0.7, 0.85, 0.02), Vector3(dx, 0.3 + dh * 0.66, fz - 0.1), Color(0.75, 0.82, 0.86), Basis.IDENTITY, 0.0)
	for sx: float in [-1.0, 1.0]:
		_b.add_box(Vector3(dw * 0.17, 0.85, 0.015), Vector3(dx + sx * dw * 0.26, 0.3 + dh * 0.66, fz - 0.115), Color(0.72, 0.1, 0.12), Basis.IDENTITY, 0.0)
	for k in 3:
		_b.add_box(Vector3(dw * 0.7, 0.025, 0.03), Vector3(dx, 0.3 + dh * 0.66 - 0.42 + k * 0.42, fz - 0.12), white, Basis.IDENTITY, 0.0)
	_b.add_box(Vector3(0.02, 0.85, 0.03), Vector3(dx, 0.3 + dh * 0.66, fz - 0.12), white, Basis.IDENTITY, 0.0)
	_b.add_box(Vector3(dw * 0.45, 0.35, 0.02), Vector3(dx, 0.3 + 0.55, fz - 0.1), white.darkened(0.12), Basis.IDENTITY, 0.0)
	_b.add_box(Vector3(0.09, 0.03, 0.05), Vector3(dx - dw * 0.38, 0.3 + 1.0, fz - 0.12), Color(0.8, 0.68, 0.35), Basis.IDENTITY, 0.0)
	# betonový schod před dveřmi
	_b.add_box(Vector3(1.6, 0.3, 1.0), Vector3(dx, 0.15, fz - 0.5), concrete)
	_col_box(Vector3(1.6, 0.3, 1.0), Transform3D(Basis.IDENTITY, Vector3(dx, 0.15, fz - 0.5)))
	# nástěnná lampa vedle dveří (v noci svítí)
	_b.add_box(Vector3(0.18, 0.28, 0.12), Vector3(dx - 0.95, 2.25, fz - 0.07), black)
	_bulbs.add_box(Vector3(0.13, 0.2, 0.08), Vector3(dx - 0.95, 2.25, fz - 0.14), Color(1.0, 0.88, 0.6), Basis.IDENTITY, 0.0)
	var lamp := OmniLight3D.new()
	lamp.position = Vector3(dx - 0.95, 2.2, fz - 0.6)
	lamp.light_color = Color(1.0, 0.8, 0.55)
	lamp.omni_range = 5.0
	lamp.visible = false
	add_child(lamp)
	_room_lights.append(lamp)
	# velké okno kuchyně s bílým rámem (sklo, příčky), uvnitř červené záclonky
	var gmk := MeshBuilder.new(2442)
	gmk.add_box(Vector3(kw1 - kw0, ky1 - ky0, 0.02), Vector3((kw0 + kw1) * 0.5, (ky0 + ky1) * 0.5, fz - 0.06), Color.WHITE, Basis.IDENTITY, 0.0)
	var gki := MeshInstance3D.new()
	gki.mesh = gmk.commit(Mats.glass_static())
	add_child(gki)
	var kcx := (kw0 + kw1) * 0.5
	_b.add_box(Vector3(kw1 - kw0 + 0.16, 0.08, 0.14), Vector3(kcx, ky1 + 0.04, fz - 0.06), white)
	_b.add_box(Vector3(kw1 - kw0 + 0.2, 0.06, 0.22), Vector3(kcx, ky0 - 0.03, fz - 0.1), white)
	for xx: float in [kw0 + 0.04, kcx, kw1 - 0.04]:
		_b.add_box(Vector3(0.08, ky1 - ky0, 0.12), Vector3(xx, (ky0 + ky1) * 0.5, fz - 0.06), white)
	_b.add_box(Vector3(kw1 - kw0, 0.04, 0.06), Vector3(kcx, (ky0 + ky1) * 0.5 + 0.15, fz - 0.06), white, Basis.IDENTITY, 0.0)
	_col_box(Vector3(kw1 - kw0, ky1 - ky0, 0.1), Transform3D(Basis.IDENTITY, Vector3(kcx, (ky0 + ky1) * 0.5, fz - 0.06)))
	_kitchen(ex0 + wt, ex1 - wt, bz, fz + wt, eh, kw0, kw1, ky0, ky1)
	# úzké okénko u rohu hlavního domu
	_b.add_box(Vector3(0.45, 1.1, 0.06), Vector3(ex0 - 0.6, 2.0, bz - 0.03), white)
	_b.add_box(Vector3(0.33, 0.95, 0.02), Vector3(ex0 - 0.6, 2.0, bz - 0.07), Color(0.75, 0.82, 0.86), Basis.IDENTITY, 0.0)
	# schody do sklepa: skutečná šachta pod zemí (v zemi je díra, viz CELLAR), stupně
	# vedou od zahrady dolů ke sklepním dveřím u zdi, zábradlí jen po stranách
	var r := cellar_rect()
	var sx0 := r.position.x
	var sx1 := r.end.x
	var s1 := r.position.y        # horní konec u zahrady (vstup)
	var s0 := r.end.y             # dolní konec u zdi přístavby
	var depth := CELLAR_DEPTH
	var cx := (sx0 + sx1) * 0.5
	var wall_t := 0.16
	# boční stěny šachty (beton) s nízkou obrubou nad zemí
	for side: float in [sx0, sx1]:
		var inner := side + (wall_t * 0.5 if side == sx0 else -wall_t * 0.5)
		_b.add_box(Vector3(wall_t, depth + 0.32, s0 - s1), Vector3(inner, (0.32 - depth) * 0.5, (s0 + s1) * 0.5), concrete)
		_col_box(Vector3(wall_t, depth + 1.2, s0 - s1), Transform3D(Basis.IDENTITY, Vector3(inner, (1.2 - depth) * 0.5, (s0 + s1) * 0.5)))
	# stěna u domu se sklepními dveřmi
	_b.add_box(Vector3(sx1 - sx0, depth + 0.32, wall_t), Vector3(cx, (0.32 - depth) * 0.5, s0 - wall_t * 0.5), concrete.darkened(0.08))
	_b.add_box(Vector3(0.8, 1.85, 0.05), Vector3(cx, -depth + 0.95, s0 - wall_t - 0.02), Color(0.32, 0.2, 0.13))
	_b.add_box(Vector3(0.08, 0.03, 0.04), Vector3(cx + 0.28, -depth + 0.95, s0 - wall_t - 0.06), Color(0.8, 0.68, 0.35), Basis.IDENTITY, 0.0)
	# podesta dole a stupně nahoru k zahradě
	var land := 0.9
	var w := sx1 - sx0 - wall_t * 2.0
	_b.add_box(Vector3(w, 0.2, land), Vector3(cx, -depth - 0.1, s0 - wall_t - land * 0.5), concrete.darkened(0.2))
	_col_box(Vector3(w, 0.2, land), Transform3D(Basis.IDENTITY, Vector3(cx, -depth - 0.1, s0 - wall_t - land * 0.5)))
	var steps := 8
	var run := (s0 - wall_t - land - s1) / steps
	var rise := depth / (steps + 1)
	for k in steps:
		# k = 0 nahoře u vstupu, podesta je o stupeň níž než poslední
		var top := -rise * (k + 1)
		var z := s1 + (k + 0.5) * run
		var col := concrete.darkened(0.05 + 0.25 * float(k) / steps)
		_b.add_box(Vector3(w, top + depth, run), Vector3(cx, (top - depth) * 0.5, z), col)
		_b.add_box(Vector3(w, 0.03, 0.05), Vector3(cx, top + 0.005, z - run * 0.5 + 0.025), col.lightened(0.15), Basis.IDENTITY, 0.0)
		_col_box(Vector3(w, top + depth, run), Transform3D(Basis.IDENTITY, Vector3(cx, (top - depth) * 0.5, z)))
	# světlo nad sklepními dveřmi (v noci)
	_bulbs.add_box(Vector3(0.12, 0.16, 0.08), Vector3(cx, -depth + 2.05, s0 - wall_t - 0.05), Color(1.0, 0.88, 0.6), Basis.IDENTITY, 0.0)
	# černé zábradlí po obou stranách, vstup od zahrady volný
	for side: float in [sx0, sx1]:
		var rx := side + (0.05 if side == sx0 else -0.05)
		_bar(_b, Vector3(rx, 0.32, s1 + 0.08), Vector3(rx, 1.2, s1 + 0.08), 0.035, black)
		_bar(_b, Vector3(rx, 0.32, s0 - 0.1), Vector3(rx, 1.2, s0 - 0.1), 0.035, black)
		_bar(_b, Vector3(rx, 1.2, s1 + 0.08), Vector3(rx, 1.2, s0 - 0.1), 0.035, black)
		var n := 8
		for i in n:
			var z := lerpf(s1 + 0.35, s0 - 0.35, float(i) / (n - 1))
			_b.add_box(Vector3(0.02, 0.88, 0.02), Vector3(rx, 0.76, z), black, Basis.IDENTITY, 0.0)
		# zábradlí dolů podél schodů (uvnitř šachty)
		var ix := side + (wall_t + 0.04 if side == sx0 else -wall_t - 0.04)
		_bar(_b, Vector3(ix, 0.85, s1 + 0.1), Vector3(ix, -depth + 0.9, s0 - wall_t - land + 0.1), 0.025, black)
	# popelnice u zdi
	for k in 3:
		var tp := Vector3(-0.2 - k * 0.72 + 2.6, 0, fz - 0.45)
		_b.add("cyl10", Transform3D(Basis.from_scale(Vector3(0.58, 0.95, 0.58)), tp + Vector3(0, 0.48, 0)), Color(0.14, 0.15, 0.16), 0.03)
		_b.add("cyl10", Transform3D(Basis.from_scale(Vector3(0.64, 0.08, 0.64)), tp + Vector3(0, 0.99, 0)), Color(0.2, 0.21, 0.22), 0.0)
	# keře u zdi
	for p: Vector3 in [Vector3(-6.8, 0, fz - 0.6), Vector3(0.75, 0, fz - 0.5), Vector3(ex0 - 1.6, 0, bz - 0.7)]:
		_b.add("sphere", Transform3D(Basis.from_scale(Vector3(1.0, 1.3, 0.9)), p + Vector3(0, 0.6, 0)), Color(0.2, 0.36, 0.22), 0.08)
	# cestička ze zahrady k zadním dveřím
	_strip(_b, dx - 0.6, fz - 1.0, dx + 0.6, fz - 6.0, 0.02, Color(0.62, 0.64, 0.68))
	_treehouse(Vector3(6.5, 0, bz - 9.0))
	# plot kolem zadní zahrady (bílý laťkový, branka vlevo k příjezdu)
	var yard_z := bz - 16.0
	Props.picket_fence(_b, _static, Vector3(-12.6, 0, yard_z), Vector3(12.6, 0, yard_z), white)
	Props.picket_fence(_b, _static, Vector3(12.6, 0, bz + 0.5), Vector3(12.6, 0, yard_z), white)
	Props.picket_fence(_b, _static, Vector3(-12.6, 0, yard_z), Vector3(-12.6, 0, bz - 3.0), white, 2.0, 1.4)
	# houpačka
	var sw := Vector3(-1.0, 0, bz - 12.5)
	for sx: float in [-1.2, 1.2]:
		for dz: float in [-0.7, 0.7]:
			_bar(_b, sw + Vector3(sx, 0, dz), sw + Vector3(sx * 0.9, 2.3, 0), 0.06, Color(0.55, 0.25, 0.2))
	_bar(_b, sw + Vector3(-1.1, 2.3, 0), sw + Vector3(1.1, 2.3, 0), 0.07, Color(0.55, 0.25, 0.2))
	for sx: float in [-0.5, 0.5]:
		for rx: float in [-0.2, 0.2]:
			_b.add_box(Vector3(0.02, 1.75, 0.02), sw + Vector3(sx + rx, 1.42, 0), Color(0.3, 0.3, 0.3), Basis.IDENTITY, 0.0)
		_b.add_box(Vector3(0.5, 0.05, 0.22), sw + Vector3(sx, 0.55, 0), wood)
	# zahradní kůlna
	var sh := Vector3(-8.5, 0, bz - 12.5)
	_b.add_box(Vector3(2.6, 2.2, 2.2), sh + Vector3(0, 1.1, 0), Color(0.42, 0.52, 0.42))
	_b.add_box(Vector3(0.9, 1.8, 0.05), sh + Vector3(0, 0.95, 1.11), white)
	_hip_roof(sh, 2.6, 2.2, 2.2, 0.9, 0.2)
	_col_box(Vector3(2.6, 2.2, 2.2), Transform3D(Basis.IDENTITY, sh + Vector3(0, 1.1, 0)))
	# sněhulák s mrkví a šálou
	var sn := Vector3(-8.5, 0, bz - 7.5)
	for k in 3:
		var rr: float = [0.55, 0.42, 0.3][k]
		var yy: float = [0.5, 1.2, 1.75][k]
		_b.add("sphere", Transform3D(Basis.from_scale(Vector3.ONE * rr * 2.0), sn + Vector3(0, yy, 0)), Color(0.97, 0.98, 1.0), 0.02)
	_b.add("cone7", Transform3D(Basis(Vector3.RIGHT, PI * 0.5) * Basis.from_scale(Vector3(0.08, 0.3, 0.08)), sn + Vector3(0, 1.75, 0.38)), Color(0.95, 0.5, 0.15), 0.0)
	_b.add("cyl10", Transform3D(Basis.from_scale(Vector3(0.62, 0.1, 0.62)), sn + Vector3(0, 1.48, 0)), XMAS_RED, 0.0)
	_b.add("cyl10", Transform3D(Basis.from_scale(Vector3(0.36, 0.3, 0.36)), sn + Vector3(0, 2.1, 0)), Color(0.12, 0.12, 0.13), 0.0)
	# stromy a keře na zahradě
	var t := []
	for p: Vector3 in [Vector3(-11.0, 0, bz - 4.5), Vector3(10.5, 0, bz - 14.0), Vector3(-5.0, 0, bz - 14.8)]:
		t.append(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * 1.1), p))
	Nature.multimesh(self, Nature.tree_mesh(2), t, true, [], 0)
	WorldMap.add_rect(Rect2(ORIGIN.x - 12.6, ORIGIN.z + yard_z, 25.2, bz - yard_z), Color(0.8, 0.85, 0.8), "Zahrada")


## Kuchyň v přístavbě: tmavé třešňové skříňky, pulty a ostrůvek se zeleno-černými
## kachličkami, zavěšené hrnce, červená konvice, šachovnicová dlažba, tapeta.
## Divák se dívá od zahrady (−z) směrem k domu (+z).
func _kitchen(x0: float, x1: float, zb: float, zf: float, h: float, kw0: float, kw1: float, ky0: float, ky1: float) -> void:
	var cab := Color(0.32, 0.12, 0.08)
	var tile_a := Color(0.08, 0.32, 0.2)
	var tile_b := Color(0.05, 0.06, 0.06)
	var fy := 0.3
	# podlaha – šachovnice
	var nx := int((x1 - x0) / 0.5)
	var nz := int((zb - zf) / 0.5)
	for i in nx:
		for j in nz:
			_i.add_box(Vector3(0.5, 0.04, 0.5), Vector3(x0 + 0.25 + i * 0.5, fy - 0.02, zf + 0.25 + j * 0.5), tile_b if (i + j) % 2 == 0 else Color(0.85, 0.82, 0.75), Basis.IDENTITY, 0.0)
	_i.add_box(Vector3(x1 - x0, 0.05, zb - zf), Vector3((x0 + x1) * 0.5, h - 0.05, (zb + zf) * 0.5), Color(0.95, 0.93, 0.88), Basis.IDENTITY, 0.0)
	# tapeta na stěnách (vzadu = stěna domu, boky)
	var paper := Color(0.9, 0.84, 0.74)
	_w.add_box(Vector3(x1 - x0, h - fy, 0.03), Vector3((x0 + x1) * 0.5, (h + fy) * 0.5, zb - 0.03), paper, Basis.IDENTITY, 0.0)
	for sx: float in [x0 + 0.02, x1 - 0.02]:
		_w.add_box(Vector3(0.03, h - fy, zb - zf), Vector3(sx, (h + fy) * 0.5, (zb + zf) * 0.5), paper, Basis.IDENTITY, 0.0)
	# přední stěna jen kolem okna (jinak by tapeta zakryla výhled dovnitř)
	_w.add_box(Vector3(kw0 - x0, h - fy, 0.03), Vector3((x0 + kw0) * 0.5, (h + fy) * 0.5, zf + 0.02), paper, Basis.IDENTITY, 0.0)
	_w.add_box(Vector3(x1 - kw1, h - fy, 0.03), Vector3((x1 + kw1) * 0.5, (h + fy) * 0.5, zf + 0.02), paper, Basis.IDENTITY, 0.0)
	# linka podél zadní stěny: spodní skříňky, kachlíkový pult, horní skříňky
	var lz := zb - 0.32
	_i.add_box(Vector3(x1 - x0 - 0.1, 0.86, 0.6), Vector3((x0 + x1) * 0.5, fy + 0.43, lz), cab, Basis.IDENTITY, 0.0)
	var nt := int((x1 - x0 - 0.1) / 0.15)
	for i in nt:
		for j in 4:
			_i.add_box(Vector3(0.145, 0.03, 0.145), Vector3(x0 + 0.12 + i * 0.15, fy + 0.875, lz - 0.23 + j * 0.15), tile_a if (i + j) % 2 == 0 else tile_b, Basis.IDENTITY, 0.0)
	for i in int((x1 - x0) / 0.6):
		var dx := x0 + 0.35 + i * 0.6
		_i.add_box(Vector3(0.52, 0.7, 0.02), Vector3(dx, fy + 0.42, lz - 0.31), cab.lightened(0.08), Basis.IDENTITY, 0.0)
		_i.add_box(Vector3(0.52, 0.7, 0.35), Vector3(dx, fy + 1.95, zb - 0.18), cab, Basis.IDENTITY, 0.0)
		_i.add_box(Vector3(0.44, 0.6, 0.02), Vector3(dx, fy + 1.95, zb - 0.36), cab.lightened(0.1), Basis.IDENTITY, 0.0)
		_i.add_box(Vector3(0.03, 0.1, 0.03), Vector3(dx + 0.2, fy + 0.65, lz - 0.33), Color(0.85, 0.72, 0.35), Basis.IDENTITY, 0.0)
	# kachlíky za linkou (obklad)
	for i in nt:
		for j in 3:
			_i.add_box(Vector3(0.145, 0.145, 0.02), Vector3(x0 + 0.12 + i * 0.15, fy + 1.0 + j * 0.15, zb - 0.05), tile_a if (i + j) % 2 == 1 else Color(0.92, 0.9, 0.84), Basis.IDENTITY, 0.0)
	# sporák s červenou konvicí, lednice
	var sx := (x0 + x1) * 0.5 + 0.4
	_i.add_box(Vector3(0.7, 0.04, 0.55), Vector3(sx, fy + 0.9, lz), Color(0.12, 0.12, 0.13), Basis.IDENTITY, 0.0)
	_i.add("sphere", Transform3D(Basis.from_scale(Vector3(0.25, 0.22, 0.25)), Vector3(sx - 0.15, fy + 1.03, lz)), Color(0.85, 0.08, 0.08), 0.0)
	_i.add_box(Vector3(0.75, 1.9, 0.65), Vector3(x1 - 0.45, fy + 0.95, zb - 0.35), Color(0.18, 0.18, 0.2), Basis.IDENTITY, 0.0)
	# ostrůvek s kachlíkovou deskou a barovými stoličkami
	var ic := Vector3(kw0 + (kw1 - kw0) * 0.5, fy, (zb + zf) * 0.5 - 0.2)
	_i.add_box(Vector3(1.8, 0.86, 0.8), ic + Vector3(0, 0.43, 0), cab, Basis.IDENTITY, 0.0)
	for i in 12:
		for j in 5:
			_i.add_box(Vector3(0.145, 0.03, 0.155), ic + Vector3(-0.83 + i * 0.15, 0.875, -0.32 + j * 0.16), tile_a if (i + j) % 2 == 0 else tile_b, Basis.IDENTITY, 0.0)
	for k in 3:
		var sp := ic + Vector3(-0.6 + k * 0.6, 0, -0.75)
		_i.add("cyl10", Transform3D(Basis.from_scale(Vector3(0.34, 0.06, 0.34)), sp + Vector3(0, 0.7, 0)), Color(0.75, 0.55, 0.32), 0.0)
		for a: float in [0.6, 2.2, 3.8, 5.4]:
			_i.add_box(Vector3(0.03, 0.7, 0.03), sp + Vector3(cos(a) * 0.12, 0.35, sin(a) * 0.12), Color(0.6, 0.42, 0.25), Basis.IDENTITY, 0.0)
	# zavěšený rošt s hrnci nad ostrůvkem
	var ry := h - 0.75
	_i.add_box(Vector3(1.6, 0.04, 0.6), ic + Vector3(0, ry - fy, 0), Color(0.12, 0.12, 0.13), Basis.IDENTITY, 0.0)
	for sxx: float in [-0.7, 0.7]:
		_i.add_box(Vector3(0.02, 0.65, 0.02), ic + Vector3(sxx, ry - fy + 0.33, 0), Color(0.12, 0.12, 0.13), Basis.IDENTITY, 0.0)
	for k in 5:
		var pp := ic + Vector3(-0.6 + k * 0.3, ry - fy - 0.3, (k % 2) * 0.2 - 0.1)
		_i.add("cyl10", Transform3D(Basis.from_scale(Vector3(0.26, 0.16, 0.26)), pp), Color(0.78, 0.12, 0.12) if k % 2 == 0 else Color(0.2, 0.2, 0.22), 0.0)
		_i.add_box(Vector3(0.015, 0.22, 0.015), pp + Vector3(0, 0.18, 0), Color(0.2, 0.2, 0.2), Basis.IDENTITY, 0.0)
	# červené záclonky na kuchyňském okně (zevnitř)
	var zc := zf + 0.06
	for s2: float in [-1.0, 1.0]:
		var cx := (kw0 if s2 < 0 else kw1) - s2 * 0.18
		_i.add_box(Vector3(0.42, ky1 - ky0 + 0.15, 0.04), Vector3(cx, (ky0 + ky1) * 0.5, zc), Color(0.9, 0.1, 0.12), Basis.IDENTITY, 0.0)
	_i.add_box(Vector3(kw1 - kw0 + 0.2, 0.28, 0.04), Vector3((kw0 + kw1) * 0.5, ky1 - 0.05, zc), Color(0.9, 0.1, 0.12), Basis.IDENTITY, 0.0)
	# vánoční hvězda na pultu a světlo
	_poinsettia(Vector3(x0 + 0.7, fy + 0.9, lz))
	var ol := OmniLight3D.new()
	ol.position = Vector3(ic.x, h - 0.5, ic.z)
	ol.light_color = Color(1.0, 0.85, 0.65)
	ol.omni_range = 5.0
	ol.visible = false
	add_child(ol)
	_room_lights.append(ol)
	# kuchyň je uzavřená přístavba bez dalších oken – i ve dne slabě svítí, ať je vidět
	var day := OmniLight3D.new()
	day.position = Vector3(ic.x, h - 0.4, zf + 0.6)
	day.light_color = Color(1.0, 0.92, 0.8)
	day.light_energy = 0.7
	day.omni_range = 5.5
	day.shadow_enabled = false
	add_child(day)
	_i.add("sphere", Transform3D(Basis.from_scale(Vector3(0.35, 0.2, 0.35)), Vector3(ic.x, h - 0.15, ic.z)), Color(0.97, 0.95, 0.88), 0.0)


## Velký strom s domkem v koruně: plošina, dřevěný domek se střechou a okénkem,
## příčky na kmeni jako žebřík.
func _treehouse(p: Vector3) -> void:
	var wood := Color(0.55, 0.38, 0.24)
	var bark := Color(0.38, 0.27, 0.18)
	var leaf := Color(0.25, 0.42, 0.24)
	var ph := 3.6
	# kmen a větve
	_b.add("cyl10", Transform3D(Basis.from_scale(Vector3(0.9, 7.5, 0.9)), p + Vector3(0, 3.75, 0)), bark, 0.04)
	for a: float in [0.4, 2.2, 4.0, 5.4]:
		var d := Vector3(cos(a), 0, sin(a))
		_bar(_b, p + Vector3(0, 5.0, 0), p + d * 2.4 + Vector3(0, 7.2, 0), 0.22, bark)
	var cs := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = 0.5
	cyl.height = 6.0
	cs.shape = cyl
	cs.position = p + Vector3(0, 3.0, 0)
	_static.add_child(cs)
	# koruna (nad domkem, ať je domek vidět)
	for k in 6:
		var a := k * TAU / 6.0
		_b.add("sphere", Transform3D(Basis.from_scale(Vector3(3.2, 2.4, 3.2)), p + Vector3(cos(a) * 1.9, 8.0 + (k % 2) * 0.6, sin(a) * 1.9)), leaf.lightened(0.04 * (k % 3)), 0.1)
	_b.add("sphere", Transform3D(Basis.from_scale(Vector3(4.0, 2.8, 4.0)), p + Vector3(0, 9.2, 0)), leaf, 0.1)
	# plošina na trámech
	_b.add_box(Vector3(3.4, 0.14, 3.0), p + Vector3(0, ph, 0), wood)
	for sx: float in [-1.5, 1.5]:
		_bar(_b, p + Vector3(sx * 0.3, ph - 1.4, 0), p + Vector3(sx, ph - 0.05, 0), 0.1, wood.darkened(0.15))
	# zábradlí plošiny
	for e: Array in [[Vector3(-1.7, 0, 1.5), Vector3(1.7, 0, 1.5)], [Vector3(-1.7, 0, -1.5), Vector3(-1.7, 0, 1.5)], [Vector3(1.7, 0, -1.5), Vector3(1.7, 0, 1.5)]]:
		var a: Vector3 = e[0]
		var c: Vector3 = e[1]
		_bar(_b, p + a + Vector3(0, ph + 0.75, 0), p + c + Vector3(0, ph + 0.75, 0), 0.05, wood)
		for i in 7:
			var q := a.lerp(c, i / 6.0)
			_b.add_box(Vector3(0.05, 0.75, 0.05), p + q + Vector3(0, ph + 0.38, 0), wood, Basis.IDENTITY, 0.0)
	# domek
	var hc := p + Vector3(0.2, ph, -0.3)
	_b.add_box(Vector3(2.2, 1.7, 1.9), hc + Vector3(0, 0.92, 0), Color(0.62, 0.45, 0.3))
	for k in 6:
		_b.add_box(Vector3(2.22, 0.02, 1.92), hc + Vector3(0, 0.2 + k * 0.28, 0), Color(0.5, 0.35, 0.22), Basis.IDENTITY, 0.0)
	# sedlová střecha
	var rh := 0.9
	for sz: float in [-1.0, 1.0]:
		var basis := Basis(Vector3.RIGHT, sz * atan2(rh, 0.95))
		_b.add_box(Vector3(2.5, 0.08, 1.55), hc + Vector3(0, 1.77 + rh * 0.5 + 0.04, sz * 0.5), Color(0.32, 0.22, 0.16), basis)
	for sx: float in [-1.0, 1.0]:
		_b.add_tri(hc + Vector3(sx * 1.1, 1.77, -0.95), hc + Vector3(sx * 1.1, 1.77, 0.95), hc + Vector3(sx * 1.1, 1.77 + rh, 0), Color(0.62, 0.45, 0.3), Vector3(sx, 0, 0))
	# dveře a okénko
	_b.add_box(Vector3(0.6, 1.1, 0.04), hc + Vector3(-0.5, 0.62, 0.96), Color(0.3, 0.2, 0.14))
	_b.add_box(Vector3(0.5, 0.45, 0.04), hc + Vector3(0.5, 1.05, 0.96), Color(0.12, 0.14, 0.16))
	_b.add_box(Vector3(0.04, 0.45, 0.05), hc + Vector3(0.5, 1.05, 0.97), wood, Basis.IDENTITY, 0.0)
	_b.add_box(Vector3(0.5, 0.04, 0.05), hc + Vector3(0.5, 1.05, 0.97), wood, Basis.IDENTITY, 0.0)
	# příčky na kmeni (žebřík)
	for k in 9:
		_b.add_box(Vector3(0.5, 0.06, 0.08), p + Vector3(0, 0.4 + k * 0.38, 0.48), wood.lightened(0.1))
	# vánoční světýlka kolem zábradlí
	for i in 18:
		var t := i / 17.0
		var q := Vector3(-1.7, 0, 1.5).lerp(Vector3(1.7, 0, 1.5), t)
		var col: Color = [Color(1.0, 0.3, 0.25), Color(1.0, 0.85, 0.3), Color(0.3, 0.8, 0.4), Color(0.35, 0.55, 1.0)][i % 4]
		_bulbs.add("sphere", Transform3D(Basis.from_scale(Vector3.ONE * 0.07), p + q + Vector3(0, ph + 0.72 - sin(t * PI) * 0.12, 0.03)), col, 0.0)


func _neighbours() -> void:
	var defs := [
		[Vector3(-36, 0, -22), 0.0, Color(0.92, 0.9, 0.84), Color(0.3, 0.32, 0.36), 11.0],
		[Vector3(36, 0, -22), 0.0, Color(0.78, 0.82, 0.86), Color(0.35, 0.3, 0.28), 12.0],
		[Vector3(-28, 0, 20), PI, Color(0.95, 0.88, 0.75), Color(0.45, 0.25, 0.2), 10.0],
		[Vector3(2, 0, 21), PI, Color(0.62, 0.3, 0.25), Color(0.3, 0.32, 0.35), 13.0],
		[Vector3(32, 0, 20), PI, Color(0.88, 0.9, 0.88), Color(0.3, 0.38, 0.32), 10.5],
	]
	for i in defs.size():
		var d: Array = defs[i]
		var w: float = d[4]
		var ops := []
		for u: float in [-w * 0.32, w * 0.32]:
			ops.append({"side": "front", "u": u, "width": 1.3, "height": 1.4, "sill": 0.9, "shutters": true, "shutter_color": Color(0.2, 0.25, 0.3)})
			ops.append({"side": "front", "u": u, "width": 1.2, "height": 1.3, "sill": STOREY + 0.8, "shutters": true, "shutter_color": Color(0.2, 0.25, 0.3)})
		ops.append({"side": "front", "type": "door", "u": 0.0, "width": 1.1, "height": 2.2, "sill": 0.0, "color": [XMAS_RED, Color(0.15, 0.3, 0.2), Color(0.2, 0.25, 0.4)][i % 3]})
		ops.append({"side": "front", "u": 0.0, "width": 1.0, "height": 1.2, "sill": STOREY + 0.85})
		HouseBuilder.build(self, {
			"name": "Soused%d" % i, "position": d[0], "rotation_y": d[1], "width": w, "depth": 9.0,
			"found_h": 0.4, "wall_h": STOREY * 2.0, "roof_h": 3.0, "seed": 2440 + i,
			"wall_color": d[2], "roof_color": d[3], "trim_color": TRIM, "openings": ops,
		})
		WorldMap.add_rect(Rect2(ORIGIN.x + (d[0] as Vector3).x - w * 0.5, ORIGIN.z + (d[0] as Vector3).z - 4.5, w, 9.0), Color(0.75, 0.7, 0.62))


func _trees() -> void:
	# dva velké duby před vilou (jako na fotkách) a stromy kolem
	var oaks := [Vector3(-13.5, 0, -10.5), Vector3(15.0, 0, -12.0), Vector3(-24.0, 0, -30.0), Vector3(22.0, 0, -32.0),
		Vector3(-46, 0, -10), Vector3(48, 0, -11), Vector3(-14, 0, 12), Vector3(18, 0, 12)]
	var xf := []
	for p: Vector3 in oaks:
		xf.append(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * _rng.randf_range(1.6, 2.1)), p))
		var cs := CollisionShape3D.new()
		var cyl := CylinderShape3D.new()
		cyl.radius = 0.45
		cyl.height = 4.0
		cs.shape = cyl
		cs.position = p + Vector3(0, 2.0, 0)
		_static.add_child(cs)
	Nature.multimesh(self, Nature.tree_mesh(0), xf, true, [], 0)
	var firs := []
	for p: Vector3 in [Vector3(-11.5, 0, -16.5), Vector3(11.8, 0, -16.5), Vector3(-30, 0, -14), Vector3(30, 0, -15)]:
		firs.append(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * 0.9), p))
	Nature.multimesh(self, Nature.tree_mesh(2), firs, true, [], 0)
	var grass := []
	for i in 1200:
		var p := Vector2(_rng.randf_range(-70, 70), _rng.randf_range(-45, 40))
		if absf(p.y) < 7.0 or (absf(p.x) < 14.0 and p.y < -12.0 and p.y > -30.0) or cellar_rect().grow(0.3).has_point(p):
			continue
		grass.append(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * _rng.randf_range(0.6, 1.0)), Vector3(p.x, 0, p.y)))
	Nature.multimesh(self, Nature.grass_mesh(), grass, false).material_override = Nature.grass_mat()


func _hills() -> void:
	var b := MeshBuilder.new(2499)
	var greens := [Color(0.38, 0.58, 0.32), Color(0.32, 0.52, 0.3), Color(0.45, 0.62, 0.35)]
	for k in 24:
		var a := k * TAU / 24.0
		var dist := _rng.randf_range(170.0, 230.0)
		var p := Vector3(cos(a) * dist * 1.2, -6.0, sin(a) * dist)
		var s := Vector3(_rng.randf_range(80, 130), _rng.randf_range(25, 55), _rng.randf_range(60, 100))
		b.add("sphere_hi", Transform3D(Basis(Vector3.UP, a).scaled(s), p), greens[k % greens.size()], 0.06)
	var mi := b.to_instance(self, "Hills", false)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _bounds() -> void:
	for d in [[Vector3(0, 5, -60), Vector3(180, 10, 2)], [Vector3(0, 5, 45), Vector3(180, 10, 2)], [Vector3(-85, 5, 0), Vector3(2, 10, 110)], [Vector3(85, 5, 0), Vector3(2, 10, 110)]]:
		_col_box(d[1], Transform3D(Basis.IDENTITY, d[0]))
