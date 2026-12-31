"""Moteur commun des combos d'arme en R15 (épée émoussée, katana) : calcul des poses et export .rbxmx.

Sans Blender : `poses = coup(cles, ...)` donne une pose par image (60 i/s) ; `ecrire(...)` fait le .rbxmx.
Dans Blender : tools/anim_arme_blender.py pose les mêmes poses sur le rig « __Rig ».

Repère : X = droite, Y = avant, Z = haut, sol à 0, 1 = 1 stud, proportions du R15 en jeu.
Directions (az, el) en degrés, vues du personnage : az 0 = devant, > 0 = à droite ; el > 0 = vers le haut.
Une clé décrit l'intention du geste, le reste est calculé :
  h=(x, y, z)       bassin, écart à la position debout
  t=(lacet, penché, roulis, torsion)  lacet > 0 = vers la gauche ; torsion = lacet du buste en plus du bassin
  tete=(lacet, penché)  regard, par rapport au monde
  m=(az, el, portée)    main droite vue de l'épaule ; b=(az, el) direction de la lame
  g=(az, el, portée)    main gauche ; deux = 0..1 main gauche sur la poignée
  pd, pg=(x, y, z, talon levé, lacet)  pieds, dans le repère du SOL (l'élan du coup est retiré ensuite)
Le tranchant reste dans le plan bras-lame. Le poignet plie de POIGNET degrés au plus (la main R15 est une
plaque : au-delà elle ressort du bras) ; la lame est ramenée dans cette limite.
"""
import numpy as np

HANCHE, CUISSE, TIBIA, CHEVILLE = 2.0, .822, .926, .252
EPAULE = np.array([1.0, 0, 1.763])      # articulation, depuis le bassin
CENTRE = np.array([.5, 0, -.3])         # centre de rotation du bras, depuis l'articulation
BRAS, AVANT = .428, 1.035               # centre -> coude, coude -> poignée dans la main
PARTS = {"LowerTorso": None, "UpperTorso": "LowerTorso", "Head": "UpperTorso"}
for _c in ("Right", "Left"):
    PARTS.update({_c + "UpperArm": "UpperTorso", _c + "LowerArm": _c + "UpperArm", _c + "Hand": _c + "LowerArm",
                  _c + "UpperLeg": "LowerTorso", _c + "LowerLeg": _c + "UpperLeg", _c + "Foot": _c + "LowerLeg"})
I3 = np.eye(3)
POIGNET = 38


def vec(az, el):
    a, e = np.radians(az), np.radians(el)
    return np.array([np.sin(a) * np.cos(e), np.cos(a) * np.cos(e), np.sin(e)])


def unit(v):
    return v / np.linalg.norm(v)


def rot(axe, deg):
    a = unit(np.asarray(axe, float)); t = np.radians(deg)
    k = np.array([[0, -a[2], a[1]], [a[2], 0, -a[0]], [-a[1], a[0], 0]])
    return I3 + np.sin(t) * k + (1 - np.cos(t)) * k @ k


def pchip(x, y, q):
    """Courbe lisse sans dépassement par les points (x, y) (Fritsch-Carlson), évaluée en q."""
    x, y = np.asarray(x, float), np.asarray(y, float)
    y = y.reshape(len(x), -1); h = np.diff(x)[:, None]; d = np.diff(y, axis=0) / h
    m = np.zeros_like(y)
    if len(x) > 2:
        w1, w2 = 2 * h[1:] + h[:-1], h[1:] + 2 * h[:-1]
        ok = d[:-1] * d[1:] > 0
        with np.errstate(divide="ignore", invalid="ignore"):
            m[1:-1] = np.where(ok, (w1 + w2) / (w1 / d[:-1] + w2 / d[1:]), 0)
    q = np.clip(np.asarray(q, float), x[0], x[-1]); i = np.clip(np.searchsorted(x, q, "right") - 1, 0, len(x) - 2)
    H = h[i]; u = ((q - x[i])[:, None]) / H
    return (y[i] * (1 + 2 * u) * (1 - u) ** 2 + H * m[i] * u * (1 - u) ** 2
            + y[i + 1] * u * u * (3 - 2 * u) + H * m[i + 1] * u * u * (u - 1))


