class_name Grabbable
extends Node3D
# ═════════════════════════════════════════════════════════════════
#  grabbable.gd  —  un objet que le renard peut porter sur son dos
#
#  RESPONSABILITÉ UNIQUE :
#    Préparer l'objet quand il est soulevé, et le remettre en état
#    quand il est reposé.
#
#  Ce script ne DÉPLACE pas l'objet : c'est fox_carrier.gd qui le
#  cache, le colle sur le dos puis le repose au sol.
#
#  Déroulement :
#    1. F devant l'objet → on demande au renard de le soulever
#       (fox_state.try_grab). Il peut refuser : occupé, en l'air,
#       mort, ou il porte déjà quelque chose.
#    2. Si le renard accepte : l'objet n'est plus détectable et sa
#       collision est coupée (sinon, sur le dos, il pousserait le renard).
#    3. Plus tard, F à nouveau → le renard le repose. fox_carrier.gd
#       appelle alors on_released() : collision et détection reviennent.
#
#  Hiérarchie attendue :
#    MonObjet [Node3D]                 ← ce script (ou un script qui en hérite)
#    ├── (mesh)
#    ├── StaticBody3D                  ← collision au sol (optionnelle)
#    │   └── CollisionShape3D
#    └── Interactable                  ← interactable.gd
#
#  Pour créer un objet portable spécial (ex : la clé) :
#    class_name MonObjet
#    extends Grabbable
# ═════════════════════════════════════════════════════════════════


# ─── Réglages (inspecteur) ───────────────────────────────────────

## Le corps physique de l'objet, coupé pendant le portage.
## Laisse vide : un enfant nommé « StaticBody3D » est utilisé s'il existe.
@export var collision_body: CollisionObject3D


# ─── Nœuds ───────────────────────────────────────────────────────

@onready var _interactable: Interactable = get_node_or_null("Interactable")


# ═════════════════════════════════════════════════════════════════
func _ready() -> void:
	if not collision_body:
		collision_body = get_node_or_null("StaticBody3D") as CollisionObject3D
	if not _interactable:
		push_error("%s : enfant 'Interactable' introuvable." % name)
		return
	_interactable.interacted.connect(_on_interacted)


# ─── Soulever ────────────────────────────────────────────────────

func _on_interacted(fox_state: FoxState) -> void:
	if not fox_state.try_grab(self):
		return
	_interactable.set_enabled(false)
	_set_collision_active(false)


# ─── Reposer (appelé par fox_carrier.gd) ─────────────────────────

## L'objet vient d'être reposé au sol : il redevient un objet normal.
func on_released() -> void:
	_set_collision_active(true)
	_interactable.set_enabled(true)


# ─── Outil ───────────────────────────────────────────────────────

## Active ou coupe la collision physique de l'objet.
## PROCESS_MODE_DISABLED retire le corps de la simulation physique.
func _set_collision_active(active: bool) -> void:
	if not collision_body:
		return
	collision_body.process_mode = Node.PROCESS_MODE_INHERIT if active else Node.PROCESS_MODE_DISABLED
