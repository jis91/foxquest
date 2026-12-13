class_name InteractionFeedback
extends Node3D
# ═════════════════════════════════════════════════════════════════
#  interaction_feedback.gd  —  montrer au joueur qu'un objet est utilisable
#
#  RESPONSABILITÉ UNIQUE :
#    L'affichage d'un interactable :
#      - le renard est à portée    → l'objet brille doucement (pulsation)
#      - l'objet est le plus proche → il brille plus fort
#                                     + un « ! » flotte au-dessus (optionnel)
#
#  Ce script ne fait qu'ÉCOUTER le nœud Interactable parent
#  (signaux in_range_changed et nearest_changed). Il ne décide rien.
#
#  Hiérarchie attendue :
#    Interactable [Node3D]                  ← interactable.gd
#    └── InteractionFeedback [Node3D]       ← ce script
#
#  IMPORTANT : la POSITION de ce nœud est l'endroit où le « ! » apparaît.
#  Place-le au-dessus de l'objet dans la vue 3D.
#  (Il remplace l'ancien nœud « IconPoint ».)
#
#  Meshes qui brillent :
#    - Soit tu les assignes dans « Highlighted Meshes » (inspecteur).
#    - Soit tu laisses la liste vide : le script trouve alors
#      automatiquement TOUS les MeshInstance3D de l'objet.
#      (Pratique pour les modèles .glb où le mesh est caché à l'intérieur.)
# ═════════════════════════════════════════════════════════════════


# ─── Réglages (inspecteur) ───────────────────────────────────────

## Afficher le « ! » quand l'objet est le plus proche.
@export var show_exclamation_mark: bool = true

## Les meshes à faire briller. Vide = recherche automatique dans l'objet.
@export var highlighted_meshes: Array[MeshInstance3D] = []

@export_group("Pulsation")
## Puissance générale de la lumière émise (multiplie toutes les valeurs ci-dessous).
@export var glow_energy: float = 3.0
## Vitesse de la pulsation lumineuse.
@export var pulse_speed: float = 2.5
## Luminosité minimale et maximale quand le renard est simplement à portée.
@export var in_range_glow_min: float = 0.5
@export var in_range_glow_max: float = 2.0
## Luminosité minimale et maximale quand l'objet est le plus proche.
@export var nearest_glow_min: float = 1.0
@export var nearest_glow_max: float = 3.0

@export_group("Point d'exclamation")
## Taille du texte du « ! ».
@export var mark_font_size: int = 256
## Amplitude du flottement vertical du « ! », en mètres.
@export var mark_bob_height: float = 0.08


# ─── État interne ────────────────────────────────────────────────

## Copies des matériaux des meshes, modifiables sans toucher aux originaux.
## (Sans copie, faire briller une pomme ferait briller TOUTES les pommes.)
var _glowing_materials: Array[BaseMaterial3D] = []

var _exclamation_mark: Label3D = null
var _is_in_range: bool = false
var _is_nearest: bool = false
## Temps écoulé depuis le début de la pulsation, sert au calcul du sinus.
var _pulse_time: float = 0.0


# ═════════════════════════════════════════════════════════════════
func _ready() -> void:
	var interactable: Interactable = get_parent() as Interactable
	if not interactable:
		push_error("InteractionFeedback : le parent doit être un nœud Interactable.")
		return
	interactable.in_range_changed.connect(_on_in_range_changed)
	interactable.nearest_changed.connect(_on_nearest_changed)

	_prepare_glowing_materials()
	if show_exclamation_mark:
		_create_exclamation_mark()

	# Rien à animer tant que le renard n'est pas à portée.
	set_process(false)


# ─── Préparation ─────────────────────────────────────────────────

