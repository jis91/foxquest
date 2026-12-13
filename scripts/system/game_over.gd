extends CanvasLayer
# ─────────────────────────────────────────
#  game_over.gd
#  Responsabilité : afficher l'écran Game Over après l'animation de mort,
#                   avec un fondu au noir, puis proposer Recommencer /
#                   Menu principal / Quitter.
#
#  Hiérarchie attendue :
#    GameOver [CanvasLayer]         ← ce script
#    └── Fade [ColorRect]           ← noir plein écran, modulate.a = 0 au départ
#        └── Panel [Control]        ← contient le titre + les boutons
#            └── VBoxContainer
#                ├── Title [Label]            "Game Over"
#                ├── RestartButton [Button]   "Recommencer"
#                ├── MenuButton [Button]      "Menu principal"
#                └── QuitButton [Button]      "Quitter"
#
#  Branchement :
#    Connecte le signal death_finished du renard (fox_movement) à
#    on_player_death() — soit dans l'éditeur, soit par code dans la scène.
#
#  Le ColorRect "Fade" doit couvrir tout l'écran (anchors full rect) et
#  avoir sa couleur = noir. L'alpha est piloté par le script.
# ─────────────────────────────────────────

## Durée du fondu au noir en secondes.
@export var fade_duration : float = 1.2

## Scène du menu principal. Laisse vide tant qu'elle n'existe pas :
## le bouton "Menu principal" sera alors désactivé.
@export_file("*.tscn") var main_menu_scene : String = ""

@onready var _fade  : ColorRect = $Fade
@onready var _panel : Control   = $Fade/Panel
@onready var _menu_button : Button = $Fade/Panel/VBoxContainer/MenuButton

# ─────────────────────────────────────────
func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	# Caché et transparent au départ.
	_fade.color.a = 0.0
	_panel.visible = false
	visible = false

	# Désactive "Menu principal" tant qu'aucune scène n'est définie.
	if _menu_button:
		_menu_button.disabled = main_menu_scene.is_empty()

# ─── Déclenché à la fin de l'animation de mort ───
func on_player_death() -> void:
	visible = true
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)

	# Fondu au noir progressif, puis affichage des boutons.
	var tween : Tween = create_tween()
	tween.tween_property(_fade, "color:a", 1.0, fade_duration)
	tween.finished.connect(_on_fade_complete)

func _on_fade_complete() -> void:
	_panel.visible = true
	# Met le jeu en pause une fois l'écran en place (le renard reste figé).
	get_tree().paused = true
	var first : Button = $Fade/Panel/VBoxContainer/RestartButton
	if first:
		first.grab_focus()

# ─── Boutons ──────────────────────────────
func _on_restart_pressed() -> void:
	get_tree().paused = false
	Input.set_mouse_mode(Input.MOUSE_MODE_CONFINED)
	get_tree().reload_current_scene()

func _on_menu_pressed() -> void:
	if main_menu_scene.is_empty():
		return
	get_tree().paused = false
	get_tree().change_scene_to_file(main_menu_scene)

func _on_quit_pressed() -> void:
	get_tree().quit()


func _on_fox_animator_death_animation_finished() -> void:
	pass # Replace with function body.
