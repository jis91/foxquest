extends Consumable
# ═════════════════════════════════════════════════════════════════
#  champignon.gd  —  un champignon vénéneux qui blesse le renard
#
#  RESPONSABILITÉS :
#    1. L'effet du champignon : retirer des points de vie.
#    2. Afficher la bonne variante visuelle parmi les 4 modèles.
#
#  Tout le déroulement du repas (F, animation, disparition) est géré
#  par consumable.gd, dont ce script hérite.
#
#  Hiérarchie attendue :
#    Champignon [Node3D]   ← ce script
#    ├── Mesh0             ← Bolet.glb
#    ├── Mesh1             ← Mushnub.glb
#    ├── Mesh2             ← Mushroom.glb
#    ├── Mesh3             ← Shroooms.glb
#    └── Interactable
#
#  Points de vie : 1 point = un demi-cœur, 2 points = un cœur.
# ═════════════════════════════════════════════════════════════════


## Variante affichée : 0 = Bolet, 1 = Mushnub, 2 = Mushroom, 3 = Shroooms.
@export_range(0, 3) var mushroom_variant: int = 0

## Points de vie retirés au renard (2 = un cœur plein).
@export var damage_amount: int = 1

## Nombre de variantes (nœuds Mesh0, Mesh1...).
const VARIANT_COUNT: int = 4


func _ready() -> void:
	# On redéfinit _ready() : il faut appeler celui de consumable.gd,
	# sinon le champignon ne réagirait plus à la touche F.
	super._ready()
	_show_only_variant(mushroom_variant)


## Rend visible le modèle choisi et cache les trois autres.
func _show_only_variant(variant_to_show: int) -> void:
	for variant in VARIANT_COUNT:
		var model: Node3D = get_node_or_null("Mesh%d" % variant)
		if model:
			model.visible = (variant == variant_to_show)


## Appelé par consumable.gd à la fin du repas.
func _apply_effect(fox_state: FoxState) -> void:
	if fox_state.health:
		fox_state.health.take_damage(damage_amount)