def deux_os(a, b, l1, l2, vers, mou=.04):
    """Pivot a, cible b : renvoie (glissement du pivot, articulation), pliée du côté `vers`."""
    d = b - a; n = np.linalg.norm(d); plein = l1 + l2; g = np.zeros(3)
    s = mou * plein; trop = n - (plein - s)
    if trop > 0:
        g = d / n * (trop - s * (1 - np.exp(-trop / s))); d = b - a - g; n = np.linalg.norm(d)
    n = max(n, abs(l1 - l2) + .02); u = unit(d)
    v = vers - u * (vers @ u); v = unit(v) if np.linalg.norm(v) > 1e-6 else unit(np.cross(u, [1, 0, 0]))
    c = np.clip((l1 * l1 + n * n - l2 * l2) / (2 * l1 * n), -1, 1)
    return g, a + g + l1 * (u * c + v * np.sqrt(1 - c * c))


def repere(axe_bas, avant):
    """Matrice d'une pièce : -Z = axe_bas, +Y proche de `avant`."""
    z = -unit(axe_bas); y = avant - z * (avant @ z); y = unit(y)
    return np.array([np.cross(y, z), y, z]).T


def bras(sortie, cote, bassin, buste, cible, lame, main=None):
    s = 1 if cote == "Right" else -1; m = np.array([s, 1, 1])
    joint = bassin + buste @ (EPAULE * m); centre = joint + buste @ (CENTRE * m)
    glisse, coude = deux_os(centre, cible, BRAS, AVANT, -lame)
    haut = repere(coude - centre - glisse, lame); bas = repere(cible - coude, lame)
    main = bas if main is None else main
    # l'articulation Roblox est au coin intérieur du bras : décalage pour tourner autour du centre
    dec = centre + glisse - haut @ (CENTRE * m) - joint
    # poignée tenue exactement en `cible` : la main tourne autour du poignet, on compense par le coude
    poignet = cible + main @ np.array([0, 0, .275])
    dec_main = poignet - (coude + bas @ np.array([0, 0, -.76]))
    sortie[cote + "UpperArm"] = (haut, buste.T @ dec)
    sortie[cote + "LowerArm"] = (bas, np.zeros(3))
    sortie[cote + "Hand"] = (main, bas.T @ dec_main)
    return np.linalg.norm(glisse), np.linalg.norm(dec_main)


def jambe(sortie, cote, bassin, R, pied):
    s = 1 if cote == "Right" else -1; repos = np.array([.5 * s, 0, 0]); hanche = bassin + R @ repos
    x, y, z, talon, lacet = pied; Rz = rot([0, 0, 1], lacet); F = Rz @ rot([1, 0, 0], -talon)
    # le pied tourne autour de sa pointe : talon levé = cheville qui monte et avance
    pointe = np.array([0, .45, -CHEVILLE])
    ch = np.array([x, y, z + CHEVILLE]) + Rz @ pointe - F @ pointe
    genou_vers = Rz @ np.array([0, 1.0, .25])
    glisse, genou = deux_os(hanche, ch, CUISSE, TIBIA, genou_vers, .03)
    av = Rz @ np.array([0, 1.0, 0])
    c, t = repere(genou - hanche - glisse, av), repere(ch - genou, av)
    sortie[cote + "UpperLeg"] = (c, R.T @ glisse)
    sortie[cote + "LowerLeg"] = (t, np.zeros(3)); sortie[cote + "Foot"] = (F, np.zeros(3))
    return np.linalg.norm(glisse)


def portee(pli):
    """Distance épaule -> poignée pour un coude plié de `pli` degrés (0 = bras droit)."""
    return np.sqrt(BRAS ** 2 + AVANT ** 2 + 2 * BRAS * AVANT * np.cos(np.radians(pli)))


