extends CharacterBody3D
# ═════════════════════════════════════════════════════════════════
#  fox_movement.gd  —  le déplacement du renard
#
#  RESPONSABILITÉ UNIQUE :
#    Déplacer le corps du renard : marcher, courir, sauter, tomber,
#    et le tourner dans la direction où il avance.
#
#  Ce script ne DÉCIDE pas si le renard a le droit de bouger.
#  Il le demande au cerveau (fox_state.gd) à chaque image :
#    - renard libre          → il marche, court et saute normalement
#    - renard occupé ou mort → il ralentit jusqu'à l'arrêt, ne saute pas,
#                              mais continue de subir la gravité
#
#  Les directions sont relatives à la caméra : « avancer » veut dire
#  « aller dans la direction où regarde la caméra ».
#
#  À assigner dans l'inspecteur :
#    fox_state  → le nœud FoxState
#    camera_arm → le nœud CameraArm (SpringArm3D)
#
#  Nœud attendu en enfant direct : MeshPivot (le modèle 3D qui tourne).
# ═════════════════════════════════════════════════════════════════


# ─── Signaux ─────────────────────────────────────────────────────

## Émis à chaque image physique avec la direction voulue par le joueur
## (Vector3.ZERO s'il ne touche à rien). La caméra l'écoute pour se
## replacer automatiquement derrière le renard.
signal moved(direction: Vector3, speed: float, is_running: bool)

## Émis au moment où le renard quitte le sol en sautant.
signal jumped

## Émis au moment où le renard retouche le sol (après un saut ou une chute).
signal landed


# ─── Réglages (inspecteur) ───────────────────────────────────────

## Le cerveau du renard (nœud FoxState) : dit si le renard peut bouger.
@export var fox_state: FoxState

## La caméra : son orientation définit ce que « avancer » veut dire.
@export var camera_arm: FoxCamera

@export_group("Déplacement")
## Vitesse de marche, en mètres par seconde.
@export var walk_speed: float = 4.5
## Vitesse de course (touche « run » maintenue), en mètres par seconde.
@export var run_speed: float = 9.0
## Vitesse à laquelle le renard atteint sa vitesse cible.
@export var acceleration: float = 12.0
## Vitesse à laquelle le renard s'arrête quand on lâche les touches.
@export var deceleration: float = 18.0
## Vitesse à laquelle le modèle se tourne vers sa direction.
@export var turn_speed: float = 12.0
## En l'air, le contrôle est réduit à cette fraction de l'accélération.
@export_range(0.0, 1.0) var air_control: float = 0.6

@export_group("Saut")
## Hauteur d'un saut normal, en mètres.
@export var jump_height: float = 1.8
## Temps pour monter jusqu'en haut du saut, en secondes.
@export var jump_rise_time: float = 0.45
## Temps pour redescendre, en secondes (plus court = chute plus nerveuse).
@export var jump_fall_time: float = 0.30
## Multiplicateur de la vitesse de saut quand la touche « run » est maintenue.
@export var high_jump_multiplier: float = 1.6
## « Coyote time » : on peut encore sauter pendant ce délai
## après avoir quitté un rebord, en secondes.
@export var coyote_time: float = 0.12
## « Jump buffer » : un appui sur saut juste avant d'atterrir
## est mémorisé pendant ce délai, en secondes.
@export var jump_buffer_time: float = 0.12


# ─── Nœuds ───────────────────────────────────────────────────────

## Le modèle 3D, qu'on tourne vers la direction de déplacement.
@onready var _mesh_pivot: Node3D = $MeshPivot


# ─── Valeurs calculées au démarrage (voir _compute_jump_physics) ─

var _rising_gravity: float = 0.0
var _falling_gravity: float = 0.0
var _jump_velocity: float = 0.0


# ─── État interne du mouvement ───────────────────────────────────

## Temps restant pendant lequel un saut est encore autorisé (coyote time).
var _coyote_time_left: float = 0.0
## Temps restant pendant lequel un appui sur saut est mémorisé.
var _jump_buffer_left: float = 0.0
## Vrai entre le moment où le renard saute et celui où il retouche le sol.
## Empêche de sauter une deuxième fois pendant le coyote time.
var _has_jumped: bool = false
## Vrai si le renard touchait le sol à l'image précédente.
var _was_on_floor: bool = false


# ═════════════════════════════════════════════════════════════════
func _ready() -> void:
	if not fox_state:
		push_error("fox_movement : assigne 'fox_state' dans l'inspecteur.")
	if not camera_arm:
		push_warning("fox_movement : 'camera_arm' non assigné. Les directions ne suivront pas la caméra.")
	_compute_jump_physics()


