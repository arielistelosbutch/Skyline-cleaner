class_name ClothRag
extends MeshInstance3D
## Hadr s jednoduchou fyzikou látky (Verlet): střed drží dlaň, okraje se volně
## ohýbají – při tahu po skle zůstávají pozadu (tření), visí dolů a mokrý hadr
## je těžší (víc se prověsí a kape z něj). Simuluje se ve světových souřadnicích.
##
## Použití: u skla volá HandRig každý snímek step(frame, …). V ruce při chůzi
## (auto = true) si hadr bere rám od rodiče a sám se houpe při pohybu hráče.

const N := 8
const ITER := 5
const STEP := 1.0 / 60.0

## Velikost látky (m) a vzor tkaniny ("rag" = utěrka s pruhy, "micro" = prošívaná mikrovlákna).
var size := Vector2(0.24, 0.22)
var pattern := "rag"
## Látka leží v rovině plane * (x, y, 0) vůči rámu ruky.
var plane := Basis.IDENTITY
## Střed a poloosy oblasti, kterou drží dlaň (v souřadnicích látky).
var pin_center := Vector2(0.0, 0.035)
var pin_radii := Vector2(0.062, 0.07)
## Samostatný režim (hadr v ruce při chůzi): rám = globální transformace rodiče.
var auto := false
var auto_offset := Transform3D.IDENTITY
## Elipsoid (v rámu ruky), přes který se látka přehodí – pěst pod hadrem. ZERO = žádný.
var coll_center := Vector3.ZERO
var coll_radii := Vector3.ZERO
## Druhý elipsoid (zápěstí), ať látka splývá přes konec rukávu a ne do něj.
var coll2_center := Vector3.ZERO
var coll2_radii := Vector3.ZERO
## 0..1 – jak je hadr nasáklý vodou (těžší, víc visí, kape).
var heavy := 0.0

var _p := PackedVector3Array()
var _prev := PackedVector3Array()
var _rest := PackedVector2Array()
var _pinned := PackedByteArray()
var _ca := PackedInt32Array()
var _cb := PackedInt32Array()
var _cl := PackedFloat32Array()
var _cs := PackedFloat32Array()
var _uv := PackedVector2Array()
var _idx := PackedInt32Array()
var _mesh: ArrayMesh
var _acc := 0.0
var _ready_sim := false
var _last_origin := Vector3.ZERO
var _drip: CPUParticles3D
var mat: StandardMaterial3D


func _init(p_size: Vector2 = Vector2(0.24, 0.22), p_pattern: String = "rag") -> void:
	size = p_size
	pattern = p_pattern
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mesh = ArrayMesh.new()
	mesh = _mesh
	mat = StandardMaterial3D.new()
	mat.albedo_texture = fabric_texture(pattern)
	mat.roughness = 1.0
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	material_override = mat
	_build_grid()


func _ready() -> void:
	top_level = true
	_drip = CPUParticles3D.new()
	_drip.emitting = false
	_drip.amount = 6
	_drip.lifetime = 0.7
	_drip.local_coords = false
	_drip.direction = Vector3.DOWN
	_drip.spread = 5.0
	_drip.gravity = Vector3(0, -9.0, 0)
	_drip.initial_velocity_min = 0.05
	_drip.initial_velocity_max = 0.2
	_drip.scale_amount_min = 0.7
	_drip.scale_amount_max = 1.2
	_drip.color = Color(0.82, 0.9, 0.96, 0.8)
	var dq := QuadMesh.new()
	dq.size = Vector2(0.008, 0.014)
	dq.material = Mats.particle(Color(1, 1, 1, 1))
	_drip.mesh = dq
	add_child(_drip)


