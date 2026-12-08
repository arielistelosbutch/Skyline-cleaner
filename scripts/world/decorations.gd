class_name Decorations
extends Node3D
## Sezónní výzdoba (Etapa 8): podle ročního období z Atmosphere ukazuje
##  - zima: světýlka pod okapy obydlených domů, věnce na dveřích, vánoční stromy
##    na návsi, v Předměstí, na náměstí ve městě a v Horizontu, sněhuláci,
##  - jaro a léto: truhlíky s kytkami u dveří (v létě slunečnice),
##  - podzim: dýně u dveří a hromádky listí.
## Všechno je jen kosmetika – žádná kolize kromě kmene vánočního stromu.
## Vypnutá roční období (Nastavení) = pořád léto.

const SEASON_NODES := ["Jaro", "Leto", "Podzim", "Zima"]
const BULB_COLORS := [Color(1.0, 0.25, 0.2), Color(1.0, 0.78, 0.25), Color(0.3, 0.95, 0.4), Color(0.35, 0.6, 1.0), Color(1.0, 0.9, 0.7)]
const BULB_STEP := 0.32

## Kde stojí vánoční stromy (přibližně – skript najde nejbližší volné místo).
var tree_spots: Array[Vector3] = [
	Vector3(-14.0, 0.0, -8.5),                   # Lipová Lhota, náves u zastávky
	Suburb.ORIGIN + Vector3(-64.0, 0.0, -10.5),  # Předměstí u zastávky
	City.ORIGIN + Vector3(0.0, 0.0, 30.5),       # Brodec, náměstí s kašnou
	Metropolis.ORIGIN + Vector3(9.0, 0.0, 26.0), # Horizont, náměstí s depem
]

var atmosphere: Atmosphere
var built := false
var trees: Array[Vector3] = []     ## skutečné polohy stromů (testy)
var snowmen: Array[Vector3] = []
var lit_houses := 0
var _groups := {}
var _shown := -1
var _tree_bodies: Array[StaticBody3D] = []
var _bulb_mat: ShaderMaterial


func _ready() -> void:
	add_to_group("decorations")
	for n in SEASON_NODES:
		var g := Node3D.new()
		g.name = n
		add_child(g)
		_groups[n] = g
	_bulb_mat = ShaderMaterial.new()
	_bulb_mat.shader = preload("res://shaders/fairy_lights.gdshader")


## Postaví výzdobu (volá se, když už stojí všechny oblasti a fyzika zná kolize).
func build() -> void:
	if built:
		return
	built = true
	var bulbs := MeshBuilder.new(801)
	var winter := MeshBuilder.new(802)
	var plain := MeshBuilder.new(806)   # bez sněhu (stromy, sněhuláci)
	var spring := MeshBuilder.new(803)
	var summer := MeshBuilder.new(804)
	var autumn := MeshBuilder.new(805)
	var rng := RandomNumberGenerator.new()
	rng.seed = 8008
	for h in get_tree().get_nodes_in_group("houses"):
		var house := h as Node3D
		if not house.is_inside_tree() or not house.get_meta("lived_in", false):
			continue
		var xf := house.global_transform
		var eaves: Array = house.get_meta("eaves", [])
		var any := false
		for e in eaves:
			# u plochých střech jen přední hrana (ulice), u sedlových oba okapy
			if house.get_meta("flat_roof", false) and float(e[0].z) < 0.0:
				continue
			_light_string(bulbs, winter, xf * (e[0] as Vector3), xf * (e[1] as Vector3), rng)
			any = true
		if any:
			lit_houses += 1
		var pxf := (house.get_parent() as Node3D).global_transform
		for d in house.get_meta("doors", []):
			_door_decor(d, pxf, winter, spring, summer, autumn, rng)
	for spot in tree_spots:
		var p: Variant = _free_spot(spot, 1.8, 6.0)
		if p != null:
			_xmas_tree(p, plain, bulbs, rng)
			trees.append(p)
	_snowmen(plain, rng)
	_commit(winter, "Zima", "Vyzdoba", Mats.vc_snow())
	_commit(plain, "Zima", "Stromy", Mats.vc())
	_commit(bulbs, "Zima", "Svetylka", _bulb_mat, false)
	_commit(spring, "Jaro", "Kvetiny", Mats.vc())
	_commit(summer, "Leto", "Kvetiny", Mats.vc())
	_commit(autumn, "Podzim", "Dyne", Mats.vc())
	_shown = -1
	_update(true)


