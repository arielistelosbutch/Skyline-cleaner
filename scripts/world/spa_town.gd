class_name SpaTown
extends Node3D
## Etapa 11 – Lázně Vřesná: lázeňské městečko s novými druhy zakázek.
## Jezdí se sem autobusem z návsi (od úrovně 6) nebo firemní dodávkou.
##  * cukrárna Šlehačka – výlohy, po umytí je majitelka nazdobí na Vánoce
##  * Lázeňský dům – solární panely a střešní světlíky (myje se ze střechy)
##  * kostel sv. Vavřince – vitráže, smí se na ně jen hadrem
##  * palmový skleník v lázeňské zahradě
##  * Mořský svět – akvária, myje se zevnitř pavilonu
## Lokální souřadnice: ulice podél X v z = 0, sever (budovy u zastávky) = -Z.

const ORIGIN := Vector3(2000, 0, -2400)
const AREA_ID := "vresna"
const AREA_NAME := "Oblast V – Lázně Vřesná"
const UNLOCK_LEVEL := 6
const ARRIVE := Vector3(-30.0, 0.0, -5.3)
const ARRIVE_YAW := -PI * 0.5
const LADDER_SPOT := Vector3(-24.0, 0.0, -11.0)
const VAN_SPOT := Vector3(-20.0, 0.0, -3.0)

const C_CAFE := "lz_cukrarna"
const C_ROOF := "lz_strecha"
const C_CHURCH := "lz_kostel"
const C_PALM := "lz_sklenik"
const C_AQUA := "lz_akvarium"

const CAFE := Vector3(-13.0, 0, -11.6)
const CAFE_W := 10.0
const CAFE_D := 8.0
const SPA := Vector3(26.0, 0, -15.0)
const SPA_W := 20.0
const SPA_D := 13.0
const SPA_H := 7.2
const ROOF_Y := 7.45
const CHURCH := Vector3(28.0, 0, 23.0)
const PALM := Vector3(-22.0, 0, 14.5)
const PALM_W := 18.0
const PALM_D := 10.0
const AQUA := Vector3(-58.0, 0, -14.5)
const AQUA_W := 16.0
const AQUA_D := 14.0

const SPA_YELLOW := Color(0.93, 0.83, 0.55)
const TRIM := Color(0.97, 0.96, 0.92)
const PLASTER := Color(0.95, 0.92, 0.84)
const STONE := Color(0.72, 0.68, 0.6)
const LEAD := Color(0.05, 0.05, 0.06)
const XMAS_RED := Color(0.75, 0.1, 0.12)
const XMAS_GREEN := Color(0.12, 0.38, 0.2)

static var _stained_mat: ShaderMaterial
static var _tint_mat: StandardMaterial3D
static var _jelly_mat: StandardMaterial3D

var _static: StaticBody3D
var _b: MeshBuilder       # exteriér (vc_snow – v zimě sníh)
var _i: MeshBuilder       # interiéry, akvária (vc)
var _bulbs: MeshBuilder   # svítící žárovky
var _sg: MeshBuilder      # vitráže
var _gl: MeshBuilder      # lesklé: solární články, kov
var _rng := RandomNumberGenerator.new()
var _exclude: Array[Rect2] = []
var window_ids: Array[String] = []
var _lights: Array[OmniLight3D] = []      # světla interiérů (v noci a jen nablízku)
var _tank_lights: Array[OmniLight3D] = [] # akvária svítí pořád (jen nablízku)
var _fish: Array[Dictionary] = []
var _bubbles: Array[CPUParticles3D] = []
var cafe_xmas: Node3D
var _check_t := 0.0


static func stained_mat() -> ShaderMaterial:
	if _stained_mat == null:
		_stained_mat = ShaderMaterial.new()
		_stained_mat.shader = preload("res://shaders/stained_glass.gdshader")
	return _stained_mat


static func tint_mat() -> StandardMaterial3D:
	if _tint_mat == null:
		_tint_mat = StandardMaterial3D.new()
		_tint_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_tint_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_tint_mat.albedo_color = Color(0.2, 0.55, 0.75, 0.16)
		_tint_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return _tint_mat


static func jelly_mat() -> StandardMaterial3D:
	if _jelly_mat == null:
		_jelly_mat = StandardMaterial3D.new()
		_jelly_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_jelly_mat.vertex_color_use_as_albedo = true
		_jelly_mat.albedo_color = Color(1, 1, 1, 0.72)
		_jelly_mat.emission_enabled = true
		_jelly_mat.emission = Color(1.0, 0.55, 0.8)
		_jelly_mat.emission_energy_multiplier = 0.9
		_jelly_mat.roughness = 0.2
	return _jelly_mat


static func gpos(local: Vector3) -> Vector3:
	return ORIGIN + local


func _ready() -> void:
	add_to_group("spa_town")
	_rng.seed = 1107
	position = ORIGIN
	_static = StaticBody3D.new()
	_static.name = "StaticCollision"
	add_child(_static)
	_b = MeshBuilder.new(1101)
	_i = MeshBuilder.new(1102)
	_bulbs = MeshBuilder.new(1103)
	_sg = MeshBuilder.new(1104)
	_gl = MeshBuilder.new(1105)
	WorldMap.add_area(AREA_ID, AREA_NAME, Rect2(ORIGIN.x - 90, ORIGIN.z - 60, 180, 110))
	_ground()
	_street()
	_cafe()
	_spa_house()
	_church()
	_palm_house()
	_aquarium()
	_colonnade()
	_park()
	_trees()
	_hills()
	_bounds()
	var mi := MeshInstance3D.new()
	mi.name = "Town"
	mi.mesh = _b.commit(Mats.vc_snow())
	add_child(mi)
	var ii := MeshInstance3D.new()
	ii.name = "Interiors"
	ii.mesh = _i.commit(Mats.vc())
	ii.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ii)
	var bi := MeshInstance3D.new()
	bi.name = "Bulbs"
	bi.mesh = _bulbs.commit(XmasStreet.bulb_mat())
	bi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(bi)
	var si := MeshInstance3D.new()
	si.name = "StainedGlass"
	si.mesh = _sg.commit(stained_mat())
	si.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(si)
	var gi := MeshInstance3D.new()
	gi.name = "Glossy"
	gi.mesh = _gl.commit(Mats.vc_glossy())
	add_child(gi)
	for pair: Array in [[C_CAFE, CAFE + Vector3(0, 0, CAFE_D * 0.5 + 2.0)], [C_ROOF, SPA + Vector3(0, 0, SPA_D * 0.5 + 2.0)],
			[C_CHURCH, CHURCH + Vector3(0, 0, -13.0)], [C_PALM, PALM + Vector3(0, 0, -PALM_D * 0.5 - 2.0)], [C_AQUA, AQUA + Vector3(0, 0, AQUA_D * 0.5 + 2.0)]]:
		var c := ContractManager.get_contract(pair[0])
		if c:
			var p: Vector3 = pair[1]
			c.map_position = Vector2(ORIGIN.x + p.x, ORIGIN.z + p.z)
	WorldMap.add_marker("bus_lz", Vector2(ORIGIN.x + ARRIVE.x, ORIGIN.z - 8.0), "Autobus – Lipová Lhota", Color(0.95, 0.8, 0.2))
	Events.contract_completed.connect(_on_contract_completed)
	_update_cafe_xmas(false)


func _process(delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var cp := cam.global_position - ORIGIN
	var here := absf(cp.x) < 140.0 and absf(cp.z) < 120.0
	var night := 0.0
	var atmo = get_parent().get("atmosphere") if get_parent() else null
	if atmo:
		night = float(atmo.night)
	stained_mat().set_shader_parameter("glow", lerpf(0.38, 1.5, night))
	for l in _lights:
		l.visible = here and night > 0.05
		l.light_energy = float(l.get_meta("energy", 1.0)) * night
	var near_aqua := here and cp.distance_to(AQUA) < 40.0
	for l in _tank_lights:
		l.visible = near_aqua
	for p in _bubbles:
		p.emitting = near_aqua
	if near_aqua:
		_swim(Time.get_ticks_msec() * 0.001)
	_check_t -= delta
	if _check_t <= 0.0:
		_check_t = 0.5
		_update_cafe_xmas(true)


# ------------------------------------------------------------------ pomocné

func _col_box(size: Vector3, xf: Transform3D) -> void:
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	cs.transform = xf
	_static.add_child(cs)


func _box(b: MeshBuilder, size: Vector3, pos: Vector3, color: Color, basis: Basis = Basis.IDENTITY, collide: bool = false, jitter: float = 0.0) -> void:
	b.add_box(size, pos, color, basis, jitter)
	if collide:
		_col_box(size, Transform3D(basis, pos))


func _strip(b: MeshBuilder, x0: float, z0: float, x1: float, z1: float, y: float, color: Color, thick: float = 0.04) -> void:
	b.add_box(Vector3(absf(x1 - x0), thick, absf(z1 - z0)), Vector3((x0 + x1) * 0.5, y - thick * 0.5, (z0 + z1) * 0.5), color, Basis.IDENTITY, 0.0)


func _quad(b: MeshBuilder, p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, color: Color, hint: Vector3) -> void:
	b.add_tri(p0, p1, p2, color, hint)
	b.add_tri(p0, p2, p3, color, hint)


## Rámec zdi: x podél zdi, y nahoru, +z ven (vnější líc v z = 0).
func _frame(origin: Vector3, yaw: float) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, yaw), origin)


## Zeď s otvory. holes: [[u0, u1, v0, v1], ...] v souřadnicích rámce.
func _wall(b: MeshBuilder, xf: Transform3D, length: float, height: float, holes: Array, color: Color, thick: float = 0.25, collide: bool = true, v_base: float = 0.0) -> void:
	var us: Array = [-length * 0.5, length * 0.5]
	for h in holes:
		us.append(float(h[0]))
		us.append(float(h[1]))
	us.sort()
	var uu: Array[float] = []
	for u in us:
		if uu.is_empty() or float(u) - uu[-1] > 0.001:
			uu.append(float(u))
	for i in uu.size() - 1:
		var a := uu[i]
		var c := uu[i + 1]
		if a < -length * 0.5 - 0.001 or c > length * 0.5 + 0.001:
			continue
		var mid := (a + c) * 0.5
		var cuts := []
		for h in holes:
			if mid > float(h[0]) and mid < float(h[1]):
				cuts.append([float(h[2]), float(h[3])])
		cuts.sort_custom(func(p, q): return p[0] < q[0])
		var v := v_base
		for ct in cuts:
			if ct[0] > v + 0.001:
				_wpiece(b, xf, a, c, v, ct[0], color, thick, collide)
			v = maxf(v, ct[1])
		if height > v + 0.001:
			_wpiece(b, xf, a, c, v, height, color, thick, collide)


func _wpiece(b: MeshBuilder, xf: Transform3D, u0: float, u1: float, v0: float, v1: float, color: Color, thick: float, collide: bool) -> void:
	var size := Vector3(u1 - u0, v1 - v0, thick)
	var p := xf * Vector3((u0 + u1) * 0.5, (v0 + v1) * 0.5, -thick * 0.5)
	b.add_box(size, p, color, xf.basis, 0.0)
	if collide:
		_col_box(size, Transform3D(xf.basis, p))


## Rám okna v otvoru (u0..u1, v0..v1) zdi o tloušťce thick.
func _window_frame(b: MeshBuilder, xf: Transform3D, u0: float, u1: float, v0: float, v1: float, color: Color, thick: float, sill: bool = true, fw: float = 0.07) -> void:
	var uc := (u0 + u1) * 0.5
	var vc := (v0 + v1) * 0.5
	var w := u1 - u0
	var h := v1 - v0
	var d := 0.12
	b.add_box(Vector3(w, fw, d), xf * Vector3(uc, v1 - fw * 0.5, -0.1), color, xf.basis, 0.0)
	b.add_box(Vector3(w, fw, d), xf * Vector3(uc, v0 + fw * 0.5, -0.1), color, xf.basis, 0.0)
	b.add_box(Vector3(fw, h - 2 * fw, d), xf * Vector3(u0 + fw * 0.5, vc, -0.1), color, xf.basis, 0.0)
	b.add_box(Vector3(fw, h - 2 * fw, d), xf * Vector3(u1 - fw * 0.5, vc, -0.1), color, xf.basis, 0.0)
	# ostění
	var rv := color.darkened(0.12)
	b.add_box(Vector3(0.02, h, thick), xf * Vector3(u0 + 0.01, vc, -thick * 0.5), rv, xf.basis, 0.0)
	b.add_box(Vector3(0.02, h, thick), xf * Vector3(u1 - 0.01, vc, -thick * 0.5), rv, xf.basis, 0.0)
	if sill and v0 > 0.05:
		b.add_box(Vector3(w + 0.14, 0.05, 0.18), xf * Vector3(uc, v0 - 0.02, 0.06), color.darkened(0.06), xf.basis, 0.0)


## Omyvatelné okno. xf = poloha středu skla (lokální +Z ven).
func _cw(id: String, size: Vector2, xf: Transform3D, profile: String, stand_y: float = 0.0, fragile: bool = false, dirt: float = 1.0) -> CleanableWindow:
	var cw := CleanableWindow.new()
	cw.name = "Window_" + id
	cw.window_id = id
	cw.glass_size = size
	cw.dirt_profile = profile
	cw.dirt_level = dirt
	cw.stand_y = stand_y
	cw.fragile = fragile
	cw.transform = xf
	add_child(cw)
	window_ids.append(id)
	return cw


## Dekorativní sklo s kolizí.
func _glass(size: Vector2, xf: Transform3D, collide: bool = true) -> void:
	var q := QuadMesh.new()
	q.size = size
	var gmi := MeshInstance3D.new()
	gmi.mesh = q
	gmi.material_override = Mats.glass_static()
	gmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	gmi.transform = xf
	add_child(gmi)
	if collide:
		_col_box(Vector3(size.x, size.y, 0.05), xf)


## Dekorativní okno se záclonou / pokojem za ním.
func _deco_window(b: MeshBuilder, xf: Transform3D, u0: float, u1: float, v0: float, v1: float, frame_c: Color, thick: float, room: Color = Color(0.45, 0.38, 0.32), curtain: Color = Color(0.96, 0.94, 0.88)) -> void:
	_window_frame(b, xf, u0, u1, v0, v1, frame_c, thick)
	var uc := (u0 + u1) * 0.5
	var vc := (v0 + v1) * 0.5
	var gw := u1 - u0 - 0.14
	var gh := v1 - v0 - 0.14
	_glass(Vector2(gw, gh), Transform3D(xf.basis, xf * Vector3(uc, vc, -0.08)))
	b.add_box(Vector3(gw + 0.1, gh + 0.1, 0.02), xf * Vector3(uc, vc, -thick - 0.25), room, xf.basis, 0.0)
	b.add_box(Vector3(gw * 0.27, gh, 0.03), xf * Vector3(u0 + 0.07 + gw * 0.135, vc, -0.16), curtain, xf.basis, 0.0)
	b.add_box(Vector3(gw * 0.27, gh, 0.03), xf * Vector3(u1 - 0.07 - gw * 0.135, vc, -0.16), curtain, xf.basis, 0.0)
	b.add_box(Vector3(gw + 0.1, 0.02, 0.3), xf * Vector3(uc, v0 + 0.02, -thick - 0.1), room.darkened(0.3), xf.basis, 0.0)


## Sedlová střecha: c = střed na úrovni okapu, span napříč hřebenem, length podél hřebene.
func _gable_roof(b: MeshBuilder, c: Vector3, span: float, length: float, rise: float, along_x: bool, roof_c: Color, gable_c: Color, ov: float = 0.4) -> void:
	var half := span * 0.5 + ov
	var slope := atan2(rise, span * 0.5)
	var slab := Vector3(length + ov * 2.0, 0.16, half / cos(slope) + 0.05)
	for e: float in [-1.0, 1.0]:
		var bas: Basis
		var off: Vector3
		if along_x:
			bas = Basis(Vector3.RIGHT, e * slope)
			off = Vector3(0, rise * 0.5 - ov * tan(slope) * 0.5, e * (span * 0.25 + ov * 0.5))
		else:
			bas = Basis(Vector3.UP, PI * 0.5) * Basis(Vector3.RIGHT, e * slope)
			off = Vector3(e * (span * 0.25 + ov * 0.5), rise * 0.5 - ov * tan(slope) * 0.5, 0)
		b.add_box(slab, c + off + Vector3(0, 0.08, 0), roof_c, bas, 0.02)
	# štíty
	for e: float in [-1.0, 1.0]:
		var p0: Vector3
		var p1: Vector3
		var p2: Vector3
		if along_x:
			p0 = c + Vector3(e * length * 0.5, 0, -span * 0.5)
			p1 = c + Vector3(e * length * 0.5, 0, span * 0.5)
			p2 = c + Vector3(e * length * 0.5, rise, 0)
			b.add_tri(p0, p1, p2, gable_c, Vector3(e, 0, 0))
		else:
			p0 = c + Vector3(-span * 0.5, 0, e * length * 0.5)
			p1 = c + Vector3(span * 0.5, 0, e * length * 0.5)
			p2 = c + Vector3(0, rise, e * length * 0.5)
			b.add_tri(p0, p1, p2, gable_c, Vector3(0, 0, e))


func _light(pos: Vector3, color: Color, energy: float, rng: float, always: bool = false) -> OmniLight3D:
	var o := OmniLight3D.new()
	o.position = pos
	o.light_color = color
	o.omni_range = rng
	o.light_energy = energy
	o.shadow_enabled = false
	o.set_meta("energy", energy)
	o.visible = false
	add_child(o)
	if always:
		_tank_lights.append(o)
	else:
		_lights.append(o)
	return o


func _label(text: String, pos: Vector3, yaw: float, size: int, color: Color, pixel: float = 0.005, outline: Color = Color(0, 0, 0, 0)) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font_size = size
	l.pixel_size = pixel
	l.modulate = color
	l.outline_size = 0 if outline.a <= 0.0 else 8
	l.outline_modulate = outline
	l.double_sided = false
	l.position = pos
	l.rotation.y = yaw
	add_child(l)
	return l


# ------------------------------------------------------------------ terén a ulice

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
	mi.material_override = mat
	add_child(mi)
	_col_box(Vector3(500, 2, 500), Transform3D(Basis.IDENTITY, Vector3(0, -1, 0)))


