class_name ToolVisuals
extends RefCounted
## Procedurální modely nástrojů – pro pohled z první osoby (HeldItems)
## i pro pracovní režim u skla (HandRig). Až budou hotové modely,
## stačí vrátit jiné meshe odsud.

const SKIN := Color(0.93, 0.74, 0.6)


const GLOVE := Color(0.84, 0.85, 0.87)
const GLOVE_PALM := Color(0.22, 0.38, 0.6)
const CUFF := Color(0.95, 0.55, 0.16)


## Úchop v pracovní rukavici kolem rukojeti. V lokálních souřadnicích xf vede
## rukojeť po ose Y (poloměr r), dlaň je vpravo vzadu (+X, +Z), prsty ji obejmou zepředu.
static func grip_hand(b: MeshBuilder, at, r: float, fist_thumb: bool = false) -> void:
	var xf: Transform3D = at if at is Transform3D else Transform3D(Basis.IDENTITY, at)
	var R := r + 0.01
	var pc := Vector3(R * 0.8 + 0.018, -0.004, R * 0.55 + 0.012)
	var pb := xf.basis * Basis(Vector3.UP, 0.6)
	b.add("sphere_hi", Transform3D(pb * Basis.from_scale(Vector3(0.042, 0.088, 0.066)), xf * pc), GLOVE, 0.0)
	b.add("sphere", Transform3D(pb * Basis.from_scale(Vector3(0.02, 0.074, 0.056)), xf * (pc - Vector3(0.012, 0, 0.008))), GLOVE_PALM, 0.0)
	# čtyři prsty obtočené kolem rukojeti (klouby jako kuličky, články jako válečky)
	for f in 4:
		var y := 0.033 - f * 0.022
		var fr := 0.0105 - f * 0.0007
		var prev := xf * Vector3(R * 0.9 + 0.008, y, R * 0.55)
		var angs := [0.25, -0.55, -1.45, -2.3]
		for k in angs.size():
			var ang: float = angs[k]
			var p := xf * Vector3(cos(ang) * R, y, sin(ang) * R)
			_limb(b, prev, p, fr, GLOVE if k < 2 else GLOVE_PALM)
			b.add("sphere", Transform3D(Basis.from_scale(Vector3.ONE * fr * 2.1), p), GLOVE, 0.0)
			prev = p
	if fist_thumb:
		# prázdná pěst (hadr): palec leží přes prostřední články prstů, nic netrčí nahoru
		var f0 := xf * Vector3(R * 0.55, 0.026, R * 0.75)
		var f1 := xf * Vector3(cos(-0.75) * R * 1.32, 0.03, sin(-0.75) * R * 1.32)
		var f2 := xf * Vector3(cos(-1.5) * R * 1.3, 0.02, sin(-1.5) * R * 1.3)
		_limb(b, f0, f1, 0.0125, GLOVE)
		b.add("sphere", Transform3D(Basis.from_scale(Vector3.ONE * 0.025), f1), GLOVE, 0.0)
		_limb(b, f1, f2, 0.011, GLOVE)
		b.add("sphere", Transform3D(Basis.from_scale(Vector3.ONE * 0.022), f2), GLOVE, 0.0)
		return
	# palec přes prsty
	var t0 := xf * Vector3(R * 0.3, 0.03, R + 0.01)
	var t1 := xf * Vector3(-R - 0.004, 0.05, 0.004)
	var t2 := xf * Vector3(-R * 0.4, 0.056, -R - 0.002)
	_limb(b, t0, t1, 0.012, GLOVE)
	b.add("sphere", Transform3D(Basis.from_scale(Vector3.ONE * 0.025), t1), GLOVE, 0.0)
	_limb(b, t1, t2, 0.011, GLOVE)
	b.add("sphere", Transform3D(Basis.from_scale(Vector3.ONE * 0.022), t2), GLOVE_PALM, 0.0)


## Samostatný mesh úchopu (osa rukojeti = Y, střed v počátku) pro pracovní režim.
static func grip_mesh(r: float) -> ArrayMesh:
	var b := MeshBuilder.new(12)
	grip_hand(b, Vector3.ZERO, r)
	return b.commit()


## Báze pro úchop tyče/rukojeti mířící směrem axis (dlaň ke kameře, vpravo).
static func grip_basis(axis: Vector3) -> Basis:
	return MeshBuilder.basis_y(axis) * Basis(Vector3.UP, PI)


## Plochá dlaň v rukavici: zaoblený kvádr (lokálně X = šířka, Y = hřbet ruky,
## prsty míří do -Z) s mírně klenutým hřbetem. Sdílí ji hadr v ruce i HandRig.
static func palm(b: MeshBuilder, xf: Transform3D) -> void:
	const W := 0.056
	const L := 0.064
	const T := 0.028
	const R := 0.014
	var bs := xf.basis
	b.add_box(Vector3(W, T, L), xf.origin, GLOVE, bs, 0.0)
	b.add_box(Vector3(W + R * 2.0, T * 0.72, L), xf.origin, GLOVE, bs, 0.0)
	b.add_box(Vector3(W, T * 0.72, L + R * 2.0), xf.origin, GLOVE, bs, 0.0)
	for e: float in [-1.0, 1.0]:
		# zaoblené boky a hrana u kloubů / zápěstí
		b.add("cyl10", Transform3D(bs * Basis(Vector3.RIGHT, PI * 0.5) * Basis.from_scale(Vector3(R * 2.0, L, T)), xf * Vector3(e * W * 0.5, 0, 0)), GLOVE, 0.0)
		b.add("cyl10", Transform3D(bs * Basis(Vector3.FORWARD, PI * 0.5) * Basis.from_scale(Vector3(T, W, R * 2.0)), xf * Vector3(0, 0, e * L * 0.5)), GLOVE, 0.0)
		for f: float in [-1.0, 1.0]:
			b.add("sphere", Transform3D(bs * Basis.from_scale(Vector3(R * 2.0, T, R * 2.0)), xf * Vector3(e * W * 0.5, 0, f * L * 0.5)), GLOVE, 0.0)
	b.add("sphere_hi", Transform3D(bs * Basis.from_scale(Vector3(W + 0.012, 0.022, L + 0.01)), xf * Vector3(0, T * 0.5 - 0.004, 0)), GLOVE, 0.0)


## Dlaň v rukavici položená shora na hadru / houbičce (prsty míří do -Z).
static func flat_hand(b: MeshBuilder, at: Vector3) -> void:
	palm(b, Transform3D(Basis.IDENTITY, at))
	for f in 4:
		var x := -0.03 + f * 0.02
		var length: float = [0.05, 0.058, 0.055, 0.045][f]
		var k0 := at + Vector3(x, 0.002, -0.038)
		var k1 := k0 + Vector3((f - 1.5) * 0.004, -0.004, -length * 0.55)
		var k2 := k1 + Vector3((f - 1.5) * 0.003, -0.01, -length * 0.45)
		b.add("sphere", Transform3D(Basis.from_scale(Vector3.ONE * 0.022), k0), GLOVE, 0.0)
		_limb(b, k0, k1, 0.0095, GLOVE)
		b.add("sphere", Transform3D(Basis.from_scale(Vector3.ONE * 0.019), k1), GLOVE, 0.0)
		_limb(b, k1, k2, 0.0088, GLOVE)
		b.add("sphere", Transform3D(Basis.from_scale(Vector3.ONE * 0.017), k2), GLOVE_PALM, 0.0)
	var t0 := at + Vector3(-0.04, -0.004, 0.0)
	var t1 := t0 + Vector3(-0.025, -0.012, -0.03)
	_limb(b, t0, t1, 0.012, GLOVE)
	b.add("sphere", Transform3D(Basis.from_scale(Vector3.ONE * 0.022), t1), GLOVE_PALM, 0.0)


