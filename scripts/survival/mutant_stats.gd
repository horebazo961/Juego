class_name MutantStats
extends RefCounted
## Estadísticas y clasificación de mutantes por EVENTOS ÚNICOS (Etapa 19).
##
## Cada mutante acumula sus eventos (mordidas, infecciones confirmadas,
## transformaciones, supervivientes convertidos y longitud de sus cadenas de
## contagio). Una transformación solo puntúa UNA vez por (cadena, víctima):
## una cadena que se ramifica no infla la puntuación repitiendo la misma
## conversión, y una víctima convertida no puntúa dos veces aunque la muerdan
## varios mutantes.
##
## No conoce la escena: se alimenta de los eventos del InfectionSystem.

const WEIGHTS: Dictionary = {
	"bite": 2.0,
	"infection": 10.0,
	"transformation": 25.0,
	"conversion": 15.0,
	"chain": 5.0,
}

## mutant_id -> {bites, infections, transformations, conversions, chains, score}
var per_mutant: Dictionary = {}
## "chain|victim" -> mutant_id que la convirtió (evento único).
var _conversions: Dictionary = {}


func _record_of(mutant_id: String) -> Dictionary:
	if not per_mutant.has(mutant_id):
		per_mutant[mutant_id] = {
			"bites": 0, "infections": 0, "transformations": 0,
			"conversions": 0, "chains": {}, "score": 0.0,
		}
	return per_mutant[mutant_id]


func record_bite(mutant_id: String) -> void:
	var rec := _record_of(mutant_id)
	rec.bites = int(rec.bites) + 1
	rec.score = float(rec.score) + float(WEIGHTS.bite)


func record_infection(mutant_id: String, victim_id: String) -> void:
	var rec := _record_of(mutant_id)
	rec.infections = int(rec.infections) + 1
	rec.score = float(rec.score) + float(WEIGHTS.infection)
	# La cadena se identifica por el origen del contagio.
	var chain := "cadena:%s" % mutant_id
	if not (rec.chains as Dictionary).has(chain):
		rec.chains[chain] = 0
	rec.chains[chain] = int(rec.chains[chain]) + 1


## Transformación provocada por `mutant_id` sobre `victim_id` en `chain`.
## Devuelve true si se contabilizó (primera vez para esa cadena y víctima).
func record_transformation(mutant_id: String, victim_id: String, chain: String) -> bool:
	var key := "%s|%s" % [chain, victim_id]
	if _conversions.has(key):
		return false
	_conversions[key] = mutant_id
	var rec := _record_of(mutant_id)
	rec.transformations = int(rec.transformations) + 1
	rec.conversions = int(rec.conversions) + 1
	rec.score = float(rec.score) + float(WEIGHTS.transformation) + float(WEIGHTS.conversion)
	rec.chains[chain] = int((rec.chains as Dictionary).get(chain, 0)) + 1
	# Primera conversión de una cadena: bono por abrirla.
	if int(rec.chains[chain]) == 1:
		rec.score = float(rec.score) + float(WEIGHTS.chain)
	return true


func already_counted(chain: String, victim_id: String) -> bool:
	return _conversions.has("%s|%s" % [chain, victim_id])


func score_for(mutant_id: String) -> float:
	return float(_record_of(mutant_id).score)


func summary_for(mutant_id: String) -> Dictionary:
	return (_record_of(mutant_id) as Dictionary).duplicate(true)


## Tabla de clasificación: mayor puntuación primero; empate → más conversiones.
func leaderboard() -> Array:
	var rows: Array = []
	for mutant_id in per_mutant.keys():
		var rec: Dictionary = per_mutant[mutant_id]
		rows.append({
			"mutant": mutant_id, "score": float(rec.score),
			"bites": int(rec.bites), "infections": int(rec.infections),
			"transformations": int(rec.transformations),
			"conversions": int(rec.conversions),
			"chains": (rec.chains as Dictionary).size(),
		})
	rows.sort_custom(func(a, b):
		if is_equal_approx(float(a.score), float(b.score)):
			return int(a.conversions) > int(b.conversions)
		return float(a.score) > float(b.score))
	for i in range(rows.size()):
		rows[i]["position"] = i + 1
	return rows


func to_state() -> Dictionary:
	return {"per_mutant": per_mutant.duplicate(true), "conversions": _conversions.duplicate()}


func from_state(state: Dictionary) -> void:
	per_mutant = (state.get("per_mutant", {}) as Dictionary).duplicate(true)
	_conversions = (state.get("conversions", {}) as Dictionary).duplicate()