func _street() -> void:
	var b := _b
	var asphalt := Color(0.3, 0.31, 0.33)
	var walk := Color(0.76, 0.72, 0.64)
	var curb := Color(0.8, 0.79, 0.76)
	_strip(b, -90, -4, 90, 4, 0.03, asphalt)
	for x in range(-88, 88, 6):
		_strip(b, x, -0.07, x + 3.0, 0.07, 0.035, Color(0.95, 0.95, 0.92), 0.01)
	for s: float in [-1.0, 1.0]:
		_strip(b, -90, s * 4.0, 90, s * 4.2, 0.08, curb, 0.09)
		_strip(b, -88, s * 4.2, 88, s * 6.4, 0.07, walk, 0.07)
		# dlažba – příčné spáry
		for x in range(-88, 88, 2):
			_strip(b, x, s * 4.2, x + 0.04, s * 6.4, 0.072, walk.darkened(0.12), 0.004)
	_exclude.append(Rect2(-90, -6.6, 180, 13.2))
	var lamps := []
	for x in range(-80, 84, 22):
		Props.lamp_post(b, Vector3(x + 5.0, 0, -5.8), -PI * 0.5, lamps)
		if absf(x + 16.0 - PALM.x) > PALM_W * 0.5 + 1.5:
			Props.lamp_post(b, Vector3(x + 16.0, 0, 5.8), PI * 0.5, lamps)
	Props.lamp_lights(self, lamps)
	# zastávka autobusu
	var sx := ARRIVE.x - 3.0
	var shelter := Color(0.25, 0.3, 0.42)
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
	var tl := _label("Lipová Lhota", Vector3(sx + 3.0, 2.15, -6.9), 0.0, 22, Color(0.1, 0.1, 0.1), 0.006)
	Props.board_behind(tl, Color(0.96, 0.96, 0.94), Vector2(0.06, 0.03), 0.03)
	var stop := _label("Lázně Vřesná", Vector3(sx, 2.75, -7.0), 0.0, 36, Color(0.97, 0.95, 0.88), 0.004)
	Props.board_behind(stop, Color(0.2, 0.32, 0.5), Vector2(0.1, 0.05), 0.04, Color(0.85, 0.72, 0.35))
	Props.sign_post(self, Vector3(-40.0, 0, -6.8), 0.0, "Lázeňská třída", true, Color(0.2, 0.32, 0.5), Color(0.97, 0.95, 0.88), 2.2, 34)
	Props.sign_post(self, Vector3(-75.0, 0, 6.9), PI, "Lázně Vřesná\nvítají hosty", true, Color(0.93, 0.83, 0.55), Color(0.25, 0.18, 0.1), 1.6, 34)
	_exclude.append(Rect2(sx - 2.0, -8.8, 7.0, 2.4))


# ------------------------------------------------------------------ cukrárna

func _cafe() -> void:
	var b := _b
	var c := CAFE
	var hw := CAFE_W * 0.5
	var hd := CAFE_D * 0.5
	var t := 0.25
	var gf := 3.4      # přízemí
	var top := 6.4
	var wall := Color(0.96, 0.86, 0.86)   # pastelově růžová
	var trim := TRIM
	_exclude.append(Rect2(c.x - hw - 1.0, c.z - hd - 1.0, CAFE_W + 2.0, CAFE_D + 2.0))
	WorldMap.add_rect(Rect2(ORIGIN.x + c.x - hw, ORIGIN.z + c.z - hd, CAFE_W, CAFE_D), Color(0.85, 0.65, 0.7), "Cukrárna")
	# sokl
	_box(b, Vector3(CAFE_W + 0.1, 0.12, CAFE_D + 0.1), c + Vector3(0, 0.06, 0), Color(0.55, 0.52, 0.5), Basis.IDENTITY, true)
	var front := _frame(c + Vector3(0, 0, hd), 0.0)
	var displays := [[-4.4, -1.2], [1.2, 4.4]]
	var holes := [[-4.4, -1.2, 0.5, 2.7], [1.2, 4.4, 0.5, 2.7], [-0.6, 0.6, 0.0, 2.4]]
	for u: float in [-3.0, 0.0, 3.0]:
		holes.append([u - 0.6, u + 0.6, 4.0, 5.5])
	_wall(b, front, CAFE_W, top, holes, wall, t)
	var back := _frame(c + Vector3(0, 0, -hd), PI)
	var bh := []
	for u: float in [-3.0, 0.0, 3.0]:
		bh.append([u - 0.6, u + 0.6, 4.0, 5.5])
	_wall(b, back, CAFE_W, top, bh, wall, t)
	var left := _frame(c + Vector3(-hw, 0, 0), -PI * 0.5)
	_wall(b, left, CAFE_D - 2 * t, top, [[0.2, 1.8, 0.8, 2.4], [-1.2, 0.2, 4.0, 5.5]], wall, t)
	var right := _frame(c + Vector3(hw, 0, 0), PI * 0.5)
	_wall(b, right, CAFE_D - 2 * t, top, [[-0.7, 0.7, 4.0, 5.5]], wall, t)
	# výlohy (omyvatelné)
	var k := 1
	for d: Array in displays:
		var u0: float = d[0]
		var u1: float = d[1]
		_window_frame(b, front, u0, u1, 0.5, 2.7, Color(0.35, 0.18, 0.2), t, true, 0.08)
		_cw("lz_c%d" % k, Vector2(u1 - u0 - 0.16, 2.2 - 0.16), Transform3D(front.basis, front * Vector3((u0 + u1) * 0.5, 1.6, -0.07)), "vyloha_mesto", 0.0)
		k += 1
	# boční okno do kavárny
	_window_frame(b, left, 0.2, 1.8, 0.8, 2.4, Color(0.35, 0.18, 0.2), t)
	_cw("lz_c3", Vector2(1.6 - 0.14, 1.6 - 0.14), Transform3D(left.basis, left * Vector3(1.0, 1.6, -0.07)), "vyloha_mesto", 0.0)
	# dveře s prosklenou výplní
	var door_c := Color(0.35, 0.18, 0.2)
	b.add_box(Vector3(1.1, 2.3, 0.06), front * Vector3(0, 1.15, -0.12), door_c, front.basis, 0.0)
	_glass(Vector2(0.7, 1.4), Transform3D(front.basis, front * Vector3(0, 1.35, -0.08)), false)
	b.add_box(Vector3(0.05, 0.3, 0.05), front * Vector3(0.4, 1.1, -0.05), Color(0.85, 0.72, 0.35), front.basis, 0.0)
	_col_box(Vector3(1.2, 2.4, 0.1), Transform3D(front.basis, front * Vector3(0, 1.2, -0.1)))
	# horní patro – byt
	for u: float in [-3.0, 0.0, 3.0]:
		_deco_window(b, front, u - 0.6, u + 0.6, 4.0, 5.5, trim, t)
		_deco_window(b, back, u - 0.6, u + 0.6, 4.0, 5.5, trim, t)
	_deco_window(b, left, -1.2, 0.2, 4.0, 5.5, trim, t)
	_deco_window(b, right, -0.7, 0.7, 4.0, 5.5, trim, t)
	# římsa mezi patry a střecha
	_box(b, Vector3(CAFE_W + 0.2, 0.18, 0.2), front * Vector3(0, gf + 0.1, 0.08), trim)
	_box(b, Vector3(CAFE_W + 0.3, 0.2, CAFE_D + 0.3), c + Vector3(0, top + 0.1, 0), trim)
	_gable_roof(b, c + Vector3(0, top + 0.2, 0), CAFE_D, CAFE_W, 2.4, true, Color(0.55, 0.25, 0.2), wall)
	# markýzy nad výlohami (pruhy)
	for d: Array in displays:
		var u0: float = d[0] - 0.15
		var u1: float = d[1] + 0.15
		var n := 10
		for s in n:
			var uu := lerpf(u0, u1, (s + 0.5) / n)
			var col := Color(0.85, 0.2, 0.3) if s % 2 == 0 else Color(0.98, 0.96, 0.92)
			var bas := front.basis * Basis(Vector3.RIGHT, 0.45)
			b.add_box(Vector3((u1 - u0) / n + 0.003, 0.03, 1.1), front * Vector3(uu, 2.78, 0.48), col, bas, 0.0)
		# volánek
		for s in n * 2:
			var uu := lerpf(u0, u1, (s + 0.5) / (n * 2))
			b.add_box(Vector3((u1 - u0) / (n * 2) - 0.02, 0.14, 0.02), front * Vector3(uu, 2.5, 0.98), Color(0.85, 0.2, 0.3) if (s / 2) % 2 == 0 else Color(0.98, 0.96, 0.92), front.basis, 0.0)
	# nápis
	var board := _label("Cukrárna Šlehačka", front * Vector3(0, 3.18, 0.08), 0.0, 50, Color(0.98, 0.95, 0.9), 0.006, Color(0.45, 0.12, 0.2))
	Props.board_behind(board, Color(0.45, 0.12, 0.2), Vector2(0.18, 0.06), 0.05, Color(0.85, 0.72, 0.35))
	# předzahrádka: stolky s deštníkem
	for x: float in [c.x - 7.2, c.x + 7.0]:
		_cafe_table(b, Vector3(x, 0, c.z + hd + 0.9), x < c.x)
	_cafe_interior()
	_cafe_xmas_build()


func _cafe_table(b: MeshBuilder, p: Vector3, umbrella: bool) -> void:
	b.add("cyl10", Transform3D(Basis.from_scale(Vector3(0.8, 0.04, 0.8)), p + Vector3(0, 0.74, 0)), Color(0.95, 0.95, 0.93))
	b.add("cyl6", Transform3D(Basis.from_scale(Vector3(0.06, 0.72, 0.06)), p + Vector3(0, 0.37, 0)), Color(0.2, 0.2, 0.22))
	for k in 2:
		var a := PI * k + 0.4
		var cp := p + Vector3(cos(a) * 0.65, 0, sin(a) * 0.65)
		b.add("cyl10", Transform3D(Basis.from_scale(Vector3(0.4, 0.04, 0.4)), cp + Vector3(0, 0.45, 0)), Color(0.85, 0.2, 0.3))
		b.add("cyl6", Transform3D(Basis.from_scale(Vector3(0.04, 0.44, 0.04)), cp + Vector3(0, 0.22, 0)), Color(0.2, 0.2, 0.22))
	if umbrella:
		b.add("cyl6", Transform3D(Basis.from_scale(Vector3(0.04, 2.3, 0.04)), p + Vector3(0, 1.15, 0)), Color(0.9, 0.9, 0.88))
		b.add("cone7", Transform3D(Basis.from_scale(Vector3(2.4, 0.5, 2.4)), p + Vector3(0, 2.35, 0)), Color(0.98, 0.96, 0.92))
	_col_box(Vector3(0.8, 0.8, 0.8), Transform3D(Basis.IDENTITY, p + Vector3(0, 0.4, 0)))


func _cafe_interior() -> void:
	var b := _i
	var c := CAFE
	var hw := CAFE_W * 0.5 - 0.25
	var hd := CAFE_D * 0.5 - 0.25
	# šachovnicová dlažba
	var n := 0
	var x := -hw
	while x < hw - 0.01:
		var z := -hd
		while z < hd - 0.01:
			var col := Color(0.95, 0.94, 0.92) if n % 2 == 0 else Color(0.2, 0.2, 0.22)
			b.add_box(Vector3(0.5, 0.02, 0.5), c + Vector3(x + 0.25, 0.13, z + 0.25), col, Basis.IDENTITY, 0.0)
			z += 0.5
			n += 1
		x += 0.5
		n += 1
	b.add_box(Vector3(CAFE_W - 0.5, 0.15, CAFE_D - 0.5), c + Vector3(0, 3.33, 0), Color(0.98, 0.96, 0.94), Basis.IDENTITY, 0.0)
	# zadní stěna s regály a sklenicemi bonbónů
	var bz := c.z - hd + 0.2
	b.add_box(Vector3(CAFE_W - 0.6, 2.2, 0.3), Vector3(c.x, 1.3, bz), Color(0.62, 0.42, 0.3), Basis.IDENTITY, 0.0)
	var jar_cols := [Color(0.95, 0.4, 0.5), Color(0.5, 0.8, 0.95), Color(0.95, 0.85, 0.3), Color(0.6, 0.9, 0.5), Color(0.9, 0.6, 0.95)]
	for row in 3:
		b.add_box(Vector3(CAFE_W - 0.7, 0.04, 0.34), Vector3(c.x, 0.9 + row * 0.6, bz + 0.18), Color(0.75, 0.55, 0.4), Basis.IDENTITY, 0.0)
		for k in 14:
			var jx := c.x - hw + 0.6 + k * 0.62
			b.add("cyl10", Transform3D(Basis.from_scale(Vector3(0.18, 0.26, 0.18)), Vector3(jx, 1.05 + row * 0.6, bz + 0.2)), jar_cols[(k + row) % jar_cols.size()], 0.0)
	# pult s vitrínou a dorty
	var cz := c.z - 1.0
	b.add_box(Vector3(5.0, 1.0, 0.7), Vector3(c.x + 1.0, 0.6, cz), Color(0.98, 0.95, 0.92), Basis.IDENTITY, 0.0)
	b.add_box(Vector3(5.0, 0.04, 0.75), Vector3(c.x + 1.0, 1.12, cz), Color(0.45, 0.3, 0.25), Basis.IDENTITY, 0.0)
	b.add_box(Vector3(3.2, 0.45, 0.6), Vector3(c.x + 0.2, 1.36, cz), Color(0.75, 0.88, 0.92), Basis.IDENTITY, 0.0)
	for k in 5:
		_cake(b, Vector3(c.x - 1.0 + k * 0.6, 1.16, cz), 0.22, k)
	# kávovar a kasa
	b.add_box(Vector3(0.6, 0.5, 0.45), Vector3(c.x + 3.0, 1.39, cz - 0.05), Color(0.7, 0.72, 0.75), Basis.IDENTITY, 0.0)
	b.add_box(Vector3(0.35, 0.25, 0.3), Vector3(c.x - 1.9, 1.27, cz), Color(0.2, 0.2, 0.22), Basis.IDENTITY, 0.0)
	# stolky u bočního okna
	for p: Vector3 in [Vector3(c.x - 3.8, 0.12, c.z + 1.0), Vector3(c.x - 3.8, 0.12, c.z - 0.6)]:
		b.add("cyl10", Transform3D(Basis.from_scale(Vector3(0.7, 0.04, 0.7)), p + Vector3(0, 0.74, 0)), Color(0.95, 0.95, 0.93), 0.0)
		b.add("cyl6", Transform3D(Basis.from_scale(Vector3(0.06, 0.72, 0.06)), p + Vector3(0, 0.37, 0)), Color(0.2, 0.2, 0.22), 0.0)
		_cake(b, p + Vector3(0.1, 0.76, 0), 0.1, int(p.z * 10.0))
		b.add("cyl10", Transform3D(Basis.from_scale(Vector3(0.38, 0.04, 0.38)), p + Vector3(0.5, 0.45, 0)), Color(0.85, 0.2, 0.3), 0.0)
	# lampy nad pultem
	for k in 3:
		var lp := Vector3(c.x - 1.0 + k * 1.6, 2.6, cz)
		b.add_box(Vector3(0.01, 0.65, 0.01), lp + Vector3(0, 0.38, 0), Color(0.1, 0.1, 0.1), Basis.IDENTITY, 0.0)
		b.add("cone7", Transform3D(Basis.from_scale(Vector3(0.35, 0.22, 0.35)), lp), Color(0.95, 0.85, 0.4), 0.0)
		_bulbs.add("sphere", Transform3D(Basis.from_scale(Vector3.ONE * 0.1), lp - Vector3(0, 0.1, 0)), Color(1, 0.9, 0.6), 0.0)
	# ve výlohách dorty na etažérách
	for d: float in [-2.8, 2.8]:
		var p := Vector3(c.x + d, 0.5, c.z + CAFE_D * 0.5 - 0.55)
		b.add_box(Vector3(2.8, 0.06, 0.6), p, Color(0.95, 0.93, 0.9), Basis.IDENTITY, 0.0)
		for k in 3:
			var ep := p + Vector3(-0.9 + k * 0.9, 0.03, 0)
			b.add("cyl10", Transform3D(Basis.from_scale(Vector3(0.05, 0.5, 0.05)), ep + Vector3(0, 0.25, 0)), Color(0.85, 0.72, 0.35), 0.0)
			for lv in 2:
				b.add("cyl10", Transform3D(Basis.from_scale(Vector3(0.42 - lv * 0.12, 0.02, 0.42 - lv * 0.12)), ep + Vector3(0, 0.12 + lv * 0.28, 0)), Color(0.98, 0.98, 0.98), 0.0)
				_cake(b, ep + Vector3(0, 0.13 + lv * 0.28, 0), 0.12 - lv * 0.03, k + lv * 3 + int(d))
	_light(c + Vector3(0, 2.6, 0.5), Color(1.0, 0.82, 0.6), 1.4, 7.0)


func _cake(b: MeshBuilder, p: Vector3, r: float, kind: int) -> void:
	var cols := [[Color(0.98, 0.92, 0.85), Color(0.85, 0.25, 0.3)], [Color(0.45, 0.25, 0.15), Color(0.95, 0.9, 0.85)], [Color(0.98, 0.75, 0.8), Color(0.95, 0.4, 0.55)], [Color(0.95, 0.88, 0.6), Color(0.4, 0.7, 0.35)]]
	var cc: Array = cols[absi(kind) % cols.size()]
	b.add("cyl10", Transform3D(Basis.from_scale(Vector3(r * 2.0, r * 0.9, r * 2.0)), p + Vector3(0, r * 0.45, 0)), cc[0], 0.0)
	b.add("cyl10", Transform3D(Basis.from_scale(Vector3(r * 2.04, r * 0.12, r * 2.04)), p + Vector3(0, r * 0.92, 0)), cc[1], 0.0)
	for k in 6:
		var a := TAU * k / 6.0
		b.add("sphere", Transform3D(Basis.from_scale(Vector3.ONE * r * 0.28), p + Vector3(cos(a) * r * 0.7, r * 1.02, sin(a) * r * 0.7)), cc[1] if k % 2 == 0 else Color(1, 1, 1), 0.0)