## Dlaň nahoru: ruka drží hadr zespodu, prsty a palec se ohýbají nahoru přes látku.
static func palm_up_hand(b: MeshBuilder, at: Vector3) -> void:
	palm(b, Transform3D(Basis(Vector3.FORWARD, PI), at))
	for f in 4:
		var x := 0.03 - f * 0.02
		var length: float = [0.05, 0.058, 0.055, 0.045][f]
		var k0 := at + Vector3(x, -0.002, -0.038)
		var k1 := k0 + Vector3((1.5 - f) * 0.004, 0.004, -length * 0.55)
		var k2 := k1 + Vector3((1.5 - f) * 0.003, 0.012, -length * 0.4)
		b.add("sphere", Transform3D(Basis.from_scale(Vector3.ONE * 0.022), k0), GLOVE, 0.0)
		_limb(b, k0, k1, 0.0095, GLOVE)
		b.add("sphere", Transform3D(Basis.from_scale(Vector3.ONE * 0.019), k1), GLOVE, 0.0)
		_limb(b, k1, k2, 0.0088, GLOVE)
		b.add("sphere", Transform3D(Basis.from_scale(Vector3.ONE * 0.017), k2), GLOVE_PALM, 0.0)
	# palec z boku přes hadr, přidržuje ho shora
	var t0 := at + Vector3(0.04, 0.002, 0.0)
	var t1 := t0 + Vector3(0.012, 0.022, -0.02)
	var t2 := t1 + Vector3(-0.016, 0.01, -0.016)
	_limb(b, t0, t1, 0.012, GLOVE)
	b.add("sphere", Transform3D(Basis.from_scale(Vector3.ONE * 0.022), t1), GLOVE, 0.0)
	_limb(b, t1, t2, 0.011, GLOVE)
	b.add("sphere", Transform3D(Basis.from_scale(Vector3.ONE * 0.02), t2), GLOVE_PALM, 0.0)


## Předloktí od zápěstí ke kameře: oranžová manžeta rukavice a rukáv pracovní bundy.
static func forearm(b: MeshBuilder, wrist: Vector3, toward: Vector3) -> void:
	var d := (toward - wrist).normalized()
	var cuff_end := wrist + d * 0.05
	_limb(b, wrist - d * 0.01, cuff_end, 0.036, CUFF)
	_limb(b, cuff_end, cuff_end + d * 0.02, 0.041, Cosmetics.sleeve().darkened(0.25))
	_limb(b, cuff_end + d * 0.02, toward, 0.044, Cosmetics.sleeve())


## Zúžená trubka podél +Y od y0 (poloměr r0) do y1 (poloměr r1) – rukávy, rukojeti.
static func tube(b: MeshBuilder, y0: float, y1: float, r0: float, r1: float, c: Color, seg: int = 14) -> void:
	for i in seg:
		var a0 := TAU * i / seg
		var a1 := TAU * (i + 1) / seg
		var d0 := Vector3(cos(a0), 0, sin(a0))
		var d1 := Vector3(cos(a1), 0, sin(a1))
		var p00 := d0 * r0 + Vector3(0, y0, 0)
		var p01 := d1 * r0 + Vector3(0, y0, 0)
		var p10 := d0 * r1 + Vector3(0, y1, 0)
		var p11 := d1 * r1 + Vector3(0, y1, 0)
		var out := (d0 + d1).normalized()
		b.add_tri(p00, p01, p11, c, out)
		b.add_tri(p00, p11, p10, c, out)


## Váleček z bodu a do bodu b o poloměru r.
static func _limb(b: MeshBuilder, from: Vector3, to: Vector3, r: float, c: Color, kind: String = "cyl10") -> void:
	var dv := to - from
	var l := dv.length()
	if l < 0.0005:
		return
	b.add(kind, Transform3D(MeshBuilder.basis_y(dv) * Basis.from_scale(Vector3(r * 2.0, l, r * 2.0)), (from + to) * 0.5), c, 0.0)


