extends Node3D
# ─────────────────────────────────────────
#  champignon.gd
#  Responsabilité : interactable consommable vénéneux (inflige des dégâts).
#
#  Hiérarchie attendue :
#    Champignon [Node3D]       ← ce script
#    ├── Mesh0 [Node3D]        ← Bolet.glb
#    ├── Mesh1 [Node3D]        ← Mushnub.glb
#    ├── Mesh2 [Node3D]        ← Mushroom.glb
#    ├── Mesh3 [Node3D]        ← Shroooms.glb
#    └── Interactable [Node3D] ← interactable.gd
#        ├── DetectionArea [Area3D]
#        │   └── CollisionShape3D
#        └── IconPoint [Node3D]
#
#  damage_amount est en POINTS DE VIE (1 PV = un demi-cœur).
#  Règle-le par champignon dans l'inspecteur.
# ─────────────────────────────────────────

## Index du mesh à afficher (0 = Bolet, 1 = Mushnub, 2 = Mushroom, 3 = Shroooms)
@export var mushroom_index : int = 0

## Dégâts infligés au renard (en points ; 2 = un cœur plein).
@export var damage_amount : int = 1

## Durée de l'animation Eating du renard (à ajuster selon ton AnimationPlayer)
@export var eat_anim_duration : float = 2.5

@onready var _meshes : Array[Node3D] = [
	$Mesh0,
	$Mesh1,
	$Mesh2,
	$Mesh3,
]
@onready var _interactable : Node3D = $Interactable

# ─────────────────────────────────────────
func _ready() -> void:
	_show_mesh(mushroom_index)
	_interactable.interacted.connect(_on_interacted)

func _show_mesh(index: int) -> void:
	for i in _meshes.size():
		_meshes[i].visible = i == index

# ─────────────────────────────────────────
func _on_interacted() -> void:
	_interactable.show_icon = false
	_interactable.set_nearest(false)
	_interactable.set_in_range(false)

	var fox : Node = get_tree().get_first_node_in_group("player")
	if fox and fox.has_method("trigger_eat"):
		fox.trigger_eat()

	await get_tree().create_timer(eat_anim_duration).timeout

	# Protection : on vérifie que fox est toujours valide après l'attente
	if is_instance_valid(fox):
		apply_effect(fox)
	queue_free()

# ─────────────────────────────────────────
## Inflige les dégâts au renard via son composant Health.
func apply_effect(fox: Node) -> void:
	var health : Node = _find_health(fox)
	if health and health.has_method("take_damage"):
		health.take_damage(damage_amount)

# Trouve le composant Health (node avec signal health_changed) dans le renard.
func _find_health(node: Node) -> Node:
	for child in node.get_children():
		if child.has_signal("health_changed"):
			return child
		var found : Node = _find_health(child)
		if found:
			return found
	return null
