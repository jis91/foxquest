extends Node3D
# ─────────────────────────────────────────
#  flower.gd
#  Responsabilité : antidote au poison du champignon jaune
#
#  Hiérarchie attendue :
#    Flower [Node3D]           ← ce script
#    ├── Mesh [Node3D]         ← Flower.glb
#    └── Interactable [Node3D] ← interactable.gd
#        ├── DetectionArea [Area3D]
#        │   └── CollisionShape3D
#        └── IconPoint [Node3D]
# ─────────────────────────────────────────

@export var eat_anim_duration : float = 2.5

@onready var _interactable : Node3D = $Interactable

# ─────────────────────────────────────────
func _ready() -> void:
	_interactable.interacted.connect(_on_interacted)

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
		cure_poison(fox)
	queue_free()

# ─────────────────────────────────────────
## Stub — à brancher sur le système de statut quand il existera
func cure_poison(fox: Node) -> void:
	pass
	# Exemple futur :
	# fox.status.remove("poison")
