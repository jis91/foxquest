# FoxQuest 🦊

RPG d'action 3D solo développé en **Godot 4**, projet portfolio personnel.

Un renard part à la recherche de son petit, enlevé par un antagoniste préhistorique. Le jeu enchaîne un hub central (village), des donjons, et des combats contre des ennemis modélisés à la main.

> 📸 *Captures d'écran / GIF de gameplay à ajouter ici*

## 🎮 Concept

- Protagoniste : un renard en quête de son kit kidnappé
- Hub central (village) reliant plusieurs donjons
- Antagoniste principal : un boss "homme des cavernes"
- Système d'objets à ramasser, transporter et poser dans le monde

## ✅ Implémenté

- **Déplacement** — `CharacterBody3D` avec coyote time et jump buffer pour un contrôle précis des sauts
- **Caméra** — caméra troisième personne sur `SpringArm3D`
- **Grab/Carry/Place** — système de saisie et transport d'objets via `BoneAttachment3D`, attaché à l'os du torse du personnage
- **Santé** — composant Health avec barre de vie en forme de cœurs (extraction depuis une sprite sheet)
- **Game Over** — écran de fin avec fondu, menu pause
- **Interactables** — fruits, champignons, fleurs, coffre à mécanique de clé
- **Ennemi caveman** — modélisé dans Blender (style low-poly arrondi cohérent avec le renard), UV unwrap complet (seams, Angle Based Unwrap, Pack Islands)

## 🛠️ Stack technique

- **Moteur** : Godot 4.5.1
- **Langage** : GDScript typé
- **Modélisation** : Blender (assets low-poly faits main)
- **Architecture** : composition — un script par responsabilité, communication par signaux, identification d'entités par groupes

## 📂 Structure du projet

Documentation technique maintenue en interne (`foxquest.md`, `blender.md`) couvrant les décisions d'architecture et le pipeline de modélisation.

## 🎯 Objectif

Pièce centrale de mon portfolio pour viser l'industrie du jeu vidéo — démontre la conception de systèmes de gameplay (mouvement, interaction, combat) et un pipeline 3D complet (modélisation → intégration moteur).