## Vánoční výzdoba výloh – objeví se, až je zakázka cukrárny hotová.
func _cafe_xmas_build() -> void:
	cafe_xmas = Node3D.new()
	cafe_xmas.name = "CafeXmas"
	add_child(cafe_xmas)
	var d := MeshBuilder.new(1150)
	var lb := MeshBuilder.new(1151)
	var c := CAFE
	var fz := c.z + CAFE_D * 0.5
	# stromeček v levé výloze
	var tp := Vector3(c.x - 3.9, 0.53, fz - 0.6)
	d.add("cyl6", Transform3D(Basis.from_scale(Vector3(0.08, 0.2, 0.08)), tp + Vector3(0, 0.1, 0)), Color(0.4, 0.25, 0.12), 0.0)
	for k in 4:
		var tt := k / 4.0
		var r := lerpf(0.42, 0.14, tt)
		d.add("cone7", Transform3D(Basis(Vector3.UP, k * 0.7) * Basis.from_scale(Vector3(r * 2.0, 0.5, r * 2.0)), tp + Vector3(0, 0.38 + tt * 1.1, 0)), XMAS_GREEN.lightened(0.05 * k), 0.06)
	for k in 26:
		# ozdoba sedí na plášti jednoho patra kužele (ne ve vzduchu)
		var tier := k % 4
		var tr := lerpf(0.42, 0.14, tier / 4.0)
		var f := _rng.randf_range(0.12, 0.55)
		var a := _rng.randf() * TAU
		var rr := tr * 0.9 * (1.0 - f) + 0.015
		var bp := tp + Vector3(cos(a) * rr, 0.38 + tier / 4.0 * 1.1 - 0.25 + f * 0.5, sin(a) * rr)
		if k % 2 == 0:
			d.add("sphere", Transform3D(Basis.from_scale(Vector3.ONE * 0.07), bp), [XMAS_RED, Color(0.95, 0.8, 0.25), Color(0.85, 0.85, 0.9)][k % 3], 0.0)
		else:
			lb.add("sphere", Transform3D(Basis.from_scale(Vector3.ONE * 0.035), bp), [Color(1, 0.85, 0.5), Color(1, 0.45, 0.4), Color(0.6, 0.9, 1.0)][k % 3], 0.0)
	lb.add("sphere", Transform3D(Basis.from_scale(Vector3(0.14, 0.14, 0.05)), tp + Vector3(0, 1.5, 0)), Color(1, 0.85, 0.3), 0.0)
	# perníková chaloupka v pravé výloze
	var hp := Vector3(c.x + 2.8, 0.56, fz - 0.6)
	var ginger := Color(0.62, 0.38, 0.2)
	d.add_box(Vector3(0.7, 0.45, 0.5), hp + Vector3(0, 0.23, 0), ginger, Basis.IDENTITY, 0.0)
	for e: float in [-1.0, 1.0]:
		d.add_box(Vector3(0.82, 0.05, 0.36), hp + Vector3(0, 0.56, e * 0.14), Color(0.98, 0.98, 0.98), Basis(Vector3.RIGHT, e * 0.7), 0.0)
	for e: float in [-1.0, 1.0]:
		# perníkové štíty pod střechou + poleva na hřebeni
		var gx := hp.x + e * 0.35
		d.add_tri(Vector3(gx, hp.y + 0.45, hp.z - 0.25), Vector3(gx, hp.y + 0.45, hp.z + 0.25), Vector3(gx, hp.y + 0.67, hp.z), ginger, Vector3(e, 0, 0))
	d.add_box(Vector3(0.1, 0.16, 0.1), hp + Vector3(0.18, 0.66, -0.08), ginger.darkened(0.1), Basis.IDENTITY, 0.0)
	d.add_box(Vector3(0.84, 0.03, 0.04), hp + Vector3(0, 0.685, 0), Color(1, 1, 1), Basis.IDENTITY, 0.0)
	d.add_box(Vector3(0.14, 0.24, 0.02), hp + Vector3(0, 0.13, 0.26), Color(0.4, 0.22, 0.12), Basis.IDENTITY, 0.0)
	for e: float in [-1.0, 1.0]:
		d.add_box(Vector3(0.12, 0.12, 0.02), hp + Vector3(e * 0.22, 0.28, 0.26), Color(0.98, 0.85, 0.4), Basis.IDENTITY, 0.0)
	for k in 10:
		var a := TAU * k / 10.0
		d.add("sphere", Transform3D(Basis.from_scale(Vector3.ONE * 0.05), hp + Vector3(cos(a) * 0.5, 0.03, sin(a) * 0.35)), [XMAS_RED, Color(1, 1, 1), Color(0.3, 0.7, 0.3)][k % 3], 0.0)
	# perníčky a svícny
	for k in 5:
		var pp := Vector3(c.x - 4.2 + k * 0.5 + (0.0 if k < 3 else 4.6), 0.56, fz - 0.4)
		d.add("cyl10", Transform3D(Basis.from_scale(Vector3(0.14, 0.02, 0.14)), pp), ginger.lightened(0.1), 0.0)
	for e: float in [-1.0, 1.0]:
		var sp := Vector3(c.x + e * 1.75, 0.56, fz - 0.45)
		d.add("cyl10", Transform3D(Basis.from_scale(Vector3(0.06, 0.22, 0.06)), sp + Vector3(0, 0.11, 0)), Color(0.95, 0.93, 0.88), 0.0)
		lb.add("sphere", Transform3D(Basis.from_scale(Vector3(0.04, 0.07, 0.04)), sp + Vector3(0, 0.27, 0)), Color(1, 0.8, 0.35), 0.0)
	# světýlka po obvodu výloh (zevnitř) a vločky na nitkách
	for dd: Array in [[-4.4, -1.2], [1.2, 4.4]]:
		var u0: float = dd[0] + 0.12
		var u1: float = dd[1] - 0.12
		var n := 18
		for k in n + 1:
			var u := lerpf(u0, u1, float(k) / n)
			var sag := sin(float(k) / n * PI) * 0.12
			lb.add("sphere", Transform3D(Basis.from_scale(Vector3.ONE * 0.045), Vector3(c.x + u, 2.55 - sag, fz - 0.2)), [Color(1, 0.85, 0.5), Color(1, 0.4, 0.4), Color(0.5, 0.9, 1.0), Color(0.6, 1.0, 0.6)][k % 4], 0.0)
		for k in 4:
			var u := lerpf(u0 + 0.3, u1 - 0.3, k / 3.0)
			var h := 0.35 + (k % 2) * 0.3
			d.add_box(Vector3(0.006, h, 0.006), Vector3(c.x + u, 2.6 - h * 0.5, fz - 0.25), Color(0.9, 0.9, 0.9), Basis.IDENTITY, 0.0)
			for a in 3:
				d.add_box(Vector3(0.24, 0.025, 0.01), Vector3(c.x + u, 2.6 - h - 0.1, fz - 0.25), Color(0.97, 0.98, 1.0), Basis(Vector3(0, 0, 1), a * PI / 3.0), 0.0)
	# věnec na dveřích a girlanda nad markýzou
	var wf := Vector3(c.x, 1.9, fz + 0.02)
	for k in 14:
		var a := TAU * k / 14.0
		d.add("sphere", Transform3D(Basis.from_scale(Vector3.ONE * 0.11), wf + Vector3(cos(a) * 0.22, sin(a) * 0.22, 0)), XMAS_GREEN, 0.0)
	d.add_box(Vector3(0.12, 0.1, 0.03), wf + Vector3(0, -0.24, 0.05), XMAS_RED, Basis.IDENTITY, 0.0)
	var n2 := 40
	for k in n2 + 1:
		var u := lerpf(-CAFE_W * 0.5 + 0.2, CAFE_W * 0.5 - 0.2, float(k) / n2)
		var sag := absf(sin(float(k) / n2 * PI * 4.0)) * 0.12
		d.add("sphere", Transform3D(Basis.from_scale(Vector3(0.16, 0.12, 0.12)), Vector3(c.x + u, 3.4 - sag, fz + 0.24)), XMAS_GREEN.darkened(0.1), 0.0)
		if k % 2 == 0:
			lb.add("sphere", Transform3D(Basis.from_scale(Vector3.ONE * 0.05), Vector3(c.x + u, 3.37 - sag, fz + 0.32)), [Color(1, 0.85, 0.5), Color(1, 0.4, 0.4)][k % 4 / 2], 0.0)
	var mi := MeshInstance3D.new()
	mi.mesh = d.commit(Mats.vc())
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cafe_xmas.add_child(mi)
	var li := MeshInstance3D.new()
	li.mesh = lb.commit(XmasStreet.bulb_mat())
	li.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cafe_xmas.add_child(li)
	var glow := OmniLight3D.new()
	glow.position = Vector3(c.x, 1.6, fz - 0.6)
	glow.light_color = Color(1.0, 0.75, 0.45)
	glow.omni_range = 6.0
	glow.light_energy = 1.2
	glow.shadow_enabled = false
	cafe_xmas.add_child(glow)


func _update_cafe_xmas(_announce: bool) -> void:
	if cafe_xmas == null:
		return
	cafe_xmas.visible = int(ContractManager.times_done.get(C_CAFE, 0)) > 0


func _on_contract_completed(id: String, _money: int, _xp: int) -> void:
	if id == C_CAFE:
		_update_cafe_xmas(false)
		Events.toast("Paní Marková už nese krabice s výzdobou – výlohy cukrárny se rozsvítí vánočními světýlky.", "success")
	elif id == C_CHURCH:
		Events.toast("Pan farář děkuje: vitráže zase svítí všemi barvami. Večer se kostel rozzáří zevnitř.", "success")


# ------------------------------------------------------------------ Lázeňský dům

const ROOF_IN := Vector3(32.0, ROOF_Y + 0.05, -10.6)
const ROOF_OUT := Vector3(37.4, 0.05, -11.0)

func _spa_house() -> void:
	var b := _b
	var c := SPA
	var hw := SPA_W * 0.5
	var hd := SPA_D * 0.5
	var t := 0.3
	var y1 := 3.6
	_exclude.append(Rect2(c.x - hw - 1.5, c.z - hd - 1.0, SPA_W + 4.0, SPA_D + 4.5))
	WorldMap.add_rect(Rect2(ORIGIN.x + c.x - hw, ORIGIN.z + c.z - hd, SPA_W, SPA_D), Color(0.9, 0.82, 0.55), "Lázeňský dům")
	_box(b, Vector3(SPA_W + 0.2, 0.5, SPA_D + 0.2), c + Vector3(0, 0.25, 0), STONE, Basis.IDENTITY, true)
	var wins := [-8.0, -5.0, -2.4, 2.4, 5.0, 8.0]
	var front := _frame(c + Vector3(0, 0, hd), 0.0)
	var fh := [[-0.9, 0.9, 0.5, 3.3]]
	for u: float in wins:
		fh.append([u - 0.7, u + 0.7, 1.0, 2.8])
		fh.append([u - 0.7, u + 0.7, 4.4, 6.2])
	fh.append([-0.7, 0.7, 3.8, 6.2])
	_wall(b, front, SPA_W, SPA_H, fh, SPA_YELLOW, t)
	var back := _frame(c + Vector3(0, 0, -hd), PI)
	var bh := []
	for u: float in wins:
		bh.append([u - 0.7, u + 0.7, 1.0, 2.8])
		bh.append([u - 0.7, u + 0.7, 4.4, 6.2])
	_wall(b, back, SPA_W, SPA_H, bh, SPA_YELLOW, t)
	var side_len := SPA_D - 2 * t
	var sw := [-3.5, 0.0, 3.5]
	var lh := []
	for u: float in sw:
		lh.append([u - 0.7, u + 0.7, 1.0, 2.8])
		lh.append([u - 0.7, u + 0.7, 4.4, 6.2])
	var left := _frame(c + Vector3(-hw, 0, 0), -PI * 0.5)
	_wall(b, left, side_len, SPA_H, lh, SPA_YELLOW, t)
	var right := _frame(c + Vector3(hw, 0, 0), PI * 0.5)
	# vpravo dveře ke schodišti na střechu (u = -(z - c.z))
	var du := -(ROOF_OUT.z - c.z)
	var rh := [[du - 0.6, du + 0.6, 0.5, 2.8]]
	for u: float in [0.5, 4.0]:
		rh.append([u - 0.7, u + 0.7, 1.0, 2.8])
	for u: float in sw:
		rh.append([u - 0.7, u + 0.7, 4.4, 6.2])
	_wall(b, right, side_len, SPA_H, rh, SPA_YELLOW, t)
	for u: float in wins:
		_deco_window(b, front, u - 0.7, u + 0.7, 1.0, 2.8, TRIM, t, Color(0.55, 0.45, 0.35))
		_deco_window(b, front, u - 0.7, u + 0.7, 4.4, 6.2, TRIM, t, Color(0.55, 0.45, 0.35))
		_deco_window(b, back, u - 0.7, u + 0.7, 1.0, 2.8, TRIM, t)
		_deco_window(b, back, u - 0.7, u + 0.7, 4.4, 6.2, TRIM, t)
	for u: float in sw:
		_deco_window(b, left, u - 0.7, u + 0.7, 1.0, 2.8, TRIM, t)
		_deco_window(b, left, u - 0.7, u + 0.7, 4.4, 6.2, TRIM, t)
		_deco_window(b, right, u - 0.7, u + 0.7, 4.4, 6.2, TRIM, t)
	for u: float in [0.5, 4.0]:
		_deco_window(b, right, u - 0.7, u + 0.7, 1.0, 2.8, TRIM, t)
	# balkonové dveře a balkon nad vchodem
	_deco_window(b, front, -0.7, 0.7, 3.8, 6.2, TRIM, t, Color(0.55, 0.45, 0.35))
	_box(b, Vector3(4.0, 0.2, 1.8), front * Vector3(0, 3.7, 0.9), TRIM, Basis.IDENTITY, true)
	for k in 13:
		var u := -1.9 + k * (3.8 / 12.0)
		b.add("cyl6", Transform3D(Basis.from_scale(Vector3(0.09, 0.7, 0.09)), front * Vector3(u, 4.15, 1.7)), TRIM)
	for e: float in [-1.0, 1.0]:
		for k in 5:
			b.add("cyl6", Transform3D(Basis.from_scale(Vector3(0.09, 0.7, 0.09)), front * Vector3(e * 1.9, 4.15, 0.2 + k * 0.3)), TRIM)
	_box(b, Vector3(4.0, 0.1, 0.14), front * Vector3(0, 4.55, 1.7), TRIM)
	# sloupy portiku
	for e: float in [-1.0, 1.0]:
		b.add("cyl10", Transform3D(Basis.from_scale(Vector3(0.36, 3.1, 0.36)), front * Vector3(e * 1.6, 2.05, 1.5)), TRIM, 0.0)
		_box(b, Vector3(0.5, 0.25, 0.5), front * Vector3(e * 1.6, 0.62, 1.5), STONE)
		_col_box(Vector3(0.4, 3.2, 0.4), Transform3D(Basis.IDENTITY, front * Vector3(e * 1.6, 2.0, 1.5)))
	# vstupní dveře (dvoukřídlé, prosklené)
	b.add_box(Vector3(1.7, 2.7, 0.08), front * Vector3(0, 1.9, -0.15), Color(0.35, 0.25, 0.18), front.basis, 0.0)
	for e: float in [-1.0, 1.0]:
		_glass(Vector2(0.55, 1.6), Transform3D(front.basis, front * Vector3(e * 0.4, 2.1, -0.1)), false)
	_col_box(Vector3(1.8, 2.8, 0.1), Transform3D(front.basis, front * Vector3(0, 1.9, -0.12)))
	for k in 3:
		_box(b, Vector3(3.6 - k * 0.3, 0.17, 1.3 - k * 0.3), front * Vector3(0, 0.085 + k * 0.17, 0.95 - k * 0.15), STONE.lightened(0.1), Basis.IDENTITY, true)
	# římsy, sokl, nápis
	for v: float in [y1, SPA_H - 0.1]:
		for side: Transform3D in [front, back]:
			_box(b, Vector3(SPA_W + 0.24, 0.2, 0.18), side * Vector3(0, v, 0.08), TRIM)
		for side: Transform3D in [left, right]:
			_box(b, Vector3(SPA_D + 0.24, 0.2, 0.18), side * Vector3(0, v, 0.08), TRIM, side.basis)
	_label("LÁZEŇSKÝ DŮM", front * Vector3(0, 6.75, 0.2), 0.0, 72, Color(0.35, 0.25, 0.12), 0.007)
	_label("Pramen · Vířivka · Masáže", front * Vector3(0, 3.35, 0.06), 0.0, 32, Color(0.35, 0.25, 0.12), 0.005)
	# boční vchod ke schodišti
	var rd := right * Vector3(du, 0, 0)
	b.add_box(Vector3(1.1, 2.2, 0.06), right * Vector3(du, 1.6, -0.12), Color(0.3, 0.42, 0.55), right.basis, 0.0)
	_col_box(Vector3(1.2, 2.3, 0.1), Transform3D(right.basis, right * Vector3(du, 1.6, -0.12)))
	for k in 2:
		_box(b, Vector3(1.6, 0.17, 0.5 - k * 0.2), right * Vector3(du, 0.085 + k * 0.17, 0.3 - k * 0.1), STONE.lightened(0.1), right.basis, true)
	var ss := _label("↑ STŘECHA – solární panely", right * Vector3(du, 3.05, 0.04), PI * 0.5, 30, Color(0.97, 0.97, 0.95), 0.005)
	Props.board_behind(ss, Color(0.2, 0.6, 0.35), Vector2(0.06, 0.04), 0.03)
	var up := SimpleInteractable.create("[E] Vyjít schodištěm na střechu (panely a světlíky)", func(p): _to_roof(p), Vector3(1.2, 2.2, 0.5), rd + Vector3(0.3, 1.6, 0))
	add_child(up)
	_exclude.append(Rect2(rd.x - 0.5, rd.z - 1.5, 3.0, 3.0))
	# střecha se světlíky
	var sky := _skylight_spots()
	var holes: Array[Rect2] = []
	for p: Vector3 in sky:
		holes.append(Rect2(p.x - 0.6, p.z - 0.6, 1.2, 1.2))
	_slab_with_holes(Rect2(c.x - hw, c.z - hd, SPA_W, SPA_D), holes, SPA_H, ROOF_Y, Color(0.42, 0.43, 0.45))
	var ph := 0.9
	var pt := 0.2
	for e: float in [-1.0, 1.0]:
		_box(b, Vector3(SPA_W, ph, pt), c + Vector3(0, ROOF_Y + ph * 0.5, e * (hd - pt * 0.5)), SPA_YELLOW, Basis.IDENTITY, true)
		_box(b, Vector3(pt, ph, SPA_D - 2 * pt), c + Vector3(e * (hw - pt * 0.5), ROOF_Y + ph * 0.5, 0), SPA_YELLOW, Basis.IDENTITY, true)
		_box(b, Vector3(SPA_W + 0.1, 0.07, 0.3), c + Vector3(0, ROOF_Y + ph + 0.035, e * (hd - 0.1)), TRIM)
		_box(b, Vector3(0.3, 0.07, SPA_D), c + Vector3(e * (hw - 0.1), ROOF_Y + ph + 0.035, 0), TRIM)
	RoofExit.build(self, _static, b, Vector3(33.8, ROOF_Y, -10.6), -PI * 0.5, func(p): _teleport(p, ROOF_OUT, -PI * 0.5))
	# technika na střeše
	_box(b, Vector3(1.6, 1.0, 1.0), Vector3(18.2, ROOF_Y + 0.5, -20.2), Color(0.7, 0.72, 0.74), Basis.IDENTITY, true)
	for k in 2:
		b.add("cyl10", Transform3D(Basis.from_scale(Vector3(0.6, 0.06, 0.6)), Vector3(17.8 + k * 0.8, ROOF_Y + 1.03, -20.2)), Color(0.3, 0.32, 0.34))
	for p: Vector3 in [Vector3(35.0, 0, -20.5), Vector3(17.2, 0, -9.4)]:
		b.add("cyl6", Transform3D(Basis.from_scale(Vector3(0.18, 0.9, 0.18)), p + Vector3(0, ROOF_Y + 0.45, 0)), Color(0.55, 0.56, 0.58))
	_solar_panels()
	_skylights(sky)
	_wellness()


