extends Node
# ─────────────────────────────────────────
#  fox_animator.gd
#  Responsabilité : piloter l'AnimationPlayer du renard
#                   et gérer le snap/libération de l'objet saisi
# ─────────────────────────────────────────

@export var movement_path   : NodePath
@export var dust_trail_path : NodePath

@export_group("Seuils de vitesse")
@export var walk_threshold : float = 0.5
@export var run_threshold  : float = 5.5

@onready var _movement : CharacterBody3D = get_node(movement_path)
@onready var _trail    : GPUParticles3D  = get_node(dust_trail_path) if dust_trail_path else null
@onready var _anim     : AnimationPlayer = _find_anim_player()

# ─── Slot sur le dos ──────────────────────
# Trouvé automatiquement par nom dans la hiérarchie du fox.
# Aucune assignation dans l'inspecteur nécessaire — il suffit que
# le node s'appelle "GrabbedObjectSlot" quelque part sous Fox.
var _grab_slot : Node3D = null

# ─── L'objet actuellement porté ───
var _carried_object : Node3D = null

# ─────────────────────────────────────────
const LOOPING_ANIMS : Array[String] = ["Idle", "Walk", "Gallop",
										"Carry_Idle", "Carry_Walk", "Carry_Gallop"]

enum State { IDLE, WALK, RUN, JUMPING, ATTACK, GRAB, CARRY, PLACE, EAT, DEAD }
var _state      : State = State.IDLE
var _is_jumping : bool  = false
var _is_busy    : bool  = false

# ─── Actions ponctuelles ──────────────────
# On distingue l'ACTION logique (ce que le renard fait) de l'ANIMATION
# jouée (le clip visuel). Plusieurs actions peuvent partager un clip :
# tant que les vraies animations Grab/Place n'existent pas, elles
# réutilisent "Attack". La logique de fin se base sur l'action, jamais
# sur le nom du clip.
enum Action { NONE, ATTACK, GRAB, PLACE, EAT, DEATH }
var _pending_action : Action = Action.NONE

# Quel clip jouer pour chaque action. Change la valeur ici le jour où
# tu importes une vraie animation dédiée (ex: ATTACK → "Bite").
const ACTION_ANIM : Dictionary = {
	Action.ATTACK: "Attack",
	Action.GRAB:   "Attack",   # ← TODO : remplacer par "Grab" quand l'anim existera
	Action.PLACE:  "Attack",   # ← TODO : remplacer par "Place" quand l'anim existera
	Action.EAT:    "Eating",
	Action.DEATH:  "Death",
}

# ─────────────────────────────────────────
func _find_anim_player() -> AnimationPlayer:
	var mesh_pivot := get_parent().get_node("MeshPivot")
	return _search_anim_player(mesh_pivot)