func _commit(b: MeshBuilder, group: String, name_: String, mat: Material, shadows: bool = true) -> void:
	var mi := MeshInstance3D.new()
	mi.name = name_
	mi.mesh = b.commit(mat)
	if not shadows:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	(_groups[group] as Node3D).add_child(mi)


func _process(_delta: float) -> void:
	_update(false)


func _update(force: bool) -> void:
	if atmosphere == null:
		return
	var idx := atmosphere.season_index()
	if idx == _shown and not force:
		return
	_shown = idx
	for i in SEASON_NODES.size():
		(_groups[SEASON_NODES[i]] as Node3D).visible = i == idx
	# jaro a léto sdílí truhlíky: v létě navíc slunečnice (skupina Leto)
	if idx == 1:
		(_groups["Jaro"] as Node3D).visible = true
	for b in _tree_bodies:
		b.collision_layer = 1 if idx == 3 else 0


## Je v dané sezóně výzdoba vidět? (testy)
func season_visible(name_: String) -> bool:
	return (_groups[name_] as Node3D).visible


# ------------------------------------------------------------------ světýlka

## Řetěz žárovek mezi body a, b, mírně prověšený mezi úchyty po ~1,6 m.
func _light_string(bulbs: MeshBuilder, wire: MeshBuilder, a: Vector3, b: Vector3, rng: RandomNumberGenerator) -> void:
	var length := a.distance_to(b)
	if length < 0.5:
		return
	var n := int(length / BULB_STEP)
	var span := 1.6
	var off := rng.randi() % BULB_COLORS.size()
	var prev := a
	for i in n + 1:
		var t := float(i) / n
		var s := t * length
		var local_t := fposmod(s, span) / span
		var sag := sin(local_t * PI) * 0.09
		var p := a.lerp(b, t) - Vector3(0, sag, 0)
		if i > 0:
			var d := p - prev
			wire.add("cyl6", Transform3D(MeshBuilder.basis_y(d) * Basis.from_scale(Vector3(0.012, d.length(), 0.012)), (p + prev) * 0.5), Color(0.12, 0.2, 0.12), 0.0)
		bulbs.add("sphere", Transform3D(Basis.from_scale(Vector3(0.065, 0.085, 0.065)), p - Vector3(0, 0.04, 0)), BULB_COLORS[(i + off) % BULB_COLORS.size()], 0.0)
		prev = p


# ------------------------------------------------------------------ u dveří