def bras_libre(sortie, cote, haut, buste, centre, cible, avant, main=None):
    """Bras dont l'épaule est posée en `centre`, plié selon la distance à `cible` (voir portee)."""
    m = np.array([1 if cote == "Right" else -1, 1, 1]); _, coude = deux_os(centre, cible, BRAS, AVANT, -avant, 1e-5)
    H, A = repere(coude - centre, avant), repere(cible - coude, avant); M = A if main is None else main
    sortie[cote + "UpperArm"] = (H, buste.T @ (centre - H @ (CENTRE * m) - haut - buste @ (EPAULE * m)))
    sortie[cote + "LowerArm"] = (A, np.zeros(3))
    sortie[cote + "Hand"] = (M, A.T @ (cible + M @ np.array([0, 0, .275]) - (coude + A @ np.array([0, 0, -.76]))))


def bras_charniere(sortie, cote, haut, buste, centre, cible):
    """Comme bras_libre, mais le coude est une charnière qui suit la rotation la plus courte depuis le bras pendant :
    il ne plie que vers l'avant du bras et ne se retourne jamais, même bras tendu devant."""
    m = np.array([1 if cote == "Right" else -1, 1, 1]); d = buste.T @ unit(cible - centre); bas = np.array([0, 0, -1.0])
    axe = np.cross(bas, d); R = buste @ (rot(axe, np.degrees(np.arctan2(np.linalg.norm(axe), bas @ d))) if np.linalg.norm(axe) > 1e-6 else np.eye(3))
    _, coude = deux_os(centre, cible, BRAS, AVANT, -R[:, 1], 1e-5)
    H, A = repere(coude - centre, R[:, 1]), repere(cible - coude, R[:, 1])
    sortie[cote + "UpperArm"] = (H, buste.T @ (centre - H @ (CENTRE * m) - haut - buste @ (EPAULE * m)))
    sortie[cote + "LowerArm"] = (A, np.zeros(3))
    sortie[cote + "Hand"] = (A, A.T @ (cible + A @ np.array([0, 0, .275]) - (coude + A @ np.array([0, 0, -.76]))))


def meler(A, B, w):
    """Rotation à la fraction w du chemin de A vers B."""
    D = A.T @ B; ang = np.arccos(np.clip((np.trace(D) - 1) / 2, -1, 1))
    if ang < 1e-6: return A
    return A @ rot([D[2, 1] - D[1, 2], D[0, 2] - D[2, 0], D[1, 0] - D[0, 1]], np.degrees(ang) * w)


def jambe_droite(sortie, cote, bassin, bas, pied):
    """Jambe d'un seul bloc, pied compris : si le bassin est bas, elle rentre dans le buste (comme en R6)."""
    s = 1 if cote == "Right" else -1; repos = np.array([.5 * s, 0, 0]); hanche = bassin + bas @ repos
    x, y, z, _, lacet = pied; S = np.array([x, y, z]); av = rot([0, 0, 1], lacet) @ np.array([0, 1.0, 0])
    R = repere(S - hanche, av)
    S = S + np.array([0, 0, .5 * (abs(R[2, 0]) + abs(R[2, 1]))])  # le coin le plus bas du pied touche le sol
    R = repere(S - hanche, av); d = S + R[:, 2] * HANCHE - hanche
    sortie[cote + "UpperLeg"] = (R, bas.T @ d)
    sortie[cote + "LowerLeg"] = (R, np.zeros(3)); sortie[cote + "Foot"] = (R, np.zeros(3))
    return np.linalg.norm(d)


def limiter(lame, axe):
    """Écarte la lame de l'axe de l'avant-bras pour que le poignet plie de POIGNET degrés au plus."""
    c = lame @ axe; perp = lame - axe * c; ang = np.degrees(np.arctan2(np.linalg.norm(perp), c)) - 90
    cible = POIGNET * np.tanh(ang / POIGNET) if abs(ang) > 1e-6 else 0
    r = np.radians(90 + cible)
    return axe * np.cos(r) + unit(perp) * np.sin(r)