func _to_roof(player) -> void:
	_teleport(player, ROOF_IN, PI * 0.5)
	Events.toast("Jsi na střeše Lázeňského domu. Panely umyješ zepředu, světlíky ze strany u obrubníku. Dolů vedou dveře se šipkou ↓.", "info")


func _teleport(player, pos: Vector3, yaw: float) -> void:
	player.global_position = gpos(pos)
	player.yaw = yaw
	player.velocity = Vector3.ZERO
	player.reset_physics_interpolation()
	player._safe_hist.clear()
	player._air_top = player.global_position.y
	Audio.play("step", -6.0, 0.8)


## Deska s obdélníkovými otvory (střecha se světlíky).
func _slab_with_holes(r: Rect2, holes: Array[Rect2], y0: float, y1: float, color: Color) -> void:
	var xs: Array[float] = [r.position.x, r.end.x]
	var zs: Array[float] = [r.position.y, r.end.y]
	for h in holes:
		xs.append(h.position.x)
		xs.append(h.end.x)
		zs.append(h.position.y)
		zs.append(h.end.y)
	xs.sort()
	zs.sort()
	for i in xs.size() - 1:
		for j in zs.size() - 1:
			var x0 := xs[i]
			var x1 := xs[i + 1]
			var z0 := zs[j]
			var z1 := zs[j + 1]
			if x1 - x0 < 0.001 or z1 - z0 < 0.001:
				continue
			var mid := Vector2((x0 + x1) * 0.5, (z0 + z1) * 0.5)
			var inside := false
			for h in holes:
				if h.has_point(mid):
					inside = true
			if inside:
				continue
			_box(_b, Vector3(x1 - x0, y1 - y0, z1 - z0), Vector3((x0 + x1) * 0.5, (y0 + y1) * 0.5, (z0 + z1) * 0.5), color, Basis.IDENTITY, true)


## Solární panel: 30° ke slunci (k ulici, +Z). Basis: lokální +Z = normála skla.
const PANEL_TILT := deg_to_rad(30.0)
const PANEL_SIZE := Vector2(1.0, 1.6)


static func panel_basis(tilt: float) -> Basis:
	return Basis(Vector3.RIGHT, -(PI * 0.5 - tilt))


func _solar_panels() -> void:
	var bas := panel_basis(PANEL_TILT)
	var k := 1
	for row in 2:
		var low_z := -11.6 - row * 3.6
		for col in 4:
			var x := 17.9 + col * 1.2
			var low := Vector3(x, ROOF_Y + 0.45, low_z)
			var center := low + bas * Vector3(0, PANEL_SIZE.y * 0.5, 0)
			var xf := Transform3D(bas, center)
			_cw("lz_s%d" % k, PANEL_SIZE, xf, "solar_strecha", ROOF_Y, false, 1.1)
			_solar_cells(xf, PANEL_SIZE)
			k += 1
			# nožičky
			var high := low + bas * Vector3(0, PANEL_SIZE.y, 0)
			for e: float in [-1.0, 1.0]:
				var fx := x + e * 0.42
				_gl.add_box(Vector3(0.05, low.y - ROOF_Y, 0.05), Vector3(fx, (low.y + ROOF_Y) * 0.5, low_z - 0.05), Color(0.7, 0.72, 0.74), Basis.IDENTITY, 0.0)
				_gl.add_box(Vector3(0.05, high.y - ROOF_Y - 0.03, 0.05), Vector3(fx, (high.y + ROOF_Y) * 0.5, high.z + 0.05), Color(0.7, 0.72, 0.74), Basis.IDENTITY, 0.0)
				_gl.add_box(Vector3(0.12, 0.04, 0.3), Vector3(fx, ROOF_Y + 0.02, low_z - 0.05), Color(0.5, 0.5, 0.5), Basis.IDENTITY, 0.0)
				_gl.add_box(Vector3(0.12, 0.04, 0.3), Vector3(fx, ROOF_Y + 0.02, high.z + 0.05), Color(0.5, 0.5, 0.5), Basis.IDENTITY, 0.0)
			# kolize pod panelem (ať se pod něj nedá vlézt)
			_col_box(Vector3(1.1, 0.42, 1.3), Transform3D(Basis.IDENTITY, Vector3(x, ROOF_Y + 0.21, low_z - 0.7)))
	# kabel a střídač
	_box(_b, Vector3(0.5, 0.7, 0.25), Vector3(23.2, ROOF_Y + 0.35, -20.9), Color(0.85, 0.86, 0.88), Basis.IDENTITY, true)
	_box(_b, Vector3(0.06, 0.06, 9.0), Vector3(23.0, ROOF_Y + 0.03, -16.2), Color(0.15, 0.15, 0.15))


## Články pod sklem panelu + hliníkový rám.
func _solar_cells(xf: Transform3D, size: Vector2) -> void:
	var n := xf.basis.z.normalized()
	var p := func(u: float, v: float, z: float) -> Vector3: return xf * Vector3(u - size.x * 0.5, v - size.y * 0.5, z)
	_quad(_gl, p.call(0.0, 0.0, -0.025), p.call(size.x, 0.0, -0.025), p.call(size.x, size.y, -0.025), p.call(0.0, size.y, -0.025), Color(0.82, 0.84, 0.86), n)
	var nx := 6
	var ny := 10
	var cw := (size.x - 0.04) / nx
	var ch := (size.y - 0.04) / ny
	for i in nx:
		for j in ny:
			var u0 := 0.02 + i * cw + 0.006
			var v0 := 0.02 + j * ch + 0.006
			var col := Color(0.07, 0.12, 0.3).lerp(Color(0.1, 0.16, 0.36), _rng.randf())
			_quad(_gl, p.call(u0, v0, -0.02), p.call(u0 + cw - 0.012, v0, -0.02), p.call(u0 + cw - 0.012, v0 + ch - 0.012, -0.02), p.call(u0, v0 + ch - 0.012, -0.02), col, n)
		for f: float in [0.33, 0.66]:
			var u := 0.02 + i * cw + cw * f
			_quad(_gl, p.call(u - 0.003, 0.02, -0.018), p.call(u + 0.003, 0.02, -0.018), p.call(u + 0.003, size.y - 0.02, -0.018), p.call(u - 0.003, size.y - 0.02, -0.018), Color(0.75, 0.77, 0.8), n)
	var al := Color(0.78, 0.8, 0.82)
	var fw := 0.035
	_gl.add_box(Vector3(size.x + fw * 2, fw, 0.05), p.call(size.x * 0.5, -fw * 0.5, -0.012), al, xf.basis, 0.0)
	_gl.add_box(Vector3(size.x + fw * 2, fw, 0.05), p.call(size.x * 0.5, size.y + fw * 0.5, -0.012), al, xf.basis, 0.0)
	_gl.add_box(Vector3(fw, size.y, 0.05), p.call(-fw * 0.5, size.y * 0.5, -0.012), al, xf.basis, 0.0)
	_gl.add_box(Vector3(fw, size.y, 0.05), p.call(size.x + fw * 0.5, size.y * 0.5, -0.012), al, xf.basis, 0.0)


const SKY_TILT := deg_to_rad(15.0)
const SKY_SIZE := Vector2(1.2, 1.2)
const SKY_CURB := 0.45


func _skylight_spots() -> Array[Vector3]:
	return [Vector3(27.0, 0, -17.6), Vector3(30.0, 0, -17.6), Vector3(33.0, 0, -17.6)]


func _skylights(spots: Array[Vector3]) -> void:
	var bas := panel_basis(SKY_TILT)
	var k := 9
	var curb_c := Color(0.62, 0.63, 0.65)
	var rise := SKY_SIZE.y * sin(SKY_TILT)
	var run := SKY_SIZE.y * cos(SKY_TILT)
	for s: Vector3 in spots:
		var y0 := ROOF_Y + SKY_CURB
		var front_z := s.z + run * 0.5
		var low := Vector3(s.x, y0, front_z)
		var center := low + bas * Vector3(0, SKY_SIZE.y * 0.5, 0)
		var xf := Transform3D(bas, center)
		_cw("lz_s%d" % k, SKY_SIZE, xf, "solar_strecha", ROOF_Y, false, 0.9)
		k += 1
		# obrubník (spodní část) a klínové boky
		var hx := SKY_SIZE.x * 0.5 + 0.08
		_box(_b, Vector3(hx * 2.0, SKY_CURB, 0.1), Vector3(s.x, ROOF_Y + SKY_CURB * 0.5, front_z + 0.05), curb_c, Basis.IDENTITY, true)
		_box(_b, Vector3(hx * 2.0, SKY_CURB + rise, 0.1), Vector3(s.x, ROOF_Y + (SKY_CURB + rise) * 0.5, s.z - run * 0.5 - 0.05), curb_c, Basis.IDENTITY, true)
		for e: float in [-1.0, 1.0]:
			var x := s.x + e * (hx - 0.04)
			_box(_b, Vector3(0.1, SKY_CURB, run + 0.2), Vector3(x, ROOF_Y + SKY_CURB * 0.5, s.z), curb_c, Basis.IDENTITY, true)
			for f: float in [-1.0, 1.0]:
				var xo := x + f * 0.05
				_b.add_tri(Vector3(xo, y0, front_z + 0.1), Vector3(xo, y0, s.z - run * 0.5 - 0.1), Vector3(xo, y0 + rise + 0.02, s.z - run * 0.5 - 0.1), curb_c, Vector3(f * e, 0, 0))
			_b.add_tri(Vector3(x - 0.05, y0, front_z + 0.1), Vector3(x + 0.05, y0, front_z + 0.1), Vector3(x + 0.05, y0 + rise + 0.02, s.z - run * 0.5 - 0.1), curb_c, Vector3(0, 1, 0.2))
			_b.add_tri(Vector3(x - 0.05, y0, front_z + 0.1), Vector3(x + 0.05, y0 + rise + 0.02, s.z - run * 0.5 - 0.1), Vector3(x - 0.05, y0 + rise + 0.02, s.z - run * 0.5 - 0.1), curb_c, Vector3(0, 1, 0.2))
		# rám okna
		var al := Color(0.3, 0.32, 0.35)
		var p := func(u: float, v: float) -> Vector3: return xf * Vector3(u - SKY_SIZE.x * 0.5, v - SKY_SIZE.y * 0.5, -0.01)
		_gl.add_box(Vector3(SKY_SIZE.x + 0.1, 0.05, 0.05), p.call(SKY_SIZE.x * 0.5, -0.025), al, bas, 0.0)
		_gl.add_box(Vector3(SKY_SIZE.x + 0.1, 0.05, 0.05), p.call(SKY_SIZE.x * 0.5, SKY_SIZE.y + 0.025), al, bas, 0.0)
		_gl.add_box(Vector3(0.05, SKY_SIZE.y, 0.05), p.call(-0.025, SKY_SIZE.y * 0.5), al, bas, 0.0)
		_gl.add_box(Vector3(0.05, SKY_SIZE.y, 0.05), p.call(SKY_SIZE.x + 0.025, SKY_SIZE.y * 0.5), al, bas, 0.0)
		# šachta pod světlíkem (bílé stěny)
		for e: float in [-1.0, 1.0]:
			_i.add_box(Vector3(0.03, 0.7, 1.2), Vector3(s.x + e * 0.61, SPA_H + 0.3, s.z), Color(0.96, 0.95, 0.93), Basis.IDENTITY, 0.0)
			_i.add_box(Vector3(1.2, 0.7, 0.03), Vector3(s.x, SPA_H + 0.3, s.z + e * 0.61), Color(0.96, 0.95, 0.93), Basis.IDENTITY, 0.0)


## Wellness v patře pod světlíky – vířivka, lehátka, rostliny.
func _wellness() -> void:
	var b := _i
	var x0 := 24.0
	var x1 := SPA.x + SPA_W * 0.5 - 0.3
	var z0 := SPA.z - SPA_D * 0.5 + 0.3
	var z1 := -13.6
	var y := 3.6
	b.add_box(Vector3(x1 - x0, 0.2, z1 - z0), Vector3((x0 + x1) * 0.5, y - 0.1, (z0 + z1) * 0.5), Color(0.86, 0.9, 0.92), Basis.IDENTITY, 0.0)
	# dlažba
	var tx := x0
	while tx < x1 - 0.01:
		b.add_box(Vector3(0.02, 0.005, z1 - z0), Vector3(tx, y + 0.003, (z0 + z1) * 0.5), Color(0.7, 0.75, 0.78), Basis.IDENTITY, 0.0)
		tx += 0.6
	b.add_box(Vector3(x1 - x0, SPA_H - y, 0.1), Vector3((x0 + x1) * 0.5, (SPA_H + y) * 0.5, z1), Color(0.75, 0.88, 0.86), Basis.IDENTITY, 0.0)
	b.add_box(Vector3(0.1, SPA_H - y, z1 - z0), Vector3(x0, (SPA_H + y) * 0.5, (z0 + z1) * 0.5), Color(0.75, 0.88, 0.86), Basis.IDENTITY, 0.0)
	# vířivka pod prostředním světlíkem
	var wp := Vector3(30.0, y, -17.6)
	b.add("cyl16", Transform3D(Basis.from_scale(Vector3(2.6, 0.6, 2.6)), wp + Vector3(0, 0.3, 0)), Color(0.92, 0.94, 0.95), 0.0)
	b.add("cyl16", Transform3D(Basis.from_scale(Vector3(2.25, 0.02, 2.25)), wp + Vector3(0, 0.55, 0)), Color(0.25, 0.75, 0.85), 0.0)
	for k in 10:
		var a := TAU * k / 10.0
		_bulbs.add("sphere", Transform3D(Basis.from_scale(Vector3.ONE * 0.06), wp + Vector3(cos(a) * 0.95, 0.4, sin(a) * 0.95)), Color(0.5, 0.95, 1.0), 0.0)
	# lehátka
	for lx: float in [27.0, 33.0]:
		var lp := Vector3(lx, y, -17.6)
		b.add_box(Vector3(0.7, 0.3, 1.9), lp + Vector3(0, 0.25, 0), Color(0.95, 0.95, 0.93), Basis.IDENTITY, 0.0)
		b.add_box(Vector3(0.7, 0.08, 0.7), lp + Vector3(0, 0.6, -0.7), Color(0.95, 0.95, 0.93), Basis(Vector3.RIGHT, 0.7), 0.0)
		b.add_box(Vector3(0.6, 0.04, 1.0), lp + Vector3(0, 0.42, 0.3), [Color(0.95, 0.55, 0.3), Color(0.35, 0.6, 0.85)][int(lx) % 2], Basis.IDENTITY, 0.0)
	for pp: Vector3 in [Vector3(25.0, y, -20.6), Vector3(35.0, y, -14.4), Vector3(25.0, y, -14.4)]:
		b.add("cyl10", Transform3D(Basis.from_scale(Vector3(0.5, 0.5, 0.5)), pp + Vector3(0, 0.25, 0)), Color(0.8, 0.55, 0.4), 0.0)
		for k in 7:
			var a := TAU * k / 7.0
			b.add_box(Vector3(0.08, 0.02, 0.9), pp + Vector3(cos(a) * 0.3, 1.0, sin(a) * 0.3), Color(0.3, 0.6, 0.3), Basis(Vector3.UP, -a + PI * 0.5) * Basis(Vector3.RIGHT, 0.6), 0.0)
		b.add("cyl6", Transform3D(Basis.from_scale(Vector3(0.06, 0.6, 0.06)), pp + Vector3(0, 0.75, 0)), Color(0.45, 0.32, 0.2), 0.0)
	_light(Vector3(30.0, 6.4, -17.0), Color(1.0, 0.85, 0.7), 1.2, 9.0)


# ------------------------------------------------------------------ kostel

const NAVE_W := 10.0
const NAVE_D := 18.0
const NAVE_H := 7.5


