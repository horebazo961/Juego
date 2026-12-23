class_name SquadCoordinator
extends Node
## Coordinación de escuadrón enemigo (Etapa 12).
## - Comparte el contacto (posición aproximada del jugador) entre los miembros.
## - Reparte funciones (suprimir / flanquear / avanzar) de forma rotatoria para
##   que no todos hagan lo mismo a la vez.
## - Difunde los disparos oídos y la caída de un compañero.
## No mueve a nadie: solo comparte información.

signal contact_reported(position: Vector3)
signal member_lost(member)

const CONTACT_MEMORY := 6.0
const ROLES: Array = ["suppress", "flank", "advance"]

var members: Array = []
var contact_position := Vector3.ZERO
var has_contact := false
var contact_time := 0.0
var _role_cycle := 0


func register(member: Node) -> void:
	if not members.has(member):
		members.append(member)


func unregister(member: Node) -> void:
	members.erase(member)


func member_count() -> int:
	return members.size()


## Un miembro ha visto al jugador: todos reciben la posición aproximada
## (incluido el que la vio, para que su memoria quede consistente).
func report_contact(pos: Vector3, _spotter: Node = null) -> void:
	contact_position = pos
	has_contact = true
	contact_time = CONTACT_MEMORY
	contact_reported.emit(pos)
	for m in members:
		if not is_instance_valid(m):
			continue
		if m.has_method("share_contact"):
			m.share_contact(pos + Vector3(randf_range(-2.0, 2.0), 0, randf_range(-2.0, 2.0)))


## Disparos oídos: los miembros cercanos investigan el origen.
func report_gunshot(pos: Vector3) -> void:
	for m in members:
		if is_instance_valid(m) and m.has_method("hear_gunshot"):
			m.hear_gunshot(pos)


## Un compañero ha caído: los demás investigan la zona (y no lo olvidan al instante).
func on_member_lost(member: Node) -> void:
	var pos := contact_position
	if is_instance_valid(member):
		pos = (member as Node3D).global_position
	member_lost.emit(member)
	unregister(member)
	for m in members:
		if is_instance_valid(m) and m.has_method("investigate_position"):
			m.investigate_position(pos)


## Siguiente función táctica del reparto rotatorio.
func request_role() -> String:
	var role := String(ROLES[_role_cycle % ROLES.size()])
	_role_cycle += 1
	return role


func _process(delta: float) -> void:
	if not has_contact:
		return
	contact_time -= delta
	if contact_time <= 0.0:
		has_contact = false
