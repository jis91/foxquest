class_name FoxAnimator
extends Node
# ═════════════════════════════════════════════════════════════════
#  fox_animator.gd  —  les animations du renard
#
#  RESPONSABILITÉ UNIQUE :
#    Choisir et jouer la bonne animation à chaque instant.
#
#  Ce script ne DÉCIDE rien sur le gameplay. Il observe :
#    - le cerveau (fox_state.gd)  → quelle action commence, la mort
#    - le corps (fox_movement.gd) → la vitesse, les sauts
#  et il prévient le cerveau quand l'animation d'une action est finie.
#
#  Trois familles d'animations, par ordre de priorité :
#    1. La mort      → « Death », puis plus rien
#    2. Les actions  → « Attack », « Eating »... (une à la fois)
#    3. Le saut      → « Jump_ToIdle » ou « Gallop_Jump »
#    4. Le reste du temps : la locomotion selon la vitesse
#       → « Idle », « Walk », « Gallop »
#       (ou « Carry_Idle », « Carry_Walk », « Carry_Gallop »
#        si le renard porte un objet et que ces animations existent)
#
#  À assigner dans l'inspecteur :
#    animation_player → l'AnimationPlayer du modèle (dans Fox2 :
#                       active « Enfants éditables » sur Fox2 pour le voir)
#    fox_body         → le nœud racine Fox
#    fox_state        → le nœud FoxState
# ═════════════════════════════════════════════════════════════════


# ─── Signal ──────────────────────────────────────────────────────

## Émis quand l'animation de mort est entièrement jouée.
## L'écran Game Over l'écoute pour lancer son fondu au noir.
signal death_animation_finished


# ─── Réglages (inspecteur) ───────────────────────────────────────

## L'AnimationPlayer du modèle 3D du renard.
@export var animation_player: AnimationPlayer

## Le corps du renard (nœud racine Fox, script fox_movement.gd).
## Sert à lire sa vitesse et à écouter ses sauts.
@export var fox_body: CharacterBody3D

## Le cerveau du renard (nœud FoxState).
@export var fox_state: FoxState

@export_group("Seuils de vitesse")
## Au-dessus de cette vitesse (m/s), le renard marche au lieu d'être immobile.
@export var walk_speed_threshold: float = 0.5
## Au-dessus de cette vitesse (m/s), le renard galope au lieu de marcher.
@export var run_speed_threshold: float = 5.5


# ─── Noms des animations ─────────────────────────────────────────
# Tous les noms sont regroupés ici : si tu renommes une animation
# dans Godot, c'est le seul endroit à modifier.

## Animations qui tournent en boucle. Toutes les autres se jouent une fois.
const LOOPING_CLIPS: Array[String] = [
	"Idle", "Walk", "Gallop",
	"Carry_Idle", "Carry_Walk", "Carry_Gallop",
]

## Animation jouée pour chaque action du cerveau.
const ACTION_CLIPS: Dictionary = {
	FoxState.Action.ATTACK: "Attack",
	FoxState.Action.EAT:    "Eating",
	FoxState.Action.GRAB:   "Attack",  # TODO : "Grab" quand l'animation existera
	FoxState.Action.PLACE:  "Attack",  # TODO : "Place" quand l'animation existera
}

const IDLE_CLIP: String = "Idle"
const WALK_CLIP: String = "Walk"
const RUN_CLIP: String = "Gallop"
const CARRY_PREFIX: String = "Carry_"
const JUMP_FROM_IDLE_CLIP: String = "Jump_ToIdle"
const JUMP_FROM_RUN_CLIP: String = "Gallop_Jump"
const DEATH_CLIP: String = "Death"

## Si une animation d'action manque, on simule sa durée avec un minuteur,
## pour que le renard ne reste jamais bloqué.
const MISSING_CLIP_DURATION: float = 0.4


# ─── État interne (uniquement visuel) ────────────────────────────

## L'action dont l'animation est en train d'être jouée.
## NONE = aucune animation d'action en cours.
var _action_being_animated: FoxState.Action = FoxState.Action.NONE

## Vrai pendant qu'une animation de saut est affichée (jusqu'à l'atterrissage).
var _is_showing_jump: bool = false


# ═════════════════════════════════════════════════════════════════
func _ready() -> void:
	if not animation_player or not fox_body or not fox_state:
		push_error("FoxAnimator : assigne 'animation_player', 'fox_body' et 'fox_state' dans l'inspecteur.")
		set_physics_process(false)
		return

	_configure_loop_modes()

	animation_player.animation_finished.connect(_on_clip_finished)
	fox_state.action_started.connect(_on_action_started)
	fox_state.died.connect(_on_fox_died)
	fox_body.jumped.connect(_on_fox_jumped)
	fox_body.landed.connect(_on_fox_landed)

	_play_clip(IDLE_CLIP)