func _church() -> void:
	var b := _b
	var c := CHURCH
	var hw := NAVE_W * 0.5
	var hd := NAVE_D * 0.5
	var t := 0.6
	var z0 := c.z - hd   # průčelí
	_exclude.append(Rect2(c.x - hw - 4.5, 6.4, NAVE_W + 9.0, NAVE_D + 13.0))
	WorldMap.add_rect(Rect2(ORIGIN.x + c.x - hw, ORIGIN.z + z0, NAVE_W, NAVE_D), Color(0.85, 0.82, 0.75), "Kostel")
	_box(b, Vector3(NAVE_W + 0.3, 0.4, NAVE_D + 0.3), c + Vector3(0, 0.2, 0), STONE, Basis.IDENTITY, true)
	var wz := [-5.0, 0.0, 5.0]   # okna podél lodi (z vůči středu)
	var west := _frame(c + Vector3(-hw, 0, 0), -PI * 0.5)    # u = z - c.z
	var east := _frame(c + Vector3(hw, 0, 0), PI * 0.5)      # u = -(z - c.z)
	var gw := 1.2
	var gh := 3.0
	var v0 := 1.4
	var wh := []
	var eh := []
	for z: float in wz:
		wh.append([z - 0.75, z + 0.75, v0 - 0.1, v0 + gh + 0.1])
		eh.append([-z - 0.75, -z + 0.75, v0 - 0.1, v0 + gh + 0.1])
	_wall(b, west, NAVE_D - 2 * t, NAVE_H, wh, PLASTER, t)
	_wall(b, east, NAVE_D - 2 * t, NAVE_H, eh, PLASTER, t)
	var front := _frame(c + Vector3(0, 0, -hd), PI)
	_wall(b, front, NAVE_W, NAVE_H, [], PLASTER, t)
	var back := _frame(c + Vector3(0, 0, hd), 0.0)
	_wall(b, back, NAVE_W, NAVE_H, [], PLASTER, t)
	# vitráže: západ k1..3, východ k4..6
	var k := 1
	for side in 2:
		var fr: Transform3D = west if side == 0 else east
		for z: float in wz:
			var u := z if side == 0 else -z
			_church_window(b, fr, u, v0, gw, gh, t, k)
			k += 1
	# lizény a římsa
	for fr: Transform3D in [west, east]:
		for u: float in [-7.5, -2.5, 2.5, 7.5]:
			_box(b, Vector3(0.5, NAVE_H, 0.08), fr * Vector3(u, NAVE_H * 0.5, 0.04), PLASTER.darkened(0.05), fr.basis)
		_box(b, Vector3(NAVE_D + 0.4, 0.3, 0.3), fr * Vector3(0, NAVE_H - 0.1, 0.12), TRIM, fr.basis)
		_box(b, Vector3(NAVE_D - 0.9, 0.6, 0.08), fr * Vector3(0, 0.7, 0.04), STONE.lightened(0.1), fr.basis)
	_gable_roof(b, c + Vector3(0, NAVE_H, 0), NAVE_W + 0.4, NAVE_D + 0.2, 4.6, false, Color(0.55, 0.28, 0.2), PLASTER, 0.5)
	# presbytář (půlkruhový závěr)
	var ap := c + Vector3(0, 0, hd)
	b.add("cyl16", Transform3D(Basis.from_scale(Vector3(7.0, 6.0, 7.0)), ap + Vector3(0, 3.0, 0)), PLASTER, 0.0)
	b.add("cone7", Transform3D(Basis.from_scale(Vector3(7.6, 2.6, 7.6)), ap + Vector3(0, 7.3, 0)), Color(0.55, 0.28, 0.2), 0.0)
	_col_box(Vector3(6.0, 6.0, 3.6), Transform3D(Basis.IDENTITY, ap + Vector3(0, 3.0, 1.6)))
	# věž v ose průčelí
	var tw := 4.0
	var tc := Vector3(c.x, 0, z0 - tw * 0.5 + 0.3)
	var th := 17.0
	_box(b, Vector3(tw, th, tw), tc + Vector3(0, th * 0.5, 0), PLASTER, Basis.IDENTITY, true)
	for v: float in [NAVE_H - 0.1, 12.5, th]:
		_box(b, Vector3(tw + 0.3, 0.3, tw + 0.3), tc + Vector3(0, v, 0), TRIM)
	for e: float in [-1.0, 1.0]:
		for f: float in [-1.0, 1.0]:
			_box(b, Vector3(0.4, th, 0.4), tc + Vector3(e * (tw * 0.5 - 0.1), th * 0.5, f * (tw * 0.5 - 0.1)), PLASTER.darkened(0.05))
	# zvonová okna a hodiny
	for s in 4:
		var bas := Basis(Vector3.UP, s * PI * 0.5)
		var o := tc + bas * Vector3(0, 0, tw * 0.5 + 0.01)
		_box(b, Vector3(1.1, 1.8, 0.05), o + Vector3(0, 14.4, 0), Color(0.15, 0.13, 0.12), bas)
		for l in 5:
			_box(b, Vector3(1.0, 0.06, 0.1), o + bas * Vector3(0, 13.7 + l * 0.32, 0.04), Color(0.45, 0.33, 0.22), bas * Basis(Vector3.RIGHT, 0.5))
		var cp := o + Vector3(0, 11.0, 0) + bas * Vector3(0, 0, 0.02)
		b.add("cyl16", Transform3D(bas * Basis(Vector3.RIGHT, PI * 0.5) * Basis.from_scale(Vector3(1.4, 0.05, 1.4)), cp), Color(0.95, 0.93, 0.85), 0.0)
		b.add("cyl16", Transform3D(bas * Basis(Vector3.RIGHT, PI * 0.5) * Basis.from_scale(Vector3(1.55, 0.03, 1.55)), cp - bas * Vector3(0, 0, 0.02)), Color(0.75, 0.6, 0.25), 0.0)
		_box(b, Vector3(0.05, 0.5, 0.03), cp + bas * Vector3(0, 0.2, 0.05), Color(0.1, 0.1, 0.1), bas)
		_box(b, Vector3(0.05, 0.38, 0.03), cp + bas * Vector3(0.12, -0.1, 0.05), Color(0.1, 0.1, 0.1), bas * Basis(Vector3(0, 0, 1), 1.0))
	# barokní cibule s lucernou
	var green := Color(0.35, 0.58, 0.48)
	b.add("sphere_hi", Transform3D(Basis.from_scale(Vector3(4.2, 3.0, 4.2)), tc + Vector3(0, th + 1.2, 0)), green, 0.0)
	b.add("cyl10", Transform3D(Basis.from_scale(Vector3(1.4, 1.4, 1.4)), tc + Vector3(0, th + 3.2, 0)), PLASTER, 0.0)
	b.add("sphere_hi", Transform3D(Basis.from_scale(Vector3(1.9, 1.6, 1.9)), tc + Vector3(0, th + 4.4, 0)), green, 0.0)
	b.add("cone7", Transform3D(Basis.from_scale(Vector3(0.6, 1.8, 0.6)), tc + Vector3(0, th + 5.9, 0)), green, 0.0)
	_box(b, Vector3(0.08, 1.4, 0.08), tc + Vector3(0, th + 7.3, 0), Color(0.85, 0.7, 0.3))
	_box(b, Vector3(0.6, 0.08, 0.08), tc + Vector3(0, th + 7.5, 0), Color(0.85, 0.7, 0.3))
	# portál
	var pf := _frame(tc + Vector3(0, 0, -tw * 0.5), PI)
	_box(b, Vector3(2.4, 3.6, 0.3), pf * Vector3(0, 1.8, 0.1), STONE)
	_box(b, Vector3(1.6, 2.9, 0.1), pf * Vector3(0, 1.45, 0.22), Color(0.35, 0.2, 0.12), pf.basis)
	for e: float in [-1.0, 1.0]:
		_box(b, Vector3(0.05, 2.7, 0.04), pf * Vector3(e * 0.02, 1.4, 0.29), Color(0.25, 0.14, 0.08), pf.basis)
		_box(b, Vector3(0.06, 0.25, 0.06), pf * Vector3(e * 0.15, 1.3, 0.3), Color(0.8, 0.65, 0.3), pf.basis)
	_box(b, Vector3(2.0, 0.6, 0.12), pf * Vector3(0, 3.0, 0.27), TRIM)
	var nm := _label("SV. VAVŘINEC", pf * Vector3(0, 3.95, 0.3), PI, 36, Color(0.3, 0.22, 0.12), 0.005)
	nm.outline_size = 0
	for kk in 3:
		_box(b, Vector3(3.2 - kk * 0.4, 0.16, 1.4 - kk * 0.4), pf * Vector3(0, 0.08 + kk * 0.16, 0.8 - kk * 0.2), STONE.lightened(0.08), Basis.IDENTITY, true)
	# ohradní zeď s brankou, cesty a zahrada
	var wall_c := Color(0.8, 0.77, 0.7)
	var x0 := c.x - hw - 4.0
	var x1 := c.x + hw + 4.0
	var zf := 6.9
	var zb := c.z + hd + 5.0
	for seg: Array in [[Vector3(x0, 0, zf), Vector3(c.x - 1.4, 0, zf)], [Vector3(c.x + 1.4, 0, zf), Vector3(x1, 0, zf)], [Vector3(x0, 0, zf), Vector3(x0, 0, zb)], [Vector3(x1, 0, zf), Vector3(x1, 0, zb)], [Vector3(x0, 0, zb), Vector3(x1, 0, zb)]]:
		var a: Vector3 = seg[0]
		var e2: Vector3 = seg[1]
		var mid := (a + e2) * 0.5
		var size := Vector3(maxf(absf(e2.x - a.x), 0.4), 1.0, maxf(absf(e2.z - a.z), 0.4))
		_box(b, size, mid + Vector3(0, 0.5, 0), wall_c, Basis.IDENTITY, true)
		_box(b, size + Vector3(0.12, -0.88, 0.12), mid + Vector3(0, 1.04, 0), Color(0.55, 0.3, 0.22))
	for e: float in [-1.0, 1.0]:
		_box(b, Vector3(0.5, 1.8, 0.5), Vector3(c.x + e * 1.6, 0.9, zf), wall_c, Basis.IDENTITY, true)
		b.add("sphere", Transform3D(Basis.from_scale(Vector3.ONE * 0.45), Vector3(c.x + e * 1.6, 1.95, zf)), STONE, 0.0)
	var gravel := Color(0.78, 0.74, 0.66)
	_strip(b, c.x - 1.2, 6.4, c.x + 1.2, tc.z - tw * 0.5, 0.05, gravel, 0.05)
	for e: float in [-1.0, 1.0]:
		var px := c.x + e * (hw + 1.8)
		_strip(b, px - 1.0, zf + 0.5, px + 1.0, zb - 0.5, 0.05, gravel, 0.05)
	_strip(b, x0 + 0.5, zf + 0.5, x1 - 0.5, zf + 2.0, 0.05, gravel, 0.05)
	Props.sign_post(self, Vector3(c.x + 2.6, 0, zf - 0.6), PI, "Kostel sv. Vavřince", false, Color(0.85, 0.8, 0.68), Color(0.25, 0.18, 0.1), 1.3, 30)
	# růže podél zdí
	for kk in 16:
		var rx := x0 + 0.9 if kk < 8 else x1 - 0.9
		var rz := lerpf(zf + 3.0, zb - 1.0, (kk % 8) / 7.0)
		b.add("sphere", Transform3D(Basis.from_scale(Vector3(0.7, 0.55, 0.7)), Vector3(rx, 0.3, rz)), Color(0.3, 0.5, 0.28), 0.06)
		for f in 4:
			b.add("sphere", Transform3D(Basis.from_scale(Vector3.ONE * 0.1), Vector3(rx + _rng.randf_range(-0.25, 0.25), 0.5 + _rng.randf() * 0.1, rz + _rng.randf_range(-0.25, 0.25))), [Color(0.85, 0.15, 0.2), Color(0.98, 0.85, 0.9)][f % 2], 0.0)
	for e: float in [-1.0, 1.0]:
		Props.bench(b, Transform3D(Basis(Vector3.UP, e * PI * 0.5), Vector3(c.x + e * (hw + 3.3), 0, c.z + hd + 2.2)))
	# světlo uvnitř (v noci jím vitráže září)
	_light(c + Vector3(0, 3.5, 0), Color(1.0, 0.85, 0.6), 1.0, 12.0)
	# zvenku večer nasvícené průčelí
	_light(tc + Vector3(0, 6.0, -5.0), Color(1.0, 0.9, 0.7), 1.4, 14.0)


func _church_window(b: MeshBuilder, fr: Transform3D, u: float, v0: float, gw: float, gh: float, t: float, k: int) -> void:
	var stone := STONE.lightened(0.15)
	var vc := v0 + gh * 0.5
	# kamenné ostění a lomený záklenek nad oknem
	for e: float in [-1.0, 1.0]:
		_box(b, Vector3(0.18, gh + 0.2, 0.12), fr * Vector3(u + e * (gw * 0.5 + 0.12), vc, 0.04), stone, fr.basis)
		b.add_box(Vector3(0.06, gh + 0.2, t), fr * Vector3(u + e * (gw * 0.5 + 0.02), vc, -t * 0.5), stone.darkened(0.1), fr.basis, 0.0)
	_box(b, Vector3(gw + 0.5, 0.14, 0.22), fr * Vector3(u, v0 - 0.12, 0.08), stone, fr.basis)
	b.add_box(Vector3(gw + 0.1, 0.06, t), fr * Vector3(u, v0 + gh + 0.04, -t * 0.5), stone.darkened(0.1), fr.basis, 0.0)
	for e: float in [-1.0, 1.0]:
		var bas := fr.basis * Basis(Vector3(0, 0, 1), -e * 0.62)
		_box(b, Vector3(1.0, 0.18, 0.14), fr * Vector3(u + e * 0.4, v0 + gh + 0.45, 0.05), stone, bas)
	b.add("sphere", Transform3D(fr.basis.scaled(Vector3.ONE * 0.18), fr * Vector3(u, v0 + gh + 0.78, 0.06)), stone, 0.0)
	var gxf := Transform3D(fr.basis, fr * Vector3(u, vc, -0.12))
	_cw("lz_k%d" % k, Vector2(gw, gh), gxf, "vitraz_prach", 0.0, true, 1.0)
	_stained(gxf, gw, gh, k)
	# za vitráží tma kostela
	b.add_box(Vector3(gw + 0.1, gh + 0.1, 0.02), fr * Vector3(u, vc, -t - 0.1), Color(0.08, 0.07, 0.07), fr.basis, 0.0)


## Vitráž: olověná mřížka, barevné tabulky, dva medailony a lomený oblouk nahoře.
func _stained(xf: Transform3D, gw: float, gh: float, k: int) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 9100 + k * 31
	var n := xf.basis.z.normalized()
	var p := func(u: float, v: float, z: float) -> Vector3: return xf * Vector3(u - gw * 0.5, v - gh * 0.5, z)
	var deep := [Color(0.12, 0.22, 0.72), Color(0.18, 0.32, 0.8), Color(0.38, 0.16, 0.6), Color(0.1, 0.45, 0.62), Color(0.15, 0.28, 0.66)]
	var accent := [Color(0.85, 0.12, 0.14), Color(0.98, 0.72, 0.15), Color(0.22, 0.62, 0.28), Color(0.95, 0.48, 0.1), Color(0.75, 0.2, 0.55)]
	var warm := k % 2 == 0
	# olověný podklad
	_quad(_sg, p.call(0, 0, -0.05), p.call(gw, 0, -0.05), p.call(gw, gh, -0.05), p.call(0, gh, -0.05), LEAD, n)
	var nx := 5
	var ny := int(round(gh / 0.24))
	var cw := gw / nx
	var ch := gh / ny
	var ins := 0.012
	for i in nx:
		for j in ny:
			var border := i == 0 or i == nx - 1 or j == 0 or j == ny - 1
			var col: Color
			if border:
				col = accent[0] if (i + j) % 2 == 0 else accent[1]
				if warm:
					col = accent[2] if (i + j) % 2 == 0 else accent[1]
			else:
				col = deep[r.randi() % deep.size()]
				if r.randf() < 0.12:
					col = accent[r.randi() % accent.size()]
				if warm and r.randf() < 0.35:
					col = col.lerp(Color(0.95, 0.7, 0.2), 0.45)
			col = col.lightened(r.randf_range(0.0, 0.12))
			var u0 := i * cw + ins
			var v0 := j * ch + ins
			# křížová dělicí linka (kosočtverce) – každá tabulka na dva trojúhelníky s jinou světlostí
			var a: Vector3 = p.call(u0, v0, -0.045)
			var b2: Vector3 = p.call(u0 + cw - 2 * ins, v0, -0.045)
			var c2: Vector3 = p.call(u0 + cw - 2 * ins, v0 + ch - 2 * ins, -0.045)
			var d: Vector3 = p.call(u0, v0 + ch - 2 * ins, -0.045)
			if (i + j) % 2 == 0:
				_sg.add_tri(a, b2, c2, col, n)
				_sg.add_tri(a, c2, d, col.lightened(0.08), n)
			else:
				_sg.add_tri(a, b2, d, col, n)
				_sg.add_tri(b2, c2, d, col.lightened(0.08), n)
	# medailony
	var meds := [[Vector2(gw * 0.5, gh * 0.62), gw * 0.36], [Vector2(gw * 0.5, gh * 0.27), gw * 0.3]]
	for mi in meds.size():
		var m: Array = meds[mi]
		var ctr: Vector2 = m[0]
		var rad: float = m[1]
		var seg := 20
		var style := (k + mi) % 3
		for s in seg:
			var a0 := TAU * s / seg
			var a1 := TAU * (s + 1) / seg
			var o0 := ctr + Vector2(cos(a0), sin(a0)) * (rad + 0.03)
			var o1 := ctr + Vector2(cos(a1), sin(a1)) * (rad + 0.03)
			var i0 := ctr + Vector2(cos(a0), sin(a0)) * rad
			var i1 := ctr + Vector2(cos(a1), sin(a1)) * rad
			_quad(_sg, p.call(o0.x, o0.y, -0.04), p.call(o1.x, o1.y, -0.04), p.call(i1.x, i1.y, -0.04), p.call(i0.x, i0.y, -0.04), LEAD, n)
			var col: Color
			var tip := rad * 0.96
			match style:
				0:   # rozeta
					col = accent[0] if s % 2 == 0 else Color(0.98, 0.85, 0.35)
				1:   # slunce
					col = Color(0.98, 0.75, 0.2) if s % 2 == 0 else Color(0.95, 0.5, 0.12)
					tip = rad * (0.96 if s % 2 == 0 else 0.7)
				_:   # květ
					col = accent[4] if s % 4 < 2 else Color(0.95, 0.9, 0.95)
			var t0 := ctr + Vector2(cos(a0), sin(a0)) * tip
			var t1 := ctr + Vector2(cos(a1), sin(a1)) * tip
			_sg.add_tri(p.call(ctr.x, ctr.y, -0.041), p.call(t0.x, t0.y, -0.041), p.call(t1.x, t1.y, -0.041), col, n)
			if tip < rad * 0.9:
				_sg.add_tri(p.call(t0.x, t0.y, -0.041), p.call(i0.x, i0.y, -0.041), p.call(i1.x, i1.y, -0.041), deep[0].lightened(0.1), n)
				_sg.add_tri(p.call(t0.x, t0.y, -0.041), p.call(i1.x, i1.y, -0.041), p.call(t1.x, t1.y, -0.041), deep[0].lightened(0.1), n)
			# paprsky z olova
			if s % 2 == 0:
				var e0 := ctr + Vector2(cos(a0), sin(a0)) * rad
				var off := Vector2(-sin(a0), cos(a0)) * 0.008
				_quad(_sg, p.call(ctr.x + off.x, ctr.y + off.y, -0.038), p.call(e0.x + off.x, e0.y + off.y, -0.038), p.call(e0.x - off.x, e0.y - off.y, -0.038), p.call(ctr.x - off.x, ctr.y - off.y, -0.038), LEAD, n)
		# střed medailonu
		for s in 10:
			var a0 := TAU * s / 10.0
			var a1 := TAU * (s + 1) / 10.0
			var q0 := ctr + Vector2(cos(a0), sin(a0)) * rad * 0.22
			var q1 := ctr + Vector2(cos(a1), sin(a1)) * rad * 0.22
			_sg.add_tri(p.call(ctr.x, ctr.y, -0.036), p.call(q0.x, q0.y, -0.036), p.call(q1.x, q1.y, -0.036), Color(0.98, 0.9, 0.5), n)
	# lomený oblouk: kouty nad obloukem tmavě modré, olověná linka
	var spring := gh - gw * 0.95
	var apex := Vector2(gw * 0.5, gh - 0.03)
	var steps := 10
	for side: float in [-1.0, 1.0]:
		var base := Vector2(0.06 if side < 0.0 else gw - 0.06, spring)
		var corner := Vector2(0.0 if side < 0.0 else gw, gh)
		var ctrl := Vector2(base.x, gh - 0.12)
		var prev := base
		for s in range(1, steps + 1):
			var tt := float(s) / steps
			var pt := base.lerp(ctrl, tt).lerp(ctrl.lerp(apex, tt), tt)
			_sg.add_tri(p.call(corner.x, corner.y, -0.039), p.call(prev.x, prev.y, -0.039), p.call(pt.x, pt.y, -0.039), Color(0.06, 0.1, 0.32), n)
			var dir := (pt - prev).normalized()
			var off := Vector2(-dir.y, dir.x) * 0.014
			_quad(_sg, p.call(prev.x + off.x, prev.y + off.y, -0.037), p.call(pt.x + off.x, pt.y + off.y, -0.037), p.call(pt.x - off.x, pt.y - off.y, -0.037), p.call(prev.x - off.x, prev.y - off.y, -0.037), LEAD, n)
			prev = pt
		_sg.add_tri(p.call(corner.x, corner.y, -0.039), p.call(base.x, base.y, -0.039), p.call(corner.x, spring, -0.039), Color(0.06, 0.1, 0.32), n)


