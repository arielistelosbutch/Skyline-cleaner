class_name HandTune
## Ruční doladění držení nástrojů (ladicí režim [F3] → Ruka).
## Každý nástroj má vlastní natočení (stupně) a posun (m) v ruce při chůzi,
## takže úprava jednoho nástroje nerozhodí ostatní. Paže při mytí (délky,
## rameno, směr lokte) je společná pro všechny nástroje.
## Výchozí hodnoty jsou v res://data/hand_tune.json; co hráč v [F3] změní, se samo
## uloží do user://hand_tune.json a při dalším spuštění načte přes výchozí hodnoty.
## Ze hry spuštěné z editoru je jde uložit i zpátky do projektu.

const PATH := "res://data/hand_tune.json"
const USER_PATH := "user://hand_tune.json"
const ARM_DEFAULT := {"upper": 0.55, "forearm": 0.4, "elbow_down": 0.15, "shoulder": [0.3, -0.34, 0.06]}

static var tools := {}
static var arm := ARM_DEFAULT.duplicate(true)
static var _loaded := false
static var dirty := false


static func ensure() -> void:
	if _loaded:
		return
	_loaded = true
	for path in [PATH, USER_PATH]:
		if not FileAccess.file_exists(path):
			continue
		var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
		if d is Dictionary:
			var t: Variant = d.get("tools", {})
			if t is Dictionary:
				tools = (t as Dictionary).duplicate(true)
			var a: Variant = d.get("arm", {})
			if a is Dictionary:
				for k: String in ARM_DEFAULT:
					if (a as Dictionary).has(k):
						arm[k] = a[k]


static func rot_deg(id: String) -> Vector3:
	ensure()
	return _vec(tools.get(id, {}).get("rot", [0, 0, 0]))


static func pos(id: String) -> Vector3:
	ensure()
	return _vec(tools.get(id, {}).get("pos", [0, 0, 0]))


static func set_tool(id: String, r: Vector3, p: Vector3) -> void:
	ensure()
	dirty = true
	if r.is_zero_approx() and p.is_zero_approx():
		tools.erase(id)
	else:
		tools[id] = {"rot": [snappedf(r.x, 0.5), snappedf(r.y, 0.5), snappedf(r.z, 0.5)], "pos": [snappedf(p.x, 0.001), snappedf(p.y, 0.001), snappedf(p.z, 0.001)]}


static func arm_f(key: String) -> float:
	ensure()
	return float(arm.get(key, ARM_DEFAULT[key]))


static func shoulder() -> Vector3:
	ensure()
	return _vec(arm.get("shoulder", ARM_DEFAULT["shoulder"]))


static func reset_arm() -> void:
	arm = ARM_DEFAULT.duplicate(true)
	dirty = true


## Uloží hráčovo doladění do user:// (volá panel F3 průběžně a při zavření).
static func save_user() -> bool:
	if not dirty:
		return true
	var f := FileAccess.open(USER_PATH, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(to_json() + "\n")
	f.close()
	dirty = false
	return true


## Úprava nástroje jako transformace modelu v ruce: posun + natočení kolem pivotu.
static func held_xf(id: String, pivot: Vector3) -> Transform3D:
	var r := rot_deg(id)
	if r.is_zero_approx():
		return Transform3D(Basis.IDENTITY, pos(id))
	var b := Basis.from_euler(Vector3(deg_to_rad(r.x), deg_to_rad(r.y), deg_to_rad(r.z)))
	return Transform3D(Basis.IDENTITY, pos(id) + pivot) * Transform3D(b, Vector3.ZERO) * Transform3D(Basis.IDENTITY, -pivot)


static func to_json() -> String:
	ensure()
	var keys := tools.keys()
	keys.sort()
	var t := {}
	for k: String in keys:
		t[k] = tools[k]
	return JSON.stringify({"tools": t, "arm": arm}, "  ")


## Zapíše hodnoty do projektu (jen ve hře spuštěné z editoru Godotu).
static func save_project() -> bool:
	if not OS.has_feature("editor"):
		return false
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(to_json() + "\n")
	f.close()
	return true


static func _vec(a: Variant) -> Vector3:
	if a is Array and (a as Array).size() >= 3:
		return Vector3(float(a[0]), float(a[1]), float(a[2]))
	return Vector3.ZERO