func _door_decor(d: Dictionary, xf: Transform3D, winter: MeshBuilder, spring: MeshBuilder, summer: MeshBuilder, autumn: MeshBuilder, rng: RandomNumberGenerator) -> void:
	# dveře jsou v souřadnicích rodiče domu (oblasti)
	var pos: Vector3 = xf * (d["pos"] as Vector3)
	var nrm: Vector3 = (xf.basis * (d["normal"] as Vector3)).normalized()
	var fh: float = d.get("fh", 0.3)
	var dw: float = d.get("width", 1.0)
	var dh: float = d.get("height", 2.1)
	if dh < 1.6 or dw > 2.2:
		return  # vrata, výlohy apod.
	var side := nrm.cross(Vector3.UP).normalized()
	# věnec na dveřích
	var wc := pos + Vector3(0, fh + minf(dh - 0.45, 1.6), 0) + nrm * -0.015
	var wb := Basis(side, nrm.cross(side).normalized() * -1.0, nrm)
	for k in 14:
		var a := TAU * k / 14.0
		var p := wc + (side * cos(a) + Vector3.UP * sin(a)) * 0.2
		winter.add("sphere", Transform3D(Basis.from_scale(Vector3.ONE * rng.randf_range(0.09, 0.12)), p), Color(0.16, 0.4, 0.2).darkened(rng.randf() * 0.25), 0.0)
		if k % 3 == 0:
			winter.add("sphere", Transform3D(Basis.from_scale(Vector3.ONE * 0.04), p + nrm * 0.05), Color(0.85, 0.12, 0.12), 0.0)
	winter.add_box(Vector3(0.14, 0.1, 0.04), wc - Vector3(0, 0.2, 0) + nrm * 0.04, Color(0.8, 0.1, 0.12), wb, 0.0)
	# vedle schodu před dveřmi: truhlíky / dýně
	for sg: float in [-1.0, 1.0]:
		if rng.randf() < 0.25:
			continue
		var base := pos + nrm * 0.35 + side * sg * (dw * 0.5 + 0.55)
		base.y = _ground_y(base)
		# jaro + léto: květináč s kytkami
		var pot := Color(0.72, 0.4, 0.27)
		spring.add("cyl10", Transform3D(Basis.from_scale(Vector3(0.36, 0.34, 0.36)), base + Vector3(0, 0.17, 0)), pot)
		spring.add("sphere", Transform3D(Basis.from_scale(Vector3(0.38, 0.22, 0.38)), base + Vector3(0, 0.38, 0)), Color(0.3, 0.55, 0.25), 0.05)
		var fc := [Color(0.95, 0.35, 0.45), Color(1.0, 0.8, 0.3), Color(0.75, 0.45, 0.9), Color(1, 1, 1)]
		for q in 7:
			var fp := base + Vector3(rng.randf_range(-0.14, 0.14), 0.47 + rng.randf() * 0.06, rng.randf_range(-0.14, 0.14))
			spring.add("sphere", Transform3D(Basis.from_scale(Vector3.ONE * 0.075), fp), fc[rng.randi() % fc.size()], 0.05)
		# léto: slunečnice v květináči
		for q in 2:
			var sp := base + Vector3(rng.randf_range(-0.08, 0.08), 0.0, rng.randf_range(-0.08, 0.08))
			var hgt := rng.randf_range(0.9, 1.2)
			summer.add("cyl6", Transform3D(Basis.from_scale(Vector3(0.025, hgt, 0.025)), sp + Vector3(0, 0.34 + hgt * 0.5, 0)), Color(0.3, 0.5, 0.2))
			var head := sp + Vector3(0, 0.34 + hgt, 0) + nrm * 0.04
			summer.add("cyl10", Transform3D(Basis(Vector3.RIGHT, PI * 0.5).rotated(Vector3.UP, atan2(nrm.x, nrm.z)) * Basis.from_scale(Vector3(0.26, 0.03, 0.26)), head), Color(1.0, 0.8, 0.15))
			summer.add("cyl10", Transform3D(Basis(Vector3.RIGHT, PI * 0.5).rotated(Vector3.UP, atan2(nrm.x, nrm.z)) * Basis.from_scale(Vector3(0.13, 0.04, 0.13)), head + nrm * 0.015), Color(0.4, 0.25, 0.1))
		# podzim: dýně (jedna velká, občas malá vedle)
		var pc := Color(0.95, 0.5, 0.1).darkened(rng.randf() * 0.15)
		_pumpkin(autumn, base, rng.randf_range(0.45, 0.6), pc)
		if rng.randf() < 0.6:
			_pumpkin(autumn, base + side * sg * 0.45 + nrm * 0.2, 0.32, Color(0.98, 0.7, 0.2))
		# podzim: hromádka listí
		for q in 6:
			var lp := base + side * sg * 0.6 + Vector3(rng.randf_range(-0.3, 0.3), 0.03, rng.randf_range(-0.3, 0.3))
			autumn.add("sphere", Transform3D(Basis.from_scale(Vector3(0.28, 0.08, 0.24)), lp), [Color(0.85, 0.4, 0.1), Color(0.7, 0.25, 0.1), Color(0.9, 0.7, 0.2)][q % 3], 0.05)


func _pumpkin(b: MeshBuilder, base: Vector3, s: float, c: Color) -> void:
	for k in 5:
		var a := TAU * k / 5.0
		b.add("sphere", Transform3D(Basis.from_scale(Vector3(s * 0.55, s * 0.8, s * 0.55)), base + Vector3(cos(a), 0, sin(a)) * s * 0.22 + Vector3(0, s * 0.38, 0)), c, 0.0)
	b.add("cyl6", Transform3D(Basis.from_scale(Vector3(0.04, 0.1, 0.04)), base + Vector3(0, s * 0.8, 0)), Color(0.35, 0.3, 0.15), 0.0)


# ------------------------------------------------------------------ vánoční strom

