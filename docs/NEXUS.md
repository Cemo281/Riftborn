# RIFTBORN : Design du Nexus (hub)

> Référence du jalon M2c. Le lot K construit la map d'après ce document, le lot M l'interface, le lot L s'appuie sur les repères.
> Les chiffres sont des cibles : on peut les ajuster à l'image, mais on garde le plan, les noms et l'ambiance.


> Le dernier refuge, 18 décembre 2026. Conserver les volumes de Shibuya et les rues de l’Éclair. Dans le quartier réquisitionné, 1 311 bandeaux sur 1 713 sont éteints. Brume pétrole, vitrines et foyers ambre, Faille violette. La place accueille les vivres et le mémorial. Le secteur 07 est provisoire. Cette direction prime sur les anciennes consignes lumineuses.

> T2c.29b — Patine regroupe les dégâts visuels et la végétation. Les vitrines éclairées restent en partie intactes. Les baies condamnées reçoivent des panneaux, les corniches du lierre. Les pièces ne participent ni aux collisions ni aux requêtes spatiales.

> T2c.29c — Parements clairs en béton teinté par îlot. Près du marché, les linteaux portent les traces des infiltrations. Le lierre descend en courbes depuis les corniches.

## 1. L'idée

> **Direction artistique fixe (2026-12-09)** : tout ce qu'on ajoute au Nexus suit la DA Blade Runner / cyberpunk décrite ici. Les maps d'invasion ont chacune la leur (`docs/GDD.md` § 3.7).

> **Changement du 2026-12-09 : le Nexus est une ville, plus une plateforme dans le vide.** La version « plateforme qui flotte » faisait trop futuriste générique. Le texte ci-dessous remplace l'ancienne idée ; le plan (§ 4), les zones (§ 5) et les repères (§ 9) ne changent pas.

**Le Nexus est la ville basse, le dernier refuge des gens d'en bas.** Une ville cyberpunk pauvre : des immeubles de béton sale serrés les uns contre les autres, des pièces en tôle ajoutées sur les façades, du linge aux balcons, des câbles qui pendent au-dessus des rues, des enseignes qui grésillent, des boutiques dans les rez-de-chaussée, des panneaux publicitaires lumineux partout, des abris de fortune, des braseros, des flaques. Au loin, derrière la brume, **la ville haute** : des tours propres et éclairées, inaccessibles (ceux d'en haut). Au centre de la place, une vieille fontaine à sec et la **statue brisée du fondateur** de la ville basse (bras levé vers le ciel, tête tombée dans le bassin) ; un petit éclat de la faille sort d'une fente du socle.

Trois mots pour chaque choix : **ville** (rues, trottoirs, façades, enseignes : on doit croire qu'on y vit), **pauvre** (béton taché, tôle, bâches, carton, objets rafistolés, rien de neuf), **cyberpunk** (néons roses et cyan dans la nuit, hologrammes abîmés, la faille violette).

Maquette en blocs : `tools/map/nexus.luau` (sections 1 « Place », 2 « Rues » et 8 « Ville »). Les détails seront repris dans Blender (§ 8).

## 2. Palette (tout en bleu-violet)

| Rôle | Couleur | Hex | Matériau conseillé |
|---|---|---|---|
| Vide, ciel | noir violet | `#0B0618` | – |
| Brume, fond | violet nuit | `#1A0F3A` | – |
| Pierre des ruines | gris bleu sombre | `#2A2D3A` | Slate, Concrete |
| Métal | acier sombre | `#3B4252` | DiamondPlate, Metal |
| Métal usé | acier clair | `#565E70` | CorrodedMetal |
| Néon principal | bleu électrique | `#2E8BFF` | Neon |
| Lueur | cyan | `#5CE1FF` | Neon |
| Faille | violet | `#8A3FFF` | Neon |
| Faille intense | magenta | `#C04BFF` | Neon |
| Hologramme | blanc bleuté | `#DCEBFF` | ForceField ou Glass, très transparent |
| Alerte, dégâts (rare) | rouge rose | `#FF3B5C` | Neon |
| Ville : enseignes | rose néon | `#FF4FD8` | Neon |
| Ville : fenêtres, lampes, feu | ambre | `#E8A05A` | Neon (peu) |
| Ville : béton sale | gris bleu, brun, vert de gris | `#3A3F4A` `#4A4038` `#35413F` | Concrete, Plaster ; la brique seulement par plaques (enduit tombé), jamais un immeuble entier |
| Ville : sol | asphalte | `#1C1D23` | Asphalt |

Règles :
- **80 % sombre, 20 % lumière.** Les néons dessinent les formes : bords des chemins, arêtes des bâtiments, contours des portails. Pas de grands aplats néon.
- **Bleu = technologie** (machines, panneaux, chemins), **violet = faille** (fissures, portails, cristal). Le rouge seulement pour les dégâts et les alertes.

## 3. Éclairage (`Nexus.Ambiance`)

Même format que `VilleEnvahie.Ambiance`, appliqué côté client par `NexusDecor`. Une propriété de Lighting que l'ambiance ne donne pas reprend sa valeur par défaut (table `DEFAUTS` de `NexusDecor`) : rien d'une zone ne reste dans l'autre. `NexusDecor` ne gère que les effets de la place et ses copies : les effets des autres controllers (flash d'impact, flou de course) ne sont pas touchés.

**Nuit de Shibuya sous la Faille** (2026-12-29, T2c.29j) : ciel peint de nuages bas éclairés en bleu et rose par la ville, enroulés en tourbillon violet autour de la Faille, au nord. Remplace le crépuscule de 17 h 43 du 2026-12-17.

| Réglage | Valeur |
|---|---|
| `ClockTime` | 12,2 (voir plus bas) |
| `Brightness` / `ExposureCompensation` | 0,5 / 0,08 |
| `Ambient` / `OutdoorAmbient` | `#2B3547` / `#44546F` |
| `ColorShift_Top` / `ColorShift_Bottom` | `#1E2232` / `#112229` |
| `EnvironmentDiffuseScale` / `EnvironmentSpecularScale` | 0,4 / 1 |
| Brouillard | `FogColor` `#192945`, `FogStart` 54, `FogEnd` 360 |
| `Bloom` | intensité 0,43, taille 24 |
| `ColorCorrection` | saturation 0,06, contraste 0,11 |
| `Sky` | 6 images peintes par `tools/ciel_nexus.py`, soleil et étoiles masqués |
| Pas d'`Atmosphere`, pas de `Clouds` | |

**Pourquoi midi pour une nuit** : Roblox noircit tout skybox la nuit. À 12,2 le ciel s'affiche, et la lumière vient de la même direction que la lune de 0 h 12. La nuit est faite par les couleurs et la luminosité basse. Ne pas remettre `ClockTime` à la nuit : le ciel redeviendrait noir.

**Pourquoi le brouillard et pas une `Atmosphere`** : avec une `Atmosphere`, `FogStart`/`FogEnd` ne comptent plus, et sa brume, teintée par le ciel, ne rend pas la maquette. Sans haze, elle prend la couleur sarcelle du ciel ; avec de la haze, elle grise ou rosit aussi le ciel ; dans tous les cas, pas de façades saumon au loin (5 réglages comparés le 2026-12-17). Le brouillard classique rend la maquette telle quelle, en qualité basse comme en haute. VilleEnvahie garde son `Atmosphere` : en mission, elle reprend la main sur le brouillard.

