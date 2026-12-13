extends Consumable
# ═════════════════════════════════════════════════════════════════
#  fruit.gd  —  un fruit qui soigne le renard
#
#  RESPONSABILITÉ UNIQUE :
#    L'effet du fruit : rendre des points de vie.
#
#  Tout le déroulement du repas (F, animation, disparition) est géré
#  par consumable.gd, dont ce script hérite.
#
#  Points de vie : 1 point = un demi-cœur, 2 points = un cœur.
#  Règle « Heal Amount » dans l'inspecteur, par fruit :
#  une pomme +2, une baie +1, etc.
# ═════════════════════════════════════════════════════════════════


## Points de vie rendus au renard (2 = un cœur plein).
@export var heal_amount: int = 2


## Appelé par consumable.gd à la fin du repas.
func _apply_effect(fox_state: FoxState) -> void:
	if fox_state.health:
		fox_state.health.heal(heal_amount)
