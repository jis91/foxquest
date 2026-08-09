extends Node
class_name Health
# ─────────────────────────────────────────
#  health.gd
#  Responsabilité : gérer les points de vie d'une entité.
#                   Composant réutilisable (renard, ennemis, PNJ...).
#                   Aucune dépendance à l'UI : communique par signaux.
#
#  Usage :
#    1. Ajoute ce node comme enfant de l'entité (ex: Fox/Health)
#    2. Règle max_health dans l'inspecteur (pair recommandé : 1 cœur = 2 PV)
#    3. Connecte health_changed / died à ce qui doit réagir
#       (HealthBar, fox_movement.trigger_death, IA ennemie, etc.)
#
#  Convention cœurs : 1 cœur = 2 points de vie (plein / demi / vide).
#  max_health = 6 → 3 cœurs.
# ─────────────────────────────────────────

## Émis à chaque variation de vie. La HealthBar écoute ce signal.
signal health_changed(current: int, maximum: int)
## Émis quand la vie atteint 0.
signal died
## Émis quand l'entité est soignée (pour effets/sons éventuels).
signal healed(amount: int)
## Émis quand l'entité subit des dégâts (pour effets/sons éventuels).
signal damaged(amount: int)

@export var max_health : int = 6

var _current : int = 0

# ─────────────────────────────────────────
func _ready() -> void:
	_current = max_health
	# Émis différé pour laisser le temps à la HealthBar de se connecter.
	health_changed.emit.call_deferred(_current, max_health)

# ─── API publique ─────────────────────────
func take_damage(amount: int) -> void:
	if amount <= 0 or _current <= 0:
		return
	_current = max(_current - amount, 0)
	damaged.emit(amount)
	health_changed.emit(_current, max_health)
	if _current == 0:
		died.emit()

func heal(amount: int) -> void:
	if amount <= 0 or _current <= 0:
		return
	_current = min(_current + amount, max_health)
	healed.emit(amount)
	health_changed.emit(_current, max_health)

func set_max_health(value: int, refill: bool = true) -> void:
	## Change la vie max (ex: cœur bonus). refill=true remet à fond.
	max_health = max(value, 1)
	if refill:
		_current = max_health
	else:
		_current = min(_current, max_health)
	health_changed.emit(_current, max_health)

func revive(to_full: bool = true) -> void:
	_current = max_health if to_full else 1
	health_changed.emit(_current, max_health)

# ─── Lecture ──────────────────────────────
func get_current() -> int:
	return _current

func get_max() -> int:
	return max_health

func is_dead() -> bool:
	return _current <= 0

func get_ratio() -> float:
	return float(_current) / float(max_health) if max_health > 0 else 0.0
