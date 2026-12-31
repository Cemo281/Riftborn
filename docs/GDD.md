# RIFTBORN : La Dernière Faille (Game Design Document)

> Document de référence. Court par choix : s'il grandit trop, c'est que le MVP grandit trop.

## 1. Le concept

**Genre :** combat en vagues (wave survival), style animé, action en vue à la 3e personne.

**Pitch :** des failles s'ouvrent entre plusieurs mondes et déversent des vagues de combattants. Le joueur est un **Riftborn**, un survivant qui absorbe les pouvoirs de ces mondes. Son but : tenir le plus longtemps possible.

**Ce qui rend le jeu accrocheur :**
- des combats courts et nerveux, avec une difficulté qui monte toujours ;
- une collection à remplir (le **Codex**) ;
- une progression permanente (niveaux, stats, armes améliorées) qui permet d'aller plus loin à chaque partie.

## 2. La boucle de jeu

```mermaid
flowchart LR
    A[Hub : Nexus] -->|Portail| B[Arène : vagues]
    B --> C[XP + or + matériaux + plans]
    C --> D[Monter de niveau<br/>répartir les stats]
    C --> E[Forge : fabriquer<br/>et améliorer]
    D --> A
    E --> A
    B -->|Boss toutes les 10 vagues| F[Meilleurs drops]
    F --> C
```

**Une partie :** le joueur entre dans l'arène, les vagues se suivent jusqu'à sa mort. Il garde tout ce qu'il a ramassé (XP, or, matériaux, plans) et revient au Nexus.

## 3. Les systèmes

### 3.1 Combat
- Le joueur équipe **1 arme + 1 pouvoir** (un Fruit ou un Écho).
- Attaque de base avec l'arme (clic), capacité du pouvoir (touche E).
- **Le serveur calcule tout** : portée, cooldown, dégâts.
- Mort **en solo** : K.O. = mort instantanée, la partie s'arrête et le joueur retourne au Nexus.
- Mort **en multi** : le joueur mort attend la vague suivante pour réapparaître. Si tous les joueurs sont morts, la partie s'arrête. *(Après le MVP : le joueur tombe d'abord « à terre » quelques secondes ; un partenaire peut le réanimer à temps, et il revient alors dans la vague en cours.)*

### 3.2 Vagues
- Chaque vague fait apparaître des ennemis. Leur nombre et leurs PV augmentent avec le numéro de la vague.
- **Mini-boss toutes les 5 vagues**, **boss toutes les 10**.
- La vague suivante démarre quand tous les ennemis sont morts (après une courte pause).
- Le décor change tous les 10 vagues (hors MVP : une seule arène).

### 3.3 Les 3 sources de pouvoir
| Source | Principe | MVP |
|---|---|---|
| **Fruits Primordiaux** | On le mange, un seul à la fois. Pouvoir élémentaire. Faiblesse : l'eau et le vide. | Fruit de **Feu** |
| **Échos** | Un esprit combattant apparaît à côté du joueur et gagne des niveaux. | Écho **Gardien** (bloque les coups) |
| **Armes** | Fabriquées à la Forge, améliorables. | **Épée, Katana, Lance** |

### 3.4 Niveaux et stats
- **3 points à chaque niveau**, à répartir entre 5 stats :

| Stat | Effet |
|---|---|
| Force | + dégâts des armes |
| Esprit | + puissance de l'Écho |
| Énergie | + dégâts des Fruits |
| Vitalité | + PV max |
| Agilité | + vitesse de déplacement (et plus tard : esquive plus rapide) |

- On peut **remettre les stats à zéro** (gratuit dans le MVP).

