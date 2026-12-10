class_name ViewmodelOverlay
extends CanvasLayer
## Ruka a nástroje v ruce (HeldItems) se kreslí zvlášť, navrch scény – jako zbraně
## v moderních střílečkách. Vlastní kamera v SubViewportu vidí jen vrstvu VIEWMODEL,
## má vlastní hloubkový buffer, takže nástroj nikdy neprojde zdí, plotem ani oknem.
## Hlavní kamera tuhle vrstvu nevidí. Kamera překryvu sdílí svět (světla, stíny,
## oblohu na okolní světlo), jen pozadí je průhledné.

const VIEWMODEL := 1 << 18

var player: Node3D
var cam: Camera3D
var vp: SubViewport
var _rect: TextureRect
var _env_t := 99.0
var _light_t := 99.0


func _init(p: Node3D) -> void:
	player = p
	layer = -1
	process_priority = 100
	name = "ViewmodelOverlay"


func _ready() -> void:
	vp = SubViewport.new()
	vp.transparent_bg = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.audio_listener_enable_3d = false
	add_child(vp)
	cam = Camera3D.new()
	cam.cull_mask = VIEWMODEL
	cam.near = 0.02
	cam.far = 6.0
	cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	vp.add_child(cam)
	cam.current = true
	_rect = TextureRect.new()
	_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rect.texture = vp.get_texture()
	_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_rect.stretch_mode = TextureRect.STRETCH_SCALE
	add_child(_rect)
	var main_cam := _main_cam()
	if main_cam:
		main_cam.cull_mask &= ~VIEWMODEL


func _main_cam() -> Camera3D:
	return player.get("camera") as Camera3D


## Všem vizuálům pod node (i nově vzniklým hadrům, kapkám) dá vrstvu VIEWMODEL.
static func tag(n: Node) -> void:
	if n is VisualInstance3D:
		(n as VisualInstance3D).layers = VIEWMODEL
	for ch in n.get_children():
		tag(ch)


func _process(delta: float) -> void:
	var main_cam := _main_cam()
	var root_vp := get_viewport()
	# překryv jen když se díváme hráčovou kamerou (ne fotorežim, jízda autobusem, testovací kamera)
	var on := main_cam != null and root_vp.get_camera_3d() == main_cam
	_rect.visible = on
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS if on else SubViewport.UPDATE_DISABLED
	if not on:
		return
	var held := player.get("held") as Node
	if held:
		tag(held)
	var sz := root_vp.get_visible_rect().size
	var want := Vector2i(maxi(int(sz.x), 2), maxi(int(sz.y), 2))
	if vp.size != want:
		vp.size = want
	vp.msaa_3d = root_vp.msaa_3d
	vp.scaling_3d_scale = root_vp.scaling_3d_scale
	cam.global_transform = main_cam.global_transform
	cam.fov = main_cam.fov
	_env_t += delta
	if _env_t > 0.5:
		_env_t = 0.0
		_sync_env()
	_light_t += delta
	if _light_t > 4.0:
		_light_t = 0.0
		_sync_lights()


## Kamera vidí jen světla na svých vrstvách: slunce a lampy dostanou i vrstvu
## VIEWMODEL, ať ruku svítí stejně jako svět (geometrii to nepřidá).
func _sync_lights() -> void:
	for l in get_tree().root.find_children("*", "Light3D", true, false):
		(l as Light3D).layers |= VIEWMODEL


## Stejné okolní světlo a tónování jako svět, ale bez oblohy, mlhy a dodatečných efektů.
func _sync_env() -> void:
	var src: Environment = null
	var w := get_viewport().world_3d
	if w:
		src = w.environment
	if src == null:
		var found := get_tree().root.find_children("*", "WorldEnvironment", true, false)
		if not found.is_empty():
			src = (found[0] as WorldEnvironment).environment
	if src == null:
		return
	var e := src.duplicate() as Environment
	e.background_mode = Environment.BG_CLEAR_COLOR
	e.fog_enabled = false
	e.volumetric_fog_enabled = false
	e.glow_enabled = false
	e.ssao_enabled = false
	e.ssil_enabled = false
	e.ssr_enabled = false
	e.sdfgi_enabled = false
	cam.environment = e
