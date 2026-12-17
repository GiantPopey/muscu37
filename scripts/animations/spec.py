# Source unique des animations d'exercices (vue de profil, personnage tourné vers la droite).
# Angles en degrés : 0 = vers le haut, 90 = vers l'avant (droite), 180 = vers le bas, -90 = vers l'arrière.
# Une valeur [a, b] va de a (k = 0, position de départ) à b (k = 1, autre extrémité).
G = 206
B = "#C9C9CF"   # matériel
S = {}

# Tirage poulie haute : barre sur un rail vertical, assis, cuisses calées
S["pouHaut"] = dict(tempo="up", root="hip", pos=[112, G-58],
    a=dict(thigh=88, shin=178, torso=-12),
    armIK=dict(fr=[22, -54], to=[20, 4]),
    props=[["line",[86,G-48],[140,G-48],10,B],["line",[112,G-42],[112,G],6,B],["pad","knee",[0,-12],7],
           ["cable",[138,6],"hand"],["bar","hand"]],
    hi=["torsoBack"], fixed=["hip","ankle"], rail="hand")
# Développé machine assis : poignées sur un rail horizontal
S["devMach"] = dict(tempo="up", root="hip", pos=[100, G-58],
    a=dict(thigh=88, shin=178, torso=-8),
    armIK=dict(fr=[16, 6], to=[60, 4]),
    props=[["line",[78,G-48],[128,G-48],10,B],["line",[100,G-42],[100,G],6,B],["line",[86,G-56],[82,G-128],10,B],
           ["handle","hand"]],
    hi=["torsoFront"], fixed=["hip","ankle"], rail="hand")
# Rowing haut du dos assis : poignées sur un rail horizontal, buste droit
S["rowing"] = dict(tempo="up", root="hip", pos=[96, G-58],
    a=dict(thigh=86, shin=176, torso=0),
    armIK=dict(fr=[60, 6], to=[12, 10]),
    props=[["line",[74,G-48],[124,G-48],10,B],["line",[96,G-42],[96,G],6,B],["line",[150,G-60],[150,G],8,B],
           ["cable",[220,100],"hand"],["handle","hand"]],
    hi=["torsoBack"], fixed=["hip","ankle"], rail="hand")
# Poulie pecs (vis-à-vis depuis le haut) : bras presque tendus qui descendent devant le bassin
S["poulPecs"] = dict(tempo="up", view="front", both=True, a=dict(up=[58, 160], fore=[70, 206]),
    props=[["cable",[226,14],"hand"],["cable",[14,14],"handL"],["handle","hand"],["handle","handL"]],
    hi=["chest"], fixed=["sh"], arm="front")
# Triceps poulie haute : coude fixe contre le buste, avant-bras qui descend
S["triceps"] = dict(tempo="up", root="ankle", pos=[108, G-6],
    a=dict(shin=3, thigh=-3, torso=10, up=176, fore=[42, 172]),
    props=[["cable",[150,12],"hand"],["handle","hand"]],
    hi=["upper"], fixed=["ankle","elbow"])
# Poulie abdos à genoux : buste qui s'enroule vers l'avant, mains près du front
S["poulAbdos"] = dict(tempo="up", root="hip", pos=[96, G-58],
    a=dict(thigh=178, shin=-88, torso=[14, 82], up=[56, 56], fore=[-74, -74]), armRel=True,
    props=[["cable",[118,6],"hand"],["handle","hand"]],
    hi=["abs"], fixed=["hip","knee"], arm="sagittal")
# Relevés de jambes sur chaise romaine : bassin calé, genoux qui montent
S["releves"] = dict(tempo="up", root="hip", pos=[112, G-110],
    a=dict(thigh=[176, 84], shin=[178, 168], torso=0, up=176, fore=92),
    props=[["line",[100,G-116],[100,G-186],10,B],["line",[100,G-152],[140,G-152],8,B],["line",[100,G-116],[100,G],6,B]],
    hi=["abs"], fixed=["hip","sh"])