## Model v ruce před kamerou (včetně ruky v rukavici a rukávu).
static func held(t: ToolData) -> Node3D:
	if t.reach_bonus > 0.0:
		return _held_pole(t)
	var root := Node3D.new()
	var arm_dir := Vector3(0.1, -0.2, 0.42)
	match t.visual:
		"finger":
			# ukazováček natažený dopředu (-Z), ostatní prsty v pěst
			var b := MeshBuilder.new(3)
			pointing_hand(b, Transform3D(Basis(Vector3.RIGHT, 0.12), Vector3(0, 0.03, -0.06)))
			forearm(b, Vector3(-0.012, 0.025, 0.09), Vector3(-0.012, 0.025, 0.09) + arm_dir)
			root.add_child(_mi(b.commit()))
		"bottle":
			# lahev je v ruce výš, ať je vidět její tvar a barva
			var up := Vector3(0, 0.075, 0)
			var bottle := spray_bottle(t.color, t.id)
			bottle.rotation = Vector3(0.0, 0.35, 0.0)
			bottle.position = up
			root.add_child(bottle)
			var hb := MeshBuilder.new(4)
			grip_hand(hb, Vector3(0.0, 0.062, 0.0) + up, 0.016)
			forearm(hb, Vector3(0.012, 0.0, 0.05) + up, Vector3(0.012, 0.0, 0.05) + up + arm_dir)
			root.add_child(_mi(hb.commit()))
		"sponge":
			var b := MeshBuilder.new(3)
			_sponge(b, Basis(Vector3.FORWARD, 0.15), Vector3.ZERO, t.color)
			flat_hand(b, Vector3(0.0, 0.058, 0.01))
			forearm(b, Vector3(0.01, 0.05, 0.07), Vector3(0.01, 0.05, 0.07) + arm_dir)
			root.add_child(_mi(b.commit()))
		"squeegee":
			var b := MeshBuilder.new(3)
			_squeegee_head(b, t.blade_width, Vector3(0, 0.16, -0.06), t.color)
			# rukojeť s protiskluzovými kroužky
			_limb(b, Vector3(0, -0.06, -0.03), Vector3(0, 0.145, -0.055), 0.017, t.color)
			for k in 4:
				var y := -0.04 + k * 0.03
				b.add("cyl10", Transform3D(Basis(Vector3.RIGHT, -0.12) * Basis.from_scale(Vector3(0.038, 0.008, 0.038)), Vector3(0, y, -0.03 - (y + 0.06) * 0.12)), t.color.darkened(0.35), 0.0)
			b.add("cyl10", Transform3D(Basis.from_scale(Vector3(0.04, 0.014, 0.04)), Vector3(0, -0.066, -0.03)), Color(0.15, 0.15, 0.16), 0.0)
			grip_hand(b, Vector3(0.0, -0.01, -0.03), 0.017)
			forearm(b, Vector3(0.012, -0.06, 0.02), Vector3(0.012, -0.06, 0.02) + arm_dir)
			var smi := _mi(b.commit())
			# stěrka v ruce mírně natočená, ať lišta nepřekrývá půl obrazu
			smi.rotation = Vector3(0.0, 0.45, 0.18)
			root.add_child(smi)
		"brush":
			var b := MeshBuilder.new(3)
			# rotační hlava se štětinami ve chomáčích
			b.add("cyl16", Transform3D(Basis(Vector3.RIGHT, PI * 0.5) * Basis.from_scale(Vector3(0.115, 0.03, 0.115)), Vector3(0, 0.12, -0.09)), Color(0.2, 0.2, 0.22), 0.0)
			for k in 10:
				var a := TAU * k / 10.0
				b.add("cyl6", Transform3D(Basis(Vector3.RIGHT, PI * 0.5) * Basis.from_scale(Vector3(0.022, 0.03, 0.022)), Vector3(cos(a) * 0.038, 0.12 + sin(a) * 0.038, -0.118)), Color(0.95, 0.95, 0.9), 0.0)
			b.add("cyl6", Transform3D(Basis(Vector3.RIGHT, PI * 0.5) * Basis.from_scale(Vector3(0.024, 0.03, 0.024)), Vector3(0, 0.12, -0.118)), Color(0.95, 0.95, 0.9), 0.0)
			# tělo s motorem a tlačítkem
			b.add("cyl10", Transform3D(Basis(Vector3.RIGHT, 0.2) * Basis.from_scale(Vector3(0.06, 0.13, 0.065)), Vector3(0, 0.06, -0.065)), t.color, 0.0)
			b.add("sphere", Transform3D(Basis.from_scale(Vector3(0.062, 0.05, 0.066)), Vector3(0, 0.125, -0.078)), t.color.darkened(0.15), 0.0)
			b.add_box(Vector3(0.022, 0.03, 0.012), Vector3(0, 0.07, -0.03), Color(0.15, 0.15, 0.15), Basis.IDENTITY, 0.0)
			grip_hand(b, Vector3(0.0, -0.0, -0.055), 0.03)
			forearm(b, Vector3(0.012, -0.06, 0.0), Vector3(0.012, -0.06, 0.0) + arm_dir)
			root.add_child(_mi(b.commit()))
		_:
			# hadr sevřený v pěsti za jeden roh: zmačkaný konec kouká nad palcem,
			# zbytek visí z pěsti dolů a houpe se při chůzi a otáčení (fyzika látky)
			var micro := t.id == "rag_micro"
			var cloth := ClothRag.new(Vector2(0.27, 0.24) if micro else Vector2(0.25, 0.22), "micro" if micro else "rag")
			# kotva = konec zápěstí; celá pěst (dlaň, prsty, hadr) je natočená
			# o 40° doleva kolem ní (bříška prstů míří k hráči), ať se dlaň nepropadá do předloktí
			var fist_w := Vector3(-0.01, 0.02, -0.07)
			var wrist := fist_w + Vector3(-0.026, -0.05, 0.034)
			var pivot := Node3D.new()
			pivot.name = "FistPivot"
			pivot.position = wrist
			pivot.rotation = Vector3(0, 0, deg_to_rad(40.0))
			root.add_child(pivot)
			# ladění [F3]: natočení se přidá k pěsti kolem zápěstí, předloktí zůstane
			pivot.set_meta("base_rot", pivot.rotation)
			root.set_meta("tune_pivot", pivot)
			# pěst posunutá doprava, ať patka dlaně sedí přímo na konci předloktí (Ari 0.11.3)
			var fist := fist_w - wrist + Vector3(0.027, -0.008, 0.0)
			# hadr přehozený přes pěst (Ari 0.11.4): střed leží na hřbetu ruky, okraje
			# se splývají přes elipsoid kolem dlaně a prstů, z ruky kouká jen palec
			var gb := Basis(Vector3.UP, -1.72)
			var hc := fist + gb * Vector3(-0.004, 0.0, 0.03)
			var top := hc + Vector3(0.0, 0.05, 0.0)
			cloth.plane = Basis(Vector3.RIGHT, -PI * 0.5) * Basis(Vector3.BACK, 0.5)
			cloth.pin_center = Vector2.ZERO
			cloth.pin_radii = Vector2(0.032, 0.032)
			cloth.repin()
			cloth.auto = true
			cloth.auto_offset = Transform3D(Basis.IDENTITY, top)
			cloth.coll_center = hc - top
			cloth.coll_radii = Vector3(0.056, 0.058, 0.056)
			# zápěstí: kolem konce rukávu (předloktí míří z pivotu ke kameře)
			var arm_l := pivot.basis.inverse() * arm_dir.normalized()
			cloth.coll2_center = arm_l * 0.035 - top
			cloth.coll2_radii = Vector3(0.05, 0.05, 0.05)
			cloth.mat.albedo_color = t.color
			pivot.add_child(cloth)
			var rb := MeshBuilder.new(3)
			var rc := t.color.darkened(0.08)
			# pěst pod hadrem: jen stín látky (kdyby záhyb odhalil vnitřek), i nad zápěstím
			var inner := rc.darkened(0.35)
			rb.add("sphere", Transform3D(Basis.from_scale(Vector3(0.1, 0.1, 0.1)), hc), inner, 0.0)
			rb.add("sphere", Transform3D(Basis.from_scale(Vector3(0.08, 0.06, 0.08)), hc.lerp(Vector3.ZERO, 0.6)), inner, 0.0)
			# palec přes hadr: vychází z boku pěsti a leží napříč přední horní stranou
			var t0 := hc + Vector3(0.052, 0.004, 0.034)
			var t1 := hc + Vector3(0.032, 0.022, 0.054)
			var t2 := hc + Vector3(0.002, 0.03, 0.058)
			_limb(rb, t0, t1, 0.0155, GLOVE)
			rb.add("sphere", Transform3D(Basis.from_scale(Vector3.ONE * 0.031), t1), GLOVE, 0.0)
			_limb(rb, t1, t2, 0.0135, GLOVE)
			rb.add("sphere", Transform3D(Basis.from_scale(Vector3(0.028, 0.024, 0.028)), t2), GLOVE, 0.0)
			rb.add("sphere", Transform3D(Basis.from_scale(Vector3.ONE * 0.034), t0), GLOVE, 0.0)
			pivot.add_child(_mi(rb.commit()))
			var ab := MeshBuilder.new(3)
			forearm(ab, wrist, wrist + arm_dir)
			root.add_child(_mi(ab.commit()))
	if t.auto_dose > 0.0:
		# elektrický stěrač: průhledná nádržka a tělo s motorem pod lištou
		var eb := MeshBuilder.new(6)
		eb.add_box(Vector3(0.07, 0.06, 0.045), Vector3(0, 0.1, -0.04), Color(0.55, 0.8, 0.95), Basis.IDENTITY, 0.0)
		eb.add_box(Vector3(0.08, 0.04, 0.055), Vector3(0, 0.055, -0.035), t.color.darkened(0.2))
		eb.add_box(Vector3(0.015, 0.012, 0.01), Vector3(0.02, 0.055, -0.065), Color(0.3, 0.9, 0.4), Basis.IDENTITY, 0.0)
		root.add_child(_mi(eb.commit()))
	return root