def garde():
    """Pose de départ de tools/marche_epee_r15.py (guard, image 0), en clé."""
    Rm = rot([0, 0, 1], -34) @ rot([1, 0, 0], -13.4) @ rot([0, 1, 0], -18)
    Lm = rot([0, 0, 1], -14) @ rot([1, 0, 0], 35) @ rot([0, 1, 0], 18)

    def azel(v):
        return (np.degrees(np.arctan2(v[0], v[1])), np.degrees(np.arcsin(v[2])))
    return dict(h=(0, -.05, -.27), t=(-24, 9.4, 1.5, 0), tete=(0, 2), m=(*azel(-Rm[:, 2]), 1.42), b=azel(Rm[:, 1]),
                g=(*azel(-Lm[:, 2]), 1.40), deux=0, pd=(.56, .5, 0, 0, -8), pg=(-.58, -.62, 0, 0, 30))


CANAUX = dict(h=3, t=4, tete=2, deux=1, pd=5, pg=5)


def coup(cles, elan=(0, 0, 0), nom="", glisse=False, libre=False):
    """cles = {image: clé partielle} (ce qui manque reprend la clé d'avant). elan = (studs, début, fin en images).
    glisse : les pieds sont donnés par rapport au corps (dash, saut), l'élan ne leur est pas retiré.
    libre : pliures dosées et épaules placées par clé. La 3e valeur de m et g est alors le pli du coude en degrés ;
    ep=(droite rentrée, droite avancée, gauche rentrée, gauche avancée), épaules dans le repère du buste, en studs ;
    art = 0 (jambes d'un seul bloc, style R6) à 1 (genoux R15).
    Renvoie une liste de poses {pièce: (rotation monde, décalage)} plus la lame, une par image."""
    ims = sorted(cles); pleines, cour = [], {}
    for i in ims:
        cour = {**cour, **cles[i]}; pleines.append(cour)
    q = np.arange(ims[0], ims[-1] + 1)
    C = {c: pchip(ims, [np.atleast_1d(k[c]) for k in pleines], q) for c in (*CANAUX, *(("ep", "art") if libre else ()))}

    def direction(c):
        v = pchip(ims, [vec(k[c][0], k[c][1]) for k in pleines], q)
        return v / np.linalg.norm(v, axis=1)[:, None]
    Dm, Dg, Db = direction("m"), direction("g"), direction("b")
    pm, pg = (pchip(ims, [[k[c][2]] for k in pleines], q)[:, 0] for c in ("m", "g"))
    poses, rap = [], dict(angle=180, poignet=0, glisse=0, jambe=0)
    for j, f in enumerate(q):
        lac, pen, rou, tor = C["t"][j]
        u = np.clip((f - elan[1]) / max(elan[2] - elan[1], 1), 0, 1); av = elan[0] * u
        # le roulis et le penché se font dans l'axe du lacet du buste
        incl = rot([0, 1, 0], rou) @ rot([1, 0, 0], -pen)
        bas = rot([0, 0, 1], lac) @ incl
        buste = rot([0, 0, 1], lac + tor) @ incl
        bassin = np.array([0, 0, HANCHE]) + C["h"][j]
        o = {"LowerTorso": (bas, C["h"][j]), "UpperTorso": (buste, np.zeros(3))}
        o["Head"] = (rot([0, 0, 1], C["tete"][j][0]) @ rot([1, 0, 0], -C["tete"][j][1]), np.zeros(3))
        # la taille est au-dessus du bassin : le buste tourne autour d'elle
        haut = bassin + bas @ np.array([0, 0, .4]) - buste @ np.array([0, 0, .4])
        cR = haut + buste @ (EPAULE + CENTRE); cL = haut + buste @ ((EPAULE + CENTRE) * [-1, 1, 1])
        if libre:
            e = C["ep"][j]
            cR = haut + buste @ (EPAULE + CENTRE + [-e[0], e[1], 0]); cL = haut + buste @ ((EPAULE + CENTRE + [-e[2], e[3], 0]) * [-1, 1, 1])
            pm[j], pg[j] = portee(pm[j]), portee(pg[j])
        cible = cR + Dm[j] * pm[j]; lame = Db[j]
        ang = np.degrees(np.arccos(np.clip(lame @ Dm[j], -1, 1))); rap["angle"] = min(rap["angle"], ang)
        for _ in range(0 if libre else 2):  # le coude dépend de la lame et la lame de l'avant-bras
            gl, coude = deux_os(cR, cible, BRAS, AVANT, -lame); lame = limiter(Db[j], unit(cible - coude))
        if libre:
            for _ in range(3):
                coude = deux_os(cR, cible, BRAS, AVANT, -lame, 1e-5)[1]; lame = limiter(Db[j], unit(cible - coude))
        av_bras = unit(cible - coude)
        tr = unit(av_bras - lame * (av_bras @ lame)); main = np.array([np.cross(lame, -tr), lame, -tr]).T
        g1, w1 = (0, 0) if libre else bras(o, "Right", haut, buste, cible, lame, main)
        libre_g = cL + Dg[j] * pg[j]; w = C["deux"][j][0]
        prise = cible - lame * .42; ciblL = libre_g * (1 - w) + prise * w
        av_b = buste @ np.array([.2, 1, .5]); mL = None
        if w > .5:
            dl = unit(ciblL - cL); tl = dl - lame * (dl @ lame)
            if np.linalg.norm(tl) > .2:
                tl = unit(tl); mL = np.array([np.cross(lame, -tl), lame, -tl]).T
        if libre:
            g2 = 0; bras_libre(o, "Right", haut, buste, cR, cible, lame, main); bras_libre(o, "Left", haut, buste, cL, libre_g, buste[:, 1] + .5 * buste[:, 2])
            if C["art"][j][0] > 0:  # coude en charnière pendant les coups ; au repos (art 0) le bras garde son orientation
                d = {}; bras_charniere(d, "Left", haut, buste, cL, libre_g); a = min(1, C["art"][j][0] * 2)
                H, A = (meler(o["Left" + n][0], d["Left" + n][0], a) for n in ("UpperArm", "LowerArm"))
                m = np.array([-1, 1, 1]); coude = cL + H @ np.array([0, 0, -BRAS])
                o["LeftUpperArm"] = (H, buste.T @ (cL - H @ (CENTRE * m) - haut - buste @ (EPAULE * m)))
                o["LeftLowerArm"] = (A, np.zeros(3)); o["LeftHand"] = (A, A.T @ (libre_g + A @ np.array([0, 0, .275]) - (coude + A @ np.array([0, 0, -.76]))))
        else:
            g2, _ = bras(o, "Left", haut, buste, ciblL, av_b * (1 - w) + lame * w, None)
        P = [C[c][j].copy() for c in ("pd", "pg")]
        l = []
        for cote, p in zip(("Right", "Left"), P):
            p[1] -= 0 if glisse else av; p[2] = max(p[2], 0); l.append(jambe(o, cote, bassin, bas, p))
            if libre and C["art"][j][0] < 1:
                d = {}; jambe_droite(d, cote, bassin, bas, p); a = C["art"][j][0]
                for n in d: o[n] = (meler(d[n][0], o[n][0], a), d[n][1] * (1 - a) + o[n][1] * a)
        rap["poignet"] = max(rap["poignet"], w1); rap["glisse"] = max(rap["glisse"], g1, g2); rap["jambe"] = max(rap["jambe"], *l)
        if poses:
            v = np.degrees(np.arccos(np.clip((np.trace(poses[-1]["_lame"][0].T @ main) - 1) / 2, -1, 1)))
            if v > rap.get("vit", (0, 0))[0]: rap["vit"] = (v, f)
        o["_lame"] = (main, cible + np.array([0, av, 0])); o["_av"] = av; o["_main"] = cible; o["_mainG"] = ciblL
        poses.append(o)
    print(f"{nom} : {len(poses)} images, lame-bras min {rap['angle']:.0f}°, poignet décollé {rap['poignet']:.2f}, "
          f"épaule glissée {rap['glisse']:.2f}, hanche étirée {rap['jambe']:.2f}, "
          f"main la plus rapide {rap['vit'][0]:.0f}°/image à {rap['vit'][1]}")
    return poses


