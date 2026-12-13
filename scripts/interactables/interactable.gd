class_name Interactable
extends Node3D
# ═════════════════════════════════════════════════════════════════
#  interactable.gd  —  « on peut interagir avec cet objet »
#
#  RESPONSABILITÉ UNIQUE :
#    Rendre un objet détectable par le renard et lui transmettre
#    l'interaction (touche F) sous forme de signal.
#
#  Ce script ne sait PAS ce que fait l'objet (se manger, s'ouvrir,
#  se soulever...). L'objet parent écoute le signal « interacted »
#  et fait ce qu'il veut.
#
#  Ce script ne s'occupe PAS non plus de l'affichage (surbrillance,
#  « ! ») : c'est le rôle de interaction_feedback.gd, qui écoute
#  les signaux « in_range_changed » et « nearest_changed ».
#
#  Hiérarchie attendue :
#    MonObjet                          ← script de l'objet (fruit.gd, coffre.gd...)
#    └── Interactable [Node3D]         ← ce script
#        ├── DetectionArea [Area3D]    ← layer 2 « interactable », aucun mask
#        │   └── CollisionShape3D
#        └── InteractionFeedback       ← interaction_feedback.gd (affichage)
#
#  Qui appelle quoi :
#    fox_interactor.gd → set_in_range(), set_nearest(), trigger_interact(),
#                        accepts_carried()
#    l'objet parent    → set_enabled(), set_accepts_carried()
# ═════════════════════════════════════════════════════════════════


# ─── Signaux ─────────────────────────────────────────────────────

## Le joueur a appuyé sur F alors que cet objet était le plus proche.
## L'objet parent écoute ce signal pour réagir.
## fox_state = le cerveau du renard qui a interagi : l'objet s'en sert
## pour lui demander une action (manger, soulever...) ou lire sa vie.
signal interacted(fox_state: FoxState)

## Le renard vient d'entrer (true) ou de sortir (false) de la zone de l'objet.
signal in_range_changed(is_in_range: bool)

## L'objet vient de devenir (true) ou de cesser d'être (false)
## l'objet le plus proche du renard, celui qui réagira à F.
signal nearest_changed(is_nearest: bool)


# ─── Nœuds ───────────────────────────────────────────────────────

## La zone que le renard détecte. Doit s'appeler exactement « DetectionArea ».
@onready var _detection_area: Area3D = get_node_or_null("DetectionArea")


# ─── État interne ────────────────────────────────────────────────

## Faux quand l'objet est désactivé (en train d'être mangé, porté...).
## Un objet désactivé ignore la touche F et n'est plus détecté.
var _is_enabled: bool = true

var _is_in_range: bool = false
var _is_nearest: bool = false

## Vrai si le renard peut interagir avec cet objet MÊME en portant
## quelque chose (au lieu de poser l'objet porté).
## Exemple : un coffre qui s'ouvre avec la clé que porte le renard.
var _accepts_carried: bool = false


# ═════════════════════════════════════════════════════════════════
func _ready() -> void:
	if not _detection_area:
		push_error("Interactable '%s' : enfant 'DetectionArea' (Area3D) introuvable." % get_parent().name)


# ─── Appelé par l'objet parent ───────────────────────────────────

## Active ou désactive l'objet.
## Désactivé : le renard ne le détecte plus, F n'a plus d'effet,
## et l'affichage (surbrillance, « ! ») s'éteint.
func set_enabled(enabled: bool) -> void:
	_is_enabled = enabled
	if _detection_area:
		# set_deferred : modifier une zone pendant un calcul physique
		# (par exemple dans un signal area_entered) est interdit.
		# set_deferred applique le changement juste après, sans risque.
		_detection_area.set_deferred("monitorable", enabled)
	if not enabled:
		set_nearest(false)
		set_in_range(false)


## Voir la variable _accepts_carried.
func set_accepts_carried(value: bool) -> void:
	_accepts_carried = value


# ─── Appelé par fox_interactor.gd ────────────────────────────────

func set_in_range(value: bool) -> void:
	if value == _is_in_range:
		return
	_is_in_range = value
	in_range_changed.emit(value)


func set_nearest(value: bool) -> void:
	if value == _is_nearest:
		return
	_is_nearest = value
	nearest_changed.emit(value)


func accepts_carried() -> bool:
	return _is_enabled and _accepts_carried


## Le joueur a appuyé sur F avec cet objet comme plus proche.
## fox_state = le cerveau du renard qui interagit (transmis par fox_interactor).
func trigger_interact(fox_state: FoxState) -> void:
	# Sécurité : un objet désactivé peut encore être « le plus proche »
	# pendant une image, le temps que la physique le retire.
	# Sans ce test, on pourrait manger deux fois le même fruit.
	if not _is_enabled:
		return
	interacted.emit(fox_state)
