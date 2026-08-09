extends Control
# ─────────────────────────────────────────
#  health_bar.gd
#  Responsabilité : afficher la vie sous forme de cœurs.
#                   Écoute un composant Health et met à jour les textures.
#                   Ne connaît rien du gameplay — juste les signaux.
#
#  Hiérarchie attendue :
#    HealthBar [Control]        ← ce script
#    └── HBoxContainer          ← les cœurs y sont ajoutés automatiquement
#
#  Setup :
#    1. Place HealthBar dans ton CanvasLayer d'UI (coin haut-gauche)
#    2. Assigne les 3 textures (plein/demi/vide) dans l'inspecteur
#    3. Renseigne target_path → pointe vers le Fox (ou directement son
#       Health). La barre trouve le composant Health automatiquement,
#       donc tu peux sélectionner Fox sans activer "Editable Children".
#
#  Convention : 1 cœur = 2 points de vie.
#    PV pair  → cœur plein
#    PV impair → dernier cœur à demi
# ─────────────────────────────────────────

@export_group("Textures")
@export var heart_full  : Texture2D
@export var heart_half  : Texture2D
@export var heart_empty : Texture2D

@export_group("Disposition")
@export var heart_size    : int = 48
@export var heart_spacing : int = 4

## Node à suivre : soit directement le composant Health, soit l'entité
## qui le contient (ex: le Fox). La barre trouve le Health automatiquement.
@export var target_path : NodePath

@onready var _container : HBoxContainer = $HBoxContainer

var _hearts : Array[TextureRect] = []
var _health : Node = null

# ─────────────────────────────────────────
func _ready() -> void:
	if not _container:
		push_error("health_bar : HBoxContainer manquant comme enfant")
		return
	_container.add_theme_constant_override("separation", heart_spacing)

	if target_path.is_empty():
		push_warning("health_bar : target_path non assigné")
		return

	var target : Node = get_node_or_null(target_path)
	if not target:
		push_warning("health_bar : node cible introuvable")
		return

	# Le target est-il déjà un Health, ou le contient-il ?
	_health = _resolve_health(target)
	if not _health:
		push_warning("health_bar : aucun composant Health trouvé sur la cible")
		return

	_health.health_changed.connect(_on_health_changed)
	# Init immédiate avec les valeurs courantes du composant.
	if _health.has_method("get_current") and _health.has_method("get_max"):
		_on_health_changed(_health.get_current(), _health.get_max())

# Retourne le node Health : soit la cible elle-même, soit un de ses enfants.
func _resolve_health(node: Node) -> Node:
	if node.has_signal("health_changed"):
		return node
	for child in node.get_children():
		if child.has_signal("health_changed"):
			return child
	return null

# ─── Construit / met à jour les cœurs ─────
func _on_health_changed(current: int, maximum: int) -> void:
	var heart_count : int = int(ceil(maximum / 2.0))
	_ensure_heart_count(heart_count)

	for i in _hearts.size():
		var heart_value : int = current - i * 2  # PV restants pour ce cœur
		var tex : Texture2D
		if heart_value >= 2:
			tex = heart_full
		elif heart_value == 1:
			tex = heart_half
		else:
			tex = heart_empty
		_hearts[i].texture = tex

# Ajuste le nombre de cœurs affichés sans tout recréer.
func _ensure_heart_count(count: int) -> void:
	while _hearts.size() < count:
		var tr := TextureRect.new()
		tr.custom_minimum_size = Vector2(heart_size, heart_size)
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST  # pixel art net
		_container.add_child(tr)
		_hearts.append(tr)
	while _hearts.size() > count:
		var tr : TextureRect = _hearts.pop_back()
		tr.queue_free()