def controle(poses, nom="", pointe=3.6):
    """Images où la lame traverse le buste, la tête ou une jambe, ou passe sous le sol."""
    touche, sol = [], []
    for i, o in enumerate(poses):
        M, _ = o["_lame"]; c = o["_main"]; b = M[:, 1]; bas, buste = o["LowerTorso"][0], o["UpperTorso"][0]
        haut = np.array([0, 0, HANCHE]) + o["LowerTorso"][1] + bas @ [0, 0, .4]; pts = c + np.linspace(.6, pointe, 30)[:, None] * b
        loc = (pts - haut) @ buste
        tb = (abs(loc[:, 0]) < .95) & (abs(loc[:, 1]) < .45) & (loc[:, 2] > 0) & (loc[:, 2] < 1.55)
        cou = haut + buste @ [0, 0, 1.6]; lt = (pts - cou) @ o["Head"][0]
        tt = (abs(lt[:, 0]) < .5) & (abs(lt[:, 1]) < .5) & (lt[:, 2] > 0) & (lt[:, 2] < 1.15)
        tj = np.zeros(len(pts), bool)
        for s, cote in ((1, "Right"), (-1, "Left")):
            R, d = o[cote + "UpperLeg"]; h = np.array([0, 0, HANCHE]) + o["LowerTorso"][1] + bas @ (np.array([.5 * s, 0, 0]) + d)
            T = o[cote + "LowerLeg"][0]; g = h - R[:, 2] * CUISSE
            for p0, Q, l in ((h, R, CUISSE), (g, T, TIBIA)):
                q = (pts - p0) @ Q; tj |= (abs(q[:, 0]) < .45) & (abs(q[:, 1]) < .45) & (q[:, 2] < 0) & (q[:, 2] > -l)
        if tb.any() or tt.any() or tj.any(): touche.append((i, "".join(n for n, t in zip("BTJ", (tb, tt, tj)) if t.any())))
        if pts[:, 2].min() < 0: sol.append((i, round(float(pts[:, 2].min()), 2)))
    dos = []
    for i, o in enumerate(poses):  # main derrière le buste et rentrée vers la colonne
        bas, buste = o["LowerTorso"][0], o["UpperTorso"][0]; haut = np.array([0, 0, HANCHE]) + o["LowerTorso"][1] + bas @ [0, 0, .4]
        for n, m in (("G", o["_mainG"]), ("D", o["_main"])):
            q = (m - haut) @ buste
            if q[1] < -.45 and abs(q[0]) < 1.25: dos.append((i, n))
    print(f"  {nom} main derrière le dos : {dos or 'jamais'}")
    print(f"  {nom} lame dans le corps : {touche or 'jamais'} ; sous le sol : {sol or 'jamais'}")


