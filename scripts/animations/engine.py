import math
from spec import S, G, HI_FOR
L = dict(shin=50, thigh=52, torso=60, up=33, fore=31, neck=22, foot=18, palm=11)
CYCLE = 3.5
TOP = 12   # marge au-dessus du cadre 240×220 (bras et têtes levés)

def ease(x): return x*x*(3-2*x)
def phase(t, down):
    if t < 0.3: return 0.0
    if down:
        if t < 2.3: return ease((t-0.3)/2)
        if t < 2.5: return 1.0
        return 1-ease(min(1,(t-2.5)/1))
    if t < 1.3: return ease(t-0.3)
    if t < 1.5: return 1.0
    return 1-ease(min(1,(t-1.5)/2))
def pol(p, l, deg):
    r = math.radians(deg); return (p[0]+l*math.sin(r), p[1]-l*math.cos(r))
def lerp(a, b, k): return a+(b-a)*k
def val(v, k):
    if v is None: return None
    return lerp(v[0], v[1], k) if isinstance(v, (list, tuple)) else v
def cross(u, v): return u[0]*v[1]-u[1]*v[0]
def sub(a, b): return (a[0]-b[0], a[1]-b[1])
def ik(a, b, l1, l2, want):
    """Milieu d'une chaîne à 2 segments ; want(+1/-1) = signe voulu de cross(a→m, m→b)"""
    dx, dy = b[0]-a[0], b[1]-a[1]; d = max(1e-6, min(math.hypot(dx, dy), l1+l2-1e-3))
    c = max(-1, min(1, (l1*l1+d*d-l2*l2)/(2*l1*d)))
    base = math.atan2(dy, dx)
    for s in (1, -1):
        ang = base+s*math.acos(c)
        m = (a[0]+l1*math.cos(ang), a[1]+l1*math.sin(ang))
        if cross(sub(m, a), sub(b, m))*want >= 0: return m
    return m

