extends Consumable
# ═════════════════════════════════════════════════════════════════
#  flower.gd  —  une fleur qui sert d'antidote
#
#  RESPONSABILITÉ UNIQUE :
#    L'effet de la fleur : soigner le poison.
#
#  Tout le déroulement du repas (F, animation, disparition) est géré
#  par consumable.gd, dont ce script hérite.
#
#  ⚠ Le système de poison n'existe pas encore : pour l'instant,
#    manger la fleur joue l'animation mais n'a aucun effet.
# ═════════════════════════════════════════════════════════════════


## Appelé par consumable.gd à la fin du repas.
func _apply_effect(_fox_state: FoxState) -> void:
	# TODO : retirer le poison quand le système de statuts existera.
	# Exemple futur : fox_state.statuses.remove("poison")
	pass