func _build_grid() -> void:
	_p.resize(N * N)
	_prev.resize(N * N)
	_rest.resize(N * N)
	_pinned.resize(N * N)
	_uv.resize(N * N)
	for j in N:
		for i in N:
			var k := j * N + i
			var u := float(i) / (N - 1)
			var v := float(j) / (N - 1)
			_rest[k] = Vector2((u - 0.5) * size.x, (v - 0.5) * size.y)
			_uv[k] = Vector2(u, 1.0 - v)
			var d := (_rest[k] - pin_center) / pin_radii
			_pinned[k] = 1 if d.length() <= 1.0 else 0
	# vazby: sousedé (pevné), úhlopříčky (smyk) a ob jeden (ohyb, měkké)
	var add := func(a: int, b: int, stiff: float) -> void:
		_ca.append(a)
		_cb.append(b)
		_cl.append(_rest[a].distance_to(_rest[b]))
		_cs.append(stiff)
	for j in N:
		for i in N:
			var k := j * N + i
			if i + 1 < N:
				add.call(k, k + 1, 1.0)
			if j + 1 < N:
				add.call(k, k + N, 1.0)
			if i + 1 < N and j + 1 < N:
				add.call(k, k + N + 1, 0.7)
				add.call(k + 1, k + N, 0.7)
			if i + 2 < N:
				add.call(k, k + 2, 0.12)
			if j + 2 < N:
				add.call(k, k + 2 * N, 0.12)
	for j in N - 1:
		for i in N - 1:
			var k := j * N + i
			_idx.append_array([k, k + 1, k + N + 1, k, k + N + 1, k + N])


## Přepočítá, které body drží dlaň (po změně pin_center / pin_radii).
func repin() -> void:
	for k in N * N:
		var d := (_rest[k] - pin_center) / pin_radii
		_pinned[k] = 1 if d.length() <= 1.0 else 0
	_ready_sim = false


func _local(k: int, squeeze: float) -> Vector3:
	var r := _rest[k]
	if squeeze > 0.0:
		r = pin_center + (r - pin_center) * (1.0 - squeeze * 0.55)
	return plane * Vector3(r.x, r.y, 0.0)


## Okamžitě srovná látku do klidové polohy (po teleportu nebo na začátku).
func reset_to(frame: Transform3D) -> void:
	for k in N * N:
		var w := frame * _local(k, 0.0)
		if not _pinned[k]:
			# volné okraje trochu visí dolů, ať to nezačne škubnutím
			w.y -= absf(_rest[k].y - pin_center.y) * 0.15
		_p[k] = w
		_prev[k] = w
	_last_origin = frame.origin
	_ready_sim = true
	_rebuild_mesh()


## Jeden snímek simulace. frame = poloha a natočení dlaně (lokálně Z = od skla),
## glass_n = normála skla (nebo ZERO bez skla), glass_o = bod na skle,
## press 0..1 = přítlak (tření o sklo), wring 0..1 = ždímání.
func step(frame: Transform3D, delta: float, glass_o: Vector3 = Vector3.ZERO, glass_n: Vector3 = Vector3.ZERO, press: float = 0.0, wring: float = 0.0) -> void:
	if not _ready_sim or frame.origin.distance_to(_last_origin) > 0.8:
		reset_to(frame)
	_last_origin = frame.origin
	_acc = minf(_acc + delta, STEP * 3.0)
	var g := Vector3(0, -9.8 * (1.0 + heavy * 1.4), 0)
	var damp := lerpf(0.975, 0.955, heavy)
	var fric := 0.55 * press + 0.1
	var twist := Basis(Vector3.BACK, wring * 1.1)
	while _acc >= STEP:
		_acc -= STEP
		var dt2 := STEP * STEP
		for k in N * N:
			if _pinned[k]:
				var t := frame * (twist * _local(k, wring))
				_prev[k] = _p[k]
				_p[k] = t
				continue
			var cur := _p[k]
			var vel := (cur - _prev[k]) * damp
			_prev[k] = cur
			_p[k] = cur + vel + g * dt2
		for it in ITER:
			for c in _ca.size():
				var a := _ca[c]
				var b := _cb[c]
				var pa := _p[a]
				var pb := _p[b]
				var dv := pb - pa
				var d := dv.length()
				if d < 0.00001:
					continue
				var diff := (d - _cl[c]) / d * _cs[c]
				var wa := 0.0 if _pinned[a] else 1.0
				var wb := 0.0 if _pinned[b] else 1.0
				var ws := wa + wb
				if ws <= 0.0:
					continue
				var corr := dv * diff / ws
				_p[a] = pa + corr * wa
				_p[b] = pb - corr * wb
			if coll_radii != Vector3.ZERO:
				var inv := frame.affine_inverse()
				for k in N * N:
					if _pinned[k]:
						continue
					for e in 2:
						var cc := coll_center if e == 0 else coll2_center
						var cr := coll_radii if e == 0 else coll2_radii
						if cr == Vector3.ZERO:
							continue
						var q := (inv * _p[k] - cc) / cr
						var ql := q.length()
						if ql < 1.0 and ql > 0.0001:
							_p[k] = frame * (cc + q / ql * cr)
			if glass_n != Vector3.ZERO:
				for k in N * N:
					if _pinned[k]:
						continue
					var dist := (_p[k] - glass_o).dot(glass_n) - 0.0015
					if dist < 0.0:
						_p[k] -= glass_n * dist
		if glass_n != Vector3.ZERO:
			# tření o sklo: okraje přitlačeného hadru zůstávají při tahu pozadu
			for k in N * N:
				if _pinned[k]:
					continue
				if (_p[k] - glass_o).dot(glass_n) < 0.004:
					var v := _p[k] - _prev[k]
					var vt := v - glass_n * v.dot(glass_n)
					_prev[k] += vt * fric
	_rebuild_mesh()
	# kapky z nasáklého hadru (z nejnižšího místa)
	if _drip:
		var low := 0
		for k in N * N:
			if _p[k].y < _p[low].y:
				low = k
		_drip.global_position = _p[low]
		_drip.emitting = heavy > 0.4 and wring <= 0.0
		_drip.speed_scale = lerpf(0.5, 1.4, heavy)


