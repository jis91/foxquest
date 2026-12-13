class_name FoxInteractor
extends Node
# ═════════════════════════════════════════════════════════════════
#  fox_interactor.gd  —  les interactions du renard avec le monde
#
#  RESPONSABILITÉ UNIQUE :
#    Savoir quels objets interactables sont à portée du renard,
#    désigner le plus proche, et réagir à la touche « interact » (F).
#
#  Comment un objet est détecté :
#    Le renard possède une Area3D (« DetectionArea »). Chaque objet
#    interactable possède aussi une Area3D (sa propre « DetectionArea »),
#    enfant d'un nœud « Interactable » (script interactable.gd).
#    Quand les deux zones se chevauchent, l'objet est « à portée ».
#
#  Ce que fait la touche F :
#    - Le renard porte un objet :
#        · si l'objet le plus proche accepte l'objet porté
#          (ex : un coffre avec une clé) → on interagit avec lui
#        · sinon → le renard pose l'objet qu'il porte
#    - Le renard ne porte rien :
#        → on interagit avec l'objet le plus proche
#
#  À assigner dans l'inspecteur :
#    detection_area → l'Area3D « DetectionArea » du renard
#    fox_state      → le nœud FoxState
# ═════════════════════════════════════════════════════════════════


# ─── Réglages (inspecteur) ───────────────────────────────────────

## La zone de détection du renard (son Area3D « DetectionArea »).
@export var detection_area: Area3D

## Le cerveau du renard (nœud FoxState).
@export var fox_state: FoxState


# ─── État interne ────────────────────────────────────────────────

## Tous les interactables actuellement à portée.
## Chaque élément est un nœud « Interactable » (script interactable.gd).
var _interactables_in_range: Array[Node3D] = []

## L'interactable le plus proche, ou null s'il n'y en a aucun.
## C'est lui qui affiche le « ! » et qui réagit à la touche F.
var _nearest_interactable: Node3D = null


# ═════════════════════════════════════════════════════════════════
func _ready() -> void:
	if not detection_area or not fox_state:
		push_error("FoxInteractor : assigne 'detection_area' et 'fox_state' dans l'inspecteur.")
		set_physics_process(false)
		set_process_unhandled_input(false)
		return
	# area_entered / area_exited : une autre Area3D entre ou sort de notre zone.
	detection_area.area_entered.connect(_on_area_entered)
	detection_area.area_exited.connect(_on_area_exited)


# ─── Entrée et sortie de portée ──────────────────────────────────

func _on_area_entered(area: Area3D) -> void:
	# La zone détectée est la « DetectionArea » d'un objet.
	# Son parent est le nœud « Interactable » qui porte le script.
	var interactable: Node3D = area.get_parent() as Node3D
	if not _is_interactable(interactable):
		return
	if interactable in _interactables_in_range:
		return
	_interactables_in_range.append(interactable)
	interactable.set_in_range(true)


func _on_area_exited(area: Area3D) -> void:
	var interactable: Node3D = area.get_parent() as Node3D
	if not interactable in _interactables_in_range:
		return
	_interactables_in_range.erase(interactable)
	interactable.set_in_range(false)
	if interactable == _nearest_interactable:
		_change_nearest(null)


## Vrai si le nœud porte le script interactable.gd (class_name Interactable).
func _is_interactable(node: Node) -> bool:
	return node is Interactable


# ─── Chaque image : qui est le plus proche ? ─────────────────────

func _physics_process(_delta: float) -> void:
	_forget_destroyed_interactables()
	_change_nearest(_find_closest_interactable())


## Retire de la liste les objets détruits (ex : un fruit mangé).
func _forget_destroyed_interactables() -> void:
	# On parcourt la liste à l'envers pour pouvoir supprimer sans sauter d'élément.
	for index in range(_interactables_in_range.size() - 1, -1, -1):
		if not is_instance_valid(_interactables_in_range[index]):
			_interactables_in_range.remove_at(index)
	if _nearest_interactable and not is_instance_valid(_nearest_interactable):
		_nearest_interactable = null


## Renvoie l'interactable le plus proche du renard, ou null.
func _find_closest_interactable() -> Node3D:
	var fox_position: Vector3 = (get_parent() as Node3D).global_position
	var closest: Node3D = null
	var closest_distance: float = INF
	for interactable in _interactables_in_range:
		var distance: float = fox_position.distance_to(interactable.global_position)
		if distance < closest_distance:
			closest_distance = distance
			closest = interactable
	return closest


## Change l'objet le plus proche et prévient l'ancien et le nouveau
## (pour qu'ils affichent ou cachent leur « ! »).
func _change_nearest(new_nearest: Node3D) -> void:
	if new_nearest == _nearest_interactable:
		return
	if _nearest_interactable:
		_nearest_interactable.set_nearest(false)
	_nearest_interactable = new_nearest
	if _nearest_interactable:
		_nearest_interactable.set_nearest(true)


# ─── La touche F ─────────────────────────────────────────────────

func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("interact"):
		return

	var input_was_used: bool = false
	if fox_state.is_carrying():
		input_was_used = _interact_while_carrying()
	else:
		input_was_used = _interact_with_nearest()

	if input_was_used:
		get_viewport().set_input_as_handled()


## Le renard porte un objet : utiliser l'objet porté, ou le poser.
func _interact_while_carrying() -> bool:
	var nearest_accepts_carried_object: bool = _nearest_interactable != null \
		and _nearest_interactable.accepts_carried()
	if nearest_accepts_carried_object:
		_nearest_interactable.trigger_interact(fox_state)
		return true
	return fox_state.try_place()


## Le renard ne porte rien : interagir avec l'objet le plus proche.
func _interact_with_nearest() -> bool:
	if not _nearest_interactable:
		return false
	# On transmet le cerveau du renard : l'objet saura à qui s'adresser,
	# sans avoir à chercher le renard dans toute la scène.
	_nearest_interactable.trigger_interact(fox_state)
	return true
