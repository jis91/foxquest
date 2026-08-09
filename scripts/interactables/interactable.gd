extends Node3D

# ─────────────────────────────────────────
#  interactable.gd
#  Responsabilité : effet visuel et déclenchement d'interaction
#  Attaché sur tout objet interactable
#
#  Hiérarchie attendue :
#    Interactable  [Node3D]  ← ce script
#    ├── MeshInstance3D
#    ├── DetectionArea  [Area3D]
#    │   └── CollisionShape3D  (SphereShape3D)
#    └── IconPoint  [Node3D]
#
#  Note : ce script est un Node3D pur, pas un StaticBody3D.
#         La collision physique (si nécessaire) appartient au parent
#         (ex: StaticBody3D ou CharacterBody3D de l'objet).
# ─────────────────────────────────────────

@export var interaction_label : String = "Interagir"
@export var mesh_path         : NodePath
@export var show_highlight    : bool = true
@export var show_icon         : bool = true

# ─── Signaux ───
signal interacted
signal became_nearest
signal lost_nearest

# ─── Nodes ───
@onready var icon_point : Node3D       = $IconPoint
@onready var mesh : MeshInstance3D     = _resolve_mesh()
@onready var _detection_area : Area3D  = get_node_or_null("DetectionArea")

# Trouve le MeshInstance3D : via mesh_path si fourni, sinon en cherchant
# d'abord à la racine, puis récursivement (utile pour les modèles importés
# où le maillage est imbriqué dans un sous-node).
func _resolve_mesh() -> MeshInstance3D:
	if mesh_path:
		var m : Node = get_node_or_null(mesh_path)
		if m is MeshInstance3D:
			return m
	var direct : Node = get_node_or_null("MeshInstance3D")
	if direct is MeshInstance3D:
		return direct
	return _find_mesh_recursive(self)

func _find_mesh_recursive(node: Node) -> MeshInstance3D:
	for child in node.get_children():
		if child is MeshInstance3D and child.mesh and child.mesh.get_surface_count() > 0:
			return child
		var found : MeshInstance3D = _find_mesh_recursive(child)
		if found:
			return found
	return null

# ─── État ───
var _is_nearest : bool  = false
var _in_range   : bool  = false
var _pulse_time : float = 0.0
var _base_color : Color
var _mat        : StandardMaterial3D
var _icon_label : Label3D

# Quand true, fox_interactor interagit avec cet objet MÊME si le renard
# porte déjà quelque chose (au lieu de poser l'objet porté).
# Activé par les objets type coffre qui se déverrouillent avec un objet porté.
var _accepts_carried : bool = false

func set_accepts_carried(value: bool) -> void:
	_accepts_carried = value

func accepts_carried() -> bool:
	return _accepts_carried

func set_detectable(value: bool) -> void:
	## Active/désactive la détection par le renard. Quand false, l'Area3D
	## n'est plus visible par celle du renard → l'objet sort de sa liste
	## et le "!" disparaît. Utilisé pendant le portage d'un grabbable.
	if _detection_area:
		_detection_area.monitorable = value
	if not value:
		# Coupe immédiatement le retour visuel (surbrillance + icône).
		set_in_range(false)
		set_nearest(false)

# ─────────────────────────────────────────
func _ready() -> void:
	_setup_material()
	_setup_icon()

func _setup_material() -> void:
	if not mesh or not show_highlight:
		return
	# Le mesh peut ne pas avoir de surface (MeshInstance3D vide, ou le
	# vrai maillage est sur un sous-node d'un modèle importé).
	if not mesh.mesh or mesh.mesh.get_surface_count() == 0:
		push_warning("interactable : '", mesh.name, "' n'a aucune surface, surbrillance désactivée")
		return
	var source_mat : Material = mesh.get_surface_override_material(0)
	if not source_mat:
		source_mat = mesh.get_active_material(0)
	if not source_mat:
		push_warning("interactable : aucun matériau trouvé sur ", mesh.name)
		return
	_mat = source_mat.duplicate() as StandardMaterial3D
	if not _mat:
		push_warning("interactable : le matériau n'est pas un StandardMaterial3D")
		return
	_mat.emission_enabled = true
	_mat.emission_energy_multiplier = 3.0
	_mat.emission = Color.BLACK
	mesh.set_surface_override_material(0, _mat)
	_base_color = _mat.albedo_color

func _setup_icon() -> void:
	if not show_icon:
		return
	_icon_label = Label3D.new()
	_icon_label.text = "!"
	_icon_label.font_size = 256
	_icon_label.modulate = Color(1.0, 0.85, 0.1)
	_icon_label.outline_modulate = Color(0.2, 0.1, 0.0)
	_icon_label.outline_size = 8
	_icon_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_icon_label.no_depth_test = true
	_icon_label.visible = false
	if icon_point:
		icon_point.add_child(_icon_label)
	else:
		add_child(_icon_label)
		_icon_label.position.y = 1.5

# ─────────────────────────────────────────
func _process(delta: float) -> void:
	if not _in_range or not _mat:
		return
	_pulse_time += delta * 2.5
	var pulse     : float = (sin(_pulse_time) + 1.0) / 2.0
	var intensity : float = 0.5 + pulse * 1.5 if not _is_nearest else 1.0 + pulse * 2.0
	_mat.emission = _base_color * intensity

	if _icon_label and _icon_label.visible:
		_icon_label.position.y = 1.5 + sin(_pulse_time * 1.2) * 0.08

# ─────────────────────────────────────────
# Appelé par fox_interactor
func set_in_range(value: bool) -> void:
	_in_range = value
	if not value:
		if _mat:
			_mat.emission = Color.BLACK
		if _icon_label:
			_icon_label.visible = false
		_pulse_time = 0.0

# Appelé par fox_interactor
func set_nearest(value: bool) -> void:
	_is_nearest = value
	if _icon_label:
		_icon_label.visible = value and _in_range
	if value:
		became_nearest.emit()
	else:
		lost_nearest.emit()

func trigger_interact() -> void:
	interacted.emit()
	_on_interact()

# À surcharger dans les scènes filles
func _on_interact() -> void:
	print("Interagir avec : ", name)

func is_in_range() -> bool:
	return _in_range
