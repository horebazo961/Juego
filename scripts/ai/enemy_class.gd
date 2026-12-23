class_name EnemyClass
extends Resource
## Perfil de una clase de soldado enemigo (Etapa 12).
## Es un Resource con campos exportados: las clases se definen con DATOS, no con
## grandes bloques de condiciones repartidos por enemy.gd. El catálogo de abajo
## es la configuración por defecto de las cinco clases del juego.

@export var id := "rifleman"
@export var display_name := "Rifleman"
@export var health := 100
@export var speed := 2.4
## Distancia a la que prefiere combatir: se acerca si está más lejos y se separa si está más cerca.
@export var preferred_range := 8.0
@export var min_range := 2.5
@export var accuracy := 0.62
@export var fire_interval := 2.2
@export var damage := 8
@export var fov_deg := 140.0
@export var sight_range := 25.0
## Armas que lleva (en orden de preferencia para larga distancia).
@export var weapons: Array = ["rifle", "pistol"]

const CATALOG: Dictionary = {
	"rifleman": {
		"name": "Rifleman", "health": 100, "speed": 2.4, "preferred_range": 8.0, "min_range": 2.5,
		"accuracy": 0.62, "fire_interval": 2.2, "damage": 8, "fov_deg": 140.0, "sight_range": 25.0,
		"weapons": ["rifle", "pistol"],
	},
	"assault": {
		"name": "Assault", "health": 90, "speed": 3.3, "preferred_range": 5.0, "min_range": 1.8,
		"accuracy": 0.55, "fire_interval": 0.9, "damage": 5, "fov_deg": 150.0, "sight_range": 22.0,
		"weapons": ["smg", "pistol"],
	},
	"machine_gunner": {
		"name": "Machine Gunner", "health": 130, "speed": 1.9, "preferred_range": 16.0, "min_range": 5.0,
		"accuracy": 0.50, "fire_interval": 0.55, "damage": 6, "fov_deg": 130.0, "sight_range": 30.0,
		"weapons": ["mg", "pistol"],
	},
	"marksman": {
		"name": "Marksman", "health": 80, "speed": 2.2, "preferred_range": 30.0, "min_range": 8.0,
		"accuracy": 0.80, "fire_interval": 2.8, "damage": 18, "fov_deg": 120.0, "sight_range": 38.0,
		"weapons": ["sniper", "pistol"],
	},
	"grenadier": {
		"name": "Grenadier", "health": 100, "speed": 2.5, "preferred_range": 12.0, "min_range": 4.0,
		"accuracy": 0.55, "fire_interval": 2.4, "damage": 7, "fov_deg": 140.0, "sight_range": 26.0,
		"weapons": ["rifle", "pistol"],
	},
}


## Crea el perfil de una clase. Si el id no existe usa rifleman (nunca falla).
static func get_profile(class_id: String) -> EnemyClass:
	var data: Dictionary = CATALOG.get(class_id, CATALOG["rifleman"])
	var p := EnemyClass.new()
	p.id = class_id if CATALOG.has(class_id) else "rifleman"
	p.display_name = String(data.name)
	p.health = int(data.health)
	p.speed = float(data.speed)
	p.preferred_range = float(data.preferred_range)
	p.min_range = float(data.min_range)
	p.accuracy = float(data.accuracy)
	p.fire_interval = float(data.fire_interval)
	p.damage = int(data.damage)
	p.fov_deg = float(data.fov_deg)
	p.sight_range = float(data.sight_range)
	p.weapons = (data.weapons as Array).duplicate()
	return p


static func ids() -> Array:
	return CATALOG.keys()


static func has_class(class_id: String) -> bool:
	return CATALOG.has(class_id)
