class_name Consumable
extends Node3D
# ═════════════════════════════════════════════════════════════════
#  consumable.gd  —  base commune de tout ce que le renard peut manger
#
#  RESPONSABILITÉ UNIQUE :
#    Le déroulement d'un repas, identique pour tous les aliments :
#      1. le joueur appuie sur F devant l'aliment
#      2. on demande au renard de manger (il peut refuser :
#         occupé, en l'air, mort...)
#      3. l'aliment se désactive (plus de surbrillance, plus de F)
#      4. on attend la fin de l'animation « manger »
#      5. on applique l'EFFET de l'aliment
#      6. l'aliment disparaît
#
#  Ce script ne connaît PAS l'effet. Chaque aliment hérite de ce
#  script et remplace la fonction _apply_effect() :
#    fruit.gd       → soigne le renard
#    champignon.gd  → blesse le renard
#    flower.gd      → soigne le poison (plus tard)
#
#  Pour créer un nouvel aliment :
#    extends Consumable
#    func _apply_effect(fox_state: FoxState) -> void:
#        ... l'effet ...
#
#  Hiérarchie attendue :
#    MonAliment [Node3D, RigidBody3D...]  ← script qui hérite de Consumable
#    ├── (mesh, collision...)
#    └── Interactable                     ← interactable.gd
# ═════════════════════════════════════════════════════════════════


# ─── Nœuds ───────────────────────────────────────────────────────

## Le nœud qui détecte le renard et transmet la touche F.
@onready var _interactable: Interactable = get_node_or_null("Interactable")


# ─── État interne ────────────────────────────────────────────────

## Vrai dès que le repas a commencé. Empêche de manger deux fois l'aliment.
var _is_being_eaten: bool = false


# ═════════════════════════════════════════════════════════════════
func _ready() -> void:
	if not _interactable:
		push_error("%s : enfant 'Interactable' introuvable." % name)
		return
	_interactable.interacted.connect(_on_interacted)


# ─── Le repas ────────────────────────────────────────────────────

func _on_interacted(fox_state: FoxState) -> void:
	if _is_being_eaten:
		return

	# Le renard peut refuser (occupé, en l'air, mort) :
	# dans ce cas, l'aliment reste là, intact.
	if not fox_state.try_eat():
		return

	_is_being_eaten = true
	_interactable.set_enabled(false)

	# « await » met cette fonction en pause jusqu'à ce que le cerveau
	# annonce la fin de l'action « manger ».
	await _wait_until_eating_finished(fox_state)

	_apply_effect(fox_state)
	queue_free()


## Attend que l'action EAT du renard soit terminée.
## (action_finished est émis pour TOUTES les actions : on ignore les autres.)
func _wait_until_eating_finished(fox_state: FoxState) -> void:
	var finished_action: FoxState.Action = FoxState.Action.NONE
	while finished_action != FoxState.Action.EAT:
		finished_action = await fox_state.action_finished


# ─── À remplacer dans chaque aliment ─────────────────────────────

## L'effet de l'aliment, appliqué à la fin du repas.
## Ne fait rien ici : chaque aliment (fruit.gd, champignon.gd...) le redéfinit.
func _apply_effect(_fox_state: FoxState) -> void:
	pass