## Nástroj na tyči (teleskopická stěrka / mop, skládací mop): ruka drží tyč,
## hlava nástroje je na jejím horním konci.
static func _held_pole(t: ToolData) -> Node3D:
	var root := Node3D.new()
	var b := MeshBuilder.new(3)
	var alu := Color(0.78, 0.8, 0.83)
	var dark := Color(0.15, 0.15, 0.16)
	var grip := Vector3(-0.02, 0.03, 0.0)
	var axis := Vector3(-0.06, 0.5, -0.6).normalized()
	var top := grip + axis * (0.5 if t.fold else 0.8)
	var bottom := grip - axis * 0.2
	# teleskopická tyč (Etapa 9): pogumovaná rukojeť s drážkami, tři výsuvné díly
	# s rychloupínacími objímkami a kloubový adaptér pod hlavou
	var seg_a := grip.lerp(top, 0.38)
	var seg_b := grip.lerp(top, 0.72)
	_limb(b, bottom, seg_a, 0.0155, alu)
	_limb(b, seg_a, seg_b, 0.0128, alu.lightened(0.06))
	_limb(b, seg_b, top, 0.0105, alu.lightened(0.12))
	for sp: Vector3 in [seg_a, seg_b]:
		_limb(b, sp - axis * 0.018, sp + axis * 0.022, 0.02, t.color.darkened(0.25))
		# páčka objímky
		var side := axis.cross(Vector3.UP).normalized()
		b.add_box(Vector3(0.012, 0.045, 0.012), sp + side * 0.022 + axis * 0.004, Color(0.2, 0.2, 0.22), MeshBuilder.basis_y(axis), 0.0)
	_limb(b, bottom - axis * 0.012, grip + axis * 0.09, 0.0205, dark)
	for k in 6:
		var rp := bottom + axis * (0.03 + k * 0.045)
		_limb(b, rp - axis * 0.006, rp + axis * 0.006, 0.0225, dark.lightened(0.08))
	b.add("sphere", Transform3D(Basis.from_scale(Vector3.ONE * 0.044), bottom - axis * 0.012), t.color.darkened(0.3), 0.0)
	if t.fold:
		for f in [0.3, 0.7]:
			b.add("sphere", Transform3D(Basis.from_scale(Vector3.ONE * 0.034), grip.lerp(top, f)), t.color.darkened(0.3), 0.0)
	# kloub adaptéru: kulička a kužel se závitem
	b.add("sphere", Transform3D(Basis.from_scale(Vector3.ONE * 0.03), top - axis * 0.012), Color(0.2, 0.2, 0.22), 0.0)
	# hlava nástroje
	var hb := MeshBuilder.basis_y(axis)
	if hb.x.x < 0.0:
		hb = hb * Basis(Vector3.UP, PI)
	_limb(b, top - axis * 0.01, top + axis * 0.05, 0.016, t.color)
	if t.visual == "squeegee":
		_squeegee_head(b, t.blade_width, top + axis * 0.06, t.color, hb)
	elif t.visual == "brush":
		# rotační hlava: motor v barevném pouzdře, pod ním kotouč se štětinami
		var bb := hb * Basis(Vector3.RIGHT, -PI * 0.35)
		var c := top + axis * 0.08
		b.add("cyl10", Transform3D(bb * Basis.from_scale(Vector3(0.06, 0.07, 0.06)), c), t.color, 0.0)
		b.add("sphere", Transform3D(bb * Basis.from_scale(Vector3(0.058, 0.03, 0.058)), c + bb * Vector3(0, -0.035, 0)), t.color.darkened(0.2), 0.0)
		b.add_box(Vector3(0.016, 0.02, 0.01), c + bb * Vector3(0, 0.01, 0.031), Color(0.3, 0.9, 0.4), bb, 0.0)
		var disc := c + bb * Vector3(0, 0.05, 0)
		b.add("cyl16", Transform3D(bb * Basis.from_scale(Vector3(0.15, 0.022, 0.15)), disc), Color(0.2, 0.2, 0.22), 0.0)
		for k in 10:
			var ang := TAU * k / 10.0
			b.add("cyl6", Transform3D(bb * Basis.from_scale(Vector3(0.024, 0.03, 0.024)), disc + bb * Vector3(cos(ang) * 0.05, 0.022, sin(ang) * 0.05)), Color(0.95, 0.95, 0.9), 0.0)
		b.add("cyl6", Transform3D(bb * Basis.from_scale(Vector3(0.028, 0.03, 0.028)), disc + bb * Vector3(0, 0.022, 0)), Color(0.95, 0.95, 0.9), 0.0)
	else:
		# mop: rámeček s návlekem
		var mb := hb * Basis(Vector3.RIGHT, PI * 0.5)
		var c := top + axis * 0.07
		b.add_box(Vector3(0.3, 0.02, 0.06), c, t.color.darkened(0.2), mb, 0.0)
		b.add_box(Vector3(0.32, 0.045, 0.075), c + mb * Vector3(0, -0.03, 0), Color(0.93, 0.93, 0.9), mb, 0.0)
		for k in 7:
			b.add_box(Vector3(0.02, 0.05, 0.075), c + mb * Vector3(-0.14 + k * 0.047, -0.035, 0), Color(0.85, 0.86, 0.82), mb, 0.0)
	grip_hand(b, Transform3D(grip_basis(axis), grip), 0.019)
	forearm(b, grip + Vector3(0.03, -0.06, 0.05), grip + Vector3(0.13, -0.28, 0.47))
	root.add_child(_mi(b.commit()))
	return root


static func _mi(m: Mesh) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


