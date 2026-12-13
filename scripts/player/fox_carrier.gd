class_name FoxCarrier
extends Node
# ═════════════════════════════════════════════════════════════════
#  fox_carrier.gd  —  ce que le renard porte sur son dos
#
#  RESPONSABILITÉ UNIQUE :
#    Garder une référence vers l'objet porté et le déplacer :
#    le cacher, le coller sur le dos, le reposer au sol ou le détruire.
#
#  Ce script ne DÉCIDE pas quand porter ou poser un objet.
#  C'est fox_state.gd (le « cerveau » du renard) qui l'appelle
#  au bon moment, à la fin des animations.
#
#  Cycle de vie d'un objet porté :
#    1. start_holding(objet)   → l'objet est mémorisé et caché
#                                (pendant l'animation de saisie)
#    2. attach_to_back()       → l'objet apparaît, collé sur le dos
#    3a. drop_in_front()       → l'objet est reposé devant le renard
#    3b. consume_held_object() → l'objet est détruit (ex : clé utilisée
#                                sur un coffre)
#
#  À assigner dans l'inspecteur :
#    back_slot   → le Node3D « GrabbedObjectSlot »
#                  (sous le BoneAttachment3D de l'os du torse)
#    facing_node → le « MeshPivot » (il tourne avec le renard,
#                  il indique donc où le renard regarde)
# ═════════════════════════════════════════════════════════════════


# ─── Signal ──────────────────────────────────────────────────────

## Émis quand le renard commence ou arrête de porter un objet.
## L'animateur l'écoute pour choisir entre « Walk » et « Carry_Walk », etc.
signal carrying_changed(is_carrying: bool)


# ─── Réglages (inspecteur) ───────────────────────────────────────

## Point d'attache sur le dos du renard (GrabbedObjectSlot).
@export var back_slot: Node3D

## Nœud qui tourne avec le renard (MeshPivot).
## Sert à calculer la direction « devant le renard » pour reposer l'objet.
@export var facing_node: Node3D

## Distance devant le renard où l'objet est reposé, en mètres.
@export var drop_distance: float = 1.0


# ─── État interne ────────────────────────────────────────────────

## L'objet actuellement porté. null = le renard ne porte rien.
## C'est la SEULE variable du projet qui sait si le renard porte quelque chose.
var _held_object: Node3D = null


# ═════════════════════════════════════════════════════════════════
func _ready() -> void:
	# On prévient tout de suite si un nœud n'a pas été assigné,
	# plutôt que de découvrir le problème en plein jeu.
	if not back_slot:
		push_warning("FoxCarrier : 'back_slot' non assigné. L'objet porté ne s'affichera pas sur le dos.")
	if not facing_node:
		push_warning("FoxCarrier : 'facing_node' non assigné. L'objet sera reposé devant le corps du renard, sans tenir compte de son orientation.")


# ─── Questions (lecture seule) ───────────────────────────────────

## Vrai si le renard porte (ou est en train de saisir) un objet.
func is_carrying() -> bool:
	return _held_object != null


## Renvoie l'objet porté, ou null s'il n'y en a pas.
## Utilisé par exemple par le coffre pour vérifier si c'est une clé.
func get_held_object() -> Node3D:
	return _held_object


# ─── Étape 1 : début de la saisie ────────────────────────────────

## Mémorise l'objet et le cache pendant l'animation de saisie.
## Il réapparaîtra sur le dos avec attach_to_back().
func start_holding(object_to_hold: Node3D) -> void:
	_held_object = object_to_hold
	_held_object.visible = false
	carrying_changed.emit(true)


# ─── Étape 2 : l'objet apparaît sur le dos ───────────────────────

## Déplace l'objet sous le point d'attache du dos et le rend visible.
## Comme back_slot suit l'os du torse, l'objet suivra les mouvements du renard.
func attach_to_back() -> void:
	if not _held_object or not back_slot:
		return
	_held_object.reparent(back_slot)
	# Position et rotation à zéro = exactement sur le point d'attache.
	_held_object.position = Vector3.ZERO
	_held_object.rotation = Vector3.ZERO
	_held_object.visible = true


# ─── Étape 3a : reposer l'objet au sol ───────────────────────────

## Sort l'objet du dos et le pose devant le renard.
func drop_in_front() -> void:
	if not _held_object:
		return

	var dropped_object: Node3D = _held_object
	_held_object = null

	# L'objet redevient un enfant de la scène du niveau
	# (sinon il continuerait à suivre le renard).
	dropped_object.reparent(get_tree().current_scene)
	dropped_object.global_position = _compute_drop_position()
	dropped_object.rotation = Vector3.ZERO
	dropped_object.visible = true

	# On prévient l'objet qu'il est de nouveau au sol
	# (il peut alors réactiver sa collision, sa surbrillance, etc.).
	if dropped_object.has_method("on_released"):
		dropped_object.on_released()

	carrying_changed.emit(false)


## Calcule l'endroit où poser l'objet : un peu devant le renard.
func _compute_drop_position() -> Vector3:
	var fox_body: Node3D = get_parent() as Node3D

	# Sans facing_node, on utilise l'orientation du corps du renard.
	var orientation_source: Node3D = facing_node if facing_node else fox_body

	# Le « devant » du renard est son axe +Z local : fox_movement.gd tourne
	# le MeshPivot avec atan2(x, z), ce qui aligne +Z sur la direction de marche.
	# (Attention : c'est l'inverse de la convention habituelle de Godot,
	#  où les caméras et les lumières regardent vers -Z.)
	var forward_direction: Vector3 = orientation_source.global_transform.basis.z

	return fox_body.global_position + forward_direction * drop_distance


# ─── Étape 3b : détruire l'objet porté ───────────────────────────

## Détruit l'objet porté sans le reposer (ex : clé consommée par un coffre).
func consume_held_object() -> void:
	if not _held_object:
		return
	_held_object.queue_free()
	_held_object = null
	carrying_changed.emit(false)