func _xmas_tree(p: Vector3, b: MeshBuilder, bulbs: MeshBuilder, rng: RandomNumberGenerator) -> void:
	var h := 6.5
	b.add("cyl10", Transform3D(Basis.from_scale(Vector3(0.35, 1.0, 0.35)), p + Vector3(0, 0.5, 0)), Color(0.4, 0.28, 0.18))
	b.add("cyl10", Transform3D(Basis.from_scale(Vector3(1.3, 0.4, 1.3)), p + Vector3(0, 0.2, 0)), Color(0.55, 0.38, 0.22))
	var tiers := 5
	for t in tiers:
		var f := float(t) / (tiers - 1)
		var r := lerpf(2.4, 0.75, f)
		var th := lerpf(2.1, 1.8, f)
		var y := 0.8 + f * (h - 0.8 - th)
		var green := Color(0.12, 0.36, 0.2).lightened(f * 0.06)
		b.add("cone7", Transform3D(Basis.from_scale(Vector3(r * 2.0, th, r * 2.0)), p + Vector3(0, y + th * 0.5, 0)), green, 0.03)
	# světýlka po spirále a koule
	var turns := 5.0
	var n := 120
	for i in n:
		var t := float(i) / n
		var a := t * turns * TAU
		var y := 1.0 + t * (h - 1.7)
		var r := lerpf(2.25, 0.35, t)
		var q := p + Vector3(cos(a) * r, y, sin(a) * r)
		bulbs.add("sphere", Transform3D(Basis.from_scale(Vector3.ONE * 0.11), q), BULB_COLORS[i % BULB_COLORS.size()], 0.0)
	for i in 28:
		var t := rng.randf_range(0.05, 0.85)
		var a := rng.randf() * TAU
		var y := 1.0 + t * (h - 1.7) - 0.25
		var r := lerpf(2.3, 0.45, t) + 0.05
		var c: Color = [Color(0.85, 0.1, 0.12), Color(0.95, 0.75, 0.2), Color(0.2, 0.35, 0.8), Color(0.9, 0.9, 0.95)][i % 4]
		b.add("sphere_hi", Transform3D(Basis.from_scale(Vector3.ONE * 0.22), p + Vector3(cos(a) * r, y, sin(a) * r)), c, 0.0)
	# hvězda na špičce
	var top := p + Vector3(0, h + 0.35, 0)
	for turn: float in [0.0, PI * 0.5]:
		var rb := Basis(Vector3.UP, turn)
		for k in 5:
			var a := TAU * k / 5.0
			bulbs.add_box(Vector3(0.12, 0.5, 0.08), top + rb * (Vector3(sin(a), cos(a), 0) * 0.18), Color(1.0, 0.85, 0.3), rb * Basis(Vector3.BACK, -a), 0.0)
	bulbs.add("sphere", Transform3D(Basis.from_scale(Vector3.ONE * 0.22), top), Color(1.0, 0.9, 0.5), 0.0)
	# dárky pod stromem
	for i in 4:
		var a := rng.randf() * TAU
		var gp := p + Vector3(cos(a), 0, sin(a)) * rng.randf_range(1.0, 1.5)
		var s := rng.randf_range(0.3, 0.5)
		var gc := Color.from_hsv(rng.randf(), 0.6, 0.85)
		var gb := Basis(Vector3.UP, rng.randf() * PI)
		b.add_box(Vector3(s, s * 0.8, s), gp + Vector3(0, s * 0.4, 0), gc, gb, 0.0)
		b.add_box(Vector3(s + 0.01, s * 0.8 + 0.01, 0.06), gp + Vector3(0, s * 0.4, 0), Color(1.0, 0.95, 0.8), gb, 0.0)
		b.add_box(Vector3(0.06, s * 0.8 + 0.01, s + 0.01), gp + Vector3(0, s * 0.4, 0), Color(1.0, 0.95, 0.8), gb, 0.0)
	var body := StaticBody3D.new()
	body.name = "VanocniStrom"
	var cs := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = 0.9
	cyl.height = 3.0
	cs.shape = cyl
	cs.position = p + Vector3(0, 1.5, 0)
	body.add_child(cs)
	(_groups["Zima"] as Node3D).add_child(body)
	_tree_bodies.append(body)


# ------------------------------------------------------------------ sněhuláci