## Rozprašovač – každý přípravek má vlastní lahev (style = id přípravku):
## základní saponát kulatá, odmašťovač hranatá s úchopem, profesionální štíhlá
## dvoubarevná, speciální chemie baculatá s pojistkou. Hlava s tryskou nahoře (-Z = tryska).
static func spray_bottle(color: Color, style: String = "") -> Node3D:
	var b := MeshBuilder.new(11)
	var white := Color(0.96, 0.96, 0.95)
	var head_c := white
	var top := 0.06
	# vlastní přípravek z dílny: laboratorní lahev s ručně psanou etiketou
	var ultra := false
	if style.begins_with("mix_"):
		var mt := GameState.get_tool(style)
		ultra = mt != null and bool(mt.get_meta("ultra", false))
		style = "mix"
	match style:
		"mix":
			b.add("cyl16", Transform3D(Basis.from_scale(Vector3(0.068, 0.12, 0.068)), Vector3(0, -0.04, 0)), color, 0.0)
			b.add("sphere_hi", Transform3D(Basis.from_scale(Vector3(0.068, 0.05, 0.068)), Vector3(0, 0.022, 0)), color, 0.0)
			b.add("cyl16", Transform3D(Basis.from_scale(Vector3(0.07, 0.01, 0.07)), Vector3(0, -0.098, 0)), color.darkened(0.25), 0.0)
			# etiketa „psaná fixou"
			b.add_box(Vector3(0.052, 0.05, 0.004), Vector3(0, -0.04, -0.034), Color(0.99, 0.97, 0.9), Basis.IDENTITY, 0.0)
			for k in 3:
				b.add_box(Vector3(0.036 - k * 0.008, 0.004, 0.002), Vector3(-0.004 + k * 0.002, -0.026 - k * 0.012, -0.0365), Color(0.2, 0.25, 0.55), Basis(Vector3.BACK, 0.06 * (k - 1)), 0.0)
			if ultra:
				b.add("cyl16", Transform3D(Basis.from_scale(Vector3(0.071, 0.012, 0.071)), Vector3(0, -0.005, 0)), Color(0.98, 0.78, 0.25), 0.0)
				b.add("sphere", Transform3D(Basis.from_scale(Vector3(0.012, 0.012, 0.004)), Vector3(0.016, -0.05, -0.037)), Color(0.98, 0.78, 0.25), 0.0)
				head_c = Color(0.98, 0.78, 0.25)
			else:
				head_c = Color(0.25, 0.25, 0.3)
			top = 0.065
		"degreaser":
			# hranatá lahev s prohlubní na prsty a šikmým ramenem
			b.add_box(Vector3(0.074, 0.13, 0.046), Vector3(0, -0.03, 0), color, Basis.IDENTITY, 0.0)
			for sx: float in [-1.0, 1.0]:
				b.add("cyl10", Transform3D(Basis.from_scale(Vector3(0.018, 0.13, 0.046)), Vector3(sx * 0.037, -0.03, 0)), color, 0.0)
			b.add_box(Vector3(0.082, 0.02, 0.04), Vector3(0, -0.015, 0.0), color.darkened(0.18), Basis.IDENTITY, 0.0)
			b.add("prism", Transform3D(Basis.from_scale(Vector3(0.09, 0.035, 0.046)), Vector3(0, 0.052, 0)), color, 0.0)
			b.add_box(Vector3(0.056, 0.05, 0.004), Vector3(0, -0.055, -0.024), Color(0.98, 0.95, 0.85), Basis.IDENTITY, 0.0)
			b.add_box(Vector3(0.04, 0.012, 0.002), Vector3(0, -0.04, -0.0265), Color(0.85, 0.2, 0.15), Basis.IDENTITY, 0.0)
			head_c = Color(0.2, 0.2, 0.22)
			top = 0.07
		"detergent_pro":
			# štíhlá vysoká lahev, bílý horní díl, dlouhá spoušť
			b.add("cyl16", Transform3D(Basis.from_scale(Vector3(0.058, 0.15, 0.058)), Vector3(0, -0.035, 0)), color, 0.0)
			b.add("cyl16", Transform3D(Basis.from_scale(Vector3(0.06, 0.05, 0.06)), Vector3(0, 0.03, 0)), white, 0.0)
			b.add("sphere_hi", Transform3D(Basis.from_scale(Vector3(0.06, 0.03, 0.06)), Vector3(0, 0.055, 0)), white, 0.0)
			b.add("cyl16", Transform3D(Basis.from_scale(Vector3(0.062, 0.008, 0.062)), Vector3(0, 0.005, 0)), Color(0.2, 0.25, 0.3), 0.0)
			b.add_box(Vector3(0.006, 0.09, 0.004), Vector3(0, -0.04, -0.03), Color(0.98, 0.98, 0.98), Basis.IDENTITY, 0.0)
			head_c = Color(0.18, 0.22, 0.28)
			top = 0.08
		"chem_special":
			# baculatá lahev s pojistným kroužkem a výstražným pruhem (bezpečná chemie)
			b.add("sphere_hi", Transform3D(Basis.from_scale(Vector3(0.085, 0.11, 0.07)), Vector3(0, -0.035, 0)), color, 0.0)
			b.add("cyl16", Transform3D(Basis.from_scale(Vector3(0.07, 0.02, 0.06)), Vector3(0, -0.088, 0)), color.darkened(0.2), 0.0)
			b.add("cyl10", Transform3D(Basis.from_scale(Vector3(0.036, 0.03, 0.036)), Vector3(0, 0.03, 0)), color.darkened(0.1), 0.0)
			b.add("cyl10", Transform3D(Basis.from_scale(Vector3(0.042, 0.01, 0.042)), Vector3(0, 0.044, 0)), Color(0.98, 0.8, 0.2), 0.0)
			b.add_box(Vector3(0.06, 0.03, 0.004), Vector3(0, -0.03, -0.034), Color(0.98, 0.8, 0.2), Basis.IDENTITY, 0.0)
			for k in 3:
				b.add_box(Vector3(0.008, 0.03, 0.002), Vector3(-0.02 + k * 0.02, -0.03, -0.0365), Color(0.15, 0.15, 0.15), Basis(Vector3.BACK, 0.5), 0.0)
			head_c = Color(0.3, 0.3, 0.33)
			top = 0.07
		_:
			# klasická kulatá lahev se zaobleným ramenem a etiketou s kapkou
			b.add("cyl16", Transform3D(Basis.from_scale(Vector3(0.07, 0.13, 0.052)), Vector3(0, -0.03, 0)), color, 0.0)
			b.add("sphere_hi", Transform3D(Basis.from_scale(Vector3(0.07, 0.04, 0.052)), Vector3(0, 0.035, 0)), color, 0.0)
			b.add("cyl16", Transform3D(Basis.from_scale(Vector3(0.068, 0.012, 0.05)), Vector3(0, -0.095, 0)), color.darkened(0.15), 0.0)
			b.add_box(Vector3(0.05, 0.06, 0.004), Vector3(0, -0.03, -0.027), Color(0.98, 0.98, 0.95), Basis.IDENTITY, 0.0)
			b.add("sphere", Transform3D(Basis.from_scale(Vector3(0.016, 0.02, 0.003)), Vector3(0, -0.035, -0.0295)), color.darkened(0.2), 0.0)
			b.add("cone7", Transform3D(Basis.from_scale(Vector3(0.012, 0.014, 0.003)), Vector3(0, -0.022, -0.0295)), color.darkened(0.2), 0.0)
	# hrdlo a hlava rozprašovače s tryskou, spouští a otočnou krytkou
	b.add("cyl10", Transform3D(Basis.from_scale(Vector3(0.03, 0.03, 0.03)), Vector3(0, top, 0)), white.darkened(0.05), 0.0)
	b.add_box(Vector3(0.036, 0.034, 0.075), Vector3(0, top + 0.033, -0.016), head_c, Basis.IDENTITY, 0.0)
	b.add_box(Vector3(0.03, 0.012, 0.06), Vector3(0, top + 0.055, -0.012), head_c.lightened(0.08), Basis(Vector3.RIGHT, 0.12), 0.0)
	b.add_box(Vector3(0.022, 0.022, 0.012), Vector3(0, top + 0.038, -0.058), color.lightened(0.2), Basis.IDENTITY, 0.0)
	b.add("cyl10", Transform3D(Basis(Vector3.RIGHT, PI * 0.5) * Basis.from_scale(Vector3(0.008, 0.006, 0.008)), Vector3(0, top + 0.038, -0.066)), Color(0.15, 0.15, 0.15), 0.0)
	b.add_box(Vector3(0.013, 0.05, 0.015), Vector3(0, top + 0.003, -0.043), head_c, Basis(Vector3.RIGHT, -0.25), 0.0)
	var root := Node3D.new()
	var mi := _mi(b.commit(Mats.vc_glossy()))
	root.add_child(mi)
	return root


