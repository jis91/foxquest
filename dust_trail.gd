extends GPUParticles3D
# ═════════════════════════════════════════════════════════════════
#  dust_trail.gd  —  la poussière soulevée par le renard qui galope
#
#  RESPONSABILITÉ UNIQUE :
#    Émettre de la poussière quand le renard court au sol,
#    et l'arrêter le reste du temps.
#
#  Le script lit simplement l'état du corps du renard à chaque image :
#    au sol ET plus rapide que « min_speed » → poussière
#    sinon (marche, arrêt, saut, chute)      → pas de poussière
#
#  À assigner dans l'inspecteur :
#    fox_body → le nœud racine Fox
#
#  Rappel : pour que les particules soient visibles, il faut un mesh
#  dans « Draw Passes → Pass 1 » (par exemple un QuadMesh).
# ═════════════════════════════════════════════════════════════════


## Le corps du renard, dont on lit la vitesse et le contact avec le sol.
@export var fox_body: CharacterBody3D

## Vitesse au-dessus de laquelle la poussière apparaît, en m/s.
## Même valeur que le seuil du galop dans fox_animator.gd.
@export var min_speed: float = 5.5


func _ready() -> void:
	emitting = false
	if not fox_body:
		push_warning("dust_trail : 'fox_body' non assigné, pas de poussière.")
		set_physics_process(false)


func _physics_process(_delta: float) -> void:
	var horizontal_speed: float = Vector2(fox_body.velocity.x, fox_body.velocity.z).length()
	emitting = fox_body.is_on_floor() and horizontal_speed > min_speed