def joints(ex, k):
    s = S[ex]; a = s["a"]; J = {}
    if s.get("view") == "front":
        hip = (120, G-6-L["shin"]-L["thigh"]); sh = (120, hip[1]-L["torso"])
        J.update(hip=hip, sh=(138, sh[1]+4), shL=(102, sh[1]+4), head=(120, sh[1]-20), ankle=(132, G-6), ankleL=(108, G-6))
        if "spread" in a:   # assis à la machine (vue de face) : cuisses vers nous, les genoux s'écartent ou se rapprochent
            sp = val(a["spread"], k); hy = G-6-L["shin"]-14; shy = hy-L["torso"]
            J.update(hip=(120, hy), sh=(138, shy+4), shL=(102, shy+4), head=(120, shy-20),
                     kneeS=(128+sp, hy+14), kneeSL=(112-sp, hy+14))
            J["ankle"] = (J["kneeS"][0], hy+14+L["shin"]); J["ankleL"] = (J["kneeSL"][0], hy+14+L["shin"])
        if "leg" in a: J["ankle"] = pol(hip, L["shin"]+L["thigh"], val(a["leg"], k))   # jambe tendue qui pivote à la hanche
        if "rot" in a:   # buste qui tourne face à nous : la carrure se rétrécit et pivote, la tête suit
            r = math.radians(val(a["rot"], k)); half = 18*math.cos(r); off = 9*math.sin(r)
            J["sh"] = (120+off+half, J["sh"][1]); J["shL"] = (120+off-half, J["shL"][1]); J["head"] = (120+off*1.4, J["head"][1])
        if "armIK" in s:   # deux mains sur la même poignée (trajet absolu)
            t = s["armIK"]; J["hand"] = (lerp(t["fr"][0], t["to"][0], k), lerp(t["fr"][1], t["to"][1], k))
            # bras tendus vers l'avant : vus de face, ils paraissent raccourcis mais restent droits (coude au milieu)
            mid = lambda a, b: ((a[0]+b[0])/2, (a[1]+b[1])/2)
            J["elbow"] = mid(J["sh"], J["hand"]); J["handL"] = J["hand"]; J["elbowL"] = mid(J["shL"], J["hand"])
            return J
        J["elbow"] = pol(J["sh"], L["up"], val(a["up"], k))
        J["hand"] = pol(J["elbow"], L["fore"]*s.get("foreScale", 1), val(a["fore"], k))
        if s.get("both"):
            J["elbowL"] = pol(J["shL"], L["up"], -val(a["up"], k)); J["handL"] = pol(J["elbowL"], L["fore"], -val(a["fore"], k))
        return J
    root = s["root"]; pos = s["pos"]
    if root == "ankle":
        J["ankle"] = tuple(pos); J["knee"] = pol(J["ankle"], L["shin"], val(a["shin"], k))
        if "foot" in a: J["toe"] = pol(J["ankle"], L["foot"], val(a["foot"], k))   # talon au sol, la pointe du pied bouge
        if "shIK" not in s: J["hip"] = pol(J["knee"], L["thigh"], val(a["thigh"], k))
    elif root == "toe":
        J["toe"] = tuple(pos); J["ankle"] = pol(J["toe"], L["foot"], val(a["foot"], k))
        if "hipAt" in s:   # assis : hanche posée sur le siège, genou par IK
            J["hip"] = tuple(s["hipAt"]); J["knee"] = ik(J["hip"], J["ankle"], L["thigh"], L["shin"], +1)
        else:
            J["knee"] = pol(J["ankle"], L["shin"], val(a["shin"], k)); J["hip"] = pol(J["knee"], L["thigh"], val(a["thigh"], k))
    elif root == "hip":
        J["hip"] = tuple(pos)
    elif root == "shoulder":
        J["sh"] = tuple(pos); J["hip"] = pol(J["sh"], L["torso"], val(a["torso"], k))
    if "pedal" in s:   # pédalage : pieds sur un cercle (manivelle), genoux par IK, la jambe du fond à l'opposé
        p = s["pedal"]; th = 360*p["tours"]*k; c = tuple(p["c"]); J["crank"] = c
        J["ankle"] = pol(c, p["r"], th); J["knee"] = ik(J["hip"], J["ankle"], L["thigh"], L["shin"], +1)
        J["ankle2"] = pol(c, p["r"], th+180); J["knee2"] = ik(J["hip"], J["ankle2"], L["thigh"], L["shin"], +1)
    elif root in ("hip", "shoulder"):
        if "legIK" in s:
            t = s["legIK"]; o = (0, 0) if t.get("abs") else J["hip"]
            J["ankle"] = (o[0]+lerp(t["fr"][0], t["to"][0], k), o[1]+lerp(t["fr"][1], t["to"][1], k))
            J["knee"] = ik(J["hip"], J["ankle"], L["thigh"], L["shin"], +1)
        else:
            J["knee"] = pol(J["hip"], L["thigh"], val(a["thigh"], k)); J["ankle"] = pol(J["knee"], L["shin"], val(a["shin"], k))
    tor = val(a.get("torso", 0), k)
    if "shIK" in s:    # épaules au-dessus du milieu du pied, les hanches reculent (charnière de hanche)
        t = s["shIK"]; J["sh"] = (lerp(t["fr"][0], t["to"][0], k), lerp(t["fr"][1], t["to"][1], k))
        J["hip"] = ik(J["knee"], J["sh"], L["thigh"], L["torso"], +1)
        tor = math.degrees(math.atan2(J["sh"][0]-J["hip"][0], J["hip"][1]-J["sh"][1]))
        J["head"] = pol(J["sh"], L["neck"], tor*0.5+4)
    elif root != "shoulder":
        J["sh"] = pol(J["hip"], L["torso"], tor)
        hd = val(a.get("head"), k); J["head"] = pol(J["sh"], L["neck"], tor*0.5+4 if hd is None else hd)
        # Haussement d'épaules : seules les épaules montent, la tête reste en place
        lift = val(a.get("lift", 0), k); J["sh"] = (J["sh"][0], J["sh"][1]-lift)
    else:
        J["head"] = pol(J["sh"], 16, val(a["head"], k))
    if "armIK" in s:
        t = s["armIK"]; o = J[t["at"]] if t.get("at") else (0, 0) if t.get("abs") else J["sh"]
        J["hand"] = (o[0]+lerp(t["fr"][0], t["to"][0], k), o[1]+lerp(t["fr"][1], t["to"][1], k))
        J["elbow"] = ik(J["sh"], J["hand"], L["up"], L["fore"], +1 if s.get("elbowUp") else -1)
    else:
        rel = tor if s.get("armRel") else 0
        J["elbow"] = pol(J["sh"], L["up"], val(a["up"], k)+rel); J["hand"] = pol(J["elbow"], L["fore"], val(a["fore"], k)+rel)
    if s.get("plate") is not None:   # pied à plat sur le plateau, perpendiculaire au rail
        J["toe"] = pol(J["ankle"], L["foot"], s["plate"]-90)
        u = pol((0, 0), 1, s["plate"]); m = ((J["ankle"][0]+J["toe"][0])/2, (J["ankle"][1]+J["toe"][1])/2)
        J["plateC"] = (m[0]+u[0]*7, m[1]+u[1]*7)
    if "upL" in a:   # de profil : bras du fond tendu, angle absolu (le poids pend vers le sol)
        J["shL"] = (J["sh"][0]-3, J["sh"][1]+2)
        J["elbowL"] = pol(J["shL"], L["up"], val(a["upL"], k)); J["handL"] = pol(J["elbowL"], L["fore"], val(a["foreL"], k))
    if s.get("both") and "armIK" in s:   # de profil, deux mains sur la même poignée ; « twist » : l'épaule du fond bouge quand le buste tourne
        J["shL"] = (J["sh"][0]+val(a.get("twist", 0), k), J["sh"][1]+2)
        J["handL"] = J["hand"]; J["elbowL"] = ik(J["shL"], J["hand"], L["up"], L["fore"], -1)
    if "palm" in a: J["handEnd"] = pol(J["hand"], L["palm"], val(a["palm"], k))
    if "thigh2" in a:
        J["knee2"] = pol(J["hip"], L["thigh"], val(a["thigh2"], k)); J["ankle2"] = pol(J["knee2"], L["shin"], val(a["shin2"], k))
    return J

