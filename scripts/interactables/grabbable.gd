extends Node3D

# ─────────────────────────────────────────
#  grabbable.gd
#  Responsabilité : rendre un objet saisissable par le renard
#
#  Hiérarchie attendue :
#    MonObjet [Node3D]          ← ce script
#    ├── MeshInstance3D
#    ├── StaticBody3D            ← collision physique au sol
#    │   └── CollisionShape3D
#    └── Interactable [Node3D]  ← interactable.gd
#        ├── DetectionArea [Area3D]
#        │   └── CollisionShape3D  (SphereShape3D)
#        └── IconPoint [Node3D]
#
#  Setup :
#  1. Ajouter ce script sur le Node3D racine de l'objet
#  2. Ajouter l'objet au groupe "grabbable" dans Godot
#  3. Connecter le signal "interacted" de l'Interactable enfant
#     → cette connexion est faite automatiquement dans _ready()
#
#  Flux :
#    Joueur appuie sur E
#    → fox_movement émet grabbed
#    → fox_animator joue "Grab"
#    → fox_interactor appelle trigger_interact() sur l'Interactable
#    → interactable émet interacted
#    → grabbable._on_interacted() appelle fox_animator.attach_object(self)
#    → fin de "Grab" → snap sur le dos
#    → joueur appuie sur E → fox_movement émet released
#    → fox_animator joue "Place" → libère devant le renard
# ─────────────────────────────────────────

@onready var _interactable : Node3D    = $Interactable
@onready var _collision    : Node3D    = get_node_or_null("StaticBody3D")

var _is_grabbed : bool = false

# ─────────────────────────────────────────
func _ready() -> void:
	add_to_group("grabbable")
	if not _interactable:
		push_error("grabbable.gd : nœud Interactable introuvable sur ", name)
		return
	_interactable.interacted.connect(_on_interacted)

func _on_interacted() -> void:
	if _is_grabbed:
		return
	# Cherche le fox dans le groupe player
	var fox : Node = get_tree().get_first_node_in_group("player")
	if not fox:
		return

	# Vérifie que le renard peut soulever maintenant
	# (pas déjà en train de porter, sauter, attaquer, etc.)
	if fox.has_method("can_grab") and not fox.can_grab():
		return

	# On cherche fox_animator dans la hiérarchie du fox
	var animator : Node = _find_animator(fox)
	if not animator or not animator.has_method("attach_object"):
		push_warning("grabbable : fox_animator introuvable ou sans méthode attach_object")
		return


	_is_grabbed = true

	# Désactive la collision au sol pendant le portage
	if _collision:
		_collision.process_mode = Node.PROCESS_MODE_DISABLED

	# Désactive la détection (! + surbrillance) pendant le portage :
	# l'Area3D devient invisible au renard, l'objet sort de sa liste.
	_interactable.show_icon = false
	if _interactable.has_method("set_detectable"):
		_interactable.set_detectable(false)
	else:
		_interactable.set_nearest(false)
		_interactable.set_in_range(false)

	# Prépare l'objet (caché jusqu'au snap) puis déclenche l'animation Grab.
	# L'ordre importe : attach_object AVANT trigger_grab pour que
	# _carried_object soit défini quand l'animation se termine.
	animator.attach_object(self)
	if fox.has_method("trigger_grab"):
		fox.trigger_grab()

func _find_animator(node: Node) -> Node:
	for child in node.get_children():
		if child.has_method("attach_object"):
			return child
		var found : Node = _find_animator(child)
		if found:
			return found
	return null

# ─── Appelé par fox_animator._release_object_to_ground() ─────
func on_released() -> void:
	## Réactive la collision et remet l'objet en état interactable
	_is_grabbed = false
	visible = true
	if _collision:
		_collision.process_mode = Node.PROCESS_MODE_INHERIT
	_interactable.show_icon = true
	# Réactive la détection : le renard pourra de nouveau le repérer.
	if _interactable.has_method("set_detectable"):
		_interactable.set_detectable(true)