## Houbička se zaoblenými hranami a zelenou drsnou vrstvou.
static func _sponge(b: MeshBuilder, basis: Basis, at: Vector3, c: Color) -> void:
	# lokálně: X délka, Y výška (zelená drsná strana nahoře), Z šířka
	sponge_block(b, Transform3D(basis * Basis(Vector3.RIGHT, -PI * 0.5), at + basis * Vector3(0, -0.022, 0)), c, Color(0.22, 0.52, 0.3), Vector3(0.13, 0.082, 0.045))


## Houbička se zaoblenými hranami, prohlubní na prsty, póry a zelenou drsnou vrstvou.
## Lokálně: X délka, Y šířka, +Z výška (spodek v z = 0, drsná vrstva nahoře).
static func sponge_block(b: MeshBuilder, xf: Transform3D, c: Color, pad: Color, sz: Vector3) -> void:
	var r := 0.012
	var hx := sz.x * 0.5
	var hy := sz.y * 0.5
	var h := sz.z
	var bs := xf.basis
	b.add_box(Vector3(sz.x - r * 2.0, sz.y, h), xf * Vector3(0, 0, h * 0.5), c, bs, 0.0)
	b.add_box(Vector3(sz.x, sz.y - r * 2.0, h), xf * Vector3(0, 0, h * 0.5), c, bs, 0.0)
	for sx: float in [-1.0, 1.0]:
		for sy: float in [-1.0, 1.0]:
			b.add("cyl10", Transform3D(bs * Basis(Vector3.RIGHT, PI * 0.5) * Basis.from_scale(Vector3(r * 2.0, h, r * 2.0)), xf * Vector3(sx * (hx - r), sy * (hy - r), h * 0.5)), c, 0.0)
	# prohlubeň na prsty po stranách (tmavší pás)
	for sy: float in [-1.0, 1.0]:
		b.add_box(Vector3(sz.x * 0.5, 0.004, h * 0.45), xf * Vector3(0, sy * (hy + 0.0005), h * 0.55), c.darkened(0.12), bs, 0.0)
	# póry na bocích a vespod
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for k in 40:
		var side := k % 4
		var p: Vector3
		match side:
			0:
				p = Vector3(rng.randf_range(-hx + r, hx - r), -hy - 0.0008, rng.randf_range(0.006, h - 0.006))
			1:
				p = Vector3(rng.randf_range(-hx + r, hx - r), hy + 0.0008, rng.randf_range(0.006, h - 0.006))
			2:
				p = Vector3(hx + 0.0008, rng.randf_range(-hy + r, hy - r), rng.randf_range(0.006, h - 0.006))
			_:
				p = Vector3(-hx - 0.0008, rng.randf_range(-hy + r, hy - r), rng.randf_range(0.006, h - 0.006))
		var s := rng.randf_range(0.004, 0.008)
		b.add("sphere", Transform3D(bs * Basis.from_scale(Vector3(s, s, s)), xf * p), c.darkened(0.22), 0.0)
	# drsná vrstva s vlákny
	b.add_box(Vector3(sz.x - 0.004, sz.y - 0.004, 0.012), xf * Vector3(0, 0, h + 0.006), pad, bs, 0.0)
	for k in 28:
		var p2 := Vector3(rng.randf_range(-hx + 0.006, hx - 0.006), rng.randf_range(-hy + 0.006, hy - 0.006), h + 0.0125)
		b.add_box(Vector3(rng.randf_range(0.01, 0.02), 0.002, 0.0015), xf * p2, pad.darkened(rng.randf_range(0.1, 0.3)), bs * Basis(Vector3.BACK, rng.randf() * PI), 0.0)


## Hlava stěrky: hliníkový žlab s koncovkami, gumová lišta, úchyt rukojeti.
static func _squeegee_head(b: MeshBuilder, w: float, at: Vector3, handle_c: Color, hb: Basis = Basis.IDENTITY) -> void:
	# v ruce: lišta nahoře (+Y), rukojeť dolů – stejný model jako u skla, jen otočený
	squeegee_channel(b, Transform3D(hb * Basis(Vector3.RIGHT, PI * 0.5), at + hb * Vector3(0, 0.022, 0)), w, handle_c)


## Žlab stěrky s gumou a koncovkami. Lokálně: X podél lišty, guma v počátku
## míří do -Z (ke sklu), žlab je za ní v +Z, úchyt rukojeti dole (-Y).
static func squeegee_channel(b: MeshBuilder, xf: Transform3D, w: float, accent: Color) -> void:
	var bs := xf.basis
	var alu := Color(0.8, 0.82, 0.86)
	var rubber := Color(0.08, 0.08, 0.09)
	# guma: tělo a tenký břit
	b.add_box(Vector3(w - 0.006, 0.01, 0.014), xf * Vector3(0, 0, 0.007), rubber, bs, 0.0)
	b.add_box(Vector3(w - 0.006, 0.004, 0.005), xf * Vector3(0, 0, -0.0015), rubber.lightened(0.08), bs, 0.0)
	# hliníkový žlab se dvěma hranami a drážkou
	b.add_box(Vector3(w, 0.026, 0.02), xf * Vector3(0, 0, 0.024), alu, bs, 0.0)
	b.add_box(Vector3(w - 0.004, 0.004, 0.022), xf * Vector3(0, 0.011, 0.024), alu.lightened(0.15), bs, 0.0)
	b.add_box(Vector3(w - 0.004, 0.003, 0.0215), xf * Vector3(0, -0.004, 0.024), alu.darkened(0.25), bs, 0.0)
	# koncovky v barvě nástroje
	for s: float in [-1.0, 1.0]:
		b.add_box(Vector3(0.01, 0.03, 0.03), xf * Vector3(s * (w * 0.5 + 0.002), 0, 0.02), accent.darkened(0.15), bs, 0.0)
	# objímka rukojeti se šroubkem
	b.add_box(Vector3(0.056, 0.034, 0.028), xf * Vector3(0, -0.016, 0.03), accent, bs, 0.0)
	b.add("cyl10", Transform3D(bs * Basis(Vector3.RIGHT, PI * 0.5) * Basis.from_scale(Vector3(0.012, 0.004, 0.012)), xf * Vector3(0, -0.016, 0.045)), alu, 0.0)


