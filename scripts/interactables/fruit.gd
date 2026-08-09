extends Node3D
# ─────────────────────────────────────────
#  fruit.gd
#  Responsabilité : interactable consommable qui soigne le renard.
#
#  Manger le fruit (F) :
#    1. soigne le renard de heal_amount (via son composant Health)
#    2. joue l'animation "manger" (trigger_eat)
#    3. le fruit disparaît après un court délai
#
#  heal_amount est en POINTS DE VIE (1 PV = un demi-cœur).
#  Règle-le par fruit dans l'inspecteur : une pomme +2, une baie +1, etc.
# ─────────────────────────────────────────

## Quantité de vie rendue (en points ; 2 = un cœur plein).
@export var heal_amount : int = 2

## Durée de l'animation Eating du renard (à ajuster selon ton AnimationPlayer)
@export var eat_anim_duration : float = 2.5

@onready var _interactable : Node3D = $Interactable

func _ready() -> void:
	if not _interactable:
		push_error("fruit.gd : Interactable introuvable")
		return
	_interactable.interacted.connect(_on_interacted)

func _on_interacted() -> void:
	var fox : CharacterBody3D = get_tree().get_first_node_in_group("player")
	if not fox or not fox.has_method("trigger_eat"):
		return

	# Soigne le renard si un composant Health est présent.
	var health : Node = _find_health(fox)
	if health and health.has_method("heal"):
		health.heal(heal_amount)

	_interactable.show_icon = false
	_interactable.set_nearest(false)
	_interactable.set_in_range(false)
	fox.trigger_eat()
	await get_tree().create_timer(eat_anim_duration).timeout
	queue_free()

# Trouve le composant Health (node avec signal health_changed) dans le renard.
func _find_health(node: Node) -> Node:
	for child in node.get_children():
		if child.has_signal("health_changed"):
			return child
		var found : Node = _find_health(child)
		if found:
			return found
	return null