## Copie les matériaux des meshes et active leur émission de lumière.
func _prepare_glowing_materials() -> void:
	# duplicate() : on travaille sur une copie de la liste, pour ne pas
	# modifier le réglage de l'inspecteur.
	var meshes: Array[MeshInstance3D] = highlighted_meshes.duplicate()
	if meshes.is_empty():
		# L'objet = le parent de l'Interactable (ex : le nœud « Apple »).
		_collect_meshes(get_parent().get_parent(), meshes)

	for mesh_instance in meshes:
		if not mesh_instance.mesh:
			continue
		# Un mesh peut avoir plusieurs surfaces, chacune avec son matériau.
		for surface_index in mesh_instance.mesh.get_surface_count():
			_make_surface_glowable(mesh_instance, surface_index)

	if _glowing_materials.is_empty():
		push_warning("InteractionFeedback : aucun matériau à faire briller sur '%s'." % get_parent().get_parent().name)


## Cherche tous les MeshInstance3D sous un nœud, à n'importe quelle profondeur.
func _collect_meshes(node: Node, found_meshes: Array[MeshInstance3D]) -> void:
	for child in node.get_children():
		if child is MeshInstance3D:
			found_meshes.append(child)
		_collect_meshes(child, found_meshes)


## Remplace le matériau d'une surface par une copie capable de briller.
func _make_surface_glowable(mesh_instance: MeshInstance3D, surface_index: int) -> void:
	var original: Material = mesh_instance.get_active_material(surface_index)
	if not original is BaseMaterial3D:
		return  # Shader personnalisé ou matériau absent : on ne sait pas le faire briller.

	var glowing_copy: BaseMaterial3D = original.duplicate()
	glowing_copy.emission_enabled = true
	glowing_copy.emission_energy_multiplier = glow_energy
	# L'émission reprend la texture de l'objet : une pomme rouge brille en rouge.
	glowing_copy.emission_texture = glowing_copy.albedo_texture
	glowing_copy.emission = Color.BLACK  # Éteint au départ.
	mesh_instance.set_surface_override_material(surface_index, glowing_copy)
	_glowing_materials.append(glowing_copy)


## Crée le « ! » (un texte 3D qui fait toujours face à la caméra).
func _create_exclamation_mark() -> void:
	_exclamation_mark = Label3D.new()
	_exclamation_mark.text = "!"
	_exclamation_mark.font_size = mark_font_size
	_exclamation_mark.modulate = Color(1.0, 0.85, 0.1)          # jaune
	_exclamation_mark.outline_modulate = Color(0.2, 0.1, 0.0)   # contour brun
	_exclamation_mark.outline_size = 8
	_exclamation_mark.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_exclamation_mark.no_depth_test = true  # visible même derrière un mur
	_exclamation_mark.visible = false
	add_child(_exclamation_mark)


# ─── Réactions aux signaux de l'Interactable ─────────────────────

func _on_in_range_changed(is_in_range: bool) -> void:
	_is_in_range = is_in_range
	if is_in_range:
		_pulse_time = 0.0
		set_process(true)
	else:
		set_process(false)
		_set_glow(0.0)
	_update_exclamation_mark_visibility()


func _on_nearest_changed(is_nearest: bool) -> void:
	_is_nearest = is_nearest
	_update_exclamation_mark_visibility()


func _update_exclamation_mark_visibility() -> void:
	if _exclamation_mark:
		_exclamation_mark.visible = _is_in_range and _is_nearest


# ─── Animation (uniquement quand le renard est à portée) ─────────

func _process(delta: float) -> void:
	_pulse_time += delta * pulse_speed
	# sin() oscille entre -1 et 1 ; on le ramène entre 0 et 1.
	var pulse: float = (sin(_pulse_time) + 1.0) / 2.0

	if _is_nearest:
		_set_glow(lerpf(nearest_glow_min, nearest_glow_max, pulse))
	else:
		_set_glow(lerpf(in_range_glow_min, in_range_glow_max, pulse))

	if _exclamation_mark and _exclamation_mark.visible:
		_exclamation_mark.position.y = sin(_pulse_time * 1.2) * mark_bob_height


## Règle la luminosité de tous les matériaux (0 = éteint).
func _set_glow(intensity: float) -> void:
	for material in _glowing_materials:
		material.emission = material.albedo_color * intensity
