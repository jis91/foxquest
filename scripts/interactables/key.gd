class_name ChestKey
extends Grabbable
# ═════════════════════════════════════════════════════════════════
#  key.gd  —  une clé qui ouvre les coffres
#
#  RESPONSABILITÉ UNIQUE :
#    Identifier l'objet comme une clé.
#
#  La clé se porte exactement comme n'importe quel objet portable :
#  tout le comportement vient de grabbable.gd, dont elle hérite.
#
#  Le coffre reconnaît la clé grâce à son type : il vérifie
#  « objet_porté is ChestKey ». C'est pour ça que ce fichier est presque vide :
#  sa seule utilité est de donner le nom « ChestKey » à cet objet.
#  (Pas simplement « Key » : ce nom est déjà pris par Godot
#   pour la liste des touches du clavier, KEY_A, KEY_ESCAPE...)
#
#  Hiérarchie : identique à tout Grabbable (voir grabbable.gd).
# ═════════════════════════════════════════════════════════════════
