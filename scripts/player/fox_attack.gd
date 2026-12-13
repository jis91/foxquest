class_name FoxAttack
extends Node
# ═════════════════════════════════════════════════════════════════
#  fox_attack.gd  —  la morsure du renard
#
#  RESPONSABILITÉ UNIQUE :
#    Tout ce qui concerne l'attaque du renard.
#
#  Pour l'instant, ce script fait une seule chose :
#    quand le joueur appuie sur « attack », il demande au cerveau
#    (fox_state.gd) de lancer l'action ATTACK. Le cerveau refuse
#    si le renard est occupé, en l'air ou mort.
#
#  Plus tard (étape « mannequin d'entraînement »), il gérera aussi
#  la BiteHitbox : l'activer pendant la morsure et infliger des dégâts
#  aux ennemis touchés.
#
#  À assigner dans l'inspecteur :
#    fox_state → le nœud FoxState
# ═════════════════════════════════════════════════════════════════


# ─── Réglages (inspecteur) ───────────────────────────────────────

## Le cerveau du renard (nœud FoxState).
@export var fox_state: FoxState


# ═════════════════════════════════════════════════════════════════
func _ready() -> void:
	if not fox_state:
		push_error("FoxAttack : assigne 'fox_state' dans l'inspecteur.")
		set_process_unhandled_input(false)


## _unhandled_input ne reçoit que les entrées qui n'ont pas déjà été
## utilisées ailleurs (par exemple un clic sur un bouton du menu pause).
func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("attack"):
		return
	# try_attack() renvoie false si l'attaque est refusée :
	# dans ce cas, on laisse l'entrée disponible pour d'autres scripts.
	if fox_state.try_attack():
		get_viewport().set_input_as_handled()