def locales(o):
    """Rotations et décalages dans le repère de la pièce parente (ce que stocke une Pose Roblox)."""
    r = {}
    for p, par in PARTS.items():
        R, d = o[p]; r[p] = ((o[par][0].T @ R) if par else R, d)
    return r


B = np.array([[1, 0, 0], [0, 0, 1], [0, -1, 0]])  # X droite, Y avant, Z haut -> repère Roblox


def ecrire(poses, chemin, priorite=2, boucle=False):
    from pathlib import Path
    from r6_vers_r15 import pose_xml, ref
    kfs = []
    for i, o in enumerate(poses):
        L = locales(o)

        def arbre(p):
            R, d = L[p]
            return pose_xml(p, list(map(float, B @ d)), (B @ R @ B.T).tolist(), "".join(arbre(e) for e in PARTS if PARTS[e] == p))
        ref[0] += 1
        kfs.append(f'<Item class="Keyframe" referent="RBX{ref[0]}K"><Properties><float name="Time">{i / 60:.8f}</float></Properties>'
                   + pose_xml("HumanoidRootPart", [0, 0, 0], I3.tolist(), arbre("LowerTorso")) + "</Item>")
    chemin = Path(chemin); chemin.parent.mkdir(parents=True, exist_ok=True)
    chemin.write_text(f'<roblox version="4"><Item class="KeyframeSequence" referent="RBX0"><Properties><string name="Name">{chemin.stem}</string>'
                      f'<bool name="Loop">{str(boucle).lower()}</bool><token name="Priority">{priorite}</token></Properties>'
                      + "".join(kfs) + "</Item></roblox>", encoding="utf-8")