# Machine abdos assise : buste qui s'enroule, pieds calés
S["machAbdos"] = dict(tempo="up", root="hip", pos=[100, G-58],
    a=dict(thigh=88, shin=178, torso=[-4, 40], up=[150, 150], fore=[22, 22]), armRel=True,
    props=[["line",[78,G-48],[128,G-48],10,B],["line",[100,G-42],[100,G],6,B],["pad","ankle",[8,-4],7]],
    hi=["abs"], fixed=["hip","ankle"], arm="sagittal")
# Leg extension : jambe qui se tend, rouleau devant la cheville
S["legExt"] = dict(tempo="up", root="hip", pos=[102, G-68],
    a=dict(thigh=86, shin=[178, 94], torso=-12, up=176, fore=150),
    props=[["line",[76,G-58],[150,G-58],10,B],["line",[80,G-64],[72,G-140],10,B],["line",[104,G-52],[104,G],6,B],["pad","ankle",[7,-2],8]],
    hi=["thigh"], fixed=["hip","knee"])
# Leg curl allongé : talons qui montent vers les fessiers
S["legCurl"] = dict(tempo="up", root="hip", pos=[118, G-74], view="prone",
    a=dict(thigh=-90, shin=[-90, 6], torso=90, up=176, fore=166, head=60),
    props=[["line",[48,G-62],[196,G-62],10,B],["line",[80,G-56],[80,G],6,B],["line",[170,G-56],[170,G],6,B],["pad","ankle",[0,-8],8]],
    hi=["thigh"], fixed=["hip","knee"])
# Poulie fessiers : jambe libre tendue vers l'arrière, câble à la cheville
S["poulFess"] = dict(tempo="up", root="ankle", pos=[124, G-6],
    a=dict(shin=4, thigh=-4, torso=24, up=118, fore=102, thigh2=[176, 214], shin2=[186, 222]),
    props=[["cable",[40,G-10],"ankle2"],["line",[178,G-120],[178,G],8,B]],
    hi=["glute"], fixed=["ankle","hand"])
# Mollets debout sur une marche : talons qui montent
S["mollets"] = dict(tempo="up", root="toe", pos=[156, G-14], hipAt=[100, G-62],
    a=dict(foot=[-100, -52], torso=-4, up=[160, 160], fore=[60, 60]),
    props=[["line",[78,G-52],[128,G-52],10,B],["line",[100,G-46],[100,G],6,B],["line",[146,G-8],[176,G-8],12,B],["pad","knee",[0,-10],7]],
    hi=["shin"], fixed=["toe","hip"])
# Bas du dos (banc à 45°) : buste qui remonte dans l'axe des jambes
S["basDos"] = dict(tempo="up", root="hip", pos=[118, G-92],
    a=dict(thigh=-132, shin=-132, torso=[152, 48], up=[168, 168], fore=[30, 30]), armRel=True,
    props=[["line",[100,G-78],[132,G-110],10,B],["line",[112,G-86],[112,G],6,B],["pad","ankle",[6,4],7],["line",[64,G-30],[64,G],6,B]],
    hi=["torsoBack"], fixed=["hip","ankle"], arm="sagittal")
# Développé épaules assis : haltères sur une ligne verticale au-dessus de l'épaule
S["devEp"] = dict(tempo="up", root="hip", pos=[106, G-58],
    a=dict(thigh=88, shin=178, torso=-4),
    armIK=dict(fr=[20, -12], to=[12, -60]),
    props=[["line",[84,G-48],[134,G-48],10,B],["line",[106,G-42],[106,G],6,B],["line",[94,G-56],[92,G-128],10,B],["weight","hand"]],
    hi=["shoulder"], fixed=["hip","ankle"], rail="hand")
# Soulevé de terre roumain : hanches vers l'arrière, barre le long des jambes
S["rdl"] = dict(tempo="down", root="ankle", pos=[118, G-6],
    a=dict(shin=[4, 12], up=180, fore=180),
    shIK=dict(fr=[125, 41], to=[134, 90]),
    props=[["weight","hand"]],
    hi=["thigh","glute"], fixed=["ankle"], vertical="hand")