# ------------------------------------------------------------------ palmový skleník

func _palm_house() -> void:
	var b := _b
	var c := PALM
	var hw := PALM_W * 0.5
	var hd := PALM_D * 0.5
	var steel := Color(0.95, 0.96, 0.95)
	var brick := Color(0.62, 0.32, 0.25)
	var bays := 8
	var bay := PALM_W / bays
	var eave := 3.6
	_exclude.append(Rect2(c.x - hw - 1.0, c.z - hd - 1.0, PALM_W + 2.0, PALM_D + 2.0))
	WorldMap.add_rect(Rect2(ORIGIN.x + c.x - hw, ORIGIN.z + c.z - hd, PALM_W, PALM_D), Color(0.7, 0.85, 0.8), "Palmový skleník")
	# průčelí míří k ulici (-Z): rámec s yaw = PI
	var front := _frame(c + Vector3(0, 0, -hd), PI)
	var back := _frame(c + Vector3(0, 0, hd), 0.0)
	var left := _frame(c + Vector3(-hw, 0, 0), -PI * 0.5)
	var right := _frame(c + Vector3(hw, 0, 0), PI * 0.5)
	var lower := Vector2(0.55, 1.95)
	var upper := Vector2(2.05, 3.45)
	var k := 1
	for side in 4:
		var fr: Transform3D = [front, back, left, right][side]
		var length: float = PALM_W if side < 2 else PALM_D
		var nb := bays if side < 2 else 4
		var bw := length / nb
		# cihlový sokl
		var door := side == 0
		for i in nb:
			var u0 := -length * 0.5 + i * bw
			var u1 := u0 + bw
			var uc := (u0 + u1) * 0.5
			var is_door := door and (i == 3 or i == 4)
			if not is_door:
				_box(b, Vector3(bw, 0.55, 0.3), fr * Vector3(uc, 0.275, -0.15), brick, fr.basis, true)
			# sloupek (uprostřed vchodu ne)
			if not (door and i == 4):
				_box(b, Vector3(0.12, eave, 0.14), fr * Vector3(u0, eave * 0.5, -0.07), steel, fr.basis, true)
			# příčky
			for v: float in [lower.y + 0.05, upper.y + 0.075]:
				_box(b, Vector3(bw, 0.1 if v < 3.0 else 0.15, 0.14), fr * Vector3(uc, v, -0.07), steel, fr.basis)
			_box(b, Vector3(bw, 0.06, 0.14), fr * Vector3(uc, lower.x - 0.03, -0.07), steel, fr.basis)
			var gw := bw - 0.12
			var lxf := Transform3D(fr.basis, fr * Vector3(uc, (lower.x + lower.y) * 0.5, -0.07))
			var uxf := Transform3D(fr.basis, fr * Vector3(uc, (upper.x + upper.y) * 0.5, -0.07))
			if side == 0 and not is_door:
				_cw("lz_p%d" % k, Vector2(gw, lower.y - lower.x), lxf, "palmovy_sklenik", 0.0, false, 1.0)
				_cw("lz_p%d" % (k + 6), Vector2(gw, upper.y - upper.x), uxf, "palmovy_sklenik", 0.0, false, 1.0)
				k += 1
			elif is_door:
				# vchod 2 m uprostřed, křídla dveří otevřená dovnitř, vedle pevné sklo
				var e := -1.0 if i == 3 else 1.0
				var jamb := e * 1.0
				var outer := u0 if i == 3 else u1
				var pw := absf(outer - jamb) - 0.1
				var pc := (outer + jamb) * 0.5
				_box(b, Vector3(pw + 0.1, 0.55, 0.3), fr * Vector3(pc, 0.275, -0.15), brick, fr.basis, true)
				_glass(Vector2(pw, lower.y - lower.x), Transform3D(fr.basis, fr * Vector3(pc, (lower.x + lower.y) * 0.5, -0.07)))
				_box(b, Vector3(0.12, 2.1, 0.14), fr * Vector3(jamb, 1.05, -0.07), steel, fr.basis, true)
				var leaf := fr.basis * Basis(Vector3.UP, PI * 0.5)
				_glass(Vector2(0.9, 2.0), Transform3D(leaf, fr * Vector3(jamb - e * 0.06, 1.05, -0.55)), true)
				_box(b, Vector3(0.9, 0.06, 0.06), fr * Vector3(jamb - e * 0.06, 2.08, -0.55), steel, leaf, false)
				_glass(Vector2(gw, upper.y - upper.x), uxf)
				_box(b, Vector3(bw, 0.1, 0.14), fr * Vector3(uc, 2.12, -0.07), steel, fr.basis)
			else:
				_glass(Vector2(gw, lower.y - lower.x), lxf)
				_glass(Vector2(gw, upper.y - upper.x), uxf)
		_box(b, Vector3(0.12, eave, 0.14), fr * Vector3(length * 0.5, eave * 0.5, -0.07), steel, fr.basis, true)
		_box(b, Vector3(length + 0.1, 0.18, 0.3), fr * Vector3(0, eave + 0.09, -0.1), steel, fr.basis)
	# práh vstupu
	_box(b, Vector3(bay * 2.0, 0.08, 0.6), front * Vector3(0, 0.04, 0.0), STONE, Basis.IDENTITY, false)
	# střecha: boční pultové skleněné střechy, střední vysoká loď s valenou klenbou
	var mid_w := bay * 2.0 + 0.6
	var mid_h := 6.4
	var ribs := 8
	for side: float in [-1.0, 1.0]:
		var xo := c.x + side * (mid_w * 0.5)
		var xe := c.x + side * hw
		var w := absf(xe - xo)
		var y_hi := 5.0
		var slope := atan2(y_hi - eave, w)
		var slen := w / cos(slope)
		var bas := Basis(Vector3(0, 0, 1), side * -slope)
		var ctr := Vector3((xo + xe) * 0.5, (eave + y_hi) * 0.5 + 0.1, c.z)
		_glass_slab(Vector2(slen, PALM_D), Transform3D(bas * Basis(Vector3.RIGHT, -PI * 0.5), ctr))
		for i in ribs + 1:
			var z := c.z - hd + i * (PALM_D / ribs)
			b.add_box(Vector3(slen, 0.08, 0.08), Vector3(ctr.x, ctr.y + 0.02, z), steel, bas, 0.0)
		for e: float in [-1.0, 1.0]:
			_gb_tri(Vector3(xe, eave + 0.18, c.z + e * hd), Vector3(xo, eave + 0.18, c.z + e * hd), Vector3(xo, y_hi, c.z + e * hd))
		# boční stěnka střední lodi nad pultovou střechou
		var wf := _frame(Vector3(xo, 0, c.z), side * PI * 0.5)
		for i in 4:
			var u0 := -hd + i * (PALM_D / 4.0)
			_glass(Vector2(PALM_D / 4.0 - 0.1, mid_h - y_hi - 0.1), Transform3D(wf.basis, wf * Vector3(u0 + PALM_D / 8.0, (mid_h + y_hi) * 0.5, 0)), false)
			_box(b, Vector3(0.1, mid_h - y_hi, 0.1), wf * Vector3(u0, (mid_h + y_hi) * 0.5, 0), steel, wf.basis)
	# valená klenba
	var segs := 8
	var rad := mid_w * 0.5
	for s in segs:
		var a0 := PI * s / segs
		var a1 := PI * (s + 1) / segs
		var p0 := Vector3(c.x + cos(a0) * rad, mid_h + sin(a0) * rad * 0.7, 0)
		var p1 := Vector3(c.x + cos(a1) * rad, mid_h + sin(a1) * rad * 0.7, 0)
		var mid := (p0 + p1) * 0.5
		var d := p1 - p0
		if d.x < 0.0:
			d = -d
		var bas := Basis(Vector3(0, 0, 1), atan2(d.y, d.x))
		_glass_slab(Vector2(d.length(), PALM_D), Transform3D(bas * Basis(Vector3.RIGHT, -PI * 0.5), Vector3(mid.x, mid.y + 0.02, c.z)))
		for i in ribs + 1:
			var z := c.z - hd + i * (PALM_D / ribs)
			b.add_box(Vector3(d.length() + 0.02, 0.08, 0.08), Vector3(mid.x, mid.y + 0.04, z), steel, bas, 0.0)
	# štíty klenby (půlkruhová okna z paprsků)
	for e: float in [-1.0, 1.0]:
		var z := c.z + e * hd
		for s in segs:
			var a0 := PI * s / segs
			var a1 := PI * (s + 1) / segs
			var cc := Vector3(c.x, eave + 0.2, z)
			var q0 := Vector3(c.x + cos(a0) * rad, mid_h + sin(a0) * rad * 0.7, z)
			var q1 := Vector3(c.x + cos(a1) * rad, mid_h + sin(a1) * rad * 0.7, z)
			b.add_box(Vector3(0.06, q0.distance_to(cc), 0.06), (cc + q0) * 0.5, steel, MeshBuilder.basis_y(q0 - cc), 0.0)
			_gb_tri(cc, q0, q1)
		_gb_tri(Vector3(c.x - rad, eave + 0.2, z), Vector3(c.x - rad, mid_h, z), Vector3(c.x + rad, mid_h, z))
		_gb_tri(Vector3(c.x - rad, eave + 0.2, z), Vector3(c.x + rad, mid_h, z), Vector3(c.x + rad, eave + 0.2, z))
	# hřebenová lucerna a vlajka
	b.add_box(Vector3(0.3, 0.3, PALM_D + 0.2), Vector3(c.x, mid_h + rad * 0.7 + 0.1, c.z), steel)
	b.add("sphere", Transform3D(Basis.from_scale(Vector3.ONE * 0.35), Vector3(c.x, mid_h + rad * 0.7 + 0.35, c.z - hd)), Color(0.85, 0.72, 0.3), 0.0)
	var nm := _label("PALMOVÝ SKLENÍK", front * Vector3(0, eave + 0.45, 0.1), PI, 48, Color(0.2, 0.35, 0.25), 0.006)
	Props.board_behind(nm, Color(0.95, 0.96, 0.92), Vector2(0.12, 0.05), 0.04, Color(0.2, 0.35, 0.25))
	_palm_interior()


## Šikmé dekorativní sklo střechy (bez kolize).
func _glass_slab(size: Vector2, xf: Transform3D) -> void:
	_glass(size, xf, false)


var _gable_mesh: MeshBuilder

func _gb_tri(a: Vector3, b2: Vector3, c2: Vector3) -> void:
	if _gable_mesh == null:
		_gable_mesh = MeshBuilder.new(1160)
		call_deferred("_commit_gable")
	_gable_mesh.add_tri(a, b2, c2, Color(0.55, 0.68, 0.72), Vector3(0, 0, 1))
	_gable_mesh.add_tri(a, c2, b2, Color(0.55, 0.68, 0.72), Vector3(0, 0, -1))


func _commit_gable() -> void:
	var mi := MeshInstance3D.new()
	mi.name = "PalmGables"
	mi.mesh = _gable_mesh.commit(Mats.glass_static())
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


func _palm_interior() -> void:
	var b := _i
	var c := PALM
	var hw := PALM_W * 0.5 - 0.3
	var hd := PALM_D * 0.5 - 0.3
	# cesta od vchodu a záhony
	_strip(b, c.x - 1.0, c.z - hd, c.x + 1.0, c.z + hd, 0.04, Color(0.75, 0.68, 0.55), 0.04)
	_strip(b, c.x - hw, c.z - 0.8, c.x + hw, c.z + 0.8, 0.045, Color(0.75, 0.68, 0.55), 0.045)
	for e: float in [-1.0, 1.0]:
		for f: float in [-1.0, 1.0]:
			var bc := Vector3(c.x + e * (hw * 0.5 + 0.5), 0, c.z + f * (hd * 0.5 + 0.4))
			b.add_box(Vector3(hw - 1.4, 0.25, hd - 1.2), bc + Vector3(0, 0.125, 0), Color(0.35, 0.24, 0.16), Basis.IDENTITY, 0.0)
			b.add_box(Vector3(hw - 1.2, 0.2, 0.1), bc + Vector3(0, 0.1, -f * (hd - 1.2) * 0.5), STONE, Basis.IDENTITY, 0.0)
	# jezírko s kameny
	var pp := Vector3(c.x + 5.0, 0, c.z + 2.6)
	b.add("cyl16", Transform3D(Basis.from_scale(Vector3(2.6, 0.3, 1.8)), pp + Vector3(0, 0.15, 0)), STONE, 0.0)
	var water := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 1.15
	cm.bottom_radius = 1.15
	cm.height = 0.02
	water.mesh = cm
	water.material_override = Mats.water()
	water.transform = Transform3D(Basis.from_scale(Vector3(1.0, 1.0, 0.68)), pp + Vector3(0, 0.27, 0))
	add_child(water)
	for kk in 3:
		b.add("cyl10", Transform3D(Basis.from_scale(Vector3(0.28, 0.06, 0.28)), pp + Vector3(-0.5 + kk * 0.5, 0.31, 0.1 * kk)), Color(0.85, 0.3, 0.3) if kk == 1 else Color(0.3, 0.6, 0.3), 0.0)
	# palmy a banánovníky
	var spots := [Vector3(-6.0, 0, -2.2), Vector3(-6.4, 0, 2.6), Vector3(-2.6, 0, 3.0), Vector3(2.8, 0, -2.6), Vector3(6.0, 0, -2.0), Vector3(0.0, 0, 3.4), Vector3(-3.0, 0, -2.6)]
	for i in spots.size():
		var sp: Vector3 = c + spots[i]
		if i == 5:
			_palm(b, sp, 6.6, 1.15)   # vysoká palma uprostřed pod klenbou
		elif i % 3 == 1:
			_banana(b, sp)
		else:
			_palm(b, sp, _rng.randf_range(3.0, 3.6), 0.85)
	# kapradiny a kvetoucí keře
	for kk in 26:
		var fp := c + Vector3(_rng.randf_range(-hw + 0.8, hw - 0.8), 0.25, _rng.randf_range(-hd + 0.6, hd - 0.6))
		if absf(fp.x - c.x) < 1.3 or absf(fp.z - c.z) < 1.1 or fp.distance_to(pp) < 1.6:
			continue
		if kk % 3 == 0:
			for l in 3:
				b.add("sphere", Transform3D(Basis.from_scale(Vector3.ONE * 0.13), fp + Vector3(_rng.randf_range(-0.2, 0.2), 0.45 + _rng.randf() * 0.15, _rng.randf_range(-0.2, 0.2))), [Color(0.95, 0.35, 0.5), Color(0.98, 0.6, 0.2), Color(0.9, 0.9, 0.3)][kk % 3], 0.0)
			b.add("sphere", Transform3D(Basis.from_scale(Vector3(0.7, 0.6, 0.7)), fp + Vector3(0, 0.25, 0)), Color(0.25, 0.5, 0.25), 0.05)
		else:
			for l in 7:
				var a := TAU * l / 7.0 + _rng.randf() * 0.3
				b.add_box(Vector3(0.12, 0.02, 0.75), fp + Vector3(cos(a) * 0.3, 0.2, sin(a) * 0.3), Color(0.25, 0.55, 0.25), Basis(Vector3.UP, -a + PI * 0.5) * Basis(Vector3.RIGHT, 0.45), 0.0)
	# lavička a cedulka
	Props.bench(b, Transform3D(Basis(Vector3.UP, PI), c + Vector3(-3.0, 0, 0.9 + 0.8)))
	_light(c + Vector3(0, 3.0, 0), Color(1.0, 0.9, 0.7), 1.0, 10.0)