## Kontaktní model nástroje u skla v pracovním režimu.
## Lokálně: X = podél skla (u stěrky podél lišty), Y = nahoru po skle, +Z = od skla.
## Vrací [mesh, používá_vertex_barvy_jako_hadr].
## Ruka s nataženým ukazováčkem. Lokálně: konec prstu v počátku, prst míří do -Z
## (ke sklu), pěst je za ním v +Z.
static func pointing_hand(b: MeshBuilder, xf: Transform3D) -> void:
	var tip := Vector3(0, 0, 0.006)
	var k1 := Vector3(0, 0.004, 0.032)
	var k0 := Vector3(0, 0.008, 0.066)
	b.add("sphere", Transform3D(xf.basis * Basis.from_scale(Vector3.ONE * 0.018), xf * tip), GLOVE_PALM, 0.0)
	_limb(b, xf * tip, xf * k1, 0.0085, GLOVE, "cyl6")
	b.add("sphere", Transform3D(xf.basis * Basis.from_scale(Vector3.ONE * 0.019), xf * k1), GLOVE, 0.0)
	_limb(b, xf * k1, xf * k0, 0.0095, GLOVE, "cyl6")
	# pěst se zatnutými prsty a palcem
	b.add("sphere_hi", Transform3D(xf.basis * Basis.from_scale(Vector3(0.07, 0.05, 0.075)), xf * Vector3(-0.016, -0.004, 0.092)), GLOVE, 0.0)
	for f in 3:
		b.add("sphere", Transform3D(xf.basis * Basis.from_scale(Vector3.ONE * 0.022), xf * Vector3(-0.02 - f * 0.017, -0.012, 0.064)), GLOVE, 0.0)
	b.add("sphere", Transform3D(xf.basis * Basis.from_scale(Vector3(0.02, 0.02, 0.03)), xf * Vector3(0.012, -0.018, 0.08)), GLOVE, 0.0)
	b.add("cyl10", Transform3D(xf.basis * Basis(Vector3.RIGHT, PI * 0.5) * Basis.from_scale(Vector3(0.068, 0.03, 0.052)), xf * Vector3(-0.016, -0.002, 0.135)), CUFF, 0.0)


static func contact_mesh(t: ToolData) -> ArrayMesh:
	match t.visual:
		"finger":
			var b := MeshBuilder.new(9)
			pointing_hand(b, Transform3D.IDENTITY)
			return b.commit()
		"sponge":
			var b := MeshBuilder.new(9)
			# barvu dává materiál (vlhkost, špína) – proto bílá a světle zelená
			sponge_block(b, Transform3D.IDENTITY, Color(1, 1, 1), Color(0.42, 0.72, 0.42), Vector3(0.15, 0.1, 0.045))
			return b.commit()
		"brush":
			# jen rotační kotouč se štětinami – tělo strojku je zvlášť (brush_body_mesh) a netočí se
			var b := MeshBuilder.new(9)
			var k := t.radius / 0.075
			var rr := 0.075 * k
			# kotouč s chomáčky štětin ve třech kruzích (bílé a žluté), náboj s logem
			b.add("cyl16", Transform3D(Basis(Vector3.RIGHT, PI * 0.5) * Basis.from_scale(Vector3(rr * 2.1, 0.016, rr * 2.1)), Vector3(0, 0, 0.034)), Color(0.18, 0.19, 0.21), 0.0)
			b.add("cyl16", Transform3D(Basis(Vector3.RIGHT, PI * 0.5) * Basis.from_scale(Vector3(rr * 2.0, 0.006, rr * 2.0)), Vector3(0, 0, 0.043)), t.color.darkened(0.1), 0.0)
			for ring in 3:
				var rad := rr * (0.3 + ring * 0.3)
				var cnt := 6 + ring * 6
				for i in cnt:
					var a := TAU * (i + ring * 0.5) / cnt
					var col := Color(0.97, 0.96, 0.9) if (i + ring) % 3 != 0 else Color(0.98, 0.8, 0.25)
					b.add("cyl6", Transform3D(Basis(Vector3.RIGHT, PI * 0.5) * Basis.from_scale(Vector3(0.017, 0.03, 0.017)), Vector3(cos(a) * rad, sin(a) * rad, 0.013)), col, 0.0)
			b.add("cyl10", Transform3D(Basis(Vector3.RIGHT, PI * 0.5) * Basis.from_scale(Vector3(0.026, 0.03, 0.026)), Vector3(0, 0, 0.013)), Color(0.2, 0.2, 0.22), 0.0)
			# výrazná značka na kotouči, ať je vidět, že se točí
			b.add_box(Vector3(0.01, rr * 1.7, 0.003), Vector3(0, 0, 0.0475), Color(0.98, 0.8, 0.25), Basis.IDENTITY, 0.0)
			return b.commit()
		"squeegee":
			var b := MeshBuilder.new(9)
			var w := t.blade_width
			squeegee_channel(b, Transform3D(Basis.IDENTITY, Vector3(0, 0, 0.0015)), w, t.color)
			# rukojeť: od objímky šikmo dolů a od skla, pogumovaný úchop s drážkami
			var hb := Basis(Vector3.RIGHT, -0.55)
			var h0 := Vector3(0, -0.03, 0.04)
			var hx := Transform3D(hb, h0)
			_limb(b, hx * Vector3(0, 0, 0), hx * Vector3(0, -0.06, 0), 0.012, Color(0.8, 0.82, 0.86))
			_limb(b, hx * Vector3(0, -0.06, 0), hx * Vector3(0, -0.2, 0), 0.0165, t.color)
			for k in 5:
				_limb(b, hx * Vector3(0, -0.085 - k * 0.022, 0), hx * Vector3(0, -0.093 - k * 0.022, 0), 0.0185, t.color.darkened(0.35))
			b.add("sphere", Transform3D(hb * Basis.from_scale(Vector3(0.038, 0.02, 0.038)), hx * Vector3(0, -0.2, 0)), Color(0.15, 0.15, 0.16), 0.0)
			if t.auto_dose > 0.0:
				# elektrický stěrač: průhledná nádržka s vodou, tělo s motorkem, kontrolka a tryska
				var eb := Basis(Vector3.RIGHT, -0.35)
				b.add_box(Vector3(0.1, 0.075, 0.055), Vector3(0, -0.07, 0.07), Color(0.7, 0.88, 0.98), eb, 0.0)
				b.add_box(Vector3(0.092, 0.045, 0.05), Vector3(0, -0.085, 0.07), Color(0.35, 0.68, 0.95), eb, 0.0)
				b.add_box(Vector3(0.11, 0.05, 0.07), Vector3(0, -0.125, 0.1), t.color.darkened(0.2), eb, 0.0)
				b.add_box(Vector3(0.016, 0.008, 0.01), Vector3(0.03, -0.11, 0.136), Color(0.3, 1.0, 0.45), eb, 0.0)
				for i in 5:
					b.add("cyl6", Transform3D(Basis(Vector3.RIGHT, PI * 0.5) * Basis.from_scale(Vector3(0.006, 0.006, 0.006)), Vector3(-w * 0.35 + i * w * 0.175, 0.017, 0.03)), Color(0.15, 0.15, 0.16), 0.0)
			return b.commit()
	return rag_mesh()


