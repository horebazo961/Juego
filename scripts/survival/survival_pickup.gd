class_name SurvivalPickup
extends Area3D
## Objeto recogible del mundo de supervivencia (Etapa 16).
## Área de detección para el jugador (se registra en su SurvivalPlayerLink) y
## objeto recogible por los NPC desde el LootRegistry. No aplica efectos: entrega
## objetos al inventario del que lo recoge.

signal collected(pickup, actor_id)

var item_id := ""
var qty := 1
var origin := "mapa"
var available := true
var sector_id := ""
var _visual: Node3D
var _time := 0.0


func setup(id: String, amount: int = 1, source: String = "mapa", sector: String = "") -> void:
	item_id = id
	qty = amount
	origin = source
	sector_id = sector
	collision_layer = 0
	collision_mask = 1
	monitoring = true
	monitorable = false
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(2.0, 2.2, 2.0)
	cs.shape = box
	cs.position.y = 0.5
	add_child(cs)
	_build_visual()
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)


func _build_visual() -> void:
	_visual = Node3D.new()
	add_child(_visual)
	var item := SurvivalItemDB.get_item(item_id)
	var cat := int(item.get("cat", 0))
	var mat := StandardMaterial3D.new()
	mat.albedo_color = category_color(cat)
	mat.roughness = 0.55
	mat.metallic = 0.15
	var body := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.42, 0.28, 0.42)
	body.mesh = box
	body.material_override = mat
	_visual.add_child(body)
	# Franja blanca superior como distintivo.
	var stripe := MeshInstance3D.new()
	var sm := BoxMesh.new()
	sm.size = Vector3(0.30, 0.06, 0.44)
	stripe.mesh = sm
	var smat := StandardMaterial3D.new()
	smat.albedo_color = Color(0.95, 0.94, 0.88)
	stripe.material_override = smat
	stripe.position.y = 0.16
	_visual.add_child(stripe)
	var label := Label3D.new()
	label.text = "%s%s" % [SurvivalItemDB.display_name(item_id).to_upper(), (" x%d" % qty) if qty > 1 else ""]
	label.font_size = 24
	label.pixel_size = 0.0026
	label.position.y = 0.55
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.modulate = Color(1.0, 0.95, 0.8, 0.95)
	_visual.add_child(label)


static func category_color(cat: int) -> Color:
	match cat:
		SurvivalItemDB.Category.FOOD: return Color(0.78, 0.58, 0.22)
		SurvivalItemDB.Category.WATER: return Color(0.25, 0.5, 0.8)
		SurvivalItemDB.Category.MEDS: return Color(0.8, 0.25, 0.25)
		SurvivalItemDB.Category.MEDICAL: return Color(0.9, 0.7, 0.7)
		SurvivalItemDB.Category.WEAPON: return Color(0.32, 0.32, 0.36)
		SurvivalItemDB.Category.AMMO: return Color(0.62, 0.55, 0.3)
		SurvivalItemDB.Category.PROTECTION: return Color(0.4, 0.46, 0.36)
		SurvivalItemDB.Category.TOOLS: return Color(0.55, 0.55, 0.6)
		SurvivalItemDB.Category.CRAFTING: return Color(0.45, 0.4, 0.35)
		SurvivalItemDB.Category.ARTIFACTS: return Color(0.45, 0.55, 0.65)
		SurvivalItemDB.Category.SURVIVAL: return Color(0.35, 0.6, 0.35)
		_: return Color(0.75, 0.75, 0.7)


func get_display_name() -> String:
	return SurvivalItemDB.display_name(item_id)


func get_prompt() -> String:
	return "[E] RECOGER %s%s" % [get_display_name().to_upper(), (" x%d" % qty) if qty > 1 else ""]


func _on_body_entered(body: Node3D) -> void:
	if not available:
		return
	var link = body.get("survival_link")
	if link != null and link.has_method("register_pickup"):
		link.register_pickup(self)


func _on_body_exited(body: Node3D) -> void:
	var link = body.get("survival_link")
	if link != null and link.has_method("unregister_pickup"):
		link.unregister_pickup(self)


## Entrega el objeto a un inventario. Devuelve true si se recogió.
func collect_by(inv: InventoryComponent, actor_id: String) -> bool:
	if not available or inv == null:
		return false
	if inv.add(item_id, qty, origin) <= 0:
		return false
	available = false
	monitoring = false
	visible = false
	collected.emit(self, actor_id)
	queue_free()
	return true


func _process(delta: float) -> void:
	_time += delta
	if available and _visual:
		_visual.position.y = 0.25 + sin(_time * 2.0) * 0.05
		_visual.rotation.y += delta * 0.8