func _palm(b: MeshBuilder, p: Vector3, h: float, s: float) -> void:
	var segs := 7
	var lean := Vector3(_rng.randf_range(-0.12, 0.12), 0, _rng.randf_range(-0.12, 0.12))
	var top := p
	for k in segs:
		var tt := float(k) / segs
		var a := p + Vector3(0, h * tt, 0) + lean * h * tt * tt
		var e2 := p + Vector3(0, h * (tt + 1.0 / segs), 0) + lean * h * (tt + 1.0 / segs) * (tt + 1.0 / segs)
		b.add("cyl6", Transform3D(MeshBuilder.basis_y(e2 - a) * Basis.from_scale(Vector3(0.26 * s - tt * 0.06, (e2 - a).length() * 1.04, 0.26 * s - tt * 0.06)), (a + e2) * 0.5), Color(0.5, 0.38, 0.25).darkened(0.08 * (k % 2)), 0.02)
		top = e2
	# listy (vějíř dlouhých převislých listů)
	var leaves := 9
	for l in leaves:
		var a := TAU * l / leaves + _rng.randf() * 0.25
		var dir := Vector3(cos(a), 0, sin(a))
		var side := Vector3(-dir.z, 0, dir.x)
		var length := 2.0 * s
		var prev := top
		var parts := 5
		for q in parts:
			var tt := float(q + 1) / parts
			var pt := top + dir * length * tt + Vector3(0, 0.5 * s * tt - 1.3 * s * tt * tt, 0)
			var w := 0.32 * s * sin(tt * PI * 0.9 + 0.2)
			var col := Color(0.22, 0.52, 0.22).lerp(Color(0.35, 0.62, 0.28), tt)
			b.add_tri(prev - side * w * 0.7, prev + side * w * 0.7, pt + side * w, col, Vector3.UP)
			b.add_tri(prev - side * w * 0.7, pt + side * w, pt - side * w, col, Vector3.UP)
			b.add_tri(prev - side * w * 0.7, pt + side * w, prev + side * w * 0.7, col.darkened(0.2), Vector3.DOWN)
			b.add_tri(prev - side * w * 0.7, pt - side * w, pt + side * w, col.darkened(0.2), Vector3.DOWN)
			prev = pt
	for k in 3:
		b.add("sphere", Transform3D(Basis.from_scale(Vector3.ONE * 0.14 * s), top + Vector3(cos(k * 2.1) * 0.15, -0.15, sin(k * 2.1) * 0.15)), Color(0.45, 0.3, 0.15), 0.0)


func _banana(b: MeshBuilder, p: Vector3) -> void:
	b.add("cyl6", Transform3D(Basis.from_scale(Vector3(0.22, 1.6, 0.22)), p + Vector3(0, 0.8, 0)), Color(0.4, 0.55, 0.3), 0.02)
	for l in 6:
		var a := TAU * l / 6.0 + 0.3
		var dir := Vector3(cos(a), 0, sin(a))
		var side := Vector3(-dir.z, 0, dir.x)
		var root := p + Vector3(0, 1.5 + (l % 2) * 0.25, 0)
		var tip := root + dir * 1.5 + Vector3(0, 0.45 - (l % 3) * 0.35, 0)
		var mid := (root + tip) * 0.5 + Vector3(0, 0.25, 0)
		var w := 0.36
		var col := Color(0.3, 0.6, 0.28)
		for pr: Array in [[root, mid], [mid, tip]]:
			var a0: Vector3 = pr[0]
			var a1: Vector3 = pr[1]
			var w0 := w * (0.4 if a0 == root else 1.0)
			var w1 := w * (1.0 if a1 == mid else 0.1)
			_quad(b, a0 - side * w0, a0 + side * w0, a1 + side * w1, a1 - side * w1, col, Vector3.UP)
			_quad(b, a0 - side * w0, a1 - side * w1, a1 + side * w1, a0 + side * w0, col.darkened(0.25), Vector3.DOWN)


# ------------------------------------------------------------------ Mořský svět (akvárium)

func _aquarium() -> void:
	var b := _b
	var c := AQUA
	var hw := AQUA_W * 0.5
	var hd := AQUA_D * 0.5
	var t := 0.3
	var h := 5.0
	var facade := Color(0.25, 0.55, 0.68)
	_exclude.append(Rect2(c.x - hw - 1.0, c.z - hd - 1.0, AQUA_W + 2.0, AQUA_D + 3.0))
	WorldMap.add_rect(Rect2(ORIGIN.x + c.x - hw, ORIGIN.z + c.z - hd, AQUA_W, AQUA_D), Color(0.35, 0.6, 0.75), "Mořský svět")
	var front := _frame(c + Vector3(0, 0, hd), 0.0)
	_wall(b, front, AQUA_W, h, [[-1.1, 1.1, 0.0, 2.7], [4.0, 6.4, 1.0, 2.4]], facade, t)
	_wall(b, _frame(c + Vector3(0, 0, -hd), PI), AQUA_W, h, [], facade, t)
	_wall(b, _frame(c + Vector3(-hw, 0, 0), -PI * 0.5), AQUA_D - 2 * t, h, [], facade, t)
	_wall(b, _frame(c + Vector3(hw, 0, 0), PI * 0.5), AQUA_D - 2 * t, h, [], facade, t)
	for u: float in [5.2]:
		_deco_window(b, front, u - 1.2, u + 1.2, 1.0, 2.4, Color(0.9, 0.95, 0.98), t, Color(0.1, 0.25, 0.4), Color(0.2, 0.45, 0.65))
	# vlny na fasádě
	for row in 3:
		for kk in 16:
			var u := -hw + 0.5 + kk * 1.0
			var v := 3.1 + row * 0.55
			b.add_box(Vector3(0.9, 0.12, 0.06), front * Vector3(u, v + sin(kk * 1.3 + row) * 0.08, 0.03), facade.lightened(0.25 + row * 0.1), Basis(Vector3(0, 0, 1), sin(kk * 0.9) * 0.2), 0.0)
	_box(b, Vector3(AQUA_W + 0.3, 0.3, AQUA_D + 0.3), c + Vector3(0, h + 0.15, 0), Color(0.9, 0.95, 0.98))
	_box(b, Vector3(AQUA_W - 0.4, 0.2, AQUA_D - 0.4), c + Vector3(0, h - 0.1, 0), Color(0.12, 0.16, 0.22), Basis.IDENTITY, true)
	# vchod: prosklené dveře rozjeté do stran, stříška
	for e: float in [-1.0, 1.0]:
		_glass(Vector2(1.0, 2.5), Transform3D(Basis.IDENTITY, front * Vector3(e * 1.65, 1.3, -0.1)), false)
	_box(b, Vector3(3.4, 0.15, 1.6), front * Vector3(0, 2.95, 0.8), Color(0.9, 0.95, 0.98))
	var neon := Props.neon_sign(self, "MOŘSKÝ SVĚT", front * Vector3(0, 4.55, 0.1), 0.0, 0.5, Color(0.3, 0.85, 1.0))
	neon.name = "AquaSign"
	# velká ryba nad vchodem
	var fish := _fish_mesh(1)
	var fm := MeshInstance3D.new()
	fm.mesh = fish
	fm.transform = Transform3D(Basis.from_scale(Vector3.ONE * 6.0), front * Vector3(-5.2, 4.3, 0.3))
	add_child(fm)
	# podlaha a strop haly
	_strip(_i, c.x - hw + t, c.z - hd + t, c.x + hw - t, c.z + hd - t, 0.05, Color(0.3, 0.36, 0.44), 0.05)
	_strip(_i, c.x - 1.0, c.z + hd - t, c.x + 1.0, c.z + hd + 1.5, 0.06, STONE, 0.06)
	for kk in 6:
		_bulbs.add("sphere", Transform3D(Basis.from_scale(Vector3(0.2, 0.05, 0.2)), Vector3(c.x - 5.0 + kk * 2.0, h - 0.22, c.z - 1.0)), Color(0.6, 0.85, 1.0), 0.0)
	# nádrže (sklo míří do haly)
	var bw := -19.5   # z skla u zadní stěny
	var tanks := [
		["lz_a1", Transform3D(Basis.IDENTITY, Vector3(c.x - 3.6, 1.55, bw)), Vector2(4.0, 1.9), 1.7, "utes"],
		["lz_a2", Transform3D(Basis.IDENTITY, Vector3(c.x + 3.6, 1.55, bw)), Vector2(4.0, 1.9), 1.7, "reka"],
		["lz_a3", Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(c.x - hw + t + 1.5, 1.55, c.z - 0.3)), Vector2(4.4, 1.9), 1.4, "laguna"],
		["lz_a4", Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(c.x + hw - t - 1.5, 1.55, c.z - 0.3)), Vector2(4.4, 1.9), 1.4, "more"],
		["lz_a5", Transform3D(Basis(Vector3.UP, PI), Vector3(c.x - 4.4, 1.55, c.z + hd - t - 1.5)), Vector2(2.6, 1.7), 1.4, "meduzy"],
	]
	for tk: Array in tanks:
		_tank(tk[0], tk[1], tk[2], tk[3], tk[4])
	# zadní příčka mezi nádržemi a boční příčky (aby nádrže byly „ve zdi")
	var part := Color(0.2, 0.32, 0.45)
	var by := Transform3D(Basis.IDENTITY, Vector3(c.x, 0, bw))
	_wall(_i, by, AQUA_W - 2 * t - 3.0, h - 0.2, [[-5.6, -1.6, 0.6, 2.5], [1.6, 5.6, 0.6, 2.5]], part, 0.2)
	# boční příčky od zadní příčky až k nádrži s medúzami (z -19.5 .. -9.3)
	var zc := (bw + c.z + hd - t - 1.5) * 0.5
	var slen := (c.z + hd - t - 1.5) - bw
	var off := c.z - 0.3 - zc
	var sl := Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(c.x - hw + t + 1.5, 0, zc))
	_wall(_i, sl, slen, h - 0.2, [[-off - 2.2, -off + 2.2, 0.6, 2.5]], part, 0.2)
	var sr := Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(c.x + hw - t - 1.5, 0, zc))
	_wall(_i, sr, slen, h - 0.2, [[off - 2.2, off + 2.2, 0.6, 2.5]], part, 0.2)
	var fx := Transform3D(Basis(Vector3.UP, PI), Vector3(c.x - 3.7, 0, c.z + hd - t - 1.5))
	_wall(_i, fx, 5.0, h - 0.2, [[-0.6, 2.0, 0.7, 2.4]], part, 0.2)
	# lavičky, stupínky pro děti, cedulky
	for e: float in [-1.0, 1.0]:
		_box(_i, Vector3(2.2, 0.45, 0.5), Vector3(c.x + e * 2.2, 0.27, c.z - 1.0), Color(0.55, 0.38, 0.25), Basis.IDENTITY, true)
	for tk: Array in tanks:
		var xf: Transform3D = tk[1]
		var sp := xf * Vector3(0.8, 0, 0.45)
		_box(_i, Vector3(0.7, 0.22, 0.4), Vector3(sp.x, 0.16, sp.z), Color(0.95, 0.75, 0.2), xf.basis, true)
		var names := {"utes": "Korálový útes", "laguna": "Laguna", "reka": "Řeka a mangrovy", "more": "Otevřené moře", "meduzy": "Medúzy"}
		var lp := xf * Vector3(-float(tk[2].x) * 0.5 + 0.5, 2.75, 0.02)
		var l := _label(str(names[tk[4]]), lp, xf.basis.get_euler().y, 28, Color(0.9, 0.97, 1.0), 0.005)
		l.outline_size = 0
	_light(c + Vector3(0, 3.8, -0.5), Color(0.6, 0.8, 1.0), 1.4, 14.0, true)
	# světelné vlny na stropě
	for row in 4:
		for kk in 10:
			var px := c.x - 5.4 + kk * 1.2
			var pz := c.z - 4.5 + row * 2.4
			_bulbs.add_box(Vector3(1.0, 0.03, 0.08), Vector3(px, h - 0.23, pz + sin(kk * 0.9 + row) * 0.25), Color(0.4, 0.75, 1.0), Basis(Vector3.UP, sin(kk * 0.7 + row) * 0.4), 0.0)


## Akvárium: sklo (CleanableWindow) + nádrž za ním s pískem, kameny, rostlinami a rybami.
func _tank(id: String, xf: Transform3D, size: Vector2, depth: float, kind: String) -> void:
	var b := _i
	_cw(id, size, xf, "akvarium_otisky", 0.0, false, 1.05)
	var n := xf.basis.z
	var p := func(u: float, v: float, z: float) -> Vector3: return xf * Vector3(u, v, z)
	var hw := size.x * 0.5
	var hh := size.y * 0.5
	var meduzy := kind == "meduzy"
	# zadní stěna s přechodem barev (od hlubin nahoru do světla)
	var bands := 7
	for k in bands:
		var v0 := -hh - 0.1 + k * (size.y + 0.3) / bands
		var v1 := v0 + (size.y + 0.3) / bands
		var col := Color(0.03, 0.12, 0.28).lerp(Color(0.15, 0.5, 0.7), float(k) / bands)
		if meduzy:
			col = Color(0.02, 0.03, 0.12).lerp(Color(0.08, 0.12, 0.35), float(k) / bands)
		_quad(b, p.call(-hw - 0.1, v0, -depth), p.call(hw + 0.1, v0, -depth), p.call(hw + 0.1, v1, -depth), p.call(-hw - 0.1, v1, -depth), col, n)
	# boky a strop nádrže
	for e: float in [-1.0, 1.0]:
		_quad(b, p.call(e * (hw + 0.1), -hh - 0.1, 0.0), p.call(e * (hw + 0.1), -hh - 0.1, -depth), p.call(e * (hw + 0.1), hh + 0.2, -depth), p.call(e * (hw + 0.1), hh + 0.2, 0.0), Color(0.05, 0.18, 0.32), xf.basis.x * -e)
	_quad(b, p.call(-hw - 0.1, hh + 0.2, 0.0), p.call(hw + 0.1, hh + 0.2, 0.0), p.call(hw + 0.1, hh + 0.2, -depth), p.call(-hw - 0.1, hh + 0.2, -depth), Color(0.4, 0.7, 0.85), -xf.basis.y)
	# písek a kameny
	var sand := Color(0.85, 0.78, 0.58) if not meduzy else Color(0.25, 0.25, 0.32)
	_quad(b, p.call(-hw - 0.1, -hh + 0.05, 0.0), p.call(hw + 0.1, -hh + 0.05, 0.0), p.call(hw + 0.1, -hh + 0.2, -depth), p.call(-hw - 0.1, -hh + 0.2, -depth), sand, xf.basis.y)
	var r := RandomNumberGenerator.new()
	r.seed = hash(id)
	for k in (6 if not meduzy else 3):
		var rp: Vector3 = p.call(r.randf_range(-hw + 0.3, hw - 0.3), -hh + 0.12, -r.randf_range(0.4, depth - 0.2))
		b.add("sphere", Transform3D(xf.basis * Basis.from_scale(Vector3(r.randf_range(0.3, 0.7), r.randf_range(0.2, 0.45), r.randf_range(0.3, 0.5))), rp), Color(0.45, 0.42, 0.4).lerp(Color(0.6, 0.55, 0.48), r.randf()), 0.05)
	match kind:
		"utes", "laguna":
			var corals := [Color(0.95, 0.4, 0.45), Color(0.98, 0.6, 0.25), Color(0.7, 0.35, 0.85), Color(0.95, 0.85, 0.35), Color(0.3, 0.8, 0.7)]
			for k in 14:
				var cp: Vector3 = p.call(r.randf_range(-hw + 0.2, hw - 0.2), -hh + 0.15, -r.randf_range(0.3, depth - 0.15))
				var cc: Color = corals[k % corals.size()]
				if k % 3 == 0:
					b.add("sphere", Transform3D(Basis.from_scale(Vector3(0.3, 0.22, 0.3)), cp + Vector3(0, 0.1, 0)), cc, 0.08)
				else:
					for br in 4:
						var a := r.randf() * TAU
						var tip := cp + Vector3(cos(a) * 0.12, r.randf_range(0.25, 0.5), sin(a) * 0.12)
						b.add("cyl6", Transform3D(MeshBuilder.basis_y(tip - cp) * Basis.from_scale(Vector3(0.05, (tip - cp).length(), 0.05)), (cp + tip) * 0.5), cc, 0.0)
						b.add("sphere", Transform3D(Basis.from_scale(Vector3.ONE * 0.08), tip), cc.lightened(0.2), 0.0)
		"reka":
			# kořeny mangrovů a rostliny
			for k in 5:
				var rp: Vector3 = p.call(-hw + 0.5 + k * 0.75, -hh + 0.1, -depth * 0.6)
				for br in 3:
					var tip := rp + xf.basis * Vector3(r.randf_range(-0.3, 0.3), size.y * 0.9, r.randf_range(-0.2, 0.2))
					b.add("cyl6", Transform3D(MeshBuilder.basis_y(tip - rp) * Basis.from_scale(Vector3(0.07, (tip - rp).length(), 0.07)), (rp + tip) * 0.5), Color(0.35, 0.25, 0.15), 0.0)
			for k in 12:
				_weed(b, p.call(r.randf_range(-hw + 0.2, hw - 0.2), -hh + 0.12, -r.randf_range(0.2, depth - 0.2)), r.randf_range(0.5, 1.3), Color(0.2, 0.55, 0.25).lerp(Color(0.45, 0.7, 0.3), r.randf()), r)
		"more":
			for k in 8:
				_weed(b, p.call(r.randf_range(-hw + 0.2, hw - 0.2), -hh + 0.12, -r.randf_range(0.2, depth - 0.2)), r.randf_range(0.8, 1.6), Color(0.35, 0.5, 0.2), r)
			# vrak lodičky (vlastní tvar)
			var wp: Vector3 = p.call(0.6, -hh + 0.3, -depth * 0.6)
			b.add_box(Vector3(1.1, 0.35, 0.5), wp, Color(0.4, 0.28, 0.18), xf.basis * Basis(Vector3(0, 0, 1), 0.25), 0.0)
			b.add_box(Vector3(0.06, 0.9, 0.06), wp + xf.basis * Vector3(0.1, 0.5, 0), Color(0.35, 0.25, 0.15), xf.basis * Basis(Vector3(0, 0, 1), 0.5), 0.0)
		"meduzy":
			pass
	# voda: jemný nádech těsně za sklem
	var q := QuadMesh.new()
	q.size = size
	var tint := MeshInstance3D.new()
	tint.mesh = q
	tint.material_override = tint_mat()
	tint.transform = Transform3D(xf.basis, xf * Vector3(0, 0, -0.06))
	tint.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(tint)
	# světlo v nádrži (svítí pořád, jen nablízku)
	_light(xf * Vector3(0, hh + 0.05, -depth * 0.45), Color(0.55, 0.8, 1.0) if not meduzy else Color(0.6, 0.45, 1.0), 1.6, maxf(size.x, 3.0), true)
	# bublinky
	var bub := CPUParticles3D.new()
	bub.amount = 24
	bub.lifetime = 2.2
	bub.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	bub.emission_box_extents = Vector3(0.08, 0.02, 0.08)
	bub.direction = Vector3.UP
	bub.spread = 6.0
	bub.gravity = Vector3(0, 0.5, 0)
	bub.initial_velocity_min = 0.3
	bub.initial_velocity_max = 0.5
	bub.scale_amount_min = 0.5
	bub.scale_amount_max = 1.0
	var sm := SphereMesh.new()
	sm.radius = 0.018
	sm.height = 0.036
	sm.radial_segments = 6
	sm.rings = 3
	bub.mesh = sm
	bub.material_override = Mats.sparkle()
	bub.position = xf * Vector3(-hw + 0.4, -hh + 0.2, -depth * 0.5)
	bub.emitting = false
	add_child(bub)
	_bubbles.append(bub)
	# ryby / medúzy
	var count := 6 if meduzy else (12 if size.x > 4.1 else 9)
	for k in count:
		var node := MeshInstance3D.new()
		if meduzy:
			node.mesh = _jelly_mesh()
			node.material_override = jelly_mat()
		else:
			var sp: int = k % 5 if kind == "utes" or kind == "laguna" else ([2, 3, 4][k % 3] if kind == "reka" else [1, 3][k % 2])
			node.mesh = _fish_mesh(sp)
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(node)
		var sc := r.randf_range(0.8, 1.3) * (1.6 if kind == "more" and k % 2 == 0 else 1.0)
		_fish.append({
			"node": node, "xf": xf, "jelly": meduzy, "scale": sc,
			"r": Vector3(hw - 0.35, hh * 0.55, depth * 0.3),
			"c": Vector3(0, r.randf_range(-0.2, 0.3), -depth * 0.5),
			"spd": r.randf_range(0.18, 0.42) * (1.0 if r.randf() < 0.5 else -1.0),
			"ph": r.randf() * TAU, "ph2": r.randf() * TAU, "ph3": r.randf() * TAU,
		})