## Spodní díl tyče v pracovním režimu (Etapa 9): osa +Y od konce rukojeti, délka 0,95 m.
## Pogumovaná rukojeť s drážkami, silnější trubka a rychloupínací objímka nahoře.
static func pole_lower_mesh(c: Color) -> ArrayMesh:
	var b := MeshBuilder.new(12)
	var alu := Color(0.78, 0.8, 0.83)
	var dark := Color(0.15, 0.15, 0.16)
	b.add("sphere", Transform3D(Basis.from_scale(Vector3.ONE * 0.046), Vector3(0, 0.0, 0)), c.darkened(0.3), 0.0)
	b.add("cyl10", Transform3D(Basis.from_scale(Vector3(0.042, 0.34, 0.042)), Vector3(0, 0.17, 0)), dark, 0.0)
	for k in 7:
		b.add("cyl10", Transform3D(Basis.from_scale(Vector3(0.047, 0.012, 0.047)), Vector3(0, 0.03 + k * 0.045, 0)), dark.lightened(0.08), 0.0)
	b.add("cyl10", Transform3D(Basis.from_scale(Vector3(0.032, 0.95, 0.032)), Vector3(0, 0.475, 0)), alu, 0.0)
	b.add("cyl10", Transform3D(Basis.from_scale(Vector3(0.043, 0.05, 0.043)), Vector3(0, 0.925, 0)), c.darkened(0.25), 0.0)
	b.add_box(Vector3(0.014, 0.06, 0.014), Vector3(0.024, 0.92, 0), Color(0.2, 0.2, 0.22), Basis.IDENTITY, 0.0)
	return b.commit()


## Horní výsuvný díl tyče: jednotková délka podél +Y (ve hře se natahuje).
static func pole_upper_mesh() -> ArrayMesh:
	var b := MeshBuilder.new(13)
	b.add("cyl10", Transform3D(Basis.from_scale(Vector3(0.024, 1.0, 0.024)), Vector3(0, 0.5, 0)), Color(0.86, 0.88, 0.9), 0.0)
	return b.commit()


## Kloubový adaptér na konci tyče: osa +Y, hlava nástroje je v počátku.
static func pole_tip_mesh(c: Color) -> ArrayMesh:
	var b := MeshBuilder.new(14)
	b.add("cyl10", Transform3D(Basis.from_scale(Vector3(0.036, 0.07, 0.036)), Vector3(0, -0.085, 0)), c.darkened(0.25), 0.0)
	b.add("sphere", Transform3D(Basis.from_scale(Vector3.ONE * 0.034), Vector3(0, -0.045, 0)), Color(0.2, 0.2, 0.22), 0.0)
	b.add("cone7", Transform3D(Basis.from_scale(Vector3(0.03, 0.04, 0.03)), Vector3(0, -0.02, 0)), Color(0.2, 0.2, 0.22), 0.0)
	return b.commit()


## Motor rotačního kartáče na konci tyče (netočí se). Lokálně jako contact_mesh.
static func brush_pole_mesh(c: Color) -> ArrayMesh:
	var b := MeshBuilder.new(10)
	b.add("cyl16", Transform3D(Basis(Vector3.RIGHT, PI * 0.5) * Basis.from_scale(Vector3(0.095, 0.03, 0.095)), Vector3(0, 0, 0.066)), c.darkened(0.2), 0.0)
	b.add("cyl10", Transform3D(Basis(Vector3.RIGHT, PI * 0.5) * Basis.from_scale(Vector3(0.07, 0.07, 0.07)), Vector3(0, 0, 0.11)), c, 0.0)
	b.add("sphere", Transform3D(Basis.from_scale(Vector3(0.07, 0.07, 0.04)), Vector3(0, 0, 0.145)), c.darkened(0.15), 0.0)
	b.add_box(Vector3(0.016, 0.01, 0.02), Vector3(0, 0.035, 0.11), Color(0.3, 0.9, 0.4), Basis.IDENTITY, 0.0)
	return b.commit()


## Tělo elektrického kartáče v pracovním režimu (netočí se). Lokálně jako contact_mesh.
static func brush_body_mesh(c: Color) -> ArrayMesh:
	var b := MeshBuilder.new(10)
	b.add("cyl16", Transform3D(Basis(Vector3.RIGHT, PI * 0.5) * Basis.from_scale(Vector3(0.1, 0.03, 0.1)), Vector3(0, 0, 0.066)), c.darkened(0.2), 0.0)
	var ax := Basis(Vector3.RIGHT, 0.4)
	b.add("cyl10", Transform3D(ax * Basis(Vector3.RIGHT, PI * 0.5) * Basis.from_scale(Vector3(0.068, 0.2, 0.068)), Vector3(0, -0.02, 0.16)), c, 0.0)
	b.add("sphere", Transform3D(Basis.from_scale(Vector3(0.072, 0.072, 0.072)), Vector3(0, -0.06, 0.255)), c.darkened(0.15), 0.0)
	b.add_box(Vector3(0.022, 0.012, 0.03), Vector3(0, 0.022, 0.15), Color(0.15, 0.15, 0.15), ax, 0.0)
	return b.commit()


static func rag_mesh() -> ArrayMesh:
	# Zmačkaný kus látky: mřížka s náhodným zvlněním a podvinutými okraji.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var nx := 9
	var ny := 8
	var sx := 0.17
	var sy := 0.14
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	var pts := []
	for j in ny + 1:
		var row := []
		for i in nx + 1:
			var u := float(i) / nx - 0.5
			var v := float(j) / ny - 0.5
			var edge := maxf(absf(u), absf(v)) * 2.0
			var z := rng.randf_range(-0.004, 0.012) + pow(edge, 3.0) * 0.02
			var px := u * sx + rng.randf_range(-0.004, 0.004)
			var py := v * sy + rng.randf_range(-0.004, 0.004)
			row.append(Vector3(px, py, z))
		pts.append(row)
	for j in ny:
		for i in nx:
			var a: Vector3 = pts[j][i]
			var b: Vector3 = pts[j][i + 1]
			var c: Vector3 = pts[j + 1][i + 1]
			var d: Vector3 = pts[j + 1][i]
			var shade := rng.randf_range(0.85, 1.05)
			var col := Color(shade, shade, shade)
			for tri in [[a, c, b], [a, d, c]]:
				var fn: Vector3 = (tri[1] - tri[0]).cross(tri[2] - tri[0]).normalized()
				if fn.z < 0.0:
					fn = -fn
				for p in tri:
					st.set_color(col)
					st.set_normal(fn)
					st.add_vertex(p)
	return st.commit()
