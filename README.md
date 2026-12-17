# ZOOPTIQUE — Guide de démarrage

Un jeu de tir et de capture pour Roblox : vise à la lunette, capture des créatures,
installe-les dans ton parc et gagne des pièces en continu. Créatures rares incluses
(Doré, Géant, Arc-en-ciel), boutique de fusils, entraînement de lunette et
sauvegarde de progression.

---

## 1. Installer et ouvrir le jeu

1. Installe **Roblox Studio** depuis https://create.roblox.com/ (compte Roblox gratuit requis).
2. Ouvre **ZOOPTIQUE.rbxlx** : double-clic dessus, ou dans Studio : **Fichier → Ouvrir un fichier depuis le disque**.
3. Clique sur **Play** (ou touche **F5**) pour tester.

À l'ouverture de l'éditeur, la scène semble presque vide : c'est normal.
**Le serveur construit toute l'arène au lancement** (sol, zones, arbres, créatures).
En mode Play, tout apparaît.

## 2. Commandes

| Action | Contrôle |
|---|---|
| Se déplacer | ZQSD (ou WASD) |
| Viser | Souris |
| Tirer / capturer | **Clic gauche** |
| Lunette (zoom) | **Clic droit maintenu** (PC) ou bouton **LUNETTE** (mobile) |
| Tirer (mobile) | Bouton **TIRER** |
| Boutique | **B** ou bouton 🛒 en bas à gauche |
| Sauter | Espace |

### Nouveautés v2

- **Fusil visible en main** : l'arme s'affiche à l'écran, se lève devant l'œil quand tu zones et produit un flash de bouche.
- **Sons** : tir, capture réussie, fuite et montée de lunette.
- **Marqueur de touche** : une croix dorée s'affiche quand une capture réussit.
- **Modèles d'animaux améliorés** : pattes, museau, bois pour le cerf, ailes et bec pour l'aigle, grandes oreilles pour le lapin.
- **Contrôles tactiles** : boutons TIRER et LUNETTE sur mobile.
- **Éclairage amélioré** : plein soleil de début d'après-midi.

## 3. Comment jouer

- **Tire sur une créature** pour la capturer. Si ton tir est trop lointain, elle s'enfuit.
- Chaque créature capturée donne **des pièces tout de suite** et **un revenu passif par minute** (affiché en haut de l'écran).
- Les créatures apparaissent dans 4 **zones** de plus en plus lointaines : plus c'est loin, plus c'est rentable.
- Variantes rares : **Doré (×5)**, **Géant (×3, plus gros et plus facile à toucher)**, **Arc-en-ciel (×15)**.
- La **cible d'entraînement** près du spawn donne des pièces et fait monter ta **lunette** (jusqu'au niveau 3) : plus de zoom et de portée.
- La **boutique (B)** permet d'acheter et d'équiper de meilleurs fusils (portée et zoom accrus, tir plus rapide).
- Ton parc de statues se trouve à droite du spawn : chaque joueur a son propre parc visible par tous.
- **Sauvegarde** : pièces, fusils, lunette et parc sont conservés entre les sessions (voir section 5).

## 4. Réglages faciles

Tout se règle en haut de `src/GameServer.server.lua` :

- `SPECIES` : créatures (valeur, revenu, zone, taille, vitesse, couleur).
- `VARIANTS` : chances des variantes rares et leurs multiplicateurs.
- `RIFLES` : fusils de la boutique (prix, portée, zoom, cadence).
- `XP_PER_LEVEL`, `MAX_ZOOM_LEVEL` : progression de la lunette à la cible.
- `MAX_WORLD_CREATURES` : nombre maximum de créatures simultanées.

Les valeurs du client (`RIFLES` dans `src/ClientMain.client.lua`) ne servent qu'à l'affichage :
le serveur fait foi. Si tu modifies les prix, change les deux.

## 5. Activer la sauvegarde (DataStore)

La sauvegarde utilise les DataStores de Roblox. Elle ne fonctionne **que** si :

1. Le jeu est **publié** : dans Studio, **Fichier → Publier sur Roblox** (Alt+P).
2. **Game Settings → Security → Enable Studio Access to API Services** est activé (pour tester la sauvegarde dans Studio).

Sans cela, le jeu fonctionne parfaitement, mais la progression repart à zéro à chaque lancement
(un avertissement s'affiche dans la fenêtre Output).

## 6. Publier ton jeu

1. **Fichier → Publier sur Roblox comme…** → donne un nom et une description.
2. Dans **Game Settings → Permissions**, choisis **Public** pour que tout le monde puisse y jouer.
3. Ta page de jeu est sur https://www.roblox.com/ → Créations.

## 7. Structure du projet

```
ZOOPTIQUE.rbxlx          Fichier de place : à ouvrir directement dans Studio
ZOOPTIQUE.zip            Archive de tout le projet
default.project.json     Projet Rojo (optionnel, pour développer avec VS Code)
src/GameServer.server.lua  Script serveur (arène, créatures, capture, boutique, sauvegarde)
src/ClientMain.client.lua  Script client (HUD, lunette, tir, boutique, notifications)
tools/build_rbxlx.py     Régénère le .rbxlx à partir des scripts (python3 tools/build_rbxlx.py)
```

Avec Rojo (optionnel, si tu veux coder dans VS Code) : `rojo serve default.project.json`
puis le plugin Rojo dans Studio → Connect.

## 8. Problèmes fréquents

- **Rien ne s'affiche / je tombe dans le vide** : vérifie que tu es bien en mode **Play** ; l'arène est générée au lancement.
- **Je ne peux pas tirer** : ferme la boutique (B) — elle bloque les clics de tir quand elle est ouverte.
- **"DataStore indisponible" dans l'Output** : normal tant que le jeu n'est pas publié (section 5).
- **Un script est en rouge dans l'Output** : copie-colle le message exact pour le faire corriger.

## 9. Monétiser (plus tard)

Quand le jeu plaît et retient les joueurs, les leviers classiques sont :

- **Game Pass** : 2× revenus passifs, lunette dorée cosmétique…
- **Devs Products** : achat de pièces, "seconde capture garantie".
- **Skins de fusils** cosmétiques vendus en boutique contre Robux.

Pour encaisser réellement : programme **DevEx** de Roblox (30 000 Robux minimum gagnés,
13 ans et +, compte vérifié, taux d'environ 0,0038 $ US par Robux). Détails sur la page
officielle DevEx de Roblox. Roblox prélève sa part sur chaque vente, et il faut un flux
de joueurs réguliers pour générer des revenus.