Fenêtres de nuit : chaque immeuble a une teinte dominante (blanc bleuté surtout, rose, cyan, ambre, violet). Côté rue, environ 65 % des fenêtres du kit sont allumées (15 % des étages tout éteints). Les façades de fond portent un panneau de fenêtres modélisé dans Blender (`DecorModels.Nexus.FacadesNuit`, une pièce par façade, étirée). **La lumière vient des pubs, des vitrines et des fenêtres, pas de traits de néon** (2026-12-09, demande du développeur) : plus de bandes ni d'arêtes néon décoratives (terrasse, garde-corps, forge, boutique, déchetterie, grille de l'entraînement, comptoirs, enseignes, arêtes des tours). Restent en néon les éléments de la faille (petit éclat du socle de la statue, portails, faille du ciel), les lampadaires, les fenêtres et les vitrines. Le cristal, ses anneaux et les fissures du sol sont retirés (« trop lumineux, pas très beau »). Plus d'étals sur la place : environ 70 % des rez-de-chaussée côté rue sont des boutiques ouvertes, avec une vitrine éclairée (la moitié jette sa lumière sur le trottoir). **Panneaux publicitaires** (fonctions `posePub` et `ecranPub`, section « Panneaux publicitaires » de `tools/map/nexus.luau`) : support modélisé dans Blender (`tools/blender_pubs.py`, `ServerStorage.DecorModels.Nexus.Pubs` : `Pub_Facade1` sur 1 étage, `Pub_Facade2` sur 2, `Pub_Banniere` sur 3, `Pub_Toit` en treillis avec passerelle et projecteurs, `Pub_Geant` pour les tours ; pivot au centre de l'écran, au pied pour le toit, face avant −Z) et écran SurfaceGui posé dans le cadre (dégradé, pastille avec un symbole, marque, slogan, katakana). Une pub de façade remplace exactement ses étages : pas de fenêtres, de cabane ni de balcon devant. Luminosité réduite (SurfaceGui 0,55 à 0,8). Environ 70 pubs. 20 marques inventées, tirées dans un ordre mélangé (toutes passent avant qu'une revienne) ; 3 fonds (dégradé, deux tons, écran sombre à grille) et 4 mises en page horizontales ou 2 verticales, avec toujours le même style d'inscriptions. 10 marques inventées (KAIRO, NEURO+, SOMA, RAMEN 24/24, KUROGANE, HOLO-AMI, ORBITAL, VOLT, SYNTH·EAU, ZEN-9). Elles sont posées sur les façades côté rue, sur les toits (tournées vers la place) et en écrans géants sur les gratte-ciel. Près de la place, une pub éclaire la rue de sa couleur (SurfaceLight douce, 40 au plus). Tirages à part (`rngP`) : ajouter ou retirer des pubs ne déplace pas les immeubles.

La ville haute est faite de 5 gratte-ciel Blender (`DecorModels.Nexus.Tours`, `tools/blender_tours.py`, environ 1 500 triangles chacun), répétés sur deux couronnes (360 à 640 studs), sauf au nord pour laisser le ciel de la faille.

Le sol reste lisible : quelques `PointLight` bleus (portée 20, luminosité 1,5) le long des chemins, jamais d'obscurité totale là où l'on marche.

## 4. Le plan

Le 17 décembre 2026, la version 64 de « Né de la faille » corrige les proportions et les matériaux du tour 8. Le générateur utilise les modèles de ServerStorage.DecorModels.Nexus. La place est sauvegardée sans publication.

![Échelle R6 au départ](NexusEchellePlace.jpg)

[Fourgon](NexusEchelleFourgon.jpg) · [Devantures](NexusEchelleVitrine.jpg) · [Rue](NexusEchelleRue.jpg) · [Forge](NexusEchelleForge.jpg) · [Marché](NexusEchelleMarche.jpg)

Les positions du plan sont en studs finaux. Appliquer le facteur 1,28 aux modules de façade et au fourgon, en conservant les emprises des bâtiments. Vérifier les dimensions avec le personnage R6 visible, au même niveau que le décor. Les 258 murs de rez-de-chaussée mesurent 7,68 studs de haut et le fourgon 6,71. Les matériaux de sol sont ceux de la maquette. Les variantes personnalisées de MaterialService ne sont plus appliquées. Les 11 008 descendants de la version 64 incluent les façades des rues secondaires. Les six chemins et les trois invites F ont été revérifiés.

### Référence historique de la version 63

![Vue depuis le départ](NexusDepart.jpg)

[Terminal](NexusPortes.jpg) · [KUZU YARD](NexusKuzu.jpg) · [Entraînement](NexusCour.jpg)

### Contrôles dans Studio

Le Nexus compte 11 599 descendants. Les six destinations passent la recherche de chemin sans saut depuis le spawn. Le test R6 en solo confirme les trois invites F et leur occultation derrière un mur. Le passage par VilleEnvahie puis le retour après défaite ont été vérifiés avant le dernier ajout de lampes.

Mesures ponctuelles côté client avec caméra fixe pendant environ 1,3 seconde par vue, interface masquée. Les colonnes indiquent les images/s, triangles et appels de dessin. Les liens ouvrent les captures. Les performances dépendent de la machine et de la qualité graphique.

| Vue | Qualité 1 | Qualité 21 |
|---|---|---|
| Départ | 47 / 110 228 / 522 | 42 / 1 563 663 / 1 076 |
| Grand-Rue | [53 / 48 518 / 354](NexusRue.jpg) | [46 / 1 095 419 / 906](NexusRueHQ.jpg) |
| Forge | [59 / 26 617 / 240](NexusForge.jpg) | [51 / 394 724 / 782](NexusForgeHQ.jpg) |
| Marché | [60 / 50 068 / 214](NexusMarche.jpg) | [39 / 1 690 931 / 1 082](NexusMarcheHQ.jpg) |
| Survol | [53 / 350 462 / 1 062](NexusHaut.jpg) | [42 / 1 723 508 / 1 820](NexusHautHQ.jpg) |

### Implantation : plan « l'Éclair » (tour 10, 2026-12-18)

Le [plan l'Éclair](NEXUS_PLAN.png) remplace le plan Bas-Fonds du tour 8. Coordonnées locales en studs par rapport à C = (−2000, 100, 0), statue en (0, 0), nord = −Z. **Échelle du joueur** : le R6 fait 5 studs ≈ 1,75 m, donc 1 m ≈ 3 studs ; cotes dans `PLAN.gabarit` et dans TASKS (T2c.27).

- **Grand-Rue en zigzag** du nord au sud, coudes A(1, −106), B(−38, −66), C(0, 0), D(52, 72), E(−12, 138) : chaussée de 22 et deux trottoirs de 7. Pas de fissure lumineuse au sol.
- **Place ronde** de rayon 38 autour de la statue, sur le coude central.
- **Rue de la Fêlure** vers l'ouest, C → (−55, 4) → (−75, 22) → (−118, 22) : chaussée de 14 et deux trottoirs de 4.
- **4 impasses** de 10 (Lanternes, Linge, Cuves, Bouilleur), courtes, qui finissent contre une façade éclairée.
- **Chaque lieu ferme l'axe d'un segment** : on le voit au bout de la rue, l'angle du coude en cache une partie ; l'enseigne du lieu suivant dépasse des toits dans l'axe de chaque coude.

| Lieu | Centre X, Z | Emprise | Au bout de | À pied depuis la statue |
|---|---|---|---|---|
| Statue (fontaine) | 0, 0 | 22 × 22 | place ronde | – |
| Terminal des failles | 37, −143 | 124 × 56 | B → A | 168 (10,5 s) |
| TETSU FORGE | −82, −113 | 72 × 66 | C → B (décalée vers l'extérieur du coude) | 134 (8,4 s) |
| RIFT-MART | 86, 103 | 60 × 34 | C → D (décalé vers l'extérieur du coude) | 118 (7,4 s) |
| KUZU YARD | −50, 177 | 84 × 64 | D → E | 181 (11,3 s) |
| Entraînement | −171, 22 | 64 × 64 | Rue de la Fêlure | 156 (9,8 s) |

Les emprises tiennent compte des modèles Blender agrandis d'environ ×1,5 pour le gabarit. Départ en (−6,8 ; 26), au sud de la place, dans l'alignement statue → Terminal. Zone jouable 324 × 436 ; la ville jouable (`PLAN.contour`) est bordée par une épaisseur d'immeubles qui suit le tracé, puis la ville lointaine.

Modifier `tools/map/plan_nexus.py` puis lancer `python tools/map/plan_nexus.py` pour vérifier le plan (spawn dégagé, rien sur les rues, lieux reliés, gabarit des rues, Terminal à ≈ 160 de marche), régénérer le dessin et réécrire la section 0 du générateur. L'option `--sans-luau` préserve cette section. Les distances sont des plus courts chemins sur une grille de 2 studs, sans les obstacles décoratifs. Pour les positions actuelles, cette section et le PLAN priment sur les descriptions historiques qui suivent.

## 5. Les zones

### 5.1 Place du Cœur
- Sol : dalles hexagonales de pierre sombre, joints fins en néon bleu. **Fissures violettes** qui rayonnent depuis le centre (Neon violet, fines, cassées en zigzag), comme si le cristal avait fendu le sol.
- **Cristal de faille** au centre : grand cristal violet (environ 8 × 8 × 26, forme de losange étiré en 2 ou 3 éclats), **flotte** 6 studs au-dessus d'un socle circulaire en métal à 3 marches. Autour : **3 anneaux** fins (cyan, bleu, violet), de diamètres 18, 22 et 26, qui tournent sur des axes différents. Particules : poussière d'énergie qui monte. Lumière violette forte (portée 40).
- Bancs en métal, bornes holographiques (petits écrans flottants) et caisses : on peut s'y retrouver et s'y asseoir.
- **Spawn** (`Jeu.PlayerSpawn`) : à (0, +32), tourné vers le nord (on voit le cristal, et derrière lui les portails).

### 5.2 Portes des Failles (missions)
- Terrasse en dalles de métal, bord avant avec garde-corps néon. Au fond, un haut mur en ruine percé de grandes arches.
- **4 portails** alignés en z = −115, en x = −66 (`TempleGele`), −22 (`VilleEnvahie`), +22 (`NeoShibuya`), +66 (`CoeurDeLaFaille`), tournés vers le sud.
- Chaque portail : **estrade** octogonale de 22 de diamètre, haute de 1,5. **Anneau vertical** de 20 de diamètre fait de 24 segments de métal sombre, arêtes néon, avec un **anneau intérieur** qui tourne en sens inverse. Le **cercle du groupe** (`Zone`, 16 de diamètre) est au sol, devant l'anneau (centre à z = −103), marqué par un anneau néon au sol et des chevrons qui pointent vers le portail.
- **Portail ouvert** (`VilleEnvahie`) : surface en tourbillon (disque de faille violet-bleu, particules aspirées vers le centre, éclairs fins), anneau néon bleu vif, lumière forte. Un **aperçu** de la mission : teinte orangée et cendres qui s'échappent par le tourbillon (la ville en feu de l'autre côté).
- **Portails scellés** : anneau éteint (néon gris-violet très faible), surface noire avec des fissures violettes figées, **3 barres d'énergie** horizontales en travers et un sceau holographique (hexagone qui tourne lentement). Pas de particules aspirées.
- `Panneau` : au-dessus de chaque anneau, à 4 studs (le lot M y pose l'affichage).
- Enseigne holographique géante au-dessus de la terrasse : **PORTES DES FAILLES**.

> **Règle (développeur, 2026-12-09) : les bâtiments du Nexus ne se visitent pas.** Seul l'**accueil** sert au jeu (le `Comptoir` où l'on passe commande, avec l'invite F). Tout le reste est **visuel** : pas d'intérieur où marcher, portes et vitrines fermées (collisions), et l'intérieur visible n'est qu'un décor peu profond (2 à 4 studs derrière le verre ou la porte), juste ce qu'on voit depuis la rue. On ne dépense pas de triangles dans ce qu'on ne voit pas.
> **Exception (développeur, 2026-12-30) : la déchetterie se visite** (§ 5.5). On y entre pour parler à Kuzu.

### 5.3 Forge (ouest) : la fonderie **TETSU FORGE** (revu le 2026-12-09)
> Remplace la halle ouverte au foyer bleu (ancienne idée « plateforme »). Demande du développeur : un style **usine cyberpunk / forge**, aussi imposant que le konbini.

- **Le lieu** : une vieille usine de la ville basse, en béton taché et tôle ondulée rouillée, haute de 2 à 3 niveaux, au **toit en dents de scie** (sheds) avec des verrières sales dont quelques carreaux manquent. **Deux grandes cheminées** d'acier et de brique crachent fumée et braises (particules), avec un feu rouge clignotant en haut (balise, le seul rouge). Tuyaux qui courent sur la façade, passerelles grillagées et escalier extérieur, rayures jaunes et noires, panneaux danger en katakana (キケン).
- **La lumière vient du feu** : une grande **porte de quai roulante** à moitié levée côté place laisse sortir la lueur orange du four ; c'est la source principale (orange `#FF7A2F` et ambre `#E8A05A`), comme la vitrine blanche pour le konbini. Le reste est sombre.
- **Visible depuis la place** (par la porte de quai, dans une profondeur de décor de quelques studs, ou dehors dans la cour devant l'usine) : un **four** (creuset) avec du métal en fusion qui coule dans une rigole (Neon orange) ; un **pont roulant** (rail, chariot, chaînes, creuset suspendu) qui va et vient lentement ; **2 bras robotiques** industriels (pistons, câbles) au-dessus de l'**enclume** ; un **marteau-pilon** qui frappe en rythme avec une gerbe d'étincelles à chaque coup ; des **cuves de trempe** qui fument ; des râteliers d'armes ; des fûts, des palettes.
- **Le lien avec le jeu** : un **réacteur de faille** (cuve vitrée où tourbillonne une énergie violette `#8A3FFF`, câbles vers le four) : c'est l'énergie de la faille qui permet de forger les armes. Seul élément violet du lieu.
- **`Comptoir`** : le **guichet de réception** de l'usine (établi de métal sous un petit auvent, écran cyan, sonnette), à la place exacte du repère actuel `Nexus.Jeu.Stations.Forge.Comptoir`, qui ne bouge pas.
- **Enseignes** en police NÉON : **TETSU FORGE** en tubes orange-ambre, fixée sur le haut de la façade ; **フォージ** en cyan, verticale, sur une cheminée ou l'angle.
- **Bâtiment (FAIT le 2026-12-16, T2c.18 ; v4 le même jour)** : `tools/blender_forge_usine.py`, fichier Blender `Riftborn-modeles\nexus\forge-usine\forge-usine-v4.blend` (v3 dans `forge-usine.blend`), asset 101408313572841 (arrivé à l'échelle 44,13, calculée sur la boîte du béton ; repère Roblox = (−x, z, y) Blender, sans rotation). La v3 (tôle rouillée, sheds) a été refusée (« trop rouillé », « tout en triangle ») et reste dans `Forge.Usine_v3` jusqu'au merge. v4 : toit plat à acrotère (16,35) chargé de matériel (groupes de ventilation et gaines, réservoirs, écran sur pieds `Ecran` recouvert d'une pub dans `nexus.luau`, antenne, parabole, câbles) ; bardage de panneaux composites anthracite à joints nets, quelques-uns dépareillés, une plaque tordue, un manquant ; béton banché (`Beton` : UV en boîte, 1 carreau = 8 studs, SurfaceAppearance avec les cartes 115991655600509 couleur, 115579842022166 normale, 97919824931948 rugosité, tirées de Concrete Wall 008 comme les murs v5) ; usure sans rouille (autocollants, tags, suie sous les grilles ; rouille en points) ; LED fines en MeshParts à part (`Neon_LedOrange` à la porte et aux bagues des cheminées, `Neon_LedCyan` au bord des toits, à l'auvent, à l'antenne) ; cheminées en conduit d'acier gris foncé avec bride, 2 bagues à feux, haut noirci, échelle sur celle de x 9, balise rouge ; passerelle, escalier et tuyaux galvanisés. 3 924 triangles en 23 MeshParts. Pivot à l'origine, au sol, au milieu de la façade (z 0), façade vers −Z ; annexe côté −X, porte de quai côté +X. `Collisions` (halle jusqu'à 16,35 avec la niche fermée, annexe, escalier ; le passage vers le `Comptoir` reste libre), 2 panneaux キケン (Part + SurfaceGui). Ancres inchangées depuis la v3 (Attachments de la Part `Ancres`, repère du modèle, attribut `PlaceLibre` = X × hauteur × Z) : `Ancre_Four` (17,3 ; 0 ; 3,3), `Ancre_Enclume` (11,8 ; 0 ; 3,3), `Ancre_PontRoulant` (14,5 ; 7,2 ; 3,0), `Ancre_Reacteur` (−15 ; 0 ; −4,5), `Ancre_Fumee1` (17 ; 36 ; 28), `Ancre_Fumee2` (9 ; 36 ; 28), `Ancre_EnseigneNom` (7 ; 12,9 ; −1,2), place 26 × 3,4, `Ancre_EnseigneKana` (−20,4 ; 14,4 ; −1,0), place 2,4 × 11,4. Rendus : `Riftborn-references\visuels\forge\rendus\Q\usine_*_v4.png`.
- **Emplacement (T2c.29h, 2026-12-29)** : façade parallèle au segment de la Grand-Rue qui passe devant (avant : 16° de travers), et cour pavée ouverte à gauche autour du marteau-pilon, avec le fourgon garé au fond. L'impasse des Cuves y débouche : deuxième accès depuis la rue de la Fêlure. Dix îlots voisins déplacés par la « Retouche » de `plan_nexus.py` ; leur état d'origine (`avant`) est rejoué à blanc par `nexus.luau`, donc le reste de la ville ne change pas.
- **Usine v5, style Shibuya (FAIT le 2026-12-29, T2c.29g ; remplace l'habillage de la v4)** : même forme, mêmes ancres, même pivot. Panneaux clairs et aluminium aux couleurs des immeubles posés, angles arrondis (annexe rayon 4, halle rayon 1,5), bandeaux de verre bleu nuit, nez d'étage à LED, vitrine à lames derrière le guichet, banque arrondie qui habille le `Comptoir` (devenu invisible, collision gardée), garde-corps vitrés. Le feu reste la signature : portail LED orange, bagues des cheminées, enseigne ambre sur bandeau sombre. Plus de béton brut, de tuyaux en façade, de tags ni de rouille. 3 064 triangles en 13 MeshParts sans texture, asset **123868393746542**, fichier `forge-usine\forge-usine-v5.blend`, assemblage par `tools/map/forge_usine.luau` ; la v4 reste dans `Forge.Usine_v4`. Les machines du lot R sont inchangées. Rendus : `Riftborn-references\visuels\forge\rendus\Q\usine_*_v5.png`.
- **Machines et enseignes (FAIT le 2026-12-16, T2c.19)** : `tools/blender_forge_machines.py` (enseignes : `enseignes_forge()` dans `tools/blender_enseignes.py` ; glyphes フォージ ajoutés à `tools/police_neon.py`), fichier Blender `Riftborn-modeles\nexus\forge-machines\`, asset 105009392275991 (pièces recalées sur les centres de `forge_machines.json` : position (−x, z, y), sans rotation). `DecorModels.Nexus.Forge` : `Four`, `Enclume`, `PontRoulant` (`Chariot`, `Creuset`), `Reacteur` (`Coeur`), `MarteauPilon` (`Tete`), `BrasRobot` (`Bras_1`, `Bras_2`, `Pince`), `Cuve`, `Ratelier`, `Enseigne_Nom` (TETSU FORGE orange souligné d'ambre, demi-tubes tournés vers la rue), `Enseigne_Kana` (フォージ cyan) ; de 266 à 1 374 triangles par modèle. Pivot au sol, au milieu, devant (face −Z) ; les sous-Models mobiles ont leur articulation pour pivot. Pose : pivot = ancre − (0, 0, P/2) (ancres au centre de leur place) ; enseignes à ancre − h/2 ; bas du pont roulant (creuset) à 6,4 pour passer sous le volet, Four ≤ 6 et Enclume ≤ 5,1 de haut. Machines de la cour avec une Part `Collision`. Rendus : `Riftborn-references\visuels\forge\rendus\R\`.
- **Intégration (FAIT le 2026-12-16, T2c.20)** : section 4 de `tools/map/nexus.luau`. Usine posée au pivot `CFrame.lookAt((−86, 0, 0), (−85, 0, 0))` du repère Nexus ; machines posées sans rotation dans le repère Usine (pivot = ancre − (0, 0, P/2), enseignes à ancre − h/2), sauf `BrasRobot` tourné de −90° vers la porte autour de son socle. Lumières : feu du four (niche, courte portée), lampe de quai cyan, écran du guichet, reflets du feu sur le haut des fûts, balises qui clignotent, lueurs des bouches. Fumée gris chaud et braises aux `Ancre_Fumee*`, vapeur de la cuve. Animations (`NexusDecor`) : `Chariot` et `Creuset` en `NexusVaVient` (axe X, 4,2, 14 s, même phase), `Tete` en `NexusFrappe` (course 2, 2,4 s, gerbe `Etincelles` à l'impact), bras robot en `NexusChaine` (cinématique directe : `Bras_1` X ±12°, `Bras_2` X ±18°, `Pince` Y ±35°, 6 s ; chaque articulation entraîne les suivantes), `Coeur` en `NexusTourne` (40°/s), `Neon_Orange` en `NexusFeu`, `Lettre_7` de l'enseigne en `NexusGresille`. Pub CHROME+ sur l'écran du toit (tirage à graine fixe : la suite des pubs du reste du Nexus ne change pas).
- Sons plus tard ; pour l'instant, mouvements : pont roulant (`NexusBalance` ou nouveau tag), marteau-pilon et étincelles (`NexusDecor`), fumée et braises des cheminées.

### 5.4 Boutique (est) : le konbini **24/7 RIFT-MART** (revu le 2026-12-09)

> **Épicerie v5, style Shibuya (FAIT le 2026-12-29, T2c.29i ; remplace le konbini et ses étages en conteneurs décrits plus bas)**. L'enseigne, le picto et la police NÉON sont gardés.
> - **Bâtiment** : panneaux clairs et aluminium, vitrine à l'angle arrondi côté ouvert de la rue (est du modèle, −X), tourelle « OPEN 24H » avec un onigiri qui tourne, étal de fruits sous un store, caisse, entrée vitrée, deux distributeurs, écran de pub sur le toit. On ne le visite pas.
> - **La pauvreté se voit dans les détails** : la boutique est belle, mais le robot vendeur est cabossé et rafistolé, les rayons sont à moitié vides, un cageot est vide et le I de RIFT grésille. Pas de pancarte (refusée par le développeur).
> - **Scripts** : `tools/blender_epicerie.py` (modèle, retourné en miroir à l'export), `tools/map/epicerie.luau` (assemblage, asset 128705000316537), `tools/map/nexus.luau` section 5 (pose, collisions, lumières). Place : `DecorModels.Nexus.Boutique.Epicerie`. `Konbini` et `Abords` restent en réserve.
> Remplace l'échoppe en conteneurs (ancienne idée « plateforme »). Référence du développeur : une rue de karaokés la nuit, avec une enseigne en double trait de tube rose suspendue au-dessus du passage, des katakana verticaux en cyan, un pictogramme en néon et des lanternes. **On en reprend l'ambiance et le principe, pas le lettrage ni les noms.**

- **Le lieu** : une supérette de nuit (konbini) au rez-de-chaussée d'un immeuble du kit, plus large que les autres commerces (environ 3 modules). La façade est en verre, éclairée de l'intérieur d'un **blanc bleuté froid** qui tranche avec le rose et le cyan de la rue. Derrière le verre : des étagères pleines et en désordre, des frigos lumineux, la caisse. Façon ville basse pauvre : verre rayé, affichettes scotchées, grille de sécurité à moitié tirée, rideau de fer relevé, auvent en tôle, câbles, bâche.
- **`Comptoir`** : le **guichet de nuit** (petite fenêtre à barreaux avec une tablette, côté place), à la place exacte du repère actuel `Nexus.Jeu.Stations.Boutique.Comptoir`, qui ne bouge pas.
- **Enseigne principale** : **24/7 RIFT-MART** en police NÉON (ci-dessous), rose `#FF4FD8`, suspendue au-dessus de l'entrée par des câbles et des équerres, comme une arche. Une lettre grésille (`NexusGresille`).
- **Enseigne verticale** : **リフトマート** en tubes cyan `#5CE1FF`, dans un caisson étroit accroché à l'angle de l'immeuble sur 2 ou 3 étages.
- **Pictogramme néon** : un bol de ramen fumant (tubes rose et ambre), à côté de l'entrée.
- **Abords** : distributeur de boissons à l'écran allumé, lanternes en papier ambre sous l'auvent, caisses de livraison, poubelles et sacs, chevalet « OUVERT 24H », flaques qui reflètent le rose.
- Lumière : la vitrine et les enseignes éclairent la rue (DA § 2.2) ; pas d'autre trait de néon. Le sol devant reste bien lisible.

**Références ajoutées par le développeur** (`Riftborn-references\visuels\boutique\ref-boutique-1..3.jpg`), à suivre au plus près :
1. **Bâtiment empilé** : le konbini n'est pas un simple rez-de-chaussée. Au-dessus, des modules ajoutés de travers (un étage en conteneur, une petite tour vitrée avec un toit à chevrons jaunes et noirs), des passerelles, des panneaux de couleurs mêlées (sarcelle, orange, jaune-noir sur le métal sombre), des petits écrans et de petites enseignes accrochées partout. Silhouette haute et rafistolée, qui se repère de loin.
2. **Devanture chaude** : un long **bandeau lumineux** au-dessus de la vitrine (fond ambre et jaune, pictos des produits : onigiri, canette, ramen, piles), un comptoir ouvert sur la rue avec des tabourets, des **guirlandes d'ampoules** tendues au-dessus de la rue, des lanternes, de petites enseignes verticales en kanji et katakana.
3. **Néons dessinés au trait** : le pictogramme ramen est un dessin au trait en tube (pas un logo plein), les lettres verticales sont empilées comme sur une enseigne de motel, et le sol mouillé devant reflète le rose, le cyan et l'ambre (flaques).

Autour du konbini, l'ambre est plus présent qu'ailleurs dans le Nexus : c'est le coin chaud de la ville, mais les 80 % de sombre restent.

**Police NÉON** (police d'enseigne, à côté de FAILLE qui reste la police de l'interface) : capitales géométriques un peu étroites, tracées **en double trait** (le tube suit le contour de la lettre), épaisseur égale partout, coins arrondis, légère inclinaison, petites coupures aux électrodes. Glyphes dessinés sur grille dans `tools/police_neon.py` (comme `tools/police_faille.py`), rendus en image pour validation, puis changés en tubes 3D dans Blender (une MeshPart `Neon` par lettre). Elle servira aux autres enseignes du Nexus.

Modèles : `ServerStorage.DecorModels.Nexus.Boutique` (détail et contrat : `docs/PARALLELE.md`, tour 5).

**Police NÉON et enseignes (FAIT le 2026-12-09, T2c.15)** : glyphes dans `tools/police_neon.py` (lignes médianes sur grille 7 × 10, trait de 2 ; le tube suit le contour de la lettre épaisse, coins en pans coupés, une coupure aux électrodes par boucle, inclinaison 0,14). Sortie : planche PNG et `neon_glyphes.json`, lu par `tools/blender_enseignes.py` (tubes à 6 faces sans bouchons, électrodes sombres, supports ajourés). Fichier Blender : `Riftborn-modeles\nexus\enseignes\`. Asset 74981436333360 (arrivé à l'échelle 79,34 et tourné : recalé sur les centres des pièces notés dans `enseignes.json`). `Enseigne_Nom` 25,8 × 4,47 (support en `#565E70` pour qu'il se lise de nuit), `Enseigne_Kana` 3,46 × 12,44 (équerres côté −X Roblox), `Picto_Ramen` 4,16 × 3,79. Pour une nouvelle enseigne : ajouter le texte dans `blender_enseignes.py` (`tubes_ligne` ou `tubes_colonne`), et les lettres manquantes au dict `G` de `police_neon.py`.

### 5.5 Déchetterie (sud-est)
> **Depuis le 2026-12-30 (T2c.29k), la cour se visite.** Ce bloc remplace, plus bas, tout ce qui parle de la guérite, du portail nord et du Comptoir en façade.
> - **Lieu** : portique KUZU YARD dans l'axe de la Grand-Rue, allée libre (x −7 à 7), grue et grand tas d'un côté, broyeur et tapis de l'autre, hall « RACHAT » au fond.
> - **Modèles** : `tools/blender_dechetterie_hall.py` (Portique 7 034 triangles, tas 7 730 + 4 890 + 1 390, Hall 8 610, Logo 252, Kuzu 1 242), asset 140170345038937, assemblés par `tools/map/dechetterie_hall.luau` dans `DecorModels.Nexus.DechetterieHall`, à l'échelle du jeu.
> - **Pose** : `nexus.luau` section 6 (cour, `IMPLANTATION`, `GROUPES`, `SOLIDES`) et section 6 bis (portique, hall, lumières, collisions). Le Comptoir est posé dans le hall en section 9.
> - **Portail et tas (T2c.29l)** : deux battants ouverts à 74° sur gonds, enseigne des deux côtés. Les tas sont faits de vraies pièces (épaves, cubes pressés, poutres, tuyaux, engrenages, fûts, électroménager) et remplacent `Tas_Grand`, `Tas_Moyen` et `Tas_Petit`. Le grand tas reste sous l'aimant de la grue.
> - **Derrière le comptoir** : un bloc de collision plein, du sol au plafond. Une paroi fine ne suffit pas, l'esquive la traverse.
> - **Kuzu** : corps R6 invisible habillé par les pièces Blender, tag `Vendeur`, animé par `Controllers/VendeurController` (repos, tête vers le joueur, dialogue). `StationController` ouvre la fenêtre Vendre.
> - **Captures** : `Riftborn-references\visuels\dechetterie\captures_v2\` et `captures_v3\`.

> **Matières de la ville (T2c.29m, 2026-12-31)** — `nexus.luau` section 12, dernière étape de la construction.
> - **MaterialVariant `Ville_*`** dans MaterialService (sources CC0 Poly Haven) : Route, Dalles, Crepi, Carreaux, Brique, Beton, Enduit ; la version « R » est tournée de 90° pour les angles en cylindre couché.
> - **Sol** : dalles sur les bandes droites, crépi sans sens visible sur les triangles, joints courbes autour de la place (`Rues.JointsTrottoir`). Les flaques plates sont masquées.
> - **Immeubles** : gardé, foncé ou changé, sans répéter le voisin. `IMPOSES` fixe ceux des vues validées par le développeur ; les autres sont tirés.
> - **Façades** : `Ville.FacadesVecues` (tuyaux, climatiseurs, affiches) sur les murs nus au bord des rues.
> - **Lieux (T2c.29n)** : murs clairs de la forge, de la déchetterie et de l'épicerie en `Ville_Crepi`, sans coulures. `COMPENSE` rattrape la teinte de la texture pour garder leur couleur à l'écran.
> - **Piège** : dans un immeuble, plusieurs pièces s'appellent `Corps` ; le mur porteur est la seule qui soit une `Part`.

- Cour de 50 × 40 entourée de grilles et de tôles.
- **Tas de ferraille** : débris de combat (plaques, tuyaux, morceaux d'armes cassées, carcasses de machines), avec quelques pièces néon cassées qui clignotent.
- **Broyeur** : grande trémie, 2 rouleaux dentés qui **tournent**, lumière violette dans la fente.
- **Tapis roulant** qui mène les débris au broyeur : des caisses et des pièces **avancent** et bouclent.
- **Grue magnétique** : bras sur un pivot, aimant au bout, qui **pivote** lentement au-dessus des tas.
- `Comptoir` : cabine avec une **balance holographique** (plateau qui pèse les objets), face à l'allée.
- Enseigne : **DÉCHETTERIE**.
- **Casse KUZU YARD (FAIT le 2026-12-17, T2c.14)** : modèles `tools/blender_dechetterie.py` (maquette en blocs : `tools/blender_dechetterie_blocs.py` ; enseignes : `enseignes_casse()` dans `tools/blender_enseignes.py` ; glyphes ジャンク ajoutés à `tools/police_neon.py`), fichier Blender `Riftborn-modeles\nexus\dechetterie\`, asset 102508390627121 (inséré réduit d'un facteur 0,693 : tailles remises d'après `dechetterie.json`, position (−x, z, y), sans rotation). `DecorModels.Nexus.Dechetterie`, 27 modèles : `Guerite` (`Balance`, `Gyrophare`), `Broyeur` (`Rouleau_1`, `Rouleau_2`), `Tapis`, `Grue` (`Fleche` > `Crochet`), `Tas_Grand`, `Tas_Moyen`, `Tas_Petit`, ferraille réutilisable (`Carcasse_Voiture`, `Carcasse_Mecha`, `Balle`, `Fut`, `Pneu`, `Plaque`, `Tuyau`, `Moteur`, `Neon_Casse`, `Ecran_Casse`, `Conteneur`, `Palette`), clôture (`Grillage`, `Tole`, `Portail`, `Barriere`), `Projecteur`, `Brasero`, `Enseigne_Nom` (KUZU YARD, tubes verts `#2BFF5E` en jeu), `Enseigne_Kana` (ジャンク rose). 12 300 triangles en tout, 2 930 au plus (KUZU YARD), 605 au plus pour un morceau de ferraille. Pivot au sol, au milieu, devant (face −Z) ; repères en attributs de Model (`Grue.Poulie`, `Grue.Projecteur`, `Tapis.Bas`, `Tapis.Haut`, `Broyeur.Fente`, `Guerite.Ecran`).
- **Pose** : section 6 de `tools/map/nexus.luau`. Tout est calé sur `COMPTOIR_DECHETTERIE` (le même CFrame que la station de la section 9) : déplacer la casse = changer ce CFrame. La table `IMPLANTATION` est générée par `implantation_luau()` du script Blender (la même que ses rendus de nuit). Guérite derrière le Comptoir, grand tas qui dépasse entre la guérite et l'enseigne, grue à gauche ; contre-jour : 2 braseros derrière les tas, projecteur vert du sud-est braqué sur le dos du grand tas, lueur violette derrière les rouleaux. Devant la guérite : flaque d'huile, 2 plots, une palette. Collisions : 4 côtés de clôture et un pan derrière le Comptoir (Parts `Collision` invisibles), barrière du portail nord. Rendus : `Riftborn-references\visuels\dechetterie\rendus\`.
- **Animations** : grue en `NexusGrue` (prise sur le grand tas, rotation, pose sur le petit, retour ; câble en Beam), rouleaux en `NexusTourne` (axe X, ±80°/s), débris du tapis en `NexusTapis`, balance holographique en `NexusFlotte`, gyrophare en `NexusTourne`, feux rouges et voyants en `NexusClignote`, braseros en `NexusFeu`, une lettre de chaque enseigne et les néons cassés en `NexusGresille`.

### 5.6 Centre d'entraînement (bout de la rue de la Fêlure)
Depuis le 2027-01-01 (T2c.31), remplace l'arène ronde provisoire. Labo de recherche cyberpunk, touche de dojo légère. Refusés par le développeur, ne pas les remettre : statues géantes, arbres sous cloche, torii, bras métalliques, drones, façade d'immeuble avec silhouettes, écrans à simple tracé, cristaux et éclairs dans les cuves.
- **Modèle** : `tools/blender_centre.py` (v13), `tools/textures_centre.py`, `tools/ecrans_centre.py` (images des écrans) et `tools/logo_centre.py` (logo : poing, hexagone, faille), asset 129186206215625, 67 pièces, 28 600 triangles, hall de 140 × 178.
- **Pose** : `tools/map/centre_entrainement.luau`, à lancer après `nexus.luau` (21 immeubles retirés, sans changer le tirage du reste de la ville). Il pose aussi les matières `Centre_*`, les collisions simples, les lumières sans ombre et les écrans.
- **Zones** : arène de rayon 31 avec gradins, 8 box de frappe, 4 cercles d'esquive de rayon 16, piste de dash à 6 arches.
- **Repères** : `Entrainement.Mannequins` contient `Mannequin1` à `8` (un par box) et `Sparring1` à `4` (un par cercle ; tout emplacement dont le nom contient « sparring » attaque). `Entrainement.Zone` couvre le hall.
- **Lasers** (`LaserService`) : un rideau rouge par arche, sur les repères `Entrainement.Lasers.Laser1` à `6` (axe X = sens de la piste). Traversé en esquivant : rien ; sinon 8 dégâts, jamais mortels.
- **Défis** (`ChallengeService`, config `Data/Challenges`), à la borne `Jeu.Stations.Defis.Comptoir` (touche F), note de S à D : Réflexes (piste chronométrée depuis `Entrainement.Depart`, +3 s par laser touché), Esquive (sparring de plus en plus rapide, 45 s ou 3 touches), Frappe (dégâts en 20 s sur un mannequin réservé, sans le bonus de Force).
- **Records** (`RecordService`) : les 5 meilleurs de chaque défi sur `Entrainement.EcranRecords`, gardés dans un OrderedDataStore par défi (stores `_Studio` à part pour les tests).

### 5.7 Ruines et vide (pourtour)
- **Tours brisées** : blocs hauts, fenêtres en bandes sombres, quelques fenêtres éclairées en bleu, armatures qui dépassent. **Leur sommet coupé flotte** 10 à 20 studs au-dessus, et tourne très lentement.
- **Îlots de débris** dans le vide : rochers et morceaux de rue qui flottent à différentes hauteurs, certains avec un lampadaire encore allumé.
- **Faille dans le ciel** : grande déchirure violette au loin (au nord, derrière les portails), qui pulse lentement. Elle se voit de partout et donne la direction des missions.
- Cendres et poussière d'énergie qui montent du vide.

## 6. Animations (tags pour `NexusDecor`)

Le lot K pose les tags sur les pièces (ou les Models) et les réglages en attributs. `NexusDecor` les anime côté client. Rien n'est animé à plus de 250 studs de la caméra.

| Tag | Effet | Attributs (valeur par défaut) | Exemples |
|---|---|---|---|
| `NexusTourne` | rotation continue | `Vitesse` (°/s, 20), `Axe` (`"Y"`) | anneaux du cristal, anneau intérieur des portails, rouleaux du broyeur, sommets de tour, vitrines |
| `NexusFlotte` | monte et descend | `Amplitude` (1), `Periode` (4 s) | cristal, débris, sommets de tour, objets des vitrines |
| `NexusPulse` | la lumière respire | `Periode` (2 s), `Min` (0,4) | néons, fissures, foyer de la forge, grille d'entraînement |
| `NexusGresille` | clignote et se décale (écran abîmé) | `Frequence` (0,3) | hologrammes, écrans, enseignes |
| `NexusTapis` | avance en boucle sur un trajet | `Vitesse` (4), `Longueur` | caisses du tapis roulant |
| `NexusBalance` | va-et-vient autour d'un pivot | `Angle` (25°), `Periode` (6 s) | grue, bras de la forge |
| `NexusGrue` | cycle de grue : descend l'aimant, tourne la flèche, redescend, revient | `Angle` (°, 0), `Descente1` (4), `Descente2` (4), `Periode` (26 s) | grue de la déchetterie (sous-Models `Fleche` et `Crochet`, axe Y) |

Particules (posées par le lot K dans la map) : étincelles bleues (forge), tourbillon aspiré (portail ouvert), poussière d'énergie (cristal, portails), cendres (vide), cendres orangées (aperçu de la ville dans le portail ouvert).

## 7. Interface (lot M)

### 7.1 Style commun (`UiStyle`)

> **Style « Enseignes » (2026-12-31, remplace peu à peu les cadres à coins coupés).** L'interface reprend les enseignes du Nexus : fond nuit `#0A1024`, cadre arrondi violet `#9D7BFF` avec un halo, bandeau violet à gauche avec un kanji. Bouton principal ambre `#FFB347`, combat et XP cyan, vie corail `#FF6B6B`, or jaune. **Pas de rose pétant.**
> - **Kanji** (`UiStyle.Kanji`) : chacun est le mot juste pour la fonction, jamais un signe au hasard. 波 vague, 命 vie, 能力 stats, 所持品 inventaire, 鍛冶 forge, 任務 missions, 図鑑 codex, 店 boutique, 設定 réglages, 帰還 retour au Nexus. Le nom français est toujours écrit à côté.
> - **Pas de cadre dans le HUD** (demande du développeur, 2026-12-31) : icônes, kanji, barres et armes posés sur le jeu, avec un contour nuit (`UiStyle.outline`, `barePicto`). Seule l'enseigne de vague garde un cadre, propre au jeu : plaque penchée, fendue en deux par la faille (image 113779675373694, kanji compris ; le titre et le nombre sont écrits par le jeu). Ombre douce (`UiStyle.softShadow`, image 97178255960144) derrière les onglets, les armes et l'esquive.
> - **Alertes** (`AlertsController`) : compteur de coups (blanc, jaune à 10, orange à 25, rouge à 50), lueur rouge au bord sous 25 % de vie, annonce de vague simple, et pour un boss la faille du ciel de la Ville envahie qui s'ouvre. Préférer discret et propre à grand et voyant.
> - **Pièces** : `UiStyle.sign`, `band`, `kanji`, `picto` (17 pictogrammes, image 118522480869567), `bar`, `keyBadge`.
> - **Écrans pleins, sans panneau** (`ScreenKit`) : voile nuit, le reste de l'interface caché, un seul écran ouvert à la fois (attribut `EcranOuvert` du joueur).
> - **Faits** : HUD de combat, barre d'armes, onglets du joueur, stats, forge. **À passer dans ce style** : autres stands, portails, écran titre, défaite, fin de mission.
- Fond des panneaux : `#0B0618` à 15 % de transparence ; bord fin (1 à 2 px) en cyan `#5CE1FF` ; **coins coupés** à 45° (cadres anguleux) ; légère lueur extérieure.
- Titres : police sur mesure **FAILLE** (`tools/police_faille.py`) : capitales anguleuses, très grasses, coins coupés en haut à gauche et en bas à droite, italique, et une faille qui fend chaque mot à mi-hauteur (moitié haute décalée vers la droite). Lettres en images (planches `rbxassetid://78154704923921` et halo `rbxassetid://139841380397373`). Si un caractère manque à la police, le titre passe en **Sarpanch 900 en italique**. Petits textes en gras et chiffres (statut, compteurs, nombres de dégâts) : Sarpanch 700 en italique. Texte courant : Builder Sans, droit et lisible, blanc bleuté `#DCEBFF`.
- Accent : bleu `#2E8BFF` (boutons, sélection), violet `#8A3FFF` (faille, mission), rouge `#FF3B5C` (dégâts, échec).
- **Titres en néon** (`UiStyle.neon`, posé par `UiStyle.title`, rendu par `FailleFont`) : dégradé chrome dans les lettres (clair en haut, cassure nette au milieu, rose-violet en bas), double halo qui vacille parfois comme un vieux tube, reflets rose `#FF2E9A` et cyan décalés de chaque côté. Allégé sur les petits textes. Titre du jeu : dégradé coucher de soleil (blanc rosé, rose, orange) et nom en katakana au-dessus, façon enseigne d'une ville sous la pluie.
- Animations : apparition en glissé de 0,25 s, lignes de balayage horizontales très discrètes, **grésillement** (décalage bleu et violet de 2 px pendant 2 images, toutes les 3 à 6 s) sur les titres seulement.
- Boutons : gros (au moins 64 px de haut), coins coupés, ils pulsent doucement et s'illuminent au survol ou à la sélection manette, et s'enfoncent au clic.

### 7.2 Écran titre (à la connexion)
- Caméra qui tourne lentement autour du cristal (rayon 90, hauteur 50, un tour en 60 s).
- Au centre : **RIFTBORN** (très grand, grésillement), sous-titre **LA DERNIÈRE FAILLE**, puis le bouton **ENTRER**.
- Fondu au noir de 0,6 s, puis caméra normale sur le personnage au spawn.

### 7.3 HUD de mission
- Tout en haut au centre, à la hauteur de la barre de Roblox : enseigne **VAGUE 7** (波) avec le nombre d'ennemis restants ; collée dessous, la barre de vie du boss avec son nom dedans.
- En haut à droite : **Réglages**, et dessous **Rentrer au Nexus** (en mission ; la liste des joueurs de Roblox est alors cachée, elle le couvrirait).
- Pause : le nombre devient un compte à rebours en ambre (« 4 s »).
- Bas : armes à gauche, niveau / vie / XP / or au centre (命), esquive à droite. À gauche, au milieu : les onglets Inventaire, Stats, Missions, Codex, puis Boutique (`TabsController`), cliquables directement. Tous ces blocs restent affichés au Nexus.
- Au toucher : armes à droite sous « Rentrer au Nexus », Course et Esquive en boutons ronds autour du saut ; le centre de l'écran reste libre.
- Écran Stats : pentagone au centre, stats autour, voile nuit sur tout l'écran. Force ambre 力, Vitalité rouge 体, Agilité cyan 速, Esprit violet 心, Énergie vert 気 ; remise à zéro 初期化. Les nombres sont en Builder Extended : le 0 barré de FAILLE se lit mal en petit.
- Écran de la forge : les armes en cases penchées à gauche (所持品, ou 設計図 pour les plans), bord ambre pour celle qu'on a choisie ; elle est couchée en grand au centre, en 3D, 鍛冶 derrière, ses dix niveaux dessous ; onglets Améliorer 強化 et Fabriquer 製作.
- Défaite : grand **MISSION ÉCHOUÉE** en rouge, puis « Vague atteinte : 12 » et « Retour au Nexus… ».
- Caché au Nexus.

### 7.4 Panneau de portail (dans le monde)
- Au-dessus de chaque portail : nom de la mission en grand, puis un badge d'état : **OUVERT** (cyan), **DÉCOMPTE 7** (bleu qui pulse), **EN MISSION** (violet), **SCELLÉ** (gris, avec un cadenas hexagonal).
- Joueurs dans le cercle : « 2 / 4 » avec 4 petits losanges qui s'allument.
- Dans le cercle : au centre de l'écran, **DÉPART DANS 7** avec un anneau qui se vide, puis un flash violet au départ.

### 7.5 Fenêtres des stands
- Fenêtre centrale (environ 720 × 460, adaptée au mobile), en-tête avec le nom du stand et une icône simple, onglets à gauche, bouton X en haut à droite.
- Contenu pour l'instant : **BIENTÔT DISPONIBLE** (grésillement), sur un fond de grille.
- Forge : onglets Fabriquer, Améliorer. Boutique : Acheter. Déchetterie : Vendre.

## 8. Passe Blender (le vrai style)

La maquette en Parts (T2c.1) sert à valider le plan et les repères. Ensuite, chaque grand élément est **modélisé dans Blender** pour donner au Nexus un vrai style, puis il remplace ses blocs dans la maquette. **Un élément à la fois**, montré au développeur (rendus Blender sous plusieurs angles, puis capture dans Studio) et validé avant le suivant.

**Style des modèles :** stylisé, façon animé, pas réaliste. Silhouettes nettes et lisibles de loin, arêtes biseautées, formes un peu exagérées (anneaux épais, pointes, cassures franches). Usure visible : éclats, fissures, plaques tordues, armatures qui dépassent. Textures sobres, cuites dans la couleur (dégradés doux, bords plus clairs, creux plus sombres), aux couleurs de la palette.

**Les lumières restent dans Roblox :** les bandes néon, les fissures lumineuses, les surfaces de portail et le cristal sont des **MeshParts à part**, en matériau `Neon` (ou `ForceField` pour les hologrammes), et non des textures émissives : c'est le Bloom de Roblox qui les fait rayonner. Les pièces qui bougent (anneaux, rouleaux, bras, grue, sommets de tour) sont aussi des MeshParts à part, pivot sur leur axe, pour recevoir les tags d'animation.

**Circuit (le même que la statue de la ville) :**
1. Modèle dans `C:\Users\alice\Documents\Roblox\Riftborn-modeles\nexus\<element>\<element>.blend` (hors git).
2. Export FBX (textures intégrées, unité : stud, moins de 20 000 triangles par MeshPart, textures de 1024 au plus) dans `Riftborn-uploads\nexus\<element>\`.
3. Envoi par Open Cloud (asset Modèle), insertion, puis vérification par liste blanche (comme pour la Toolbox).
4. Rangement dans `ServerStorage.DecorModels.Nexus.<Element>`, avec le pivot noté (centre du bas, face vers −Z).
5. `tools/map/nexus.luau` pose le modèle à la place de ses blocs. On règle à la main la `Color` des MeshParts (teinte moyenne) et l'ancrage, puis on remet les tags et les attributs d'animation. Les repères de `Nexus.Jeu` ne bougent pas.

**Ordre des passes (revu le 2026-12-09, Nexus en ville) :** (1) **kit d'immeubles** (FAIT le 2026-12-09 : asset 113368697607988, rangé dans `ServerStorage.DecorModels.Nexus.Kit` ; pivot de chaque module en bas, au milieu, devant, −Z vers la rue ; murs `Mur_*` teintés par `SurfaceAppearance.Color`, détails `Details_*` en texture couleur ; centres Blender dans `kit-immeuble/modules.json` ; utilisé par la section 8 de `tools/map/nexus.luau` pour les façades côté rue ; **murs retexturés le 2026-12-16** (`tools/blender_murs.py`) : l'ancienne texture étirait son bruit en hauteur (aspect « planches de bois », refusé) ; béton sombre et usé, grain non étiré, taches d'humidité, fissures irrégulières, joints aux bords du module, rouille sous les appuis, suie au-dessus des fenêtres, affichettes et autocollants en bas, 3 versions par module dans `Kit.Variantes.<Mur_*>.Variante_1..3`, choisies par la position du mur (`habillerMur`, sections 5 et 8) ; **murs v5 le 2026-12-16** (`tools/blender_temoin.py`, la v4 « peinte » a été refusée) : béton photo CC0 de Poly Haven (Concrete Wall 008, béton banché à trous de tirants, mélangé par zones à Concrete Wall 006, sombre et taché ; textures dans `Riftborn-modeles/textures/polyhaven/`), cuit avec `ColorMap`, `NormalMap` (relief des joints et des pores) et `RoughnessMap` (bandes mouillées et coulures presque lisses, où les néons se reflètent), coulures sous les appuis et suie au-dessus des fenêtres à bord net ; ids des cartes en annexe de `docs/DECISIONS.md` (v3 gardée pour un retour en arrière). **Murs v7 le 2026-12-17** : béton v6 (coulures irrégulières, taches sombres à bord adouci) et plaques de brique des détails d'étage redessinées (`tools/retouche_briques.py` : briques sombres et sales, bord d'enduit cassé avec son ombre, briques manquantes), ids en annexe de `docs/DECISIONS.md` (v5 gardée pour un retour en arrière). **Fouillis de façade** (`fouillisFacade`, section 8) : tuyau de descente, climatiseurs, grille d'aération, boîtier électrique, parabole (`Kit.Facade`, asset 134672054266829, 284 triangles pour les 5 pièces), enseignes verticales à katakana et affiches déchirées (`tools/textures_facade.py`, marques inventées), faisceaux de câbles en Beams ; tirage par la position de la façade, à part des autres tirages. Coût : +21 900 triangles (+4,9 % sur le Nexus), FPS inchangé) : modules d'étage (fenêtres allumées, à barreaux, condamnées par des planches, climatiseur), rez-de-chaussée à rideau de fer et auvent, corniche, plaques de brique sous l'enduit tombé, cabane de tôle sur étais, enseigne en caisson, tuyau, citerne (`Riftborn-modeles\nexus\kit-immeuble\`, rendu `rendus/immeuble_exemple_v1.png`) ; (2) étals du marché (FAIT le 2026-12-09 : asset 96180507204967, `ServerStorage.DecorModels.Nexus.Etals` : `Etal_Nouilles`, `Etal_Pieces`, `Etal_Bric` en texture couleur et `Bache_*` teintées ; même pivot que le kit d'immeubles ; centres dans `kit-immeuble/etals.json`) ; (2 bis) **grand escalier des portes** (FAIT le 2026-12-09 : asset 110454558951396, `ServerStorage.DecorModels.Nexus.Escalier`, script `tools/blender_escalier.py`, fichier `Riftborn-modeles\nexus\escalier\`) : 2 volées de 6 marches et un palier à +3 (profil changé, validé par le développeur), dalles de pierre claire ébréchées, nez de marche en métal, murets de béton à piliers, mains courantes, 2 lampadaires, herbes ; 6 MeshParts, 2 800 triangles en tout, sans collision (blocs invisibles `Collision` qui suivent les marches et les murets, section 2 de `tools/map/nexus.luau`) ; (3) cristal de faille et ses anneaux ; (4) portails ; (5) forge ; (6) boutique et déchetterie.

**Légèreté (demande du développeur, 2026-12-09) :** on est dans Roblox, les modèles doivent rester légers en triangles. Pas de biseaux en géométrie (l'éclat des arêtes est cuit dans la texture), tubes à 6 faces, pas de petits détails invisibles en jeu ; compter les triangles de chaque MeshPart avant l'export.

### Kit Shibuya (T2c.30, 2026-12-18)

Remplace le kit d'immeubles de 2026-12-09 pour le style Shibuya (immeubles modernes aux angles arrondis, lumineux). Script `tools/blender_kit_shibuya.py` (`construire_kit()`, `apercu()`, `scene_nuit(v)`, `scene_vraies_couleurs(v)`, `exporter_kit()`), fichier `Riftborn-modeles\nexus\kit-shibuya\kit-shibuya.blend`, rendus dans `kit-shibuya\rendus\`, asset **98191876790402**, rangé dans `ServerStorage.DecorModels.Nexus.KitShibuya`.

- **Contrat avec `nexus.luau`** : `Riftborn-modeles\nexus\kit-shibuya\modules.json` (types, tailles, centres des pièces et ancres en repère Roblox, rôles et couleurs). Chaque module est un `Model` dont le `WorldPivot` est l'origine : **en bas, au milieu, devant** (plan de façade), façade vers **−Z**, droite vue de la rue = −X. Attributs : `Type`, `Largeur`, `Hauteur`, `Rayon` (angles, tour), `Ancre_<nom>_Centre` (Vector3, repère du module) et `Ancre_<nom>_Taille` (Vector2) pour les écrans et enseignes SurfaceGui.
- **Gabarit** : rez-de-chaussée 12, étage 9,5, fenêtre 4 × 5 à allège 3, porte 3 × 7 (double 6 × 7), dessous de marquise 9. Largeurs 6 et 8 : toute façade paire de 18 à 34.
- **Modules (41)** : `Etage_Panneau|Bandeau|Verre|Balcon|Clim_6|8`, `RDC_Vitrine_6|8`, `RDC_Porte_6`, `RDC_Double_8`, `Marquise_6|8` (même CFrame que le rez-de-chaussée), `Acrotere_6|8`, `Terrasse_6|8` (retrait de 3 des étages au-dessus), `Ecran_Cadre_8|12|18x19` (remplace 2 étages ; ses attaches dépassent de 0,6 au-dessus), `Toit_Enseigne_12`, `Toit_Ecran_16`, `Toit_Edicule` ; angles en quart de cercle `Angle_R6|R9|R12_RDC|Verre|Bandeau|Acrotere` (pivot au centre de courbure, de la façade avant à la façade de droite ; tourner de 90° pour l'autre coin) ; tour ronde repère `Tour_RDC|Etage|Couronne` (rayon 10, pivot au centre ; tourner chaque étage d'un multiple de 22,5° pour varier les fenêtres).
- **Pièces par rôle** (une MeshPart chacune, sans texture) : `Corps` (panneaux clairs, SmoothPlastic `#E6E4DE`), `Alu` (meneaux, nez, appuis, Metal `#AEB6C4`), `Cadre` (menuiseries, socles, fonds d'écran `#2A3040`), `Verre` (bleu nuit, Glass `#1C3166`), `Vitre` (vitrines, portes, garde-corps, Glass transparent 0,6), `Lumiere` (fenêtres allumées et fonds de vitrine, Neon `#DCEBFF`), `LED` (bandes d'arête, Neon `#5CE1FF`, facultatives). Pas de collision : les blocs `Collision` restent dans `nexus.luau`, comme le volume plein derrière les façades.
- **Couleurs validées par le développeur le 2026-12-18** sur le rendu de nuit `rendus\apercu_3_angle_tour.png` : fenêtres allumées blanc bleuté, verre bleu nuit, LED cyan. `nexus.luau` peut teinter `Lumiere` par immeuble ou l'éteindre (Glass `#1C3166`).
- **Légèreté** : 356 triangles au plus par module (tour), 4 222 pour tout le kit.

## 9. Noms et repères

Les repères de `Nexus.Jeu` et les attributs des portails sont dans les contrats du tour 4 (`docs/PARALLELE.md`). Ce document ne les change pas.

## Matières sur mesure (2026-12-09)

Générées par l'Assistant de Studio, rangées dans `MaterialService.AssistantMaterials` (dans la place, pas dans Rojo) et posées par la section 11 de `tools/map/nexus.luau` sur les sections Ville, Rues et Place :

| Variante | Matière de base | Où | StudsPerTile |
|---|---|---|---|
| `NexusBeton` | Concrete | murs en béton (pièces de 6 studs et plus) | 12 |
| `NexusEnduit` | Plaster | murs enduits, peinture écaillée avec la brique par plaques | 10 |
| `NexusAsphalte` | Asphalt | rues et couronne de la place | 16 |
| `NexusTour` | Concrete | tours du lointain (grille de fenêtres) | 24 |

Chaque génération a laissé 3 autres propositions (`NexusBeton1` à `3`, etc.), gardées pour essayer une autre version.


> T2c.29d — Ornieres ajoute les réparations, les fissures et les reflets stylisés. Patine porte cinq collages. Incendies regroupe cinq baies brûlées et treize enseignes verticales avec des pannes fixes. Aucun de ces décors ne bloque le joueur.

> T2c.29e — Les 13 enseignes verticales réutilisent les lettres 3D de NÉON sur les deux faces. 90 immeubles sur 224 en panne, 1 453 bandeaux éteints sur 1 713. TETSU conserve son nom ambre sur un bardage bleu pétrole.
