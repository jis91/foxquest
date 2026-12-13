class_name FoxState
extends Node
# ═════════════════════════════════════════════════════════════════
#  fox_state.gd  —  le « cerveau » du renard
#
#  RESPONSABILITÉ UNIQUE :
#    Savoir ce que le renard est en train de faire, et décider
#    s'il a le droit de commencer une nouvelle action.
#
#  C'est la SEULE source de vérité pour :
#    - l'action en cours (mordre, manger, soulever, poser)
#    - le fait que le renard soit mort
#
#  Ce script NE fait PAS :
#    - déplacer le renard        → fox_movement.gd
#    - jouer les animations      → fox_animator.gd
#    - porter les objets         → fox_carrier.gd
#
#  Déroulement d'une action (exemple : manger un fruit) :
#    1. Le fruit appelle   fox_state.try_eat()
#    2. Le cerveau vérifie que le renard est libre et au sol.
#       Si oui : il mémorise l'action et émet « action_started ».
#       Il renvoie true au fruit (false si l'action est refusée).
#    3. L'animateur entend « action_started » et joue l'animation.
#    4. À la fin de l'animation, l'animateur appelle
#          fox_state.on_action_animation_finished(action)
#    5. Le cerveau termine l'action (et, pour soulever/poser,
#       demande au porteur de déplacer l'objet), puis émet
#       « action_finished ». Le renard est de nouveau libre.
#
#  À assigner dans l'inspecteur :
#    carrier → le nœud FoxCarrier
#    health  → le nœud Health du renard
#
#  Ce nœud doit être un enfant direct du renard (CharacterBody3D).
# ═════════════════════════════════════════════════════════════════


# ─── Liste des actions possibles ─────────────────────────────────

## Une seule action peut être en cours à la fois.
## NONE = le renard est libre (il peut marcher, sauter, agir).
enum Action { NONE, ATTACK, EAT, GRAB, PLACE }


# ─── Signaux ─────────────────────────────────────────────────────

## Une action vient de commencer. L'animateur joue l'animation qui correspond.
signal action_started(action: Action)

## Une action vient de se terminer. Le renard est de nouveau libre.
## Exemple : un fruit peut attendre ce signal pour appliquer son effet.
signal action_finished(action: Action)

## Le renard vient de mourir. Le mouvement s'arrête,
## l'animateur joue l'animation de mort.
signal died


# ─── Réglages (inspecteur) ───────────────────────────────────────

## Le porteur d'objets du renard (nœud FoxCarrier).
@export var carrier: FoxCarrier

## Les points de vie du renard (nœud Health).
@export var health: Health


# ─── État interne ────────────────────────────────────────────────

## L'action en cours. Action.NONE = le renard est libre.
var _current_action: Action = Action.NONE

## Vrai une fois que le renard est mort. Ne revient jamais à false
## (on recharge la scène pour recommencer).
var _is_dead: bool = false

## Le corps physique du renard (le parent de ce nœud).
## Sert uniquement à savoir s'il touche le sol.
@onready var _fox_body: CharacterBody3D = get_parent() as CharacterBody3D


# ═════════════════════════════════════════════════════════════════
func _ready() -> void:
	if not _fox_body:
		push_error("FoxState : ce nœud doit être un enfant direct du renard (CharacterBody3D).")
	if not carrier:
		push_warning("FoxState : 'carrier' non assigné. Soulever et poser ne fonctionneront pas.")
	if health:
		# Quand la vie tombe à zéro, le cerveau déclare le renard mort.
		health.died.connect(_on_health_died)
	else:
		push_warning("FoxState : 'health' non assigné. Le renard ne pourra pas mourir.")


# ─── Questions (lecture seule) ───────────────────────────────────

## Vrai si le renard peut se déplacer et sauter :
## il est vivant et ne fait aucune action.
func can_move() -> bool:
	return not _is_dead and _current_action == Action.NONE


## Vrai si le renard peut commencer une action :
## il peut bouger ET il a les pattes au sol.
func can_start_action() -> bool:
	return can_move() and _fox_body.is_on_floor()


## Vrai si le renard peut soulever un objet :
## il peut agir ET il ne porte rien.
func can_grab() -> bool:
	return can_start_action() and not is_carrying()


## Vrai si le renard porte (ou est en train de soulever) un objet.
func is_carrying() -> bool:
	return carrier != null and carrier.is_carrying()


## Renvoie l'objet porté, ou null.
func get_carried_object() -> Node3D:
	return carrier.get_held_object() if carrier else null


## L'action en cours (Action.NONE si le renard est libre).
func get_current_action() -> Action:
	return _current_action


## Vrai si le renard est mort.
func is_dead() -> bool:
	return _is_dead


# ─── Demandes d'action ───────────────────────────────────────────
# Chaque fonction renvoie true si l'action a bien démarré,
# false si elle a été refusée (renard occupé, en l'air, mort...).
# L'appelant DOIT tenir compte de cette réponse : par exemple,
# un fruit ne doit pas soigner le renard si try_eat() renvoie false.

## Mordre.
func try_attack() -> bool:
	if not can_start_action():
		return false
	_start_action(Action.ATTACK)
	return true


## Manger.
func try_eat() -> bool:
	if not can_start_action():
		return false
	_start_action(Action.EAT)
	return true


## Soulever un objet et le mettre sur le dos.
## L'objet est caché pendant l'animation, puis apparaît sur le dos à la fin.
func try_grab(object_to_grab: Node3D) -> bool:
	if not can_grab() or not carrier:
		return false
	carrier.start_holding(object_to_grab)
	_start_action(Action.GRAB)
	return true


## Reposer l'objet porté devant le renard.
## L'objet est reposé à la fin de l'animation.
func try_place() -> bool:
	if not can_start_action() or not is_carrying():
		return false
	_start_action(Action.PLACE)
	return true


## Détruire l'objet porté sans animation (ex : clé utilisée sur un coffre).
func consume_carried_object() -> void:
	if carrier:
		carrier.consume_held_object()


# ─── Fin d'une action ────────────────────────────────────────────

## Appelé par l'animateur quand l'animation d'une action est terminée.
## Le cerveau termine l'action et libère le renard.
func on_action_animation_finished(action: Action) -> void:
	# Sécurité : on ignore une fin d'animation qui ne correspond pas
	# à l'action en cours (par exemple si le renard est mort entre-temps).
	if action != _current_action:
		return

	# Conséquences propres à certaines actions.
	match action:
		Action.GRAB:
			carrier.attach_to_back()
		Action.PLACE:
			carrier.drop_in_front()

	_current_action = Action.NONE
	action_finished.emit(action)


# ─── Fonctions internes ──────────────────────────────────────────

## Mémorise l'action et prévient les autres scripts qu'elle commence.
func _start_action(action: Action) -> void:
	_current_action = action
	action_started.emit(action)


## Appelé quand la vie du renard tombe à zéro.
func _on_health_died() -> void:
	if _is_dead:
		return
	_is_dead = true

	# Si le renard portait quelque chose, on le repose au sol,
	# pour que l'objet ne reste pas caché ou collé à un renard mort.
	if is_carrying():
		carrier.drop_in_front()

	# L'action en cours est abandonnée.
	_current_action = Action.NONE
	died.emit()
