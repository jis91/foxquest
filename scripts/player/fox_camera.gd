class_name FoxCamera
extends SpringArm3D
# ═════════════════════════════════════════════════════════════════
#  fox_camera.gd  —  la caméra à la troisième personne
#
#  RESPONSABILITÉ UNIQUE :
#    Orienter et éloigner la caméra autour du renard.
#
#  Contrôles (style MMO / RPG) :
#    - Clic gauche ou droit maintenu + souris → tourne la caméra
#    - Molette                                → zoom avant / arrière
#    - Souris inactive quelques instants      → la caméra revient
#                                               doucement derrière le renard
#
#  Pourquoi un SpringArm3D :
#    C'est un « bras » invisible au bout duquel est fixée la caméra.
#    S'il rencontre un mur, il se raccourcit tout seul : la caméra
#    ne traverse jamais le décor.
#    - rotation du bras    → angle de vue
#    - spring_length       → distance de la caméra (le zoom)
#
#  Le mouvement du renard appelle get_target_yaw() pour savoir
#  ce que « avancer » veut dire (voir fox_movement.gd).
#
#  À assigner dans l'inspecteur :
#    fox_body → le nœud racine Fox (pour écouter son signal « moved »)
# ═════════════════════════════════════════════════════════════════


# ─── Réglages (inspecteur) ───────────────────────────────────────

## Le corps du renard : on écoute sa direction pour le suivi automatique.
@export var fox_body: CharacterBody3D

@export_group("Rotation")
## Sensibilité de la souris (radians par pixel déplacé).
@export var mouse_sensitivity: float = 0.003
## Angle vertical minimal et maximal, en degrés
## (négatif = caméra au-dessus, regarde vers le bas).
@export var min_pitch_degrees: float = -25.0
@export var max_pitch_degrees: float = 55.0
## Angle vertical au démarrage, en degrés.
@export var start_pitch_degrees: float = -15.0
## Douceur de la rotation : plus c'est haut, plus la caméra rattrape vite la souris.
@export var rotation_smoothing: float = 8.0

@export_group("Suivi automatique")
## Vitesse à laquelle la caméra revient derrière le renard.
@export var auto_follow_speed: float = 3.0
## Délai sans toucher à la souris avant le retour automatique, en secondes.
@export var auto_follow_delay: float = 1.5
## Force du suivi quand le renard revient vers la caméra en biais
## (0 = la caméra ne bouge pas, 1 = même force que vers l'avant).
## Voir _get_follow_strength() pour le détail.
@export_range(0.0, 1.0) var backward_follow_strength: float = 1.0
## Quand le renard revient vers la caméra avec un écart inférieur à cet
## angle par rapport à « tout droit », la caméra ne bouge pas du tout.
## Évite que la caméra dérive lentement quand on recule presque droit.
@export_range(0.0, 90.0) var backward_dead_zone_degrees: float = 25.0

@export_group("Zoom")
## Distance ajoutée ou retirée à chaque cran de molette, en mètres.
@export var zoom_step: float = 0.5
## Distance minimale et maximale de la caméra, en mètres.
@export var min_distance: float = 2.0
@export var max_distance: float = 10.0


# ─── État interne ────────────────────────────────────────────────

## Angles VISÉS. La rotation réelle les rattrape en douceur dans _process.
var _target_yaw: float = 0.0     # rotation horizontale (autour de l'axe vertical)
var _target_pitch: float = 0.0   # rotation verticale (regarder en haut / en bas)

## Temps restant avant que le suivi automatique ne reprenne.
var _time_before_auto_follow: float = 0.0

## Dernière direction de marche du renard (ZERO = il ne bouge pas).
var _fox_walk_direction: Vector3 = Vector3.ZERO


# ═════════════════════════════════════════════════════════════════
func _ready() -> void:
	_target_yaw = rotation.y
	_target_pitch = deg_to_rad(start_pitch_degrees)

	if fox_body:
		fox_body.moved.connect(_on_fox_moved)
	else:
		push_warning("fox_camera : 'fox_body' non assigné, pas de suivi automatique.")

	# La souris reste dans la fenêtre, pour pouvoir tourner la caméra
	# sans sortir de l'écran. (Le menu pause et l'écran Game Over
	# la libèrent quand ils s'affichent, puis la reconfinent.)
	Input.mouse_mode = Input.MOUSE_MODE_CONFINED


# ─── Souris ──────────────────────────────────────────────────────