# Presse à cuisses 45° : le plateau glisse sur un rail aligné avec la hanche ;
# les pieds restent à plat sur le plateau (appui = semelle), le bassin reste calé dans le siège
S["presse"] = dict(tempo="down", root="hip", pos=[92, G-54],
    a=dict(torso=-58, up=150, fore=118),
    legIK=dict(fr=[67, -67], to=[37, -37]), plate=45,
    props=[["line",[56,G-34],[104,G-34],10,B],["line",[56,G-30],[30,G-84],10,B],["line",[92,G-30],[92,G],6,B],
           ["line",[138,G-78],[214,G-154],6,"#B5B5BC"],["line",[164,G-104],[164,G],6,B]],
    hi=["thigh","glute"], fixed=["hip"], rail="ankle", railThrough="hip")
# Hip thrust : épaules sur le banc, pieds au sol, le bassin monte
S["hipThrust"] = dict(tempo="up", root="shoulder", pos=[84, G-50],
    a=dict(torso=[126, 94], head=-80),
    armIK=dict(fr=[-6, -10], to=[-6, -10], at="hip"),
    legIK=dict(fr=[186, G-6], to=[186, G-6], abs=True),
    props=[["line",[40,G-40],[86,G-40],12,B],["line",[60,G-34],[60,G],6,B],["weight","hip"]],
    hi=["glute"], fixed=["sh","ankle"])
# Shrugs : épaules qui montent, bras tendus
S["shrugs"] = dict(tempo="up", root="ankle", pos=[118, G-6],
    a=dict(shin=3, thigh=-3, torso=2, up=180, fore=180, lift=[0, 9]),
    props=[["weight","hand"]],
    hi=["traps"], fixed=["ankle"], minAmp=8)
# Avant-bras (flexion des poignets) : avant-bras posés sur les cuisses, la main monte
S["avantBras"] = dict(tempo="up", root="hip", pos=[96, G-58],
    a=dict(thigh=88, shin=178, torso=32, palm=[150, 52]),
    armIK=dict(fr=[30, 40], to=[30, 40]),
    props=[["line",[74,G-48],[124,G-48],10,B],["line",[96,G-42],[96,G],6,B],["weight","handEnd"]],
    hi=["fore"], fixed=["hip","hand"], arm="sagittal")
# Face pull : coudes hauts qui reculent, mains vers le visage
S["facePull"] = dict(tempo="up", root="ankle", pos=[104, G-6],
    a=dict(shin=6, thigh=-4, torso=-6),
    armIK=dict(fr=[58, -4], to=[16, -8]), elbowUp=True,
    props=[["cable",[226,62],"hand"],["handle","hand"]],
    hi=["shoulderBack"], fixed=["ankle"], arm="mixed", rail="hand")
# Vues de face : élévation latérale 1 bras et machine épaules coude plié
S["elevLat"] = dict(tempo="up", view="front", a=dict(up=[178, 96], fore=[176, 92]),
    props=[["weight","hand"]], hi=["shoulder"], fixed=["sh"], arm="front")
S["machEp"] = dict(tempo="up", view="front", a=dict(up=[178, 98], fore=[178, 180]), foreScale=0.4,
    props=[["pad","elbow",[0,-6],7]], hi=["shoulder"], fixed=["sh"], arm="front")

# Relevés de pointes, dos contre un mur : talons au sol, la pointe des pieds monte (jambier antérieur)
S["relevesPointes"] = dict(tempo="up", root="ankle", pos=[100, G-6],
    a=dict(shin=4, thigh=-2, torso=-6, up=178, fore=178, foot=[96, 60]),
    props=[["line",[83,G-200],[83,G],8,B]],
    hi=["shin"], fixed=["ankle","hip"], minAmp=8)
# Adducteurs (vue de face) : la jambe revient de l'extérieur vers l'intérieur, contre la résistance
S["adduct"] = dict(tempo="up", view="front", a=dict(up=176, fore=178, leg=[150, 183]),
    props=[["cable",[226,G-14],"ankle"],["pad","ankle",[0,0],6]],
    hi=["thigh"], fixed=["sh","ankleL","hip"], arm="front")