func _process(delta: float) -> void:
	if not auto or not is_visible_in_tree():
		return
	var par := get_parent() as Node3D
	if par == null:
		return
	step(par.global_transform * auto_offset, delta)


func _rebuild_mesh() -> void:
	var nrm := PackedVector3Array()
	nrm.resize(N * N)
	var verts := PackedVector3Array()
	verts.resize(N * N)
	var inv := global_transform.affine_inverse() if is_inside_tree() else Transform3D.IDENTITY
	for k in N * N:
		verts[k] = inv * _p[k]
	for j in N:
		for i in N:
			var k := j * N + i
			var dx := verts[j * N + mini(i + 1, N - 1)] - verts[j * N + maxi(i - 1, 0)]
			var dy := verts[mini(j + 1, N - 1) * N + i] - verts[maxi(j - 1, 0) * N + i]
			var nn := dx.cross(dy)
			nrm[k] = nn.normalized() if nn.length() > 0.0000001 else Vector3.BACK
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = nrm
	arr[Mesh.ARRAY_TEX_UV] = _uv
	arr[Mesh.ARRAY_INDEX] = _idx
	_mesh.clear_surfaces()
	_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)


## Nejnižší bod látky (pro kapky při ždímání).
func lowest_point() -> Vector3:
	var low := Vector3(0, INF, 0)
	for p in _p:
		if p.y < low.y:
			low = p
	return low


static var _tex_cache := {}


## Procedurální textura tkaniny (odstíny šedi – barvu dává materiál).
static func fabric_texture(kind: String) -> ImageTexture:
	if _tex_cache.has(kind):
		return _tex_cache[kind]
	const S := 128
	var img := Image.create(S, S, false, Image.FORMAT_RGB8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7 if kind == "rag" else 11
	for y in S:
		for x in S:
			var v := 0.9 + rng.randf_range(-0.04, 0.04)
			if kind == "rag":
				# kostkovaná vazba utěrky, dva pruhy a obšitý lem
				v *= 0.94 + 0.06 * float(((x / 2) + (y / 2)) % 2)
				var edge := mini(mini(x, y), mini(S - 1 - x, S - 1 - y))
				if edge < 4:
					v *= 0.72
				elif (y > 14 and y < 22) or (y > 106 and y < 114):
					v *= 0.62
				elif (y > 24 and y < 27) or (y > 101 and y < 104):
					v *= 0.75
			else:
				# mikrovlákno: měkký vlas a prošití do kosočtverců
				v = 0.88 + rng.randf_range(-0.07, 0.07)
				var d1 := posmod(x + y, 24)
				var d2 := posmod(x - y, 24)
				if d1 < 2 or d2 < 2:
					v *= 0.7
				var edge2 := mini(mini(x, y), mini(S - 1 - x, S - 1 - y))
				if edge2 < 5:
					v *= 0.8
			img.set_pixel(x, y, Color(v, v, v))
	img.generate_mipmaps()
	var tex := ImageTexture.create_from_image(img)
	_tex_cache[kind] = tex
	return tex