func _snowmen(b: MeshBuilder, rng: RandomNumberGenerator) -> void:
	var spots: Array[Vector3] = []
	for t in trees:
		spots.append(t + Vector3(3.6, 0, 1.5))
	spots.append(Vector3(-26.0, 0.0, -18.0))   # základna, vedle garáže
	for s in spots:
		var p: Variant = _free_spot(s, 0.7, 3.0)
		if p == null:
			continue
		_snowman(b, p, rng)
		snowmen.append(p)


func _snowman(b: MeshBuilder, p: Vector3, rng: RandomNumberGenerator) -> void:
	var snow := Color(0.95, 0.96, 0.98)
	var yaw := rng.randf() * TAU
	var fwd := Vector3(sin(yaw), 0, cos(yaw))
	b.add("sphere_hi", Transform3D(Basis.from_scale(Vector3.ONE * 0.9), p + Vector3(0, 0.4, 0)), snow, 0.02)
	b.add("sphere_hi", Transform3D(Basis.from_scale(Vector3.ONE * 0.66), p + Vector3(0, 1.0, 0)), snow, 0.02)
	b.add("sphere_hi", Transform3D(Basis.from_scale(Vector3.ONE * 0.46), p + Vector3(0, 1.5, 0)), snow, 0.02)
	var head := p + Vector3(0, 1.5, 0)
	b.add("cone7", Transform3D(MeshBuilder.basis_y(fwd) * Basis.from_scale(Vector3(0.07, 0.3, 0.07)), head + fwd * 0.3), Color(0.95, 0.5, 0.1), 0.0)
	var side := fwd.cross(Vector3.UP)
	for sg: float in [-1.0, 1.0]:
		b.add("sphere", Transform3D(Basis.from_scale(Vector3.ONE * 0.05), head + fwd * 0.2 + side * sg * 0.08 + Vector3(0, 0.07, 0)), Color(0.08, 0.08, 0.08), 0.0)
		# ruce z větví
		var arm := side * sg
		var a0 := p + Vector3(0, 1.05, 0) + arm * 0.28
		var dir := (arm + Vector3(0, 0.45, 0)).normalized()
		b.add("cyl6", Transform3D(MeshBuilder.basis_y(dir) * Basis.from_scale(Vector3(0.03, 0.6, 0.03)), a0 + dir * 0.3), Color(0.35, 0.24, 0.15), 0.0)
	for k in 3:
		b.add("sphere", Transform3D(Basis.from_scale(Vector3.ONE * 0.06), p + Vector3(0, 0.85 + k * 0.15, 0) + fwd * (0.31 - absf(k - 1) * 0.015)), Color(0.1, 0.1, 0.1), 0.0)
	# kbelík jako klobouk a šála
	b.add("cyl10", Transform3D(Basis.from_scale(Vector3(0.3, 0.26, 0.3)), head + Vector3(0, 0.3, 0)), Color(0.75, 0.2, 0.15), 0.0)
	b.add("cyl10", Transform3D(Basis.from_scale(Vector3(0.5, 0.08, 0.5)), p + Vector3(0, 1.28, 0)), Color(0.2, 0.45, 0.75), 0.0)


# ------------------------------------------------------------------ pomocné

func _ground_y(p: Vector3) -> float:
	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(p + Vector3(0, 4.0, 0), p - Vector3(0, 6.0, 0))
	var hit := space.intersect_ray(q)
	return float(hit["position"].y) if not hit.is_empty() else p.y


## Nejbližší volné místo kolem `want` (žádná kolize v poloměru r, nestíní oknům).
func _free_spot(want: Vector3, r: float, max_shift: float) -> Variant:
	var space := get_world_3d().direct_space_state
	var shape := CylinderShape3D.new()
	shape.radius = r
	shape.height = 2.4
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = shape
	var step := 0.75
	var ring := 0
	while ring * step <= max_shift:
		var count := 1 if ring == 0 else 8 * ring
		for i in count:
			var a := TAU * i / count
			var p := want + Vector3(cos(a), 0, sin(a)) * ring * step
			p.y = _ground_y(p)
			q.transform = Transform3D(Basis.IDENTITY, p + Vector3(0, 1.4, 0))
			if not space.intersect_shape(q, 1).is_empty():
				continue
			if Nature.blocks_window(self, p, 0.6):
				continue
			return p
		ring += 1
	return null
