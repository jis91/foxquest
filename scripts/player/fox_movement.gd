extends CharacterBody3D

# ─────────────────────────────────────────
#  fox_movement.gd
#  Responsabilité : mouvement, saut, gravité, actions
#  Émet des signaux pour la caméra et l'animateur
# ─────────────────────────────────────────

@export_group("Mouvement")
@export var walk_speed     : float = 4.5
@export var run_speed      : float = 9.0
@export var acceleration   : float = 12.0
@export var deceleration   : float = 18.0
@export var rotation_speed : float = 12.0

@export_group("Saut")
@export var jump_height      : float = 1.8
@export var jump_time_up     : float = 0.45
@export var jump_time_down   : float = 0.30
@export var coyote_time      : float = 0.12
@export var jump_buffer_time : float = 0.12

# ─── Signaux ───
signal moved(direction: Vector3, speed: float, is_running: bool)
signal jumped
signal landed
signal attacked
signal grabbed        # déclenché par grabbable (F sur objet au sol) → soulever
signal released       # déclenché par F quand on porte un objet → poser
signal ate
signal died
signal death_finished   # émis quand l'animation de mort est complètement jouée

# ─── Nodes ───
@onready var mesh_pivot : Node3D = $MeshPivot

## Composant Health du renard (optionnel : laisse vide pour auto-détection).
@export var health_path : NodePath

# ─── Physique ───
var gravity_up    : float
var gravity_down  : float
var jump_velocity : float

# ─── État ───
var _cam_yaw        : float = 0.0
var _coyote_timer   : float = 0.0
var _jump_buffer    : float = 0.0
var _is_jumping     : bool  = false
var _was_on_floor   : bool  = false
var _is_dead        : bool  = false
var _is_busy        : bool  = false
var _is_carrying    : bool  = false  # true quand un objet est sur le dos

# ─────────────────────────────────────────
func _ready() -> void:
	_compute_jump_physics()
	_connect_health()

func _connect_health() -> void:
	## Relie la mort du composant Health à trigger_death().
	var health : Node = null
	if not health_path.is_empty():
		health = get_node_or_null(health_path)
	if not health:
		health = _find_health(self)
	if health and health.has_signal("died"):
		health.died.connect(trigger_death)

func _find_health(node: Node) -> Node:
	for child in node.get_children():
		if child.has_signal("health_changed"):
			return child
		var found : Node = _find_health(child)
		if found:
			return found
	return null

func _compute_jump_physics() -> void:
	gravity_up    = (2.0 * jump_height) / (jump_time_up * jump_time_up)
	gravity_down  = (2.0 * jump_height) / (jump_time_down * jump_time_down)
	jump_velocity = gravity_up * jump_time_up

func _physics_process(delta: float) -> void:
	if _is_dead:
		return
	_update_timers(delta)
	_apply_gravity(delta)
	_handle_jump()
	_handle_movement(delta)
	_handle_actions()
	move_and_slide()

# ─────────────────────────────────────────
func _update_timers(delta: float) -> void:
	if is_on_floor():
		if not _was_on_floor:
			landed.emit()
		_coyote_timer = coyote_time
		_was_on_floor = true
		_is_jumping   = false
	else:
		_coyote_timer -= delta
		_was_on_floor  = false

	if Input.is_action_just_pressed("jump"):
		_jump_buffer = jump_buffer_time
	else:
		_jump_buffer -= delta

func _apply_gravity(delta: float) -> void:
	if is_on_floor():
		velocity.y = -0.5
		return
	var g : float = gravity_up if velocity.y > 0.0 else gravity_down
	velocity.y -= g * delta

func _handle_jump() -> void:
	var can_jump : bool = (_coyote_timer > 0.0) and not _is_jumping
	if _jump_buffer > 0.0 and can_jump:
		var is_high_jump : bool = Input.is_action_pressed("run")
		velocity.y    = jump_velocity * (1.6 if is_high_jump else 1.0)
		_jump_buffer  = 0.0
		_coyote_timer = 0.0
		_is_jumping   = true
		jumped.emit()

func _handle_movement(delta: float) -> void:
	if _is_busy:
		velocity.x = move_toward(velocity.x, 0, deceleration * delta)
		velocity.z = move_toward(velocity.z, 0, deceleration * delta)
		moved.emit(Vector3.ZERO, 0.0, false)
		return

	var is_running   : bool  = Input.is_action_pressed("run")
	var target_speed : float = run_speed if is_running else walk_speed

	var input_dir : Vector2 = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var cam_basis : Basis   = Basis(Vector3.UP, _cam_yaw)
	var direction : Vector3 = (cam_basis * Vector3(input_dir.x, 0, input_dir.y)).normalized()

	if direction.length() > 0.01:
		var accel : float = acceleration if is_on_floor() else acceleration * 0.6
		velocity.x = move_toward(velocity.x, direction.x * target_speed, accel * delta)
		velocity.z = move_toward(velocity.z, direction.z * target_speed, accel * delta)

		var target_angle : float = atan2(direction.x, direction.z)
		mesh_pivot.rotation.y = lerp_angle(mesh_pivot.rotation.y, target_angle, rotation_speed * delta)

		moved.emit(direction, Vector2(velocity.x, velocity.z).length(), is_running)
	else:
		velocity.x = move_toward(velocity.x, 0, deceleration * delta)
		velocity.z = move_toward(velocity.z, 0, deceleration * delta)
		moved.emit(Vector3.ZERO, 0.0, false)

func _handle_actions() -> void:
	if _is_busy or _is_jumping:
		return
	if Input.is_action_just_pressed("attack"):
		_is_busy = true
		attacked.emit()
	# Saisir/manger ne passent PLUS par l'input direct :
	# c'est l'interaction (F sur l'objet) qui les déclenche, via
	# trigger_grab() / trigger_eat() appelés par les interactables.

# ─── API publique ─────────────────────────
func set_action_finished() -> void:
	## Appelé par fox_animator quand une animation d'action est terminée
	_is_busy = false

func set_carrying(value: bool) -> void:
	## Appelé par fox_animator pour synchroniser l'état de portage
	_is_carrying = value

func trigger_death() -> void:
	## Appelé par le système de santé/combat
	if _is_dead:
		return
	_is_dead  = true
	_is_busy  = true
	velocity  = Vector3.ZERO
	died.emit()

func notify_death_finished() -> void:
	## Appelé par fox_animator quand l'animation de mort est terminée.
	## Relaie pour l'UI (écran Game Over).
	death_finished.emit()

func trigger_eat() -> void:
	if _is_busy or _is_jumping or _is_dead:
		return
	_is_busy = true
	ate.emit()

func trigger_grab() -> void:
	## Appelé par grabbable quand le renard interagit (F) avec un objet au sol.
	## Ne fait rien si on porte déjà quelque chose, si occupé ou en l'air.
	if _is_busy or _is_jumping or _is_dead or _is_carrying:
		return
	_is_busy = true
	grabbed.emit()

func trigger_place() -> void:
	## Appelé par fox_interactor quand F est pressé et qu'un objet est porté.
	if _is_busy or _is_jumping or _is_dead or not _is_carrying:
		return
	_is_busy = true
	released.emit()

func is_carrying() -> bool:
	return _is_carrying

func can_grab() -> bool:
	## Vrai si le renard peut soulever un objet maintenant.
	return not _is_busy and not _is_jumping and not _is_dead and not _is_carrying

func set_cam_yaw(yaw: float) -> void:
	_cam_yaw = yaw