func _search_anim_player(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node
	for child in node.get_children():
		var result := _search_anim_player(child)
		if result:
			return result
	return null

func _find_node_by_name(node: Node, target: String) -> Node3D:
	if node.name == target:
		return node as Node3D
	for child in node.get_children():
		var result := _find_node_by_name(child, target)
		if result:
			return result
	return null

# ─────────────────────────────────────────
func _ready() -> void:
	if not _anim:
		push_error("fox_animator : AnimationPlayer introuvable sous MeshPivot")
		return

	# Recherche automatique du GrabbedObjectSlot dans toute la hiérarchie du fox
	_grab_slot = _find_node_by_name(get_parent(), "GrabbedObjectSlot")
	if not _grab_slot:
		push_warning("fox_animator : GrabbedObjectSlot introuvable — le portage visuel ne fonctionnera pas. Vérifie que le BoneAttachment3D et son enfant GrabbedObjectSlot existent dans fox2.tscn.")

	_anim.animation_finished.connect(_on_animation_finished)
	_play("Idle")

	if _movement and _movement.has_signal("moved"):
		_movement.moved.connect(_on_fox_moved)
	if _movement and _movement.has_signal("jumped"):
		_movement.jumped.connect(_on_fox_jumped)
	if _movement and _movement.has_signal("landed"):
		_movement.landed.connect(_on_fox_landed)
	if _movement and _movement.has_signal("attacked"):
		_movement.attacked.connect(_on_fox_attacked)
	if _movement and _movement.has_signal("grabbed"):
		_movement.grabbed.connect(_on_fox_grabbed)
	if _movement and _movement.has_signal("released"):
		_movement.released.connect(_on_fox_released)
	if _movement and _movement.has_signal("ate"):
		_movement.ate.connect(_on_fox_ate)
	if _movement and _movement.has_signal("died"):
		_movement.died.connect(_on_fox_died)

# ─── Lecture d'animation ──────────────────
func _play(anim_name: String) -> bool:
	## Joue l'animation. Retourne true si elle a pu être jouée,
	## false si elle n'existe pas (l'appelant peut alors gérer un fallback).
	if _anim.current_animation == anim_name:
		return true
	if not _anim.has_animation(anim_name):
		return false
	_anim.play(anim_name)
	var lib : AnimationLibrary = _anim.get_animation_library("")
	if lib and lib.has_animation(anim_name):
		var anim_res : Animation = lib.get_animation(anim_name)
		anim_res.loop_mode = Animation.LOOP_LINEAR if anim_name in LOOPING_ANIMS else Animation.LOOP_NONE
	return true

func _play_locomotion(carry_anim: String, base_anim: String) -> void:
	## Joue l'anim de portage si elle existe, sinon retombe sur l'anim
	## normale. Permet de porter un objet même sans les animations Carry_*.
	if not _play(carry_anim):
		_play(base_anim)

func _start_action(action: Action, fallback_duration: float) -> void:
	## Lance une action ponctuelle : mémorise l'action logique, joue le
	## clip associé (ACTION_ANIM). Si le clip n'existe pas, un timer
	## simule la fin pour ne jamais rester bloqué.
	_pending_action = action
	var clip : String = ACTION_ANIM.get(action, "")
	if clip != "" and _play(clip):
		return
	# Clip absent : on planifie manuellement la fin de l'action.
	push_warning("fox_animator : clip absent pour action, fallback timer")
	get_tree().create_timer(fallback_duration).timeout.connect(_finish_pending_action)

# ─── Sync état depuis vitesse ─────────────
func _sync_state_from_speed() -> void:
	if not _movement:
		return
	var speed      : float = Vector2(_movement.velocity.x, _movement.velocity.z).length()
	var is_running : bool  = speed > run_threshold
	var carrying   : bool  = _carried_object != null

	if speed > run_threshold:
		_state = State.RUN
		_play_locomotion("Carry_Gallop" if carrying else "Gallop", "Gallop")
	elif speed > walk_threshold:
		_state = State.WALK
		_play_locomotion("Carry_Walk" if carrying else "Walk", "Walk")
	else:
		_state = State.IDLE
		_play_locomotion("Carry_Idle" if carrying else "Idle", "Idle")

	if _trail:
		_trail.emitting = is_running

# ─── Signaux mouvement ────────────────────
func _on_fox_moved(_direction: Vector3, speed: float, is_running: bool) -> void:
	if not _anim or _is_jumping or _is_busy:
		return
	var carrying  : bool  = _carried_object != null
	var new_state : State
	if speed > run_threshold:
		new_state = State.RUN
	elif speed > walk_threshold:
		new_state = State.WALK
	else:
		new_state = State.IDLE

	if _trail:
		_trail.emitting = is_running and new_state == State.RUN

	if new_state == _state:
		return
	_state = new_state
	match _state:
		State.IDLE: _play_locomotion("Carry_Idle"   if carrying else "Idle",   "Idle")
		State.WALK: _play_locomotion("Carry_Walk"   if carrying else "Walk",   "Walk")
		State.RUN:  _play_locomotion("Carry_Gallop" if carrying else "Gallop", "Gallop")

func _on_fox_jumped() -> void:
	_is_jumping = true
	if _trail:
		_trail.emitting = false
	# Même en portant, on joue l'animation de saut normale
	if _state == State.RUN:
		_play("Gallop_Jump")
	else:
		_play("Jump_ToIdle")

func _on_fox_landed() -> void:
	_is_jumping = false
	if _trail:
		_trail.emitting = false
	_sync_state_from_speed()

# ─── Signaux actions ──────────────────────
func _on_fox_attacked() -> void:
	if _is_busy or _is_jumping:
		return
	_is_busy = true
	_state = State.ATTACK
	_start_action(Action.ATTACK, 0.4)

func _on_fox_grabbed() -> void:
	## Soulever : à la fin de l'action, snap l'objet sur le dos.
	if _is_busy or _is_jumping:
		return
	_is_busy = true
	_state = State.GRAB
	_start_action(Action.GRAB, 0.4)

func _on_fox_released() -> void:
	## Poser : à la fin de l'action, libère l'objet devant le renard.
	if _is_busy or _is_jumping:
		return
	_is_busy = true
	_state = State.PLACE
	_start_action(Action.PLACE, 0.4)

func _on_fox_ate() -> void:
	if _is_busy or _is_jumping:
		return
	_is_busy = true
	_state = State.EAT
	_start_action(Action.EAT, 0.4)

func _on_fox_died() -> void:
	_is_busy = true
	_is_jumping = false
	_state = State.DEAD
	if _trail:
		_trail.emitting = false
	_start_action(Action.DEATH, 1.0)

# ─── Fin d'animation ──────────────────────
func _on_animation_finished(anim_name: String) -> void:
	# Les sauts ne sont pas des "actions" ponctuelles : on les traite à part.
	if anim_name in ["Jump_ToIdle", "Gallop_Jump"]:
		if not _is_jumping:
			_sync_state_from_speed()
		return
	# Toute autre fin de clip termine l'action ponctuelle en cours, en se
	# basant sur l'ACTION logique (pas le nom du clip, car Grab/Place/Attack
	# partagent le même clip "Attack").
	if _pending_action != Action.NONE:
		_finish_pending_action()

func _finish_pending_action() -> void:
	## Conclut l'action ponctuelle en cours selon sa nature logique.
	var action : Action = _pending_action
	_pending_action = Action.NONE

	match action:
		Action.GRAB:
			# Soulèvement terminé → snap l'objet sur le dos.
			# Sécurité : si aucun objet n'a été attaché, on ne porte rien.
			_is_busy = false
			_movement.set_action_finished()
			if _carried_object:
				_snap_object_to_back()
				_movement.set_carrying(true)
				_state = State.CARRY
			_sync_state_from_speed()

		Action.PLACE:
			# Pose terminée → libère l'objet devant le renard.
			_release_object_to_ground()
			_is_busy = false
			_movement.set_action_finished()
			_movement.set_carrying(false)
			_sync_state_from_speed()

		Action.ATTACK, Action.EAT:
			_is_busy = false
			_movement.set_action_finished()
			_sync_state_from_speed()

		Action.DEATH:
			# Animation de mort terminée : on reste figé sur la dernière
			# frame, et on notifie le mouvement (qui relaiera pour l'UI).
			if _movement.has_method("notify_death_finished"):
				_movement.notify_death_finished()

# ─── Gestion de l'objet porté ─────────────
func _snap_object_to_back() -> void:
	if not _carried_object or not _grab_slot:
		return
	var obj : Node3D = _carried_object
	obj.reparent(_grab_slot)
	obj.position = Vector3.ZERO
	obj.rotation = Vector3.ZERO
	obj.visible  = true

func _release_object_to_ground() -> void:
	if not _carried_object:
		return
	var obj      : Node3D  = _carried_object
	var scene    : Node    = get_tree().current_scene
	var fox_pos  : Vector3 = get_parent().global_position
	var forward  : Vector3 = -get_parent().get_node("MeshPivot").global_transform.basis.z
	var drop_pos : Vector3 = fox_pos + forward * 1.0

	obj.reparent(scene)
	obj.global_position = drop_pos
	obj.rotation        = Vector3.ZERO
	_carried_object     = null

	# Notifie l'objet qu'il a été posé (réactive collision, surbrillance, etc.)
	if obj.has_method("on_released"):
		obj.on_released()

# ─── API publique ─────────────────────────
func attach_object(obj: Node3D) -> void:
	## Appelé par grabbable.gd quand le renard déclenche l'interaction saisir.
	## L'objet est caché pendant l'animation "Grab", réapparaît au snap.
	_carried_object = obj
	obj.visible = false

func release_grab() -> void:
	## Libération forcée (puzzle, script externe)
	if _carried_object:
		_release_object_to_ground()
	_movement.set_carrying(false)

func get_carried_object() -> Node3D:
	## Retourne l'objet actuellement porté, ou null.
	return _carried_object

func consume_carried_object() -> void:
	## Consomme l'objet porté SANS le reposer au sol (ex: clé utilisée
	## sur un coffre). Détruit l'objet et remet le renard en état normal.
	if _carried_object:
		_carried_object.queue_free()
		_carried_object = null
	_movement.set_carrying(false)
	_state = State.IDLE
	_sync_state_from_speed()