func _weed(b: MeshBuilder, base: Vector3, h: float, col: Color, r: RandomNumberGenerator) -> void:
	var segs := 4
	var prev := base
	var sway := r.randf_range(-0.15, 0.15)
	for k in segs:
		var tt := float(k + 1) / segs
		var pt := base + Vector3(sin(tt * 3.0 + sway * 10.0) * 0.08, h * tt, 0)
		b.add("cyl6", Transform3D(MeshBuilder.basis_y(pt - prev) * Basis.from_scale(Vector3(0.05, (pt - prev).length() * 1.05, 0.02)), (prev + pt) * 0.5), col.lightened(tt * 0.15), 0.0)
		prev = pt


static var _fish_cache := {}

static func _fish_mesh(kind: int) -> ArrayMesh:
	if _fish_cache.has(kind):
		return _fish_cache[kind]
	var b := MeshBuilder.new(700 + kind)
	var L := 0.24
	var body: Color
	var fin: Color
	match kind:
		0:
			body = Color(1.0, 0.45, 0.08)
			fin = Color(1.0, 0.5, 0.15)
		1:
			body = Color(0.15, 0.35, 0.85)
			fin = Color(1.0, 0.85, 0.2)
		2:
			body = Color(1.0, 0.85, 0.15)
			fin = Color(1.0, 0.9, 0.3)
		3:
			body = Color(0.65, 0.72, 0.7)
			fin = Color(0.5, 0.6, 0.6)
		_:
			body = Color(0.92, 0.32, 0.42)
			fin = Color(0.95, 0.55, 0.6)
	b.add("sphere", Transform3D(Basis.from_scale(Vector3(L, L * 0.5, L * 0.22)), Vector3.ZERO), body, 0.0)
	for z: float in [1.0, -1.0]:
		b.add_tri(Vector3(-L * 0.42, 0, 0), Vector3(-L * 0.78, L * 0.28, 0), Vector3(-L * 0.78, -L * 0.28, 0), fin, Vector3(0, 0, z))
		b.add_tri(Vector3(-L * 0.18, L * 0.22, 0), Vector3(L * 0.15, L * 0.22, 0), Vector3(-L * 0.1, L * 0.45, 0), fin, Vector3(0, 0, z))
		b.add("sphere", Transform3D(Basis.from_scale(Vector3.ONE * 0.022), Vector3(L * 0.33, L * 0.06, z * L * 0.09)), Color(0.05, 0.05, 0.05), 0.0)
	if kind == 0:
		for x: float in [0.12, -0.18]:
			b.add_box(Vector3(0.025, L * 0.42, L * 0.23), Vector3(x * L, 0, 0), Color(1, 1, 1), Basis.IDENTITY, 0.0)
	var m := b.commit(Mats.vc())
	_fish_cache[kind] = m
	return m


static var _jelly: ArrayMesh

static func _jelly_mesh() -> ArrayMesh:
	if _jelly:
		return _jelly
	var b := MeshBuilder.new(790)
	b.add("sphere_hi", Transform3D(Basis.from_scale(Vector3(0.3, 0.2, 0.3)), Vector3.ZERO), Color(1.0, 0.7, 0.85), 0.0)
	for k in 8:
		var a := TAU * k / 8.0
		b.add_box(Vector3(0.008, 0.35 + (k % 3) * 0.1, 0.008), Vector3(cos(a) * 0.09, -0.25 - (k % 3) * 0.05, sin(a) * 0.09), Color(1.0, 0.85, 0.95), Basis.IDENTITY, 0.0)
	_jelly = b.commit()
	return _jelly


func _swim(t: float) -> void:
	for f in _fish:
		var node: MeshInstance3D = f["node"]
		var xf: Transform3D = f["xf"]
		var r: Vector3 = f["r"]
		var c: Vector3 = f["c"]
		var spd: float = f["spd"]
		var s: float = t * spd + float(f["ph"])
		var sc: float = f["scale"]
		if f["jelly"]:
			var lp := c + Vector3(r.x * 0.8 * sin(s * 0.5), r.y * 1.2 * sin(t * 0.35 + float(f["ph2"])), r.z * sin(s * 0.3 + float(f["ph3"])))
			var pulse := 1.0 + 0.12 * sin(t * 2.2 + float(f["ph"]))
			node.transform = Transform3D(Basis.from_scale(Vector3(pulse, 2.0 - pulse, pulse) * sc), xf * lp)
			continue
		var lp := c + Vector3(r.x * sin(s), r.y * sin(s * 0.63 + float(f["ph2"])), r.z * sin(s * 1.37 + float(f["ph3"])))
		var s2 := s + 0.05 * signf(spd)
		var lp2 := c + Vector3(r.x * sin(s2), r.y * sin(s2 * 0.63 + float(f["ph2"])), r.z * sin(s2 * 1.37 + float(f["ph3"])))
		var gp := xf * lp
		var dir := (xf * lp2) - gp
		if dir.length_squared() < 1e-8:
			continue
		dir.y *= 0.4
		var bas := Basis.looking_at(dir.normalized(), Vector3.UP) * Basis(Vector3.UP, PI * 0.5)
		bas = bas * Basis(Vector3.UP, 0.22 * sin(t * 9.0 + float(f["ph"])))
		node.transform = Transform3D(bas.scaled(Vector3.ONE * sc), gp)


# ------------------------------------------------------------------ kolonáda, park, zeleň

func _colonnade() -> void:
	var b := _b
	var c := Vector3(3.0, 0, -13.0)
	var w := 9.0
	var d := 5.0
	_exclude.append(Rect2(c.x - w * 0.5 - 1.0, c.z - d * 0.5 - 1.0, w + 2.0, d + 2.0))
	_box(b, Vector3(w + 0.6, 0.25, d + 0.6), c + Vector3(0, 0.125, 0), STONE.lightened(0.1), Basis.IDENTITY, true)
	for i in 5:
		for e: float in [-1.0, 1.0]:
			var cp := c + Vector3(-w * 0.5 + i * (w / 4.0), 0, e * d * 0.5)
			b.add("cyl10", Transform3D(Basis.from_scale(Vector3(0.32, 3.4, 0.32)), cp + Vector3(0, 1.95, 0)), TRIM, 0.0)
			_box(b, Vector3(0.45, 0.2, 0.45), cp + Vector3(0, 3.7, 0), TRIM)
			_col_box(Vector3(0.32, 3.4, 0.32), Transform3D(Basis.IDENTITY, cp + Vector3(0, 1.95, 0)))
	_box(b, Vector3(w + 0.8, 0.4, d + 0.8), c + Vector3(0, 4.0, 0), TRIM)
	_gable_roof(b, c + Vector3(0, 4.2, 0), d + 0.8, w + 0.8, 1.3, true, Color(0.35, 0.55, 0.5), TRIM, 0.3)
	# pramen
	b.add("cyl16", Transform3D(Basis.from_scale(Vector3(1.6, 0.6, 1.6)), c + Vector3(0, 0.55, 0)), STONE, 0.0)
	b.add("cyl10", Transform3D(Basis.from_scale(Vector3(0.3, 1.1, 0.3)), c + Vector3(0, 1.35, 0)), Color(0.72, 0.55, 0.3), 0.0)
	b.add("sphere", Transform3D(Basis.from_scale(Vector3(0.4, 0.25, 0.4)), c + Vector3(0, 1.95, 0)), Color(0.72, 0.55, 0.3), 0.0)
	var water := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.7
	cm.bottom_radius = 0.7
	cm.height = 0.02
	water.mesh = cm
	water.material_override = Mats.water()
	water.position = c + Vector3(0, 0.86, 0)
	add_child(water)
	_col_box(Vector3(1.5, 0.9, 1.5), Transform3D(Basis.IDENTITY, c + Vector3(0, 0.45, 0)))
	var nm := _label("Pramen Vřesenka", c + Vector3(0, 3.62, d * 0.5 + 0.25), 0.0, 36, Color(0.3, 0.22, 0.12), 0.005)
	nm.outline_size = 0
	# pramínek vody
	var jet := CPUParticles3D.new()
	jet.amount = 30
	jet.lifetime = 0.6
	jet.direction = Vector3(0, -1, 0.2)
	jet.spread = 4.0
	jet.initial_velocity_min = 0.6
	jet.initial_velocity_max = 0.8
	jet.gravity = Vector3(0, -6, 0)
	var sm := SphereMesh.new()
	sm.radius = 0.02
	sm.height = 0.04
	sm.radial_segments = 6
	sm.rings = 3
	jet.mesh = sm
	jet.material_override = Mats.sparkle()
	jet.position = c + Vector3(0, 1.7, 0.25)
	add_child(jet)
	for e: float in [-1.0, 1.0]:
		Props.bench(b, Transform3D(Basis(Vector3.UP, PI * 0.5 * e), c + Vector3(e * 3.2, 0.25, 0)))


func _park() -> void:
	var b := _b
	# lázeňský park mezi skleníkem a kostelem (jih)
	var c := Vector3(4.0, 0, 16.0)
	_exclude.append(Rect2(c.x - 10.0, 7.0, 20.0, 20.0))
	_strip(b, c.x - 1.0, 6.4, c.x + 1.0, c.z + 8.0, 0.05, Color(0.78, 0.74, 0.66), 0.05)
	_strip(b, c.x - 9.0, c.z - 1.0, c.x + 9.0, c.z + 1.0, 0.05, Color(0.78, 0.74, 0.66), 0.05)
	# kašna
	b.add("cyl16", Transform3D(Basis.from_scale(Vector3(5.0, 0.6, 5.0)), c + Vector3(0, 0.3, 0)), STONE, 0.0)
	b.add("cyl10", Transform3D(Basis.from_scale(Vector3(0.5, 1.6, 0.5)), c + Vector3(0, 0.8, 0)), STONE.lightened(0.1), 0.0)
	b.add("cyl16", Transform3D(Basis.from_scale(Vector3(1.6, 0.2, 1.6)), c + Vector3(0, 1.6, 0)), STONE.lightened(0.1), 0.0)
	var water := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 2.3
	cm.bottom_radius = 2.3
	cm.height = 0.02
	water.mesh = cm
	water.material_override = Mats.water()
	water.position = c + Vector3(0, 0.52, 0)
	add_child(water)
	_col_box(Vector3(4.6, 0.7, 4.6), Transform3D(Basis.IDENTITY, c + Vector3(0, 0.35, 0)))
	var jet := CPUParticles3D.new()
	jet.amount = 60
	jet.lifetime = 1.0
	jet.direction = Vector3.UP
	jet.spread = 12.0
	jet.initial_velocity_min = 2.4
	jet.initial_velocity_max = 2.8
	jet.gravity = Vector3(0, -7, 0)
	var sm := SphereMesh.new()
	sm.radius = 0.025
	sm.height = 0.05
	sm.radial_segments = 6
	sm.rings = 3
	jet.mesh = sm
	jet.material_override = Mats.sparkle()
	jet.position = c + Vector3(0, 1.75, 0)
	add_child(jet)
	# záhony a lavičky
	var flower_cols := [Color(0.92, 0.3, 0.35), Color(0.98, 0.75, 0.25), Color(0.85, 0.45, 0.8), Color(1, 1, 1)]
	for e: float in [-1.0, 1.0]:
		for f: float in [-1.0, 1.0]:
			var bc := c + Vector3(e * 5.5, 0, f * 4.5)
			b.add("cyl16", Transform3D(Basis.from_scale(Vector3(4.0, 0.25, 3.0)), bc + Vector3(0, 0.12, 0)), Color(0.35, 0.24, 0.16), 0.0)
			for k in 22:
				var a := _rng.randf() * TAU
				var rr := sqrt(_rng.randf())
				b.add("sphere", Transform3D(Basis.from_scale(Vector3.ONE * 0.12), bc + Vector3(cos(a) * rr * 1.8, 0.32, sin(a) * rr * 1.3)), flower_cols[k % flower_cols.size()], 0.0)
			Props.bench(b, Transform3D(Basis(Vector3.UP, PI if f < 0.0 else 0.0), c + Vector3(e * 2.2, 0, f * 1.6)))
	var lamps := []
	for p: Vector3 in [c + Vector3(-1.6, 0, 6.0), c + Vector3(1.6, 0, -4.0), c + Vector3(8.0, 0, 1.6), c + Vector3(-8.0, 0, -1.6)]:
		Props.lamp_post(b, p, 0.0, lamps)
	Props.lamp_lights(self, lamps)
	Props.sign_post(self, Vector3(c.x + 1.8, 0, 7.2), PI, "Lázeňský park", true, Color(0.2, 0.32, 0.5), Color(0.97, 0.95, 0.88), 1.5, 30)


func _trees() -> void:
	var xf := []
	var spots := [Vector3(-38, 0, -16), Vector3(-44, 0, -12), Vector3(-4, 0, -20), Vector3(10, 0, -22), Vector3(-70, 0, 14), Vector3(-6, 0, 28),
		Vector3(14, 0, 28), Vector3(48, 0, -14), Vector3(56, 0, -22), Vector3(50, 0, 16), Vector3(60, 0, 28), Vector3(-42, 0, 22),
		Vector3(-72, 0, -30), Vector3(-36, 0, -30), Vector3(40, 0, -32), Vector3(-50, 0, 34), Vector3(4, 0, 38)]
	for p: Vector3 in spots:
		var s := _rng.randf_range(1.3, 1.8)
		var ok = Nature.clear_spot(self, p, s, Vector3(1, 0, 0), 6.0)
		if ok == null:
			continue
		var q: Vector3 = ok
		xf.append(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * s), q))
		var cs := CollisionShape3D.new()
		var cyl := CylinderShape3D.new()
		cyl.radius = 0.4
		cyl.height = 4.0
		cs.shape = cyl
		cs.position = q + Vector3(0, 2.0, 0)
		_static.add_child(cs)
	Nature.multimesh(self, Nature.tree_mesh(0), xf, true, [], 0)
	var firs := []
	for p: Vector3 in [Vector3(CHURCH.x - 7.5, 0, 9.5), Vector3(CHURCH.x + 7.5, 0, 9.5), Vector3(CHURCH.x - 7.5, 0, 36.0), Vector3(CHURCH.x + 7.5, 0, 36.0), Vector3(-34, 0, 30), Vector3(66, 0, -8)]:
		var ok = Nature.clear_spot(self, p, 0.9, Vector3(0, 0, 1), 4.0)
		if ok != null:
			firs.append(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * 0.9), ok))
	Nature.multimesh(self, Nature.tree_mesh(2), firs, true, [], 0)
	var grass := []
	for i in 1500:
		var p := Vector2(_rng.randf_range(-80, 80), _rng.randf_range(-50, 42))
		var skip := false
		for r in _exclude:
			if r.has_point(p):
				skip = true
				break
		if skip:
			continue
		grass.append(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * _rng.randf_range(0.6, 1.0)), Vector3(p.x, 0, p.y)))
	Nature.multimesh(self, Nature.grass_mesh(), grass, false).material_override = Nature.grass_mat()


func _hills() -> void:
	var b := MeshBuilder.new(1199)
	var greens := [Color(0.38, 0.58, 0.32), Color(0.32, 0.52, 0.3), Color(0.45, 0.62, 0.35)]
	for k in 24:
		var a := k * TAU / 24.0
		var dist := _rng.randf_range(170.0, 230.0)
		var p := Vector3(cos(a) * dist * 1.2, -6.0, sin(a) * dist)
		var s := Vector3(_rng.randf_range(80, 130), _rng.randf_range(30, 70), _rng.randf_range(60, 100))
		b.add("sphere_hi", Transform3D(Basis(Vector3.UP, a).scaled(s), p), greens[k % greens.size()], 0.06)
	var mi := b.to_instance(self, "Hills", false)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _bounds() -> void:
	for d in [[Vector3(0, 5, -60), Vector3(180, 10, 2)], [Vector3(0, 5, 45), Vector3(180, 10, 2)], [Vector3(-85, 5, 0), Vector3(2, 10, 110)], [Vector3(85, 5, 0), Vector3(2, 10, 110)]]:
		_col_box(d[1], Transform3D(Basis.IDENTITY, d[0]))
