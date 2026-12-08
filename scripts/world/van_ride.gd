class_name VanRide
extends Node3D
## Etapa 9: cesta firemní dodávkou s animací. Zatmí se, hráč se přesune (Countryside.van_travel)
## a v cíli se dívá, jak dodávka přijede: na základně jede po silnici a zacouvá na své místo,
## ve městech přijede podél chodníku a zastaví. Pak vyskočí pes a hráč může jít.

const FADE := 0.45
const ROAD_Z := 1.6

var world: Countryside
var player: Player
var dest := ""
var running := false
var _fade: ColorRect
var _layer: CanvasLayer


static func start(w: Countryside, p: Player, target: String) -> VanRide:
	var r := VanRide.new()
	r.world = w
	r.player = p
	r.dest = target
	w.add_child(r)
	r._go()
	return r


func _ready() -> void:
	add_to_group("van_ride")
	_layer = CanvasLayer.new()
	_layer.layer = 50
	add_child(_layer)
	_fade = ColorRect.new()
	_fade.color = Color(0, 0, 0, 0)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_layer.add_child(_fade)


## Poloha a natočení dodávky v čase k (0..1) cesty do cíle. Předek dodávky je +Z.
static func path_at(target: String, end: Transform3D, k: float) -> Transform3D:
	var spot := end.origin
	if target == "zakladna" or target == "venkov":
		# 0..0.6: po silnici směrem +X kolem místa, 0.6..1: zacouvání obloukem na místo
		var a := Vector3(spot.x - 45.0, spot.y, ROAD_Z)
		var b := Vector3(spot.x + 6.5, spot.y, ROAD_Z)
		if k < 0.6:
			var u := k / 0.6
			u = 1.0 - pow(1.0 - u, 2.0)
			return Transform3D(Basis(Vector3.UP, PI * 0.5), a.lerp(b, u))
		var v := smoothstep(0.0, 1.0, (k - 0.6) / 0.4)
		var c := Vector3(spot.x, spot.y, ROAD_Z)
		var p := b.lerp(c, v).lerp(c.lerp(spot, v), v)
		var tan := (c - b).lerp(spot - c, v)
		var fwd := -tan.normalized()
		return Transform3D(Basis(Vector3.UP, atan2(fwd.x, fwd.z)), p)
	var f := end.basis.z.normalized()
	var u2 := 1.0 - pow(1.0 - k, 2.2)
	return Transform3D(end.basis, spot - f * 40.0 * (1.0 - u2))


func _go() -> void:
	running = true
	player.ui_open = true
	player.velocity = Vector3.ZERO
	await _fade_to(1.0)
	if not world.van_travel(dest, player, false):
		await _fade_to(0.0)
		_finish()
		return
	var van: Node3D = world.base.van_node() if world.base else null
	if van == null:
		await _fade_to(0.0)
		_finish()
		return
	var end := van.global_transform
	# hráč stojí v cíli a kouká, kudy dodávka přijede
	var look := end.origin + Vector3(0, 1.0, 0)
	var d := look - (player.global_position + Vector3(0, 1.65, 0))
	player.yaw = atan2(-d.x, -d.z)
	player.pitch = clampf(atan2(d.y, Vector2(d.x, d.z).length()), -0.4, 0.2)
	var pet := get_tree().get_first_node_in_group("pet") as CompanionPet
	if pet:
		pet.visible = false
		pet.set_physics_process(false)
	var dur := 5.0 if dest == "zakladna" or dest == "venkov" else 3.6
	van.global_transform = path_at(dest, end, 0.0)
	van.reset_physics_interpolation()
	var smoke := van.get_node_or_null("Exhaust") as CPUParticles3D
	if smoke == null:
		smoke = Traffic.add_exhaust(van, Vector3(0.6, 0.35, -2.55))
	smoke.emitting = true
	_fade_to(0.0)
	var t := 0.0
	while t < dur:
		t += get_process_delta_time()
		player.ui_open = true
		van.global_transform = path_at(dest, end, clampf(t / dur, 0.0, 1.0))
		Traffic.bounce(van, 5.0, 1.0)
		await get_tree().process_frame
	smoke.emitting = false
	van.global_transform = end
	van.reset_physics_interpolation()
	Audio.play("spray", -12.0, 0.6)   # dveře
	if pet:
		pet.set_physics_process(true)
		pet.go_home()
	await get_tree().create_timer(0.4).timeout
	_finish()


func _fade_to(a: float) -> void:
	var tw := create_tween()
	tw.tween_property(_fade, "color:a", a, FADE)
	await tw.finished


func _finish() -> void:
	running = false
	if player:
		var ui := get_tree().get_first_node_in_group("ui_root")
		if ui == null or not ui.any_open():
			player.ui_open = false
	queue_free()