SEGS = [("ankle","knee","shin"),("knee","hip","thigh"),("hip","sh","torso"),("sh","elbow","up"),("elbow","hand","fore"),
        ("knee2","hip","thigh"),("ankle2","knee2","shin"),("toe","ankle","foot"),("hand","handEnd","palm")]

def kat(ex, t):
    """Avancement du mouvement à l'instant t : aller-retour, ou tour complet régulier pour le pédalage"""
    s = S[ex]
    if "pedal" in s: return (t/CYCLE) % 1
    return phase(t, s["tempo"] == "down")

def frames(ex, fps=60):
    s = S[ex]; n = int(CYCLE*fps)
    return [joints(ex, kat(ex, i/fps)) for i in range(n)]

def check(ex):
    s = S[ex]; F = frames(ex); err = []
    front = s.get("view") == "front"
    # 1. longueurs constantes
    for a_, b_, name in SEGS:
        if a_ in F[0] and b_ in F[0] and not (front and name == "fore" and s.get("foreScale")) and not (front and name == "torso" and "rot" in s["a"]) and not (front and name in ("up", "fore") and "armIK" in s):
            ls = [math.dist(f[a_], f[b_]) for f in F]
            if max(ls)-min(ls) > 0.5 and not (name == "torso" and s["a"].get("lift")): err.append(f"segment {name} change de longueur ({min(ls):.1f}→{max(ls):.1f})")
            if not front and abs(ls[0]-L[name]) > 0.5: err.append(f"segment {name} mal dimensionné")
    # 2. sol et cadre
    for f in F:
        for j, p in f.items():
            r = 13 if j == "head" else 4
            if p[1]+r > G+2: err.append(f"{j} passe sous le sol"); break
            if not (r-2 <= p[0] <= 240-r+2 and p[1]-r >= -TOP): err.append(f"{j} sort du cadre"); break
    # 3. points d'appui fixes
    for j in s.get("fixed", []):
        xs = [f[j][0] for f in F]; ys = [f[j][1] for f in F]
        if max(xs)-min(xs) > 0.6 or max(ys)-min(ys) > 0.6: err.append(f"appui {j} bouge ({max(xs)-min(xs):.1f}, {max(ys)-min(ys):.1f})")
    # 4. articulations dans le bon sens et l'amplitude humaine
    for f in F:
        if not front and "knee" in f:
            c = cross(sub(f["knee"], f["hip"]), sub(f["ankle"], f["knee"]))
            ang = math.degrees(math.acos(max(-1, min(1, (sub(f["knee"], f["hip"])[0]*sub(f["ankle"], f["knee"])[0]+sub(f["knee"], f["hip"])[1]*sub(f["ankle"], f["knee"])[1])/(L["thigh"]*L["shin"])))))
            if c < -0.02*L["thigh"]*L["shin"]: err.append("genou en hyperextension"); break
            if ang > 160: err.append("genou trop fléchi"); break
        if s.get("arm", "sagittal") == "sagittal" and not front:
            u, v = sub(f["elbow"], f["sh"]), sub(f["hand"], f["elbow"])
            ang = math.degrees(math.acos(max(-1, min(1, (u[0]*v[0]+u[1]*v[1])/(L["up"]*L["fore"])))))
            if cross(u, v) > 0.05*L["up"]*L["fore"]: err.append("coude plié à l'envers"); break
            if ang > 160: err.append("coude trop fléchi"); break
    # 5. fluidité : pas de saut, accélérations douces, arrêt net aux extrémités (mouvement non linéaire)
    vmax = 0; amax = 0
    for j in F[0]:
        v = [math.dist(F[i][j], F[i-1][j]) for i in range(1, len(F))]
        vmax = max(vmax, max(v)); amax = max(amax, max(abs(v[i]-v[i-1]) for i in range(1, len(v))))
    if vmax > 3.5: err.append(f"trop rapide ({vmax:.1f} px/image)")
    if amax > 0.25: err.append(f"à-coup ({amax:.2f} px/image²)")
    # 6. rail : trajectoire droite imposée par la machine
    if s.get("rail"):
        j = s["rail"]; p0, p1 = F[0][j], max(F, key=lambda f: math.dist(f[j], F[0][j]))[j]
        d = math.dist(p0, p1) or 1
        dev = max(abs(cross(sub(p1, p0), sub(f[j], p0)))/d for f in F)
        if dev > 1: err.append(f"{j} quitte son rail ({dev:.1f} px)")
    if s.get("railThrough"):   # le rail doit être dans l'axe de la hanche (on pousse dans l'axe des jambes)
        j = s["rail"]; p0, p1 = F[0][j], F[-1][j] if math.dist(F[-1][j], F[0][j]) > 1 else max(F, key=lambda f: math.dist(f[j], F[0][j]))[j]
        q = F[0][s["railThrough"]]; d = math.dist(p0, p1) or 1
        off = abs(cross(sub(p1, p0), sub(q, p0)))/d
        if off > 3: err.append(f"rail décalé de {off:.0f} px par rapport à {s['railThrough']}")
    if s.get("plate") is not None:   # le bas du plateau glisse sur la glissière dessinée
        track = next(p for p in s["props"] if p[0] == "line" and p[4] == "#B5B5BC")
        u = pol((0, 0), 1, s["plate"]); v = (-u[1], u[0])
        for f in F:
            low = (f["plateC"][0]+v[0]*24, f["plateC"][1]+v[1]*24)
            t0, t1 = track[1], track[2]
            off = abs(cross(sub(t1, t0), sub(low, t0)))/math.dist(t0, t1)
            if off > 3: err.append(f"plateau à {off:.0f} px de sa glissière"); break
    if s.get("plate") is not None:   # la semelle touche le plateau à chaque image
        for f in F:
            u = pol((0, 0), 1, s["plate"])
            heel = (f["plateC"][0]-u[0]*7, f["plateC"][1]-u[1]*7)
            mid = ((f["ankle"][0]+f["toe"][0])/2, (f["ankle"][1]+f["toe"][1])/2)
            if math.dist(heel, mid) > 0.5: err.append("pied décollé du plateau"); break
    if s.get("vertical"):
        xs = [f[s["vertical"]][0] for f in F]
        if max(xs)-min(xs) > 14: err.append(f"barre pas verticale ({max(xs)-min(xs):.0f} px)")
    # 7. amplitude visible
    amp = max(math.dist(F[0][j], f[j]) for f in F for j in F[0])
    if amp < s.get("minAmp", 15): err.append(f"mouvement trop petit ({amp:.0f} px)")
    return sorted(set(err))

def hi_ok(ex, primary):
    if not primary: return "heart" in S[ex]["hi"]   # cardio : pas de muscle principal, le cœur
    want = set().union(*(HI_FOR.get(m, set()) for m in primary)) if primary else set()
    return bool(want & set(S[ex]["hi"]))
