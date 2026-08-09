extends SpringArm3D

# ─────────────────────────────────────────
#  fox_camera.gd
#  Responsabilité : rotation caméra, zoom, suivi automatique
#  Attaché au nœud CameraArm (SpringArm3D)
#
#  Comportement souris style MMO/RPG :
#  - Souris confinée dans la fenêtre
#  - Clic gauche ou droit enfoncé → tourne la caméra
#  - Molette → zoom / dézoom
#
#  FIX : le toggle souris sur Échap a été retiré.
#        C'est pause_menu.gd qui en est responsable.
# ─────────────────────────────────────────

@export_group("Caméra")
@export var sensitivity   : float = 0.003
@export var vertical_min  : float = -25.0
@export var vertical_max  : float = 55.0
@export var smooth        : float = 8.0
@export var follow_speed  : float = 3.0
@export var follow_delay  : float = 1.5

@export_group("Zoom")
@export var zoom_step : float = 0.5
@export var zoom_min  : float = 2.0
@export var zoom_max  : float = 10.0

@export var movement_path : NodePath
@onready var _movement : CharacterBody3D = get_node(movement_path)

# ─── État ───
var _yaw              : float = 0.0
var _pitch            : float = deg_to_rad(-15.0)
var _cam_input_timer  : float = 0.0
var _target_direction : Vector3 = Vector3.ZERO

# ─────────────────────────────────────────
func _ready() -> void:
	Input.set_mouse_mode(Input.MOUSE_MODE_CONFINED)
	get_viewport().grab_focus()
	if _movement and _movement.has_signal("moved"):
		_movement.moved.connect(_on_fox_moved)

func _input(event: InputEvent) -> void:
	# Rotation caméra — clic gauche ou droit enfoncé
	if event is InputEventMouseMotion:
		var rotating : bool = Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT) or \
							  Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
		if rotating:
			_yaw             -= event.relative.x * sensitivity
			_pitch           -= event.relative.y * sensitivity
			_pitch            = clamp(_pitch, deg_to_rad(vertical_min), deg_to_rad(vertical_max))
			_cam_input_timer  = follow_delay
			_movement.set_cam_yaw(_yaw)

	# Zoom / dézoom — molette souris
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			spring_length = clamp(spring_length - zoom_step, zoom_min, zoom_max)
		if event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			spring_length = clamp(spring_length + zoom_step, zoom_min, zoom_max)

	# NOTE : le toggle souris sur Échap a été retiré d'ici.
	# pause_menu.gd gère Input.MOUSE_MODE_VISIBLE / CONFINED à l'ouverture/fermeture du menu.

func _process(delta: float) -> void:
	_cam_input_timer -= delta

	# Suivi automatique derrière le renard si la souris est inactive
	if _target_direction.length() > 0.01 and _cam_input_timer <= 0.0:
		var target_angle : float = atan2(_target_direction.x, _target_direction.z) + PI
		_yaw = lerp_angle(_yaw, target_angle, follow_speed * delta)
		_movement.set_cam_yaw(_yaw)

	# Rotation fluide de la caméra
	rotation.y = lerp_angle(rotation.y, _yaw, smooth * delta)
	rotation.x = lerp(rotation.x, _pitch, smooth * delta)

# ─── Reçoit la direction depuis fox_movement ───
func _on_fox_moved(direction: Vector3, _speed: float, _is_running: bool) -> void:
	_target_direction = direction
