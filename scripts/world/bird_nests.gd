class_name BirdNests
extends Node3D
## Ptačí hnízda na pár oknech (ne na každém domě): na venkovním parapetu sedí
## hnízdo se třemi mláďaty. Kolem hnízda se musí mýt pomalu a jemně – rychlý tah
## u hnízda skoro nečistí a mláďata se přikrčí (CleaningController._nest_care).
## Když se okno umyje, aniž by se mláďata lekla, je za pečlivost malý bonus XP.

const CHANCE := 7          # zhruba každé sedmé vhodné okno…
## Hnízda jen u obytných domů na vsi, na Předměstí, v Cesmínové a v Lázních – ne ve městě.
const AREAS := ["venkov", "predmesti", "cesminova", "vresna"]
const MAX_NESTS := 12      # …ale nejvýš tolik hnízd v celé hře
const CAREFUL_XP := 15

var nests: Array[CleanableWindow] = []


static func populate(world: Node3D) -> BirdNests:
	var bn := BirdNests.new()
	bn.name = "BirdNests"
	world.add_child(bn)
	bn._place()
	return bn


## Vhodná okna: venkovní parapet obytného domu (HouseBuilder dá meta nest_ok),
## ne okna vlastní základny (tutoriál). Výběr je pevný podle id okna.
static func candidates() -> Array[String]:
	var out: Array[String] = []
	for id in WindowRegistry.windows:
		var w: CleanableWindow = WindowRegistry.windows[id]
		if w == null or not w.has_meta("nest_ok") or str(id).begins_with("zakladna"):
			continue
		if not AREAS.has(WorldMap.area_at(Vector2(w.global_position.x, w.global_position.z))):
			continue
		# jen v přízemí a prvním patře (ze žebříku), ne pod střechou paneláku
		if w.global_position.y > 5.5:
			continue
		if absi(hash(str(id) + "hnizdo")) % CHANCE == 0:
			out.append(str(id))
	out.sort()
	return out


func _place() -> void:
	add_to_group("bird_nests")
	Events.window_completed.connect(_on_window_done)
	var cand := candidates()
	var step := maxi(1, ceili(cand.size() / float(MAX_NESTS)))
	for i in range(0, cand.size(), step):
		var id := cand[i]
		if nests.size() >= MAX_NESTS:
			break
		var w := WindowRegistry.find_window(id)
		var right := absi(hash(id)) % 2 == 0
		var x := w.glass_size.x - 0.17 if right else 0.17
		w.nest_pos = Vector2(x, 0.02)
		var n := NestNode.new()
		n.name = "Nest"
		w.add_child(n)
		# na parapet: pod spodní hranou skla (rám) a kus před sklem
		n.position = Vector3(x - w.glass_size.x * 0.5, -w.glass_size.y * 0.5 - HouseBuilder.FRAME + 0.006, 0.1)
		n.rotation.y = randf() * TAU
		w.nest_scared_now.connect(n.scare)
		nests.append(w)


func _on_window_done(id: String) -> void:
	var w := WindowRegistry.find_window(id)
	if w == null or not w.has_nest():
		return
	if w.nest_scared:
		Events.toast("Okno s hnízdem je čisté. Mláďata se trochu lekla – příště kolem hnízda pomaleji.", "info")
		return
	GameState.stats["nests_careful"] = int(GameState.stats.get("nests_careful", 0)) + 1
	GameState.add_xp(CAREFUL_XP)
	Events.toast("Mláďata ani nepípla – pečlivá práce u hnízda!  +%d XP" % CAREFUL_XP, "success")


## Hnízdo z větviček se třemi mláďaty; mláďata pokyvují, když je hráč blízko,
## a při leknutí se přikrčí.
class NestNode extends Node3D:
	var chicks: Array[Node3D] = []
	var _scared := 0.0
	var _t := 0.0

	func _ready() -> void:
		var b := MeshBuilder.new(hash(get_path()) % 1000)
		var twig := Color(0.5, 0.36, 0.2)
		b.add("cyl16", Transform3D(Basis.from_scale(Vector3(0.2, 0.06, 0.17)), Vector3(0, 0.03, 0)), twig)
		b.add("cyl16", Transform3D(Basis.from_scale(Vector3(0.15, 0.02, 0.12)), Vector3(0, 0.062, 0)), twig.darkened(0.35), 0.0)
		for k in 9:
			var a := k * TAU / 9.0
			b.add_box(Vector3(0.13, 0.012, 0.012), Vector3(cos(a) * 0.085, 0.055 + (k % 3) * 0.006, sin(a) * 0.07), twig.lightened(0.1 * (k % 2)), Basis(Vector3.UP, a + 1.2) * Basis(Vector3.FORWARD, 0.25))
		b.to_instance(self, "NestMesh")
		for k in 3:
			var c := Node3D.new()
			add_child(c)
			c.position = Vector3((k - 1) * 0.045, 0.06, (k % 2) * 0.02 - 0.01)
			var cb := MeshBuilder.new(k + 3)
			cb.add("sphere", Transform3D(Basis.from_scale(Vector3(0.05, 0.05, 0.05)), Vector3(0, 0.02, 0)), Color(0.55, 0.5, 0.45))
			cb.add("sphere", Transform3D(Basis.from_scale(Vector3(0.035, 0.035, 0.035)), Vector3(0, 0.055, 0.005)), Color(0.6, 0.55, 0.48))
			# otevřený žlutý zobáček
			cb.add("cone7", Transform3D(Basis(Vector3.RIGHT, -0.5) * Basis.from_scale(Vector3(0.018, 0.026, 0.018)), Vector3(0, 0.075, 0.016)), Color(1.0, 0.82, 0.2), 0.0)
			cb.add("sphere", Transform3D(Basis.from_scale(Vector3.ONE * 0.008), Vector3(-0.011, 0.062, 0.015)), Color(0.05, 0.05, 0.05), 0.0)
			cb.add("sphere", Transform3D(Basis.from_scale(Vector3.ONE * 0.008), Vector3(0.011, 0.062, 0.015)), Color(0.05, 0.05, 0.05), 0.0)
			cb.to_instance(c, "Chick", false)
			chicks.append(c)

	func scare() -> void:
		_scared = 2.5

	func _process(delta: float) -> void:
		var cam := get_viewport().get_camera_3d()
		if cam == null or cam.global_position.distance_squared_to(global_position) > 144.0:
			return
		_t += delta
		_scared = maxf(0.0, _scared - delta)
		var duck := smoothstep(0.0, 0.4, _scared)
		for k in chicks.size():
			var c := chicks[k]
			var bob := 0.0 if duck > 0.5 else maxf(0.0, sin(_t * 5.0 + k * 1.7)) * 0.012
			c.position.y = 0.06 + bob - duck * 0.035
			c.scale = Vector3(1.0, lerpf(1.0, 0.65, duck), 1.0)
			c.rotation.x = -bob * 8.0
