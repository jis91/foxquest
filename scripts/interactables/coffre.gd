extends Node3D
# ─────────────────────────────────────────
#  coffre.gd
#  Responsabilité : coffre verrouillé qui s'ouvre seulement si le
#                   renard PORTE une clé (objet du groupe "key").
#                   La clé est consommée à l'ouverture.
#
#  Hiérarchie attendue :
#    Coffre [Node3D]            ← ce script
#    ├── MeshInstance3D / modèle
#    ├── AnimationPlayer        ← animations "Open" (et idéalement "Locked")
#    └── Interactable [Node3D]  ← interactable.gd
#        ├── DetectionArea [Area3D]
#        │   └── CollisionShape3D
#        └── IconPoint [Node3D]
#
#  Flux :
#    Renard porte une clé → F sur le coffre
#    → fox_interactor voit accepts_carried() → trigger_interact()
#    → _on_interacted() : la clé est-elle portée ?
#        oui  → consomme la clé + joue "Open"
#        non  → joue le retour "verrouillé" (secoue), reste fermé
# ─────────────────────────────────────────

## Décalage horizontal de la secousse quand le coffre est verrouillé
@export var shake_strength : float = 0.06
## Durée totale de la secousse en secondes
@export var shake_duration : float = 0.35

@onready var _anim         : AnimationPlayer = $AnimationPlayer
@onready var _interactable : Node3D          = $Interactable

var _is_open    : bool = false
var _base_pos   : Vector3
var _is_shaking : bool = false

# ─────────────────────────────────────────
func _ready() -> void:
	_base_pos = position
	_interactable.interacted.connect(_on_interacted)
	# Active la prise en charge "interagir même en portant un objet"
	# pour que F déclenche l'ouverture (clé) au lieu de poser la clé.
	if _interactable.has_method("set_accepts_carried"):
		_interactable.set_accepts_carried(true)

# ─────────────────────────────────────────
func _on_interacted() -> void:
	if _is_open or _is_shaking:
		return

	var fox : Node = get_tree().get_first_node_in_group("player")
	if not fox:
		return

	var key : Node3D = _get_carried_key(fox)
	if key:
		_open_with_key(fox)
	else:
		_play_locked_feedback()

# ─── Récupère l'objet porté SI c'est une clé ───
func _get_carried_key(fox: Node) -> Node3D:
	var animator : Node = _find_animator(fox)
	if not animator or not animator.has_method("get_carried_object"):
		return null
	var carried : Node3D = animator.get_carried_object()
	if carried and carried.is_in_group("key"):
		return carried
	return null

func _find_animator(node: Node) -> Node:
	for child in node.get_children():
		if child.has_method("get_carried_object"):
			return child
		var found : Node = _find_animator(child)
		if found:
			return found
	return null

# ─── Ouverture : consomme la clé + anime ───
func _open_with_key(fox: Node) -> void:
	_is_open = true

	var animator : Node = _find_animator(fox)
	if animator and animator.has_method("consume_carried_object"):
		animator.consume_carried_object()

	if _anim and _anim.has_animation("Open"):
		_anim.play("Open")

	_interactable.show_icon = false
	_interactable.set_nearest(false)
	_interactable.set_in_range(false)
	if _interactable.has_method("set_accepts_carried"):
		_interactable.set_accepts_carried(false)

# ─── Refus : petite secousse (et son si dispo) ───
func _play_locked_feedback() -> void:
	# Si une animation "Locked" existe dans l'AnimationPlayer, on la
	# privilégie ; sinon on fait une secousse procédurale via un Tween.
	if _anim and _anim.has_animation("Locked"):
		_anim.play("Locked")
		return

	_is_shaking = true
	var tween : Tween = create_tween()
	var steps : int   = 6
	for i in steps:
		var dir    : float   = 1.0 if i % 2 == 0 else -1.0
		var offset : Vector3 = Vector3(shake_strength * dir, 0.0, 0.0)
		tween.tween_property(self, "position", _base_pos + offset,
			shake_duration / float(steps))
	tween.tween_property(self, "position", _base_pos, shake_duration / float(steps))
	tween.finished.connect(func() -> void: _is_shaking = false)