## Règle une fois pour toutes quelles animations bouclent.
func _configure_loop_modes() -> void:
	for clip_name in animation_player.get_animation_list():
		var clip: Animation = animation_player.get_animation(clip_name)
		if clip_name in LOOPING_CLIPS:
			clip.loop_mode = Animation.LOOP_LINEAR
		else:
			clip.loop_mode = Animation.LOOP_NONE


# ─── Chaque image : la locomotion ────────────────────────────────

func _physics_process(_delta: float) -> void:
	if _can_show_locomotion():
		_show_locomotion()


## La locomotion ne s'affiche que si rien de plus prioritaire n'est en cours.
func _can_show_locomotion() -> bool:
	return not fox_state.is_dead() \
		and _action_being_animated == FoxState.Action.NONE \
		and not _is_showing_jump


## Choisit Idle / Walk / Gallop selon la vitesse horizontale du renard.
func _show_locomotion() -> void:
	var speed: float = _get_horizontal_speed()
	if speed > run_speed_threshold:
		_play_locomotion_clip(RUN_CLIP)
	elif speed > walk_speed_threshold:
		_play_locomotion_clip(WALK_CLIP)
	else:
		_play_locomotion_clip(IDLE_CLIP)


## Joue la version « Carry_ » si le renard porte un objet ET si elle existe.
## Sinon, joue la version normale.
func _play_locomotion_clip(base_clip: String) -> void:
	var carry_clip: String = CARRY_PREFIX + base_clip
	if fox_state.is_carrying() and animation_player.has_animation(carry_clip):
		_play_clip(carry_clip)
	else:
		_play_clip(base_clip)


## Vitesse au sol, sans tenir compte de la vitesse verticale (chute, saut).
func _get_horizontal_speed() -> float:
	return Vector2(fox_body.velocity.x, fox_body.velocity.z).length()


# ─── Les sauts ───────────────────────────────────────────────────

func _on_fox_jumped() -> void:
	_is_showing_jump = true
	if _get_horizontal_speed() > run_speed_threshold:
		_play_clip(JUMP_FROM_RUN_CLIP)
	else:
		_play_clip(JUMP_FROM_IDLE_CLIP)


func _on_fox_landed() -> void:
	# La locomotion reprend automatiquement à la prochaine image.
	_is_showing_jump = false


# ─── Les actions ─────────────────────────────────────────────────

## Le cerveau vient de lancer une action : on joue son animation.
func _on_action_started(action: FoxState.Action) -> void:
	_action_being_animated = action
	_is_showing_jump = false

	var clip_name: String = ACTION_CLIPS.get(action, "")
	if animation_player.has_animation(clip_name):
		# restart = true : rejoue l'animation depuis le début,
		# même si c'était déjà la dernière jouée (ex : deux morsures de suite).
		_play_clip(clip_name, true)
	else:
		push_warning("FoxAnimator : animation '%s' introuvable, durée simulée." % clip_name)
		get_tree().create_timer(MISSING_CLIP_DURATION).timeout.connect(
			_finish_action_animation.bind(action))


## Prévient le cerveau que l'animation de l'action est terminée.
func _finish_action_animation(action: FoxState.Action) -> void:
	# Sécurité : une autre action (ou la mort) a pu remplacer celle-ci entre-temps.
	if action != _action_being_animated:
		return
	_action_being_animated = FoxState.Action.NONE
	fox_state.on_action_animation_finished(action)


# ─── La mort ─────────────────────────────────────────────────────

func _on_fox_died() -> void:
	_action_being_animated = FoxState.Action.NONE
	_is_showing_jump = false
	if animation_player.has_animation(DEATH_CLIP):
		_play_clip(DEATH_CLIP, true)
	else:
		push_warning("FoxAnimator : animation '%s' introuvable." % DEATH_CLIP)
		get_tree().create_timer(MISSING_CLIP_DURATION).timeout.connect(
			death_animation_finished.emit)


# ─── Fin d'une animation ─────────────────────────────────────────

## Appelé par l'AnimationPlayer quand une animation non bouclée se termine.
func _on_clip_finished(clip_name: StringName) -> void:
	if clip_name == DEATH_CLIP:
		death_animation_finished.emit()
		return

	# Fin de l'animation de l'action en cours ?
	var is_action_clip: bool = _action_being_animated != FoxState.Action.NONE \
		and clip_name == ACTION_CLIPS.get(_action_being_animated, "")
	if is_action_clip:
		_finish_action_animation(_action_being_animated)

	# Les fins de saut ne demandent rien : l'animation reste sur sa dernière
	# image jusqu'à l'atterrissage (_on_fox_landed).


# ─── Outil ───────────────────────────────────────────────────────

## Joue une animation.
## Par défaut, ne fait rien si elle est déjà en cours (évite de la relancer
## à chaque image). Avec restart = true, la relance depuis le début.
func _play_clip(clip_name: String, restart: bool = false) -> void:
	if not animation_player.has_animation(clip_name):
		return
	if animation_player.current_animation == clip_name and not restart:
		return
	if restart:
		animation_player.stop()
	animation_player.play(clip_name)
