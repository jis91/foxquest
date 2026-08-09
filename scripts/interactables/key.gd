extends "res://scripts/interactables/grabbable.gd"
# ─────────────────────────────────────────
#  key.gd
#  Responsabilité : une clé saisissable qui ouvre un coffre.
#
#  C'est un grabbable standard (hérite de grabbable.gd) avec en plus
#  l'appartenance au groupe "key", que le coffre vérifie pour décider
#  s'il s'ouvre.
#
#  Hiérarchie attendue (identique à tout grabbable) :
#    Key [Node3D]               ← ce script
#    ├── MeshInstance3D         ← modèle de la clé (Key.glb)
#    ├── StaticBody3D           ← collision au sol
#    │   └── CollisionShape3D
#    └── Interactable [Node3D]  ← interactable.gd
#        ├── DetectionArea [Area3D]
#        │   └── CollisionShape3D  (SphereShape3D)
#        └── IconPoint [Node3D]
#
#  Adapte le chemin de l'extends ci-dessus si grabbable.gd est ailleurs.
# ─────────────────────────────────────────

func _ready() -> void:
	super._ready()        # exécute le _ready() de grabbable.gd
	add_to_group("key")