# Rotation à la poulie (vue de face) : bras tendu qui traverse devant le bassin, le buste tourne (obliques)
S["rotPoulie"] = dict(tempo="up", view="front", a=dict(up=[120, 240], fore=[120, 240]),
    props=[["cable",[226,60],"hand"],["handle","hand"]],
    hi=["abs"], fixed=["sh"], arm="front")

# Muscle principal (Anatomy.map) → partie colorée attendue
HI_FOR = {"dorsaux": {"torsoBack"}, "pec_mil": {"torsoFront", "chest"}, "pec_haut": {"torsoFront", "chest"}, "traps": {"traps", "torsoBack"},
          "biceps": {"upper"}, "triceps": {"upper"}, "abdos": {"abs"}, "quad": {"thigh"}, "ischios": {"thigh"},
          "fess_max": {"glute"}, "mollets": {"shin"}, "lombaires": {"torsoBack"}, "delt_ant": {"shoulder"},
          "delt_lat": {"shoulder"}, "delt_post": {"shoulderBack", "shoulder"}, "avantbras": {"fore"},
          "tibial": {"shin"}, "adducteurs": {"thigh"}, "obliques": {"abs"}, "fess_moy": {"glute", "thigh"}}

# ---- Programme de Yen (2.7.0) ----
# Tirage horizontal assis à la poulie : la poignée revient vers le nombril, coudes le long du corps
S["tirageHoriz"] = dict(tempo="up", root="hip", pos=[96, G-58],
    a=dict(thigh=86, shin=176, torso=[6, -2]),
    armIK=dict(fr=[58, 20], to=[16, 30]),
    props=[["line",[74,G-48],[124,G-48],10,B],["line",[96,G-42],[96,G],6,B],["line",[150,G-60],[150,G],8,B],
           ["cable",[226,G-40],"hand"],["handle","hand"]],
    hi=["torsoBack"], fixed=["hip","ankle"], rail="hand")
# Tirage vertical prise serrée : poignée triangle, coudes qui descendent devant le buste
S["tirageVertSerre"] = dict(tempo="up", root="hip", pos=[112, G-58],
    a=dict(thigh=88, shin=178, torso=-10),
    armIK=dict(fr=[20, -54], to=[18, 8]),
    props=[["line",[86,G-48],[140,G-48],10,B],["line",[112,G-42],[112,G],6,B],["pad","knee",[0,-12],7],
           ["cable",[136,6],"hand"],["handle","hand"]],
    hi=["torsoBack"], fixed=["hip","ankle"], rail="hand")
# Curl biceps à la barre, debout : coude fixe contre le buste, la barre monte vers les épaules
S["curlBarre"] = dict(tempo="up", root="ankle", pos=[112, G-6],
    a=dict(shin=3, thigh=-3, torso=-2, up=178, fore=[172, 38]),
    props=[["bar","hand"]],
    hi=["upper"], fixed=["ankle","elbow"])
# Curl marteau aux haltères : même trajet, prise neutre (pouces vers le haut)
S["curlMarteau"] = dict(tempo="up", root="ankle", pos=[112, G-6],
    a=dict(shin=3, thigh=-3, torso=-2, up=178, fore=[172, 44]),
    props=[["weight","hand"]],
    hi=["upper","fore"], fixed=["ankle","elbow"])
# Extensions triceps à la poulie haute, paumes vers le bas puis vers le haut (barre droite)
S["tricepsPronation"] = dict(tempo="up", root="ankle", pos=[108, G-6],
    a=dict(shin=3, thigh=-3, torso=10, up=176, fore=[42, 172]),
    props=[["cable",[150,12],"hand"],["bar","hand"]],
    hi=["upper"], fixed=["ankle","elbow"])
S["tricepsSupination"] = dict(tempo="up", root="ankle", pos=[108, G-6],
    a=dict(shin=3, thigh=-3, torso=6, up=178, fore=[50, 174]),
    props=[["cable",[150,12],"hand"],["handle","hand"]],
    hi=["upper"], fixed=["ankle","elbow"])