## On utilise _input (et non _unhandled_input) pour recevoir les
## mouvements de souris même quand elle passe au-dessus de l'interface
## (barre de vie...). Pendant la pause, ce nœud est figé : il ne
## réagit donc pas aux clics dans les menus.
func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		_handle_mouse_motion(event)
	elif event is InputEventMouseButton and event.pressed:
		_handle_mouse_wheel(event)


## Tourne la caméra si un bouton de la souris est maintenu.
func _handle_mouse_motion(event: InputEventMouseMotion) -> void:
	var is_rotating: bool = Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) \
		or Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT)
	if not is_rotating:
		return
	_target_yaw -= event.relative.x * mouse_sensitivity
	_target_pitch -= event.relative.y * mouse_sensitivity
	_target_pitch = clampf(_target_pitch, deg_to_rad(min_pitch_degrees), deg_to_rad(max_pitch_degrees))
	# Le joueur contrôle la caméra : on repousse le suivi automatique.
	_time_before_auto_follow = auto_follow_delay


## Zoom avec la molette.
func _handle_mouse_wheel(event: InputEventMouseButton) -> void:
	if event.button_index == MOUSE_BUTTON_WHEEL_UP:
		spring_length = clampf(spring_length - zoom_step, min_distance, max_distance)
	elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
		spring_length = clampf(spring_length + zoom_step, min_distance, max_distance)


# ─── Chaque image ────────────────────────────────────────────────

func _process(delta: float) -> void:
	_time_before_auto_follow -= delta
	if _should_auto_follow():
		_turn_target_behind_fox(delta)
	_smoothly_rotate_toward_target(delta)


## Le suivi automatique ne s'active que si le renard bouge
## et que le joueur n'a pas touché la souris depuis un moment.
func _should_auto_follow() -> bool:
	return _fox_walk_direction != Vector3.ZERO and _time_before_auto_follow <= 0.0


## Fait glisser l'angle visé vers « derrière le renard ».
func _turn_target_behind_fox(delta: float) -> void:
	var speed: float = auto_follow_speed * _get_follow_strength()
	_target_yaw = lerp_angle(_target_yaw, _get_angle_behind_fox(), speed * delta)


## Force du suivi, entre 0 (aucun) et 1 (complet), selon la direction du renard.
##
##   Le renard s'éloigne de la caméra (avant, côtés) → 1, suivi complet.
##   Il revient vers la caméra en biais              → suivi partiel, d'autant
##                                                     plus fort que le biais est grand.
##   Il revient droit vers la caméra                 → 0, la caméra ne bouge pas.
##
## Pourquoi ne pas suivre quand il revient tout droit : les directions
## du renard sont relatives à la caméra. Si la caméra se replaçait derrière
## lui, « reculer » changerait de sens, le renard tournerait, la caméra le
## suivrait encore... et tout tournerait en rond.
func _get_follow_strength() -> float:
	# Écart entre la caméra actuelle et la position « derrière le renard » :
	# 0° = il s'éloigne tout droit, 180° = il revient droit vers la caméra.
	var angle_gap: float = absf(angle_difference(_target_yaw, _get_angle_behind_fox()))
	if angle_gap <= PI / 2.0:
		return 1.0
	# Zone morte : le renard revient presque droit vers la caméra.
	if angle_gap >= PI - deg_to_rad(backward_dead_zone_degrees):
		return 0.0
	# Entre les deux, sin() vaut 1 à 90° et diminue en approchant de 180° :
	# plus le renard revient droit vers la caméra, moins elle tourne.
	return sin(angle_gap) * backward_follow_strength


## L'angle horizontal qui place la caméra juste derrière le renard.
func _get_angle_behind_fox() -> float:
	# atan2 donne l'angle de la direction de marche.
	# + PI (un demi-tour) place la caméra DERRIÈRE le renard, pas devant.
	return atan2(_fox_walk_direction.x, _fox_walk_direction.z) + PI


## La rotation réelle rattrape l'angle visé, en douceur.
func _smoothly_rotate_toward_target(delta: float) -> void:
	rotation.y = lerp_angle(rotation.y, _target_yaw, rotation_smoothing * delta)
	rotation.x = lerpf(rotation.x, _target_pitch, rotation_smoothing * delta)


# ─── Lecture (utilisé par fox_movement.gd) ───────────────────────

## L'angle horizontal VISÉ par la caméra (pas la rotation lissée en cours).
## Le mouvement s'en sert comme référence : les directions restent stables
## même pendant que la caméra termine de tourner.
func get_target_yaw() -> float:
	return _target_yaw


# ─── Signal du renard ────────────────────────────────────────────

func _on_fox_moved(direction: Vector3, _speed: float, _is_running: bool) -> void:
	_fox_walk_direction = direction
