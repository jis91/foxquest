extends Node

# ─────────────────────────────────────────
#  fox_interactor.gd
#  Responsabilité : détecter les interactables via leurs Area3D,
#                   gérer le nearest, déclencher l'interaction
#  Attaché à FoxInteractor (Node) enfant de Fox
#
#  Fonctionnement :
#  - Fox entre dans l'Area3D d'un interactable → ajout à la liste
#  - Fox sort → retrait de la liste
#  - Le plus proche reçoit set_nearest(true) et affiche le "!"
#  - F ou clic gauche → trigger_interact() sur le nearest
# ─────────────────────────────────────────

# ─── Signaux ───
signal nearest_changed(interactable)

# ─── Nodes ───
@export var detection_area_path : NodePath
@onready var _area : Area3D = get_node(detection_area_path)

# ─── État ───
var _interactables_in_range : Array[Node3D] = []
var _nearest : Node3D = null

# ─────────────────────────────────────────
func _ready() -> void:
	if not _area:
		push_error("fox_interactor : detection_area_path non assigné")
		return
	# On écoute les Area3D des interactables qui entrent dans notre zone
	_area.area_entered.connect(_on_area_entered)
	_area.area_exited.connect(_on_area_exited)

func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("interact"):
		return

	# Priorité 1 : si le renard porte un objet, F le pose.
	var fox : Node = get_tree().get_first_node_in_group("player")
	if fox and fox.has_method("is_carrying") and fox.is_carrying():
		# Exception : si l'objet le plus proche accepte d'être déverrouillé
		# par l'objet porté (ex: coffre + clé), on interagit AVEC lui
		# plutôt que de poser. Le coffre gère lui-même la consommation.
		if _nearest and _nearest.has_method("accepts_carried") and _nearest.accepts_carried():
			_nearest.trigger_interact()
			get_viewport().set_input_as_handled()
			return
		# Sinon comportement normal : F pose l'objet porté.
		if fox.has_method("trigger_place"):
			fox.trigger_place()
			get_viewport().set_input_as_handled()
		return

	# Priorité 2 : sinon, interagir avec l'objet le plus proche.
	if _nearest:
		_nearest.trigger_interact()
		get_viewport().set_input_as_handled()

# ─────────────────────────────────────────
func _physics_process(_delta: float) -> void:
	_update_nearest()

func _update_nearest() -> void:
	# Nettoie les instances invalides
	_interactables_in_range = _interactables_in_range.filter(
		func(i): return is_instance_valid(i)
	)

	if _interactables_in_range.is_empty():
		_set_nearest(null)
		return

	var fox_pos  : Vector3 = get_parent().global_position
	var closest  : Node3D  = null
	var min_dist : float   = INF

	for interactable in _interactables_in_range:
		var dist : float = fox_pos.distance_to(interactable.global_position)
		if dist < min_dist:
			min_dist = dist
			closest  = interactable

	_set_nearest(closest)

func _set_nearest(interactable: Node3D) -> void:
	if _nearest == interactable:
		return
	if _nearest and _nearest.has_method("set_nearest"):
		_nearest.set_nearest(false)
	_nearest = interactable
	if _nearest and _nearest.has_method("set_nearest"):
		_nearest.set_nearest(true)
	nearest_changed.emit(_nearest)

# ─────────────────────────────────────────
func _on_area_entered(area: Area3D) -> void:
	var parent := area.get_parent()
	if not parent or not parent.has_method("trigger_interact"):
		return
	if _interactables_in_range.has(parent):
		return
	_interactables_in_range.append(parent)
	if parent.has_method("set_in_range"):
		parent.set_in_range(true)

func _on_area_exited(area: Area3D) -> void:
	var parent := area.get_parent()
	if not parent:
		return
	_interactables_in_range.erase(parent)
	if parent.has_method("set_in_range"):
		parent.set_in_range(false)
	if parent.has_method("set_nearest"):
		parent.set_nearest(false)