# Élévations latérales aux haltères (vue de face) : les deux bras montent à hauteur d'épaules
S["elevLatHalt"] = dict(tempo="up", view="front", both=True, a=dict(up=[176, 96], fore=[174, 92]),
    props=[["weight","hand"],["weight","handL"]], hi=["shoulder"], fixed=["sh"], arm="front")
# Rotation du buste depuis la poulie basse (vue de face) : bras tendus, de bas à droite vers haut à gauche
S["rotPoulieBasse"] = dict(tempo="up", view="front", a=dict(up=[160, 280], fore=[160, 280]),
    props=[["cable",[226,G-24],"hand"],["handle","hand"]],
    hi=["abs"], fixed=["sh"], arm="front")
# Haussements d'épaules à la barre : bras tendus, barre devant les cuisses
S["shrugsBarre"] = dict(tempo="up", root="ankle", pos=[118, G-6],
    a=dict(shin=3, thigh=-3, torso=2, up=178, fore=178, lift=[0, 9]),
    props=[["bar","hand"]],
    hi=["traps"], fixed=["ankle"], minAmp=8)
# Super squat (machine guidée) : épaules sous les coussins, sur un rail vertical ; genoux vers l'avant (quadriceps)
S["superSquat"] = dict(tempo="down", root="ankle", pos=[118, G-6],
    a=dict(shin=[4, 40]),
    shIK=dict(fr=[121, 39], to=[121, 92]),
    armIK=dict(fr=[12, 10], to=[12, 10]),
    props=[["line",[92,0],[92,G],8,B],["line",[92,G-150],[124,G-150],6,B],["pad","sh",[0,-7],8],["line",[100,G-3],[152,G-3],6,B]],
    hi=["thigh"], fixed=["ankle"], vertical="sh")
# Fentes alternées au hack squat : jambe avant qui travaille, genou arrière qui descend vers le sol, épaules sur le rail
S["fentesHack"] = dict(tempo="down", root="ankle", pos=[140, G-6],
    a=dict(shin=[8, 30], thigh2=[160, 149], shin2=[-133, -94]),
    shIK=dict(fr=[120, 56], to=[120, 90]),
    armIK=dict(fr=[12, 10], to=[12, 10]),
    props=[["line",[94,0],[94,G],8,B],["line",[94,G-150],[124,G-150],6,B],["pad","sh",[0,-7],8],["line",[60,G-3],[170,G-3],6,B]],
    hi=["thigh"], fixed=["ankle"], vertical="sh")
# Mollets debout au super squat : épaules sous les coussins, la pointe des pieds sur une marche, les talons montent
S["molletsSuperSquat"] = dict(tempo="up", root="toe", pos=[150, G-6],
    a=dict(foot=[-94, -50], shin=[2, 2], thigh=[-2, -2], torso=0),
    armIK=dict(fr=[12, 10], to=[12, 10]),
    props=[["line",[100,0],[100,G],8,B],["line",[100,G-160],[130,G-160],6,B],["pad","sh",[0,-7],8]],
    hi=["shin"], fixed=["toe"], vertical="sh", minAmp=10)
# Abducteurs (vue de face) : la jambe part de l'intérieur vers l'extérieur, contre le coussin
S["abduct"] = dict(tempo="up", view="front", a=dict(up=176, fore=178, leg=[181, 152]),
    props=[["cable",[14,G-14],"ankle"],["pad","ankle",[7,0],6]],
    hi=["thigh"], fixed=["sh","ankleL","hip"], arm="front")
# V latéral assis sur un petit banc, poids contre la poitrine : buste et genoux se rapprochent (en tournant d'un côté puis de l'autre)
S["vLateral"] = dict(tempo="up", root="hip", pos=[104, G-48],
    a=dict(thigh=[92, 52], shin=[150, 118], torso=[-48, -18]),
    armIK=dict(fr=[16, 18], to=[16, 18]),
    props=[["line",[78,G-40],[124,G-40],10,B],["line",[100,G-34],[100,G],6,B],["weight","hand"]],
    hi=["abs"], fixed=["hip"])
