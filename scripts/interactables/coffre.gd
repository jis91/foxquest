extends Node3D
# ═════════════════════════════════════════════════════════════════
#  coffre.gd  —  un coffre verrouillé qui s'ouvre avec une clé
#
#  RESPONSABILITÉ UNIQUE :
#    Décider, quand le joueur appuie sur F, si le coffre s'ouvre
#    ou s'il refuse.
#
#  Déroulement :
#    F devant le coffre
#    ├── le renard porte une clé → la clé est consommée,
#    │                             le coffre joue « Open » et reste ouvert
#    └── sinon                   → le coffre « refuse » :
#                                  animation « Locked » si elle existe,
#                                  sinon il tremble quelques instants
#
#  Pour que F déclenche le coffre même quand le renard porte la clé
#  (au lieu de la poser), le coffre active « accepts_carried »
#  sur son Interactable.
#
#  Hiérarchie attendue :
#    Coffre [Node3D ou StaticBody3D]   ← ce script
#    ├── (modèle, collision)
#    ├── AnimationPlayer               ← « Open » (et « Locked », optionnelle)
#    └── Interactable                  ← interactable.gd
# ═════════════════════════════════════════════════════════════════


# ─── Réglages (inspecteur) ───────────────────────────────────────

@export_group("Tremblement (coffre verrouillé)")
## Amplitude du tremblement, en mètres.
@export var shake_strength: float = 0.06
## Durée totale du tremblement, en secondes.
@export var shake_duration: float = 0.35
## Nombre d'allers-retours du tremblement.
@export var shake_steps: int = 6


# ─── Noms des animations ─────────────────────────────────────────

const OPEN_ANIMATION: String = "Open"
const LOCKED_ANIMATION: String = "Locked"


# ─── Nœuds ───────────────────────────────────────────────────────

@onready var _animation_player: AnimationPlayer = get_node_or_null("AnimationPlayer")
@onready var _interactable: Interactable = get_node_or_null("Interactable")


# ─── État interne ────────────────────────────────────────────────

var _is_open: bool = false
var _is_shaking: bool = false
## Position de repos, pour revenir exactement au même endroit après le tremblement.
var _rest_position: Vector3


# ═════════════════════════════════════════════════════════════════
func _ready() -> void:
	_rest_position = position
	if not _interactable:
		push_error("%s : enfant 'Interactable' introuvable." % name)
		return
	_interactable.set_accepts_carried(true)
	_interactable.interacted.connect(_on_interacted)


# ─── F devant le coffre ──────────────────────────────────────────

func _on_interacted(fox_state: FoxState) -> void:
	if _is_open or _is_shaking:
		return
	if fox_state.get_carried_object() is ChestKey:
		_open(fox_state)
	else:
		_refuse()


# ─── Ouverture ───────────────────────────────────────────────────

func _open(fox_state: FoxState) -> void:
	_is_open = true
	fox_state.consume_carried_object()  # la clé disparaît
	_interactable.set_enabled(false)    # un coffre ouvert n'est plus interactable
	if _animation_player and _animation_player.has_animation(OPEN_ANIMATION):
		_animation_player.play(OPEN_ANIMATION)


# ─── Refus (pas de clé) ──────────────────────────────────────────

func _refuse() -> void:
	if _animation_player and _animation_player.has_animation(LOCKED_ANIMATION):
		_animation_player.play(LOCKED_ANIMATION)
	else:
		_shake()


## Fait trembler le coffre de gauche à droite, puis le remet en place.
func _shake() -> void:
	_is_shaking = true
	var step_duration: float = shake_duration / float(shake_steps + 1)
	var tween: Tween = create_tween()
	for step in shake_steps:
		# Une fois à droite, une fois à gauche...
		var side: float = 1.0 if step % 2 == 0 else -1.0
		var offset: Vector3 = Vector3(shake_strength * side, 0.0, 0.0)
		tween.tween_property(self, "position", _rest_position + offset, step_duration)
	tween.tween_property(self, "position", _rest_position, step_duration)
	tween.finished.connect(func() -> void: _is_shaking = false)