### 3.5 Forge
- Les ennemis lâchent des **plans** (recette d'une arme) et des **matériaux** : Fer de faille, Cristal, Essence de boss.
- **Fabriquer** une arme la première fois la **débloque pour toujours dans le Codex**.
- **Amélioration** de +1 à +10 (matériaux + or). Chaque niveau augmente les dégâts.
- Raretés : Commun, Rare, Épique, Légendaire, Mythique.
- **Évolution** à +10 avec une Essence de boss, en choisissant une branche (ex. Katana de Fer → Katana Écarlate / Katana Tonnerre). **Hors MVP.**

### 3.6 Le Nexus (hub)
Une cité en ruines high-tech qui flotte dans un vide violet : le lieu où les joueurs se retrouvent. Style **futuriste, apocalyptique et animé, tout en bleu-violet** (néons, hologrammes, fissures lumineuses, débris qui flottent, portails qui tournent). On y trouve :
- les **portails de mission** (MVP) : on se tient à plusieurs dans le cercle d'un portail, et à la fin du compte à rebours le groupe part ensemble. Un portail par map (Ville envahie ouverte ; les autres scellés au début) ;
- la **Forge** (MVP) : fabriquer et améliorer les armes ;
- la **Boutique** (MVP) : contenu à décider ;
- la **Déchetterie** (MVP) : reprend contre de l'or les objets lâchés en combat ;
- la **zone d'entraînement** (MVP) : mannequins qui affichent les dégâts et le DPS, et un adversaire pour s'entraîner à l'esquive ;
- le **Codex**, la collection (hors MVP ; un simple écran suffit au début) ;
- le **Mur des Légendes**, le classement (hors MVP).

### 3.7 Arènes
Chaque arène a **sa propre direction artistique**, tirée du thème de son invasion (fiche à écrire et valider avant de la construire). Le Nexus garde la sienne (Blade Runner / cyberpunk, `docs/NEXUS.md`). Communs à tout le jeu : l'interface et le violet de la faille.

| Arène | Thème | Ennemis | MVP |
|---|---|---|---|
| Ville envahie | Ville en ruines envahie par la faille | Pirates, utilisateurs de fruits | ✅ |
| ~~Archipel Brisé~~ | Îles, bateaux échoués (supprimé le 2026-12-08, remplacé par la Ville envahie) | – | – |
| Néo-Shibuya | Ville néon la nuit | Manieurs d'Échos | ❌ |
| Temple Gelé | Montagne enneigée | Samouraïs, épéistes | ❌ |
| Cœur de la Faille | Lave, gravité instable | Mélange + boss final | ❌ |

### 3.8 Boss
| Boss | Mécanique | MVP |
|---|---|---|
| **Capitaine Vortex** | Aspire les joueurs vers lui, puis fait une onde de choc | ✅ (vague 10) |
| L'Horloger Fantôme | Arrête le temps 3 s, sauf dans les zones lumineuses | ❌ |
| Shogun de Givre | Se divise en 2 clones à 50 % PV, à tuer à moins de 10 s d'écart | ❌ |
| La Faille Vivante | Boss final, reprend les attaques des autres | ❌ |

Mini-boss du MVP (vague 5) : **Quartier-maître Brisecoque**, un pirate costaud qui charge en ligne droite.

## 4. Le MVP (première version jouable)

- 1 arène : **la Ville envahie**
- 1 Fruit (**Feu**), 1 Écho (**Gardien**), 3 armes (**Épée, Katana, Lance**)
- Vagues 1 à 20 : mini-boss à la vague 5 (et 15), **Capitaine Vortex** à la vague 10 (et 20), puis difficulté qui continue de monter
- Forge de base : **fabriquer + améliorer** (pas d'évolution)
- Niveaux + stats + sauvegarde DataStore
- Nexus : portails de mission, Forge, Boutique, Déchetterie, zone d'entraînement
- Personnages et assets gratuits de la Toolbox

### Simplifications choisies pour le MVP
Ces points du concept sont réduits pour rester faisables seul (détails dans `DECISIONS.md`) :
1. **Hub et arène dans la même place.** Le Portail téléporte le joueur dans l'arène (simple changement de position), sans téléportation entre places.
2. **Un serveur par groupe.** Le groupe parti par un portail joue dans son propre serveur, avec sa copie de la map ; le portail est libre aussitôt pour les suivants. Le Nexus est public, pour 10 à 15 joueurs.
3. **L'Écho Gardien monte de niveau avec la stat Esprit.** Il n'a pas encore d'XP à lui.
4. **Les stats changent seulement les valeurs** (dégâts, PV, vitesse). Le « type de dégâts selon les stats » viendra plus tard.
5. **La faiblesse à l'eau est simple :** dans l'eau, le pouvoir du Fruit ne marche pas.
6. **Mouvement :** double saut et esquive (dash avec un court instant d'invincibilité) font partie du MVP. L'Agilité donne de la vitesse.

## 5. Après le MVP
Évolution des armes · bonus de partie (1 parmi 3, style roguelite) · autres arènes et boss · Codex complet · classement mondial (Mur des Légendes) · Raids de boss à 4 · Défi de la semaine · PvP · XP propre aux Échos · autres Fruits et Échos.

## 6. Règles de contenu
- **Noms 100 % originaux** : pas de noms, personnages ou marques existants.
- Les **assets de la Toolbox** sont vérifiés avant usage : on retire tous les scripts qu'ils contiennent (risque de scripts malveillants).