## Calcule la gravité et la vitesse de saut à partir des réglages
## « hauteur » et « durées », plus intuitifs à régler que des forces.
## Formules du mouvement uniformément accéléré :
##   gravité = 2 × hauteur / temps²      vitesse initiale = gravité × temps
func _compute_jump_physics() -> void:
	_rising_gravity = (2.0 * jump_height) / (jump_rise_time * jump_rise_time)
	_falling_gravity = (2.0 * jump_height) / (jump_fall_time * jump_fall_time)
	_jump_velocity = _rising_gravity * jump_rise_time


# ─── Chaque image physique ───────────────────────────────────────

func _physics_process(delta: float) -> void:
	_update_floor_contact(delta)
	_update_jump_buffer(delta)
	_apply_gravity(delta)

	if fox_state and fox_state.can_move():
		_try_to_jump()
		_move_toward_input(delta)
	else:
		_slow_down_to_stop(delta)

	move_and_slide()


# ─── Contact avec le sol ─────────────────────────────────────────

## Met à jour le coyote time et détecte l'atterrissage.
func _update_floor_contact(delta: float) -> void:
	if is_on_floor():
		if not _was_on_floor:
			landed.emit()
		_coyote_time_left = coyote_time
		_has_jumped = false
		_was_on_floor = true
	else:
		_coyote_time_left -= delta
		_was_on_floor = false


## Mémorise un appui sur saut pendant un court instant.
func _update_jump_buffer(delta: float) -> void:
	if Input.is_action_just_pressed("jump"):
		_jump_buffer_left = jump_buffer_time
	else:
		_jump_buffer_left -= delta


# ─── Gravité ─────────────────────────────────────────────────────

func _apply_gravity(delta: float) -> void:
	if is_on_floor():
		# Une petite vitesse vers le bas garde le renard « collé » au sol,
		# pour que is_on_floor() reste vrai dans les descentes.
		velocity.y = -0.5
		return
	# Gravité plus forte en descente : le saut paraît plus nerveux.
	var gravity: float = _rising_gravity if velocity.y > 0.0 else _falling_gravity
	velocity.y -= gravity * delta


# ─── Saut ────────────────────────────────────────────────────────

func _try_to_jump() -> void:
	var jump_was_requested: bool = _jump_buffer_left > 0.0
	var is_allowed_to_jump: bool = _coyote_time_left > 0.0 and not _has_jumped
	if not (jump_was_requested and is_allowed_to_jump):
		return

	var is_high_jump: bool = Input.is_action_pressed("run")
	velocity.y = _jump_velocity * (high_jump_multiplier if is_high_jump else 1.0)

	_jump_buffer_left = 0.0
	_coyote_time_left = 0.0
	_has_jumped = true
	jumped.emit()


# ─── Déplacement horizontal ──────────────────────────────────────

## Renard libre : accélère vers la direction demandée par le joueur.
func _move_toward_input(delta: float) -> void:
	var is_running: bool = Input.is_action_pressed("run")
	var target_speed: float = run_speed if is_running else walk_speed
	var direction: Vector3 = _get_input_direction()

	if direction == Vector3.ZERO:
		_slow_down_to_stop(delta)
		return

	var current_acceleration: float = acceleration if is_on_floor() else acceleration * air_control
	velocity.x = move_toward(velocity.x, direction.x * target_speed, current_acceleration * delta)
	velocity.z = move_toward(velocity.z, direction.z * target_speed, current_acceleration * delta)

	_turn_model_toward(direction, delta)
	moved.emit(direction, _get_horizontal_speed(), is_running)


## Renard immobile, occupé ou mort : ralentit jusqu'à l'arrêt.
func _slow_down_to_stop(delta: float) -> void:
	velocity.x = move_toward(velocity.x, 0.0, deceleration * delta)
	velocity.z = move_toward(velocity.z, 0.0, deceleration * delta)
	moved.emit(Vector3.ZERO, _get_horizontal_speed(), false)


## Transforme les touches du joueur en direction dans le monde,
## en tenant compte de l'orientation horizontale de la caméra.
func _get_input_direction() -> Vector3:
	var input: Vector2 = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	# On utilise l'angle VISÉ par la caméra, pas sa rotation lissée :
	# pendant que la caméra finit de tourner, « reculer » doit rester
	# exactement opposé à la caméra, sinon le renard dévie et la caméra
	# se remet à le suivre.
	var camera_yaw: float = camera_arm.get_target_yaw() if camera_arm else 0.0
	var camera_rotation: Basis = Basis(Vector3.UP, camera_yaw)
	return (camera_rotation * Vector3(input.x, 0.0, input.y)).normalized()


## Tourne progressivement le modèle 3D vers la direction de déplacement.
func _turn_model_toward(direction: Vector3, delta: float) -> void:
	var target_angle: float = atan2(direction.x, direction.z)
	_mesh_pivot.rotation.y = lerp_angle(_mesh_pivot.rotation.y, target_angle, turn_speed * delta)


func _get_horizontal_speed() -> float:
	return Vector2(velocity.x, velocity.z).length()
