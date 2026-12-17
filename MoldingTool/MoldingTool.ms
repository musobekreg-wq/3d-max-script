/*
================================================================================
 MoldingTool v1.2  —  3ds Max uchun devor moldinglari (ramka panellar) yasovchi
================================================================================
 Nima qiladi:
   Alohida oynada devor razvertkasi sichqoncha bilan chiziladi: torting =
   panel, suring = ko'chirish, chetidan = o'lcham, qizil raqamga 2 marta
   bosish = aniq o'lcham, o'ng tugma = menyu. Chapda faqat 4 ta tanlov:
   profil, hajmi, burchak, ramka soni. "YARATISH" hammasini Editable Poly
   qilib yaratadi (profil yo'l bo'ylab sweep qilinadi, burchaklar 45° kesiladi).

 Koordinatalar: devor Front ko'rinishida, X = o'ngga, Z = yuqoriga,
   molding devordan -Y tomonga (ko'ruvchiga) chiqadi. Barcha o'lchamlar mm.

 Tuzilishi (keyin potolok asbobi bilan bo'lishish uchun):
   1) MT_ kutubxona: birliklar, profillar, yo'llar, sweep-mesh  (UI'siz)
   2) MT_Roll: oyna, chizma, sichqoncha, saqlash/yuklash, yaratish

 Talablar: 3ds Max 2020+ (2023+ tavsiya). Renderer ahamiyatsiz (Corona ham).
 Ishga tushirish: Scripting > Run Script... > MoldingTool.ms
================================================================================
*/

global MT_Roll
global MT_Panels
global MT_CustomNode
global MT_CustomPts
if MT_Panels == undefined do MT_Panels = #()

struct MT_Panel (x = 100.0, y = 900.0, w = 600.0, h = 1200.0, corner = 1, prof = 4, size = 2, flip = false, inner = 0, cat = 0)

-- profil o'lchami (eni x chuqurligi, mm)
global MT_SizeNames = #("Kichik  25x12", "O'rta  40x20", "Katta  60x30", "Juda katta  80x40")
global MT_SizeVals = #([25, 12], [40, 20], [60, 30], [80, 40])
global MT_Cat
fn MT_pw p = if p.cat > 0 then (MT_Cat[p.cat][3] as float) else MT_SizeVals[p.size].x
fn MT_pd p = if p.cat > 0 then (MT_Cat[p.cat][4] as float) else MT_SizeVals[p.size].y

global MT_ProfNames = #("Yassi (to'rtburchak)", "Yarim doira", "Chorak doira", "Klassik ogee", "Pog'onali", "Bo'rtma (bolection)", "Botiq (cove)", "Plintus", "Karniz", "Maxsus (sahnadan)")
global MT_CornerNames = #("To'g'ri", "Qiya kesik", "Yumaloq", "Ichki yoy", "Pog'onali kesik", "Ravoq (tepasi yoy)")

-- ============================================================================
-- 1. KUTUBXONA
-- ============================================================================

-- 1 mm necha tizim birligiga teng
fn MT_mmK =
(
    local f = case units.SystemType of
    (
        #inches:      1.0 / 25.4
        #feet:        1.0 / 304.8
        #miles:       1.0 / 1609344.0
        #millimeters: 1.0
        #centimeters: 0.1
        #meters:      0.001
        #kilometers:  0.000001
        default:      1.0
    )
    f / units.SystemScale
)

fn MT_d2 a b = sqrt ((a.x - b.x) * (a.x - b.x) + (a.y - b.y) * (a.y - b.y))

fn MT_n2 v =
(
    local l = sqrt (v.x * v.x + v.y * v.y)
    if l < 1e-9 then [0.0, 0.0] else [v.x / l, v.y / l]
)

-- ketma-ket takrorlanuvchi nuqtalarni olib tashlash
fn MT_cleanPts pts closed:true =
(
    local res = #()
    for p in pts do
        if res.count == 0 or (MT_d2 p res[res.count]) > 1e-4 do append res p
    if closed and res.count > 2 and (MT_d2 res[1] res[res.count]) < 1e-4 do deleteItem res res.count
    res
)

fn MT_signedArea pts =
(
    local a = 0.0
    local n = pts.count
    for i = 1 to n do
    (
        local j = if i == n then 1 else i + 1
        a += pts[i].x * pts[j].y - pts[j].x * pts[i].y
    )
    a * 0.5
)

-- "S" egri chiziq (ogee): 0..1 -> 0..1, uchlarida yassi
fn MT_sCurve t = t - (sin (360.0 * t)) / (2.0 * pi)

-- Profil: normallashgan [u,v] nuqtalar. u = 0..1 molding eni (0 = tashqi qirra),
-- v = 0..1 devordan chiqishi. Oxirgi nuqtadan birinchisiga yopiladi (devorga tegadigan tomon).
fn MT_builtinProfile idx =
(
    local p = #()
    local n = 16
    case idx of
    (
        1: p = #([0,0], [0,1], [1,1], [1,0])
        2: (
            append p [0,0]
            for i = 0 to n do (local a = 180.0 - 180.0 * i / n; append p [0.5 + 0.5 * cos a, sin a])
        )
        3: (
            p = #([0,0], [0,1])
            for i = 0 to n do (local a = 90.0 - 90.0 * i / n; append p [cos a, sin a])
        )
        4: (
            p = #([0,0], [0,0.3])
            for i = 0 to 6 do (local a = 180.0 - 180.0 * i / 6; append p [0.06 + 0.06 * cos a, 0.3 + 0.06 * sin a])
            for i = 0 to n do (local t = (i as float) / n; append p [0.12 + 0.68 * t, 0.3 + 0.7 * (MT_sCurve t)])
            join p #([0.93,1.0], [1.0,0.92], [1,0])
        )
        5: p = #([0,0], [0,0.45], [0.3,0.45], [0.3,0.72], [0.6,0.72], [0.6,1], [1,1], [1,0])
        6: (
            p = #([0,0], [0,0.25])
            for i = 0 to 8 do (local a = 90.0 * i / 8; append p [0.25 * sin a, 0.55 - 0.3 * cos a])
            for i = 0 to n do (local a = 180.0 * i / n; append p [0.5 - 0.25 * cos a, 0.55 + 0.45 * sin a])
            for i = 8 to 0 by -1 do (local a = 90.0 * i / 8; append p [1.0 - 0.25 * sin a, 0.55 - 0.3 * cos a])
            append p [1,0]
        )
        7: (
            p = #([0,0], [0,1], [0.2,1])
            for i = 0 to n do (local a = 180.0 + 90.0 * i / n; append p [1.0 + 0.8 * cos a, 1.0 + 0.8 * sin a])
            append p [1,0]
        )
        8: (
            p = #([0,0], [0,1], [0.72,1])
            for i = 0 to n do (local t = (i as float) / n; append p [0.72 + 0.2 * t, 1.0 - 0.55 * (MT_sCurve t)])
            join p #([0.96,0.45], [1.0,0.4], [1,0])
        )
        9: (
            p = #([0,0], [0,1], [0.08,1], [0.08,0.9])
            for i = 0 to n do (local a = 90.0 * i / n; append p [0.8 - 0.72 * cos a, 0.9 - 0.75 * sin a])
            join p #([0.88,0.15], [0.88,0.08], [1,0.08], [1,0])
        )
        default: p = #([0,0], [0,1], [1,1], [1,0])
    )
    MT_cleanPts p
)

-- Sahnadagi splayndan profil o'qish. Splaynni Front ko'rinishida chizing:
-- lokal X = molding eni (chapda tashqi qirra), lokal Y = devordan chiqishi (pastda devor).
fn MT_readCustom node =
(
    if not isValidNode node do return undefined
    local res = undefined
    local tmp = copy node
    try
    (
        convertToSplineShape tmp
        local inv = inverse node.transform
        local pts = #()
        local ns = numSegments tmp 1
        for s = 1 to ns do
            for j = 0 to 7 do
            (
                local lp = (interpBezier3D tmp 1 s (j / 8.0)) * inv
                append pts [lp.x, lp.y]
            )
        if not (isClosed tmp 1) do
        (
            local lp = (getKnotPoint tmp 1 (numKnots tmp 1)) * inv
            append pts [lp.x, lp.y]
        )
        local mnx = 1e9
        local mny = 1e9
        local mxx = -1e9
        local mxy = -1e9
        for p in pts do
        (
            if p.x < mnx do mnx = p.x
            if p.y < mny do mny = p.y
            if p.x > mxx do mxx = p.x
            if p.y > mxy do mxy = p.y
        )
        local dx = amax #(mxx - mnx, 1e-6)
        local dy = amax #(mxy - mny, 1e-6)
        res = MT_cleanPts (for p in pts collect [(p.x - mnx) / dx, (p.y - mny) / dy])
        if res.count < 3 do res = undefined
    )
    catch (res = undefined)
    try (delete tmp) catch ()
    res
)

fn MT_getProfile idx flip =
(
    local p = if idx == 10 then
        (if MT_CustomPts != undefined then deepCopy MT_CustomPts else MT_builtinProfile 1)
    else MT_builtinProfile idx
    if flip do p = for i = p.count to 1 by -1 collect [1.0 - p[i].x, p[i].y]
    p
)

-- Bitta burchak nuqtalari. C = burchak, d1 = kiruvchi qirra yo'nalishi, d2 = chiquvchi
fn MT_cornerPts C d1 d2 ctype s seg =
(
    case ctype of
    (
        2: #(C - d1 * s, C + d2 * s)
        3: (
            local O = C - d1 * s + d2 * s
            for i = 0 to seg collect (O - d2 * (s * cos (90.0 * i / seg)) + d1 * (s * sin (90.0 * i / seg)))
        )
        4: for i = 0 to seg collect (C - d1 * (s * cos (90.0 * i / seg)) + d2 * (s * sin (90.0 * i / seg)))
        5: #(C - d1 * s, C - d1 * s + d2 * s, C + d2 * s)
        default: #(C)
    )
)

-- Ramka yo'li (soat strelkasiga teskari, mm). x,y = chap-past burchak (tashqi qirra)
fn MT_framePath x y w h ctype cs seg =
(
    local pts = #()
    if ctype == 6 and cs > 0.5 then
    (
        local rise = amin #(cs, w * 0.5, h - 1.0)
        local rad = (w * w / 4.0 + rise * rise) / (2.0 * rise)
        local cx = x + w / 2.0
        local cz = y + h - rad
        local aR = atan2 (y + h - rise - cz) (w / 2.0)
        local aL = 180.0 - aR
        local n = seg * 4
        pts = #([x, y], [x + w, y], [x + w, y + h - rise])
        for i = 1 to n - 1 do
        (
            local a = aR + (aL - aR) * i / n
            append pts [cx + rad * cos a, cz + rad * sin a]
        )
        append pts [x, y + h - rise]
    )
    else
    (
        local s = amax #(0.0, (amin #(cs, w * 0.5 - 0.1, h * 0.5 - 0.1)))
        local ct = if s < 0.1 or ctype == 6 then 1 else ctype
        local corners = #( #([x, y], [0, -1], [1, 0]), #([x + w, y], [1, 0], [0, 1]), \
                           #([x + w, y + h], [0, 1], [-1, 0]), #([x, y + h], [-1, 0], [0, -1]) )
        for c in corners do
            for q in (MT_cornerPts c[1] c[2] c[3] ct s seg) do append pts q
    )
    pts = MT_cleanPts pts
    if (MT_signedArea pts) < 0 do pts = for i = pts.count to 1 by -1 collect pts[i]
    pts
)

-- Yopiq yo'l uchun ichkariga yo'nalishlar va kesik (miter) koeffitsiyentlari
fn MT_miter pts =
(
    local n = pts.count
    local dirs = #()
    local scl = #()
    for i = 1 to n do
    (
        local p0 = pts[if i == 1 then n else i - 1]
        local p1 = pts[i]
        local p2 = pts[if i == n then 1 else i + 1]
        local e1 = MT_n2 (p1 - p0)
        local e2 = MT_n2 (p2 - p1)
        local n1 = [-e1.y, e1.x]
        local n2 = [-e2.y, e2.x]
        local m = MT_n2 (n1 + n2)
        if m.x == 0.0 and m.y == 0.0 do m = n1
        local c = m.x * n1.x + m.y * n1.y
        append dirs m
        append scl (if c < 0.25 then 4.0 else 1.0 / c)
    )
    #(dirs, scl)
)

fn MT_offsetPath pts d =
(
    local md = MT_miter pts
    for i = 1 to pts.count collect (pts[i] + md[1][i] * (md[2][i] * d))
)

-- Panelning barcha ramkalari (tashqi + ichki)
fn MT_panelFrames p seg =
(
    local res = #()
    local pw = MT_pw p
    for f = 0 to p.inner do
    (
        local ins = f * (pw * 2.5)
        local fw = p.w - 2.0 * ins
        local fh = p.h - 2.0 * ins
        if fw > 2.0 * pw + 1.0 and fh > 2.0 * pw + 1.0 do
        (
            local c = case p.corner of
            (
                6: p.w * 0.2
                3: amax #(0.0, pw * 1.8 - ins)
                default: pw * 1.8
            )
            append res (MT_framePath (p.x + ins) (p.y + ins) fw fh p.corner c seg)
        )
    )
    res
)

-- Profilni yo'l bo'ylab sweep qilib Editable Poly yaratadi.
-- path: [x,z] mm nuqtalar, dirs: ichkariga yo'nalish, scls: miter, prof: [u,v] 0..1
fn MT_sweep pathPts closed dirs scls prof pw pd k nm =
(
    local np = pathPts.count
    local nq = prof.count
    if np < 2 or nq < 3 do return undefined
    local verts = #()
    for i = 1 to np do
        for j = 1 to nq do
        (
            local q = prof[j]
            local P = pathPts[i] + dirs[i] * (scls[i] * q.x * pw)
            append verts ([P.x, -q.y * pd, P.y] * k)
        )
    local faces = #()
    local segs = if closed then np else np - 1
    for i = 1 to segs do
    (
        local i2 = if i == np then 1 else i + 1
        for j = 1 to nq do
        (
            local j2 = if j == nq then 1 else j + 1
            local a = (i - 1) * nq + j
            local b = (i2 - 1) * nq + j
            local c = (i2 - 1) * nq + j2
            local d = (i - 1) * nq + j2
            append faces [a, b, c]
            append faces [a, c, d]
        )
    )
    local m = mesh vertices:verts faces:faces name:nm
    for f = 1 to faces.count by 2 do
    (
        setEdgeVis m f 3 false
        setEdgeVis m (f + 1) 1 false
    )
    -- normallar devordan tashqariga qarashi kerak: eng chiqqan yuzani tekshiramiz
    local best = 1
    local bestY = 1e12
    for f = 1 to m.numfaces do
    (
        local cy = (meshop.getFaceCenter m f).y
        if cy < bestY do (bestY = cy; best = f)
    )
    local flipped = false
    if (getFaceNormal m best).y > 0 do
    (
        meshop.flipNormals m #{1..m.numfaces}
        flipped = true
    )
    for f = 1 to m.numfaces do setFaceSmoothGroup m f 0
    try (meshop.autoSmooth m #{1..m.numfaces} 35.0) catch ()
    update m
    convertToPoly m
    if not closed do
    (
        local cap1 = for j = 1 to nq collect j
        local cap2 = for j = nq to 1 by -1 collect ((np - 1) * nq + j)
        if flipped do
        (
            cap1 = for i = cap1.count to 1 by -1 collect cap1[i]
            cap2 = for i = cap2.count to 1 by -1 collect cap2[i]
        )
        for cap in #(cap1, cap2) do
        (
            local r = undefined
            try (r = polyop.createPolygon m cap) catch ()
            if r == undefined do
                try (r = polyop.createPolygon m (for i = cap.count to 1 by -1 collect cap[i])) catch ()
            if r != undefined do try (local fb = #{}; fb[r] = true; polyop.setFaceSmoothGroup m fb 0) catch ()
        )
    )
    m
)

fn MT_sweepFrame pts prof pw pd k nm =
(
    local md = MT_miter pts
    MT_sweep pts true md[1] md[2] prof pw pd k nm
)

-- To'g'ri yugurish (plintus, karniz, reyka). up = true bo'lsa profil yuqoriga qarab
fn MT_sweepRun x0 x1 z up prof pw pd k nm =
(
    local d = if up then [0.0, 1.0] else [0.0, -1.0]
    MT_sweep #([x0, z], [x1, z]) false #(d, d) #(1.0, 1.0) prof pw pd k nm
)

-- Yo'l splayni (o'zingiz Sweep qilmoqchi bo'lsangiz)
fn MT_pathSpline pts closed k nm =
(
    local ss = SplineShape name:nm
    addNewSpline ss
    for p in pts do addKnot ss 1 #corner #line ([p.x, 0, p.y] * k)
    if closed do close ss 1
    updateShape ss
    ss
)

-- Profilni Front tekisligida splayn qilib chiqarish (lokal X = eni, lokal Y = chiqishi)
fn MT_profileSpline prof pw pd k nm =
(
    local ss = SplineShape name:nm
    addNewSpline ss
    for p in prof do addKnot ss 1 #corner #line ([p.x * pw, p.y * pd, 0] * k)
    close ss 1
    updateShape ss
    ss.transform = matrix3 [1,0,0] [0,0,1] [0,-1,0] [0,0,0]
    ss
)

fn MT_getMaterial =
(
    local m = undefined
    for sm in sceneMaterials do if m == undefined and sm.name == "Molding_Oq" do m = sm
    if m == undefined do try (m = CoronaPhysicalMtl name:"Molding_Oq"; m.baseColor = color 236 234 228) catch (m = undefined)
    if m == undefined do try (m = CoronaMtl name:"Molding_Oq"; m.colorDiffuse = color 236 234 228) catch (m = undefined)
    if m == undefined do m = StandardMaterial name:"Molding_Oq" diffuse:(color 236 234 228)
    m
)

fn MT_fmt v =
(
    local r = floor (v + 0.5)
    if abs (v - r) < 0.05 then (r as integer) as string else formattedPrint v format:".1f"
)

fn MT_col r g b = (dotNetClass "System.Drawing.Color").FromArgb r g b

-- ============================================================================
-- 2. OYNA
-- ============================================================================
-- ============================================================================
-- KATALOG: Evroplast (Rossiya) poliuretan profillari. Kod va o'lchamlar ochiq
-- katalog/do'kon sahifalaridan olingan (2026). Kesim shakllari o'lchamlar asosida
-- taxminiy chizilgan (zavod chizmasi emas). Tur: 1 molding (eni, qalinligi),
-- 2 karniz (devordagi balandligi, shiftdagi eni), 3 plintus (balandligi, qalinligi)
-- ============================================================================
global MT_CatT = #(
    #([0,0], [0,0.45], [0.12,0.45], [0.12,0.55], [0.1614,0.5511], [0.2029,0.5583], [0.2443,0.5766], [0.2857,0.6087], [0.3271,0.6547], [0.3686,0.7118], [0.41,0.775], [0.4514,0.8382], [0.4929,0.8953], [0.5343,0.9413], [0.5757,0.9734], [0.6171,0.9917], [0.6586,0.9989], [0.7,1], [0.92,1], [0.9506,0.9924], [0.9766,0.9707], [0.9939,0.9383], [1,0.9], [1,0]),
    #([0,0], [0,0.25], [0.086,0.2562], [0.17,0.2745], [0.2497,0.3045], [0.3233,0.3455], [0.3889,0.3964], [0.445,0.4561], [0.4901,0.523], [0.5231,0.5955], [0.5432,0.6718], [0.55,0.75], [0.561,0.8273], [0.593,0.8969], [0.6427,0.9523], [0.7055,0.9878], [0.775,1], [0.8445,0.9878], [0.9073,0.9523], [0.957,0.8969], [0.989,0.8273], [1,0.75], [1,0]),
    #([0,0], [0,0.25], [0.0488,0.2558], [0.0957,0.2728], [0.1389,0.3006], [0.1768,0.3379], [0.2079,0.3833], [0.231,0.4352], [0.2452,0.4915], [0.25,0.55], [0.2563,0.6501], [0.2748,0.7452], [0.3045,0.8306], [0.3441,0.9018], [0.3915,0.9554], [0.4444,0.9887], [0.5,1], [0.5556,0.9887], [0.6085,0.9554], [0.6559,0.9018], [0.6955,0.8306], [0.7252,0.7452], [0.7437,0.6501], [0.75,0.55], [0.7548,0.4915], [0.769,0.4352], [0.7921,0.3833], [0.8232,0.3379], [0.8611,0.3006], [0.9043,0.2728], [0.9512,0.2558], [1,0.25], [1,0]),
    #([0,0], [0,0.35], [0.12,0.35], [0.1273,0.4768], [0.1489,0.5987], [0.184,0.7111], [0.2313,0.8096], [0.2889,0.8905], [0.3546,0.9505], [0.4259,0.9875], [0.5,1], [0.5741,0.9875], [0.6454,0.9505], [0.7111,0.8905], [0.7687,0.8096], [0.816,0.7111], [0.8511,0.5987], [0.8727,0.4768], [0.88,0.35], [1,0.35], [1,0]),
    #([0,0], [0,0.3], [0.008,0.33], [0.03,0.352], [0.06,0.36], [0.09,0.352], [0.112,0.33], [0.12,0.3], [0.1686,0.3017], [0.2171,0.3129], [0.2657,0.3414], [0.3143,0.3914], [0.3629,0.4629], [0.4114,0.5517], [0.46,0.65], [0.5086,0.7483], [0.5571,0.8371], [0.6057,0.9086], [0.6543,0.9586], [0.7029,0.9871], [0.7514,0.9983], [0.8,1], [0.93,1], [1,0.92], [1,0]),
    #([0,0], [0,0.6], [0.0039,0.7236], [0.0153,0.8351], [0.033,0.9236], [0.0553,0.9804], [0.08,1], [0.2,1], [0.25,0.85], [0.75,0.85], [0.8,1], [0.92,1], [0.9447,0.9804], [0.967,0.9236], [0.9847,0.8351], [0.9961,0.7236], [1,0.6], [1,0]),
    #([0,0], [0,0.75], [0.0076,0.8457], [0.0293,0.9268], [0.0617,0.981], [0.1,1], [0.1383,0.981], [0.1707,0.9268], [0.1924,0.8457], [0.2,0.75], [0.8,0.75], [0.8076,0.8457], [0.8293,0.9268], [0.8617,0.981], [0.9,1], [0.9383,0.981], [0.9707,0.9268], [0.9924,0.8457], [1,0.75], [1,0]),
    #([0,0], [0,0.5], [0.0127,0.6913], [0.0488,0.8536], [0.1029,0.9619], [0.1667,1], [0.2304,0.9619], [0.2845,0.8536], [0.3206,0.6913], [0.3333,0.5], [0.346,0.6913], [0.3821,0.8536], [0.4362,0.9619], [0.5,1], [0.5638,0.9619], [0.6179,0.8536], [0.654,0.6913], [0.6667,0.5], [0.6794,0.6913], [0.7155,0.8536], [0.7696,0.9619], [0.8333,1], [0.8971,0.9619], [0.9512,0.8536], [0.9873,0.6913], [1,0.5], [1,0]),
    #([0,0], [0,0.4], [0.15,0.4], [0.15,1], [0.2479,0.9949], [0.3441,0.9796], [0.437,0.9543], [0.525,0.9196], [0.6066,0.876], [0.6803,0.8243], [0.745,0.7653], [0.7995,0.7], [0.8429,0.6296], [0.8744,0.5553], [0.8936,0.4783], [0.9,0.4], [1,0.4], [1,0]),
    #([0,0], [0,1], [0.55,1], [0.6378,0.9952], [0.7222,0.981], [0.8,0.9579], [0.8682,0.9268], [0.9242,0.8889], [0.9657,0.8457], [0.9914,0.7988], [1,0.75], [1,0]),
    #([0,0], [0,1], [0.12,1], [0.12,0.9], [0.2048,0.8944], [0.2882,0.8779], [0.3687,0.8505], [0.445,0.8129], [0.5157,0.7657], [0.5796,0.7096], [0.6357,0.6457], [0.6829,0.575], [0.7205,0.4987], [0.7479,0.4182], [0.7644,0.3348], [0.77,0.25], [0.77,0.12], [0.88,0.12], [0.88,0.06], [1,0.06], [1,0]),
    #([0,0], [0,1], [0.08,1], [0.08,0.9], [0.0845,0.816], [0.0981,0.7331], [0.1204,0.6523], [0.1513,0.5746], [0.1904,0.501], [0.2371,0.4324], [0.2909,0.3697], [0.3511,0.3136], [0.4169,0.265], [0.4876,0.2243], [0.5622,0.1921], [0.6398,0.1688], [0.7194,0.1547], [0.8,0.15], [0.88,0.15], [0.88,0.08], [1,0.08], [1,0]),
    #([0,0], [0,1], [0.06,1], [0.064,0.9272], [0.076,0.8554], [0.0959,0.7853], [0.1234,0.718], [0.1581,0.6542], [0.1996,0.5947], [0.2475,0.5404], [0.301,0.4918], [0.3595,0.4496], [0.4223,0.4144], [0.4886,0.3865], [0.5576,0.3663], [0.6283,0.3541], [0.7,0.35], [0.7459,0.3409], [0.7849,0.3149], [0.8109,0.2759], [0.82,0.23], [0.8109,0.1841], [0.7849,0.1451], [0.7459,0.1191], [0.7,0.11], [0.82,0.12], [1,0.12], [1,0]),
    #([0,0], [0,1], [0.1,1], [0.1,0.85], [0.2,0.85], [0.2292,0.8487], [0.2583,0.8399], [0.2875,0.8182], [0.3167,0.7816], [0.3458,0.732], [0.375,0.675], [0.4042,0.618], [0.4333,0.5684], [0.4625,0.5318], [0.4917,0.5101], [0.5208,0.5013], [0.55,0.5], [0.6,0.5], [0.6,0.38], [0.7,0.38], [0.7459,0.3693], [0.7849,0.339], [0.8109,0.2936], [0.82,0.24], [0.8109,0.1864], [0.7849,0.141], [0.7459,0.1107], [0.7,0.1], [0.8,0.1], [0.92,0.1], [0.92,0.05], [1,0.05], [1,0]),
    #([0,0], [0,1], [0.7,1], [0.7,0.8], [1,0.75], [1,0]),
    #([0,0], [0,1], [0.06,1], [0.06,0.94], [0.12,0.94], [0.1638,0.9387], [0.2075,0.9298], [0.2512,0.9068], [0.295,0.8655], [0.3387,0.8043], [0.3825,0.7248], [0.4262,0.6312], [0.47,0.53], [0.5137,0.4288], [0.5575,0.3352], [0.6012,0.2557], [0.645,0.1945], [0.6887,0.1532], [0.7325,0.1302], [0.7762,0.1213], [0.82,0.12], [0.9,0.12], [0.9,0.06], [1,0.06], [1,0]),
    #([0,0], [0,1], [0.75,1], [0.78,0.85], [0.82,0.85], [0.85,1], [0.88,1], [1,0.55], [1,0]),
    #([0,0], [0,1], [0.7,1], [0.7,0.8], [0.85,0.8], [0.85,0.6], [1,0.6], [1,0]),
    #([0,0], [0,1], [0.7,1], [0.74,0.75], [0.78,0.75], [0.7854,0.8118], [0.801,0.8676], [0.8253,0.9118], [0.856,0.9402], [0.89,0.95], [0.924,0.9402], [0.9547,0.9118], [0.979,0.8676], [0.9946,0.8118], [1,0.75], [1,0]),
    #([0,0], [0,1], [0.72,1], [0.7343,0.9987], [0.7486,0.9899], [0.7629,0.9675], [0.7771,0.9282], [0.7914,0.872], [0.8057,0.8023], [0.82,0.725], [0.8343,0.6477], [0.8486,0.578], [0.8629,0.5218], [0.8771,0.4825], [0.8914,0.4601], [0.9057,0.4513], [0.92,0.45], [0.96,0.45], [1,0.4], [1,0])
)
global MT_Cat = #(
    #(1, "1.51.301", 42, 16, 1),
    #(1, "1.51.302", 60, 25, 2),
    #(1, "1.51.303", 82, 19, 3),
    #(1, "1.51.304", 51, 25, 4),
    #(1, "1.51.305", 28, 15, 5),
    #(1, "1.51.306", 31, 10, 1),
    #(1, "1.51.307", 96, 25, 2),
    #(1, "1.51.308", 41, 20, 3),
    #(1, "1.51.309", 74, 21, 4),
    #(1, "1.51.310", 96, 19, 6),
    #(1, "1.51.311", 86, 20, 1),
    #(1, "1.51.312", 40, 19, 2),
    #(1, "1.51.313", 53, 20, 3),
    #(1, "1.51.314", 66, 18, 4),
    #(1, "1.51.315", 75, 22, 5),
    #(1, "1.51.316", 90, 18, 7),
    #(1, "1.51.317", 101, 20, 8),
    #(1, "1.51.318", 65, 32, 3),
    #(1, "1.51.319", 124, 30, 4),
    #(1, "1.51.320", 113, 20, 7),
    #(1, "1.51.321", 19, 8, 1),
    #(1, "1.51.322", 25, 12, 2),
    #(1, "1.51.323", 32, 10, 3),
    #(1, "1.51.324", 54, 12, 4),
    #(1, "1.51.325", 125, 15, 8),
    #(1, "1.51.326", 50, 28, 5),
    #(1, "1.51.327", 80, 21, 2),
    #(1, "1.51.328", 46, 30, 9),
    #(1, "1.51.329", 23, 12, 5),
    #(1, "1.51.330", 60, 28, 5),
    #(1, "1.51.331", 67, 20, 1),
    #(1, "1.51.332", 50, 16, 2),
    #(1, "1.51.334", 33, 14, 4),
    #(1, "1.51.335", 75, 16, 5),
    #(1, "1.51.336", 66, 12, 7),
    #(1, "1.51.337", 78, 14, 8),
    #(1, "1.51.338", 40, 9, 3),
    #(1, "1.51.339", 56, 13, 4),
    #(1, "1.51.340", 78, 25, 5),
    #(1, "1.51.341", 75, 21, 1),
    #(1, "1.51.342", 75, 15, 6),
    #(1, "1.51.343", 75, 12, 1),
    #(1, "1.51.344", 90, 18, 7),
    #(1, "1.51.345", 94, 22, 5),
    #(1, "1.51.346", 34, 16, 1),
    #(1, "1.51.347", 91, 27, 2),
    #(1, "1.51.348", 49, 25, 4),
    #(1, "1.51.349", 105, 20, 8),
    #(1, "1.51.350", 139, 36, 5),
    #(1, "1.51.351", 58, 28, 1),
    #(1, "1.51.352", 36, 21, 9),
    #(1, "1.51.353", 26, 16, 5),
    #(1, "1.51.354", 68, 26, 4),
    #(1, "1.51.355", 102, 38, 5),
    #(1, "1.51.356", 48, 9, 7),
    #(1, "1.51.357", 48, 12, 2),
    #(1, "1.51.358", 82, 18, 3),
    #(1, "1.51.359", 36, 10, 4),
    #(1, "1.51.360", 72, 12, 7),
    #(1, "1.51.361", 51, 29, 9),
    #(1, "1.51.362", 46, 10, 2),
    #(1, "1.51.363", 70, 13, 1),
    #(1, "1.51.364", 58, 8, 7),
    #(1, "1.51.365", 60, 10, 8),
    #(1, "1.51.367", 124, 24, 1),
    #(1, "1.51.368", 138, 40, 3),
    #(1, "1.51.369", 54, 11, 4),
    #(1, "1.51.370", 75, 15, 6),
    #(1, "1.51.371", 97, 10, 1),
    #(1, "1.51.372", 25, 7, 2),
    #(1, "1.51.373", 100, 21, 3),
    #(1, "1.51.374", 101, 9, 6),
    #(1, "1.51.375", 41, 20, 5),
    #(1, "1.51.376", 63, 20, 1),
    #(1, "1.51.377", 52, 17, 2),
    #(1, "1.51.378", 21, 9, 3),
    #(1, "1.51.379", 30, 13, 4),
    #(1, "1.51.380", 220, 25, 7),
    #(1, "1.51.381", 193, 24, 8),
    #(1, "1.51.382", 92, 35, 2),
    #(1, "1.51.383", 75, 22, 3),
    #(1, "1.51.384", 47, 8, 7),
    #(1, "1.51.385", 103, 12, 8),
    #(1, "1.51.386", 35, 15, 1),
    #(1, "1.51.400", 44, 16, 5),
    #(1, "1.51.401", 22, 12, 5),
    #(1, "1.51.601", 215, 40, 8),
    #(1, "1.51.605", 121, 19, 8),
    #(1, "1.51.606", 200, 19, 6),
    #(1, "1.51.711", 175, 55, 1),
    #(2, "1.50.298", 13, 40, 10),
    #(2, "1.50.266", 21, 76, 10),
    #(2, "1.50.154", 23, 23, 11),
    #(2, "1.50.155", 26, 17, 12),
    #(2, "1.50.258", 27, 25, 13),
    #(2, "1.50.123", 30, 30, 13),
    #(2, "1.50.295", 30, 30, 12),
    #(2, "1.50.130", 32, 30, 12),
    #(2, "1.50.157", 33, 31, 14),
    #(2, "1.50.158", 33, 33, 13),
    #(2, "1.50.296", 35, 110, 10),
    #(2, "1.50.257", 38, 38, 14),
    #(2, "1.50.135", 41, 161, 15),
    #(2, "1.50.150", 41, 40, 12),
    #(2, "1.50.294", 43, 43, 11),
    #(2, "1.50.172", 44, 47, 14),
    #(2, "1.50.142", 45, 195, 10),
    #(2, "1.50.159", 45, 22, 14),
    #(2, "1.50.171", 45, 30, 16),
    #(2, "1.50.269", 47, 220, 15),
    #(2, "1.50.115", 49, 46, 12),
    #(2, "1.50.103", 50, 50, 13),
    #(2, "1.50.122", 50, 40, 14),
    #(2, "1.50.160", 51, 70, 12),
    #(2, "1.50.215", 51, 49, 12),
    #(2, "1.50.173", 55, 40, 13),
    #(2, "1.50.226", 55, 55, 16),
    #(2, "1.50.225", 55, 57, 12),
    #(2, "1.50.140", 58, 57, 12),
    #(2, "1.50.288", 58, 53, 13),
    #(2, "1.50.105", 60, 63, 12),
    #(2, "1.50.131", 60, 135, 15),
    #(2, "1.50.276", 60, 100, 16),
    #(2, "1.50.174", 61, 36, 14),
    #(2, "1.50.100", 64, 55, 12),
    #(2, "1.50.101", 68, 69, 16),
    #(2, "1.50.102", 69, 76, 14),
    #(2, "1.50.106", 72, 90, 16),
    #(2, "1.50.141", 72, 68, 16),
    #(2, "1.50.143", 73, 70, 13),
    #(2, "1.50.199", 73, 72, 11),
    #(2, "1.50.211", 74, 177, 15),
    #(2, "1.50.212", 74, 171, 10),
    #(2, "1.50.170", 79, 113, 12),
    #(2, "1.50.144", 80, 82, 11),
    #(2, "1.50.179", 81, 77, 11),
    #(2, "1.50.165", 83, 81, 12),
    #(2, "1.50.113", 84, 80, 13),
    #(2, "1.50.293", 84, 85, 13),
    #(2, "1.50.129", 86, 75, 11),
    #(2, "1.50.126", 91, 95, 16),
    #(2, "1.50.161", 91, 82, 16),
    #(2, "1.50.145", 92, 262, 15),
    #(2, "1.50.139", 98, 98, 11),
    #(2, "1.50.121", 100, 50, 13),
    #(2, "1.50.261", 101, 102, 16),
    #(2, "1.50.249", 104, 72, 11),
    #(2, "1.50.275", 106, 74, 12),
    #(2, "1.50.148", 115, 120, 13),
    #(2, "1.50.623", 118, 75, 13),
    #(2, "1.50.168", 119, 121, 13),
    #(2, "1.50.108", 119, 117, 13),
    #(2, "1.50.133", 120, 115, 13),
    #(2, "1.50.177", 120, 55, 14),
    #(2, "1.50.180", 120, 94, 12),
    #(2, "1.50.262", 120, 50, 13),
    #(2, "1.50.229", 120, 48, 13),
    #(2, "1.50.621", 120, 51, 14),
    #(2, "1.50.220", 126, 122, 12),
    #(2, "1.50.254", 130, 93, 11),
    #(2, "1.50.228", 141, 80, 14),
    #(2, "1.50.146", 149, 76, 16),
    #(2, "1.50.134", 150, 193, 11),
    #(2, "1.50.209", 150, 118, 11),
    #(2, "1.50.221", 150, 140, 16),
    #(2, "1.50.117", 154, 104, 14),
    #(2, "1.50.210", 155, 121, 12),
    #(2, "1.50.260", 166, 133, 12),
    #(2, "1.50.222", 170, 162, 14),
    #(2, "1.50.264", 170, 170, 11),
    #(2, "1.50.147", 173, 125, 14),
    #(2, "1.50.273", 198, 130, 13),
    #(2, "1.50.227", 200, 73, 16),
    #(2, "1.50.624", 200, 120, 14),
    #(2, "1.50.622", 200, 83, 13),
    #(2, "1.50.132", 218, 117, 14),
    #(3, "1.53.101", 110, 27, 17),
    #(3, "1.53.102", 150, 22, 18),
    #(3, "1.53.103", 109, 14, 19),
    #(3, "1.53.104", 120, 26, 20),
    #(3, "1.53.105", 160, 24, 17),
    #(3, "1.53.106", 70, 17, 18),
    #(3, "1.53.107", 80, 22, 19),
    #(3, "1.53.108", 120, 14, 20)
)

fn MT_catFind code =
(
    local res = 0
    for i = 1 to MT_Cat.count while res == 0 do if MT_Cat[i][2] == code do res = i
    res
)
fn MT_catProfile idx flip =
(
    local p = deepCopy MT_CatT[MT_Cat[idx][5]]
    if flip do p = for i = p.count to 1 by -1 collect [1.0 - p[i].x, p[i].y]
    p
)
fn MT_catLabel idx = if idx > 0 then (MT_Cat[idx][2] + "  (" + (MT_fmt MT_Cat[idx][3]) + "x" + (MT_fmt MT_Cat[idx][4]) + ")") else ""
fn MT_panelProfile p = if p.cat > 0 then MT_catProfile p.cat p.flip else MT_getProfile p.prof p.flip

-- Katalogdan tanlash oynasi (Sweep profillari kabi rasm + kod)
global MT_CatType = 1
global MT_CatCur = 0
global MT_CatResult = 0
try (destroyDialog MT_CatRoll) catch ()
rollout MT_CatRoll "Evroplast katalogi" width:760 height:560
(
    local items = #()
    local page = 1
    local perPage = 28
    local cols = 7
    local cellW = 106
    local cellH = 117
    local sel = 0
    local fntC, fntS, brC, brS, brFill, penO, penWall, penSel

    dropdownlist ddType "" pos:[8, 8] width:150 items:#("Moldinglar", "Karnizlar", "Plintuslar")
    edittext edtFind "Kod qidirish:" pos:[175, 10] width:220
    button btnPrev "<" pos:[560, 7] width:40 height:22
    label lbPage "" pos:[605, 11] width:90
    button btnNext ">" pos:[705, 7] width:45 height:22
    dotNetControl pic "System.Windows.Forms.PictureBox" pos:[8, 36] width:744 height:470
    label lbInfo "" pos:[8, 518] width:520 height:34 align:#left
    button btnOk "Tanlash" pos:[560, 514] width:92 height:38
    button btnCancel "Bekor" pos:[658, 514] width:92 height:38

    fn filterItems =
    (
        local f = edtFind.text
        items = for i = 1 to MT_Cat.count where MT_Cat[i][1] == ddType.selection and (f == "" or (findString MT_Cat[i][2] f) != undefined) collect i
        page = 1
    )
    fn pageCount = amax #(1, (items.count + perPage - 1) / perPage)

    fn drawThumb g idx x0 y0 =
    (
        local it = MT_Cat[idx]
        local typ = it[1]
        local a = it[3] as float
        local b = it[4] as float
        local rw = if typ == 1 then a else b
        local rh = if typ == 1 then b else a
        local boxW = cellW - 26.0
        local boxH = cellH - 46.0
        local s = amin #(boxW / rw, boxH / rh)
        local ox = x0 + (cellW - rw * s) / 2.0
        local oy = y0 + 10.0 + (boxH - rh * s) / 2.0
        local spts = for q in MT_CatT[it[5]] collect
        (
            case typ of
            (
                1: [ox + q.x * a * s, oy + rh * s - q.y * b * s]
                2: [ox + q.y * b * s, oy + q.x * a * s]
                default: [ox + q.y * b * s, oy + rh * s - q.x * a * s]
            )
        )
        -- devor / shift / pol chizig'i
        case typ of
        (
            1: g.DrawLine penWall ((ox - 6) as integer) ((oy + rh * s) as integer) ((ox + rw * s + 6) as integer) ((oy + rh * s) as integer)
            2: (g.DrawLine penWall (ox as integer) ((oy - 6) as integer) (ox as integer) ((oy + rh * s + 6) as integer)
                g.DrawLine penWall ((ox - 6) as integer) (oy as integer) ((ox + rw * s + 6) as integer) (oy as integer))
            default: (g.DrawLine penWall (ox as integer) ((oy - 6) as integer) (ox as integer) ((oy + rh * s) as integer)
                g.DrawLine penWall ((ox - 6) as integer) ((oy + rh * s) as integer) ((ox + rw * s + 6) as integer) ((oy + rh * s) as integer))
        )
        local ok = false
        try
        (
            local arr = for q in spts collect (dotNetObject "System.Drawing.PointF" q.x q.y)
            local darr = dotNet.ValueToDotNetObject arr (dotNetClass "System.Drawing.PointF[]")
            g.FillPolygon brFill darr
            g.DrawPolygon penO darr
            ok = true
        )
        catch ()
        if not ok do
            for i = 1 to spts.count do
            (
                local q1 = spts[i]
                local q2 = spts[if i == spts.count then 1 else i + 1]
                g.DrawLine penO (q1.x as integer) (q1.y as integer) (q2.x as integer) (q2.y as integer)
            )
        local c = it[2]
        g.DrawString c fntC brC ((x0 + cellW / 2.0 - c.count * 3.6) as float) ((y0 + cellH - 34) as float)
        local d = (MT_fmt a) + " x " + (MT_fmt b)
        g.DrawString d fntS brS ((x0 + cellW / 2.0 - d.count * 2.9) as float) ((y0 + cellH - 19) as float)
    )

    fn redraw =
    (
        local bmp = dotNetObject "System.Drawing.Bitmap" 744 470
        local g = (dotNetClass "System.Drawing.Graphics").FromImage bmp
        g.SmoothingMode = (dotNetClass "System.Drawing.Drawing2D.SmoothingMode").AntiAlias
        g.Clear (MT_col 252 252 250)
        local first = (page - 1) * perPage
        for k = 1 to perPage do
        (
            local n = first + k
            if n <= items.count do
            (
                local col = mod (k - 1) cols
                local row = (k - 1) / cols
                local x0 = col * cellW
                local y0 = row * cellH
                if items[n] == sel do
                    g.FillRectangle (dotNetObject "System.Drawing.SolidBrush" (MT_col 215 230 252)) (x0 as integer) (y0 as integer) (cellW - 2) (cellH - 2)
                g.DrawRectangle (if items[n] == sel then penSel else (dotNetObject "System.Drawing.Pen" (MT_col 225 225 222) 1.0)) (x0 as integer) (y0 as integer) (cellW - 2) (cellH - 2)
                drawThumb g items[n] x0 y0
            )
        )
        g.Dispose()
        local old = pic.Image
        pic.Image = bmp
        if old != undefined do old.Dispose()
        lbPage.text = (page as string) + " / " + ((pageCount()) as string) + "  (" + (items.count as string) + ")"
        lbInfo.text = if sel > 0 then ("Tanlandi: " + (MT_catLabel sel) + " mm\nKesim shakli taxminiy, o'lchamlari katalogdan.") else "Profilni bosing, 2 marta bossangiz darhol tanlanadi."
    )
    fn hitIdx x y =
    (
        local col = (x as integer) / cellW
        local row = (y as integer) / cellH
        local k = (page - 1) * perPage + row * cols + col + 1
        if col < cols and row < 4 and k <= items.count then items[k] else 0
    )

    on MT_CatRoll open do
    (
        fntC = dotNetObject "System.Drawing.Font" "Arial" 9.0 (dotNetClass "System.Drawing.FontStyle").Bold
        fntS = dotNetObject "System.Drawing.Font" "Arial" 7.5
        brC = dotNetObject "System.Drawing.SolidBrush" (MT_col 30 30 30)
        brS = dotNetObject "System.Drawing.SolidBrush" (MT_col 120 120 120)
        brFill = dotNetObject "System.Drawing.SolidBrush" (MT_col 222 220 212)
        penO = dotNetObject "System.Drawing.Pen" (MT_col 40 40 40) 1.0
        penWall = dotNetObject "System.Drawing.Pen" (MT_col 170 170 170) 2.0
        penSel = dotNetObject "System.Drawing.Pen" (MT_col 20 90 220) 2.0
        MT_CatResult = 0
        ddType.selection = MT_CatType
        filterItems()
        sel = MT_CatCur
        if sel > 0 do
        (
            local k = findItem items sel
            if k > 0 do page = (k - 1) / perPage + 1
        )
        redraw()
    )
    on ddType selected i do (filterItems(); redraw())
    on edtFind changed t do (filterItems(); redraw())
    on btnPrev pressed do (if page > 1 do (page -= 1; redraw()))
    on btnNext pressed do (if page < pageCount() do (page += 1; redraw()))
    on pic MouseClick s e do (local k = hitIdx e.X e.Y; if k > 0 do (sel = k; redraw()))
    on pic MouseDoubleClick s e do
    (
        local k = hitIdx e.X e.Y
        if k > 0 do (MT_CatResult = k; destroyDialog MT_CatRoll)
    )
    on btnOk pressed do (MT_CatResult = sel; destroyDialog MT_CatRoll)
    on btnCancel pressed do (MT_CatResult = 0; destroyDialog MT_CatRoll)
)
fn MT_pickCatalog typ cur =
(
    MT_CatType = typ
    MT_CatCur = cur
    createDialog MT_CatRoll modal:true
    MT_CatResult
)

global MT_PanelMenu
global MT_WallMenu
global MT_NumVal
global MT_NumOK
global MT_NumCaption = ""

-- v1.0 dan qolgan eski panellar yangi tuzilishga mos kelmasa tozalanadi
try (for p in MT_Panels do (local t = p.cat)) catch (MT_Panels = #())

-- Aniq raqam kiritish uchun kichik oyna
try (destroyDialog MT_NumRoll) catch ()
rollout MT_NumRoll "Aniq o'lcham" width:230 height:62
(
    label lbCap "" pos:[10, 6] width:210 align:#left
    spinner spV "mm:" pos:[10, 30] fieldwidth:90 range:[-100000, 100000, 0] type:#float
    button btnOk "OK" pos:[165, 28] width:55 height:24
    fn finish = (MT_NumVal = spV.value; MT_NumOK = true; destroyDialog MT_NumRoll)
    on MT_NumRoll open do (lbCap.text = MT_NumCaption; spV.value = MT_NumVal; setFocus spV)
    on spV entered inSpin inCancel do (if not inSpin and not inCancel do finish())
    on btnOk pressed do finish()
)
fn MT_askNumber caption v =
(
    MT_NumCaption = caption
    MT_NumVal = v
    MT_NumOK = false
    createDialog MT_NumRoll modal:true
    if MT_NumOK then MT_NumVal else undefined
)

try (destroyDialog MT_Roll) catch ()

rollout MT_Roll "Molding asbobi v1.2" width:900 height:600
(
    local bmpW = 680
    local bmpH = 590
    local selIdx = 0
    local dragMode = #none
    local dragA = [0, 0]
    local dragB = [0, 0]
    local dragOrig = [0, 0]
    local origRect = #(0, 0, 0, 0)
    local rzL = false
    local rzR = false
    local rzB = false
    local rzT = false
    local lastDraw = 0
    local viewS = 1.0
    local viewOX = 0.0
    local viewOY = 0.0
    local dimHits = #()
    local wallW = 4000.0
    local wallH = 2800.0
    local railY = 900.0
    local baseH = 100.0
    local baseD = 16.0
    local crownH = 120.0
    local crownD = 80.0
    local railH = 40.0
    local railD = 20.0
    local baseCat = 0
    local crownCat = 0
    local defStyle = MT_Panel()
    local penWall, penBand, penFrame, penInner, penSel, penSelIn, penDim, penRub, fntS, fntD, brTxt, brDim, brSel, brBand

    fn shapeFilt o = superClassOf o == shape
    fn profItems = (local a = deepCopy MT_ProfNames; a[10] = if MT_CustomNode != undefined and isValidNode MT_CustomNode then ("Maxsus: " + MT_CustomNode.name) else "Sahnadan tanlash..."; a)

    dotNetControl pb "System.Windows.Forms.PictureBox" pos:[5, 5] width:680 height:590
    label lbSel "Yangi panel uslubi" pos:[695, 8] width:200 align:#left
    label lb1 "Profil:" pos:[695, 34] align:#left
    dropdownlist ddProf "" pos:[748, 30] width:148 items:MT_ProfNames selection:4
    button btnCat "Evroplast katalogi..." pos:[748, 56] width:148 height:22
    label lbCat "" pos:[695, 82] width:200 align:#left
    label lb2 "Hajmi:" pos:[695, 104] align:#left
    dropdownlist ddSize "" pos:[748, 100] width:148 items:MT_SizeNames selection:2
    label lb3 "Burchak:" pos:[695, 130] align:#left
    dropdownlist ddCorner "" pos:[748, 126] width:148 items:MT_CornerNames selection:1
    label lb4 "Ramka:" pos:[695, 156] align:#left
    dropdownlist ddFrames "" pos:[748, 152] width:148 items:#("1 ta", "2 ta (qo'sh ramka)", "3 ta") selection:1
    groupBox gW "Devor" pos:[690, 182] width:206 height:94
    checkbox chkBase "Plintus" pos:[700, 202] checked:true
    button btnBaseCat "standart" pos:[772, 199] width:118 height:20
    checkbox chkCrown "Karniz" pos:[700, 226] checked:true
    button btnCrownCat "standart" pos:[772, 223] width:118 height:20
    checkbox chkRail "Gorizontal reyka" pos:[700, 250] checked:true
    label lbHelp "" pos:[695, 284] width:200 height:178 align:#left
    button btnOpen "Ochish..." pos:[692, 468] width:100 height:24
    button btnSave "Saqlash..." pos:[796, 468] width:100 height:24
    button btnCreate "YARATISH" pos:[692, 500] width:204 height:90

    -- ------------------------------------------------------------ ko'rinish
    fn gridS v = (floor (v / 10.0 + 0.5)) * 10.0
    fn calcView =
    (
        local s1 = (bmpW - 100.0) / wallW
        local s2 = (bmpH - 90.0) / wallH
        viewS = if s1 < s2 then s1 else s2
        viewOX = (bmpW - wallW * viewS) / 2.0 - 10.0
        viewOY = bmpH - (bmpH - wallH * viewS) / 2.0 + 5.0
    )
    fn toScr p = [viewOX + p.x * viewS, viewOY - p.y * viewS]
    fn toWall sx sy = [(sx - viewOX) / viewS, (viewOY - sy) / viewS]

    fn ln g pen a b = g.DrawLine pen (a.x as integer) (a.y as integer) (b.x as integer) (b.y as integer)
    fn lnW g pen a b = ln g pen (toScr a) (toScr b)
    fn polyW g pen pts =
    (
        local n = pts.count
        for i = 1 to n do lnW g pen pts[i] pts[if i == n then 1 else i + 1]
    )
    fn txt g s fnt br x y = g.DrawString s fnt br (x as float) (y as float)

    -- o'lcham chizig'i; raqam joyi dimHits ga yoziladi (2 marta bosish uchun)
    fn dimH g x0 x1 sy kind =
    (
        if abs (x1 - x0) > 0.5 do
        (
            local a = toScr [x0, 0]
            local b = toScr [x1, 0]
            ln g penDim [a.x, sy] [b.x, sy]
            ln g penDim [a.x, sy - 4] [a.x, sy + 4]
            ln g penDim [b.x, sy - 4] [b.x, sy + 4]
            local s = MT_fmt (abs (x1 - x0))
            local tx = (a.x + b.x) / 2.0 - s.count * 3.4
            local ty = sy - 15
            txt g s fntD brDim tx ty
            append dimHits #(tx - 3, ty - 2, tx + s.count * 7 + 3, ty + 15, kind)
        )
    )
    fn dimV g y0 y1 sx kind =
    (
        if abs (y1 - y0) > 0.5 do
        (
            local a = toScr [0, y0]
            local b = toScr [0, y1]
            ln g penDim [sx, a.y] [sx, b.y]
            ln g penDim [sx - 4, a.y] [sx + 4, a.y]
            ln g penDim [sx - 4, b.y] [sx + 4, b.y]
            local s = MT_fmt (abs (y1 - y0))
            local tx = sx + 3
            local ty = (a.y + b.y) / 2.0 - 7
            txt g s fntD brDim tx ty
            append dimHits #(tx - 3, ty - 2, tx + s.count * 7 + 3, ty + 15, kind)
        )
    )

    fn redraw =
    (
        calcView()
        dimHits = #()
        local bmp = dotNetObject "System.Drawing.Bitmap" bmpW bmpH
        local g = (dotNetClass "System.Drawing.Graphics").FromImage bmp
        g.SmoothingMode = (dotNetClass "System.Drawing.Drawing2D.SmoothingMode").AntiAlias
        g.Clear (MT_col 250 250 247)

        polyW g penWall #([0, 0], [wallW, 0], [wallW, wallH], [0, wallH])
        if chkBase.checked do lnW g penBand [0, baseH] [wallW, baseH]
        if chkCrown.checked do lnW g penBand [0, wallH - crownH] [wallW, wallH - crownH]
        if chkRail.checked do
        (
            lnW g penBand [0, railY] [wallW, railY]
            lnW g penBand [0, railY + railH] [wallW, railY + railH]
        )

        for i = 1 to MT_Panels.count do
        (
            local p = MT_Panels[i]
            local isSel = (i == selIdx)
            for fr in (MT_panelFrames p 4) do
            (
                polyW g (if isSel then penSel else penFrame) fr
                polyW g (if isSel then penSelIn else penInner) (MT_offsetPath fr (MT_pw p))
            )
            if not isSel do
            (
                local c = toScr [p.x + p.w / 2.0, p.y + p.h / 2.0]
                local s = (MT_fmt p.w) + " x " + (MT_fmt p.h)
                txt g s fntS brTxt (c.x - s.count * 3.0) (c.y - 6)
            )
        )

        if selIdx > 0 and selIdx <= MT_Panels.count do
        (
            local p = MT_Panels[selIdx]
            local tl = toScr [p.x, p.y + p.h]
            local mid = toScr [p.x + p.w / 2.0, p.y + p.h / 2.0]
            dimH g p.x (p.x + p.w) (tl.y - 10) #pw
            dimV g p.y (p.y + p.h) (tl.x - 14) #ph
            dimH g 0 p.x (mid.y + 4) #left
            dimH g (p.x + p.w) wallW (mid.y + 4) #right
            dimV g 0 p.y (mid.x + 6) #bottom
            dimV g (p.y + p.h) wallH (mid.x + 6) #top
        )
        if chkRail.checked do dimV g 0 railY (viewOX + 6) #railY
        dimH g 0 wallW (viewOY + 26) #wallW
        dimV g 0 wallH (viewOX + wallW * viewS + 16) #wallH

        if dragMode == #draw do
            polyW g penRub #(dragA, [dragB.x, dragA.y], dragB, [dragA.x, dragB.y])

        g.Dispose()
        local old = pb.Image
        pb.Image = bmp
        if old != undefined do old.Dispose()
    )

    -- ------------------------------------------------------------ uslub
    fn styleTarget = if selIdx > 0 and selIdx <= MT_Panels.count then MT_Panels[selIdx] else defStyle
    fn loadStyle =
    (
        local t = styleTarget()
        ddProf.selection = t.prof
        ddSize.selection = t.size
        ddCorner.selection = t.corner
        ddFrames.selection = t.inner + 1
        lbCat.text = if t.cat > 0 then ("Katalog: " + (MT_catLabel t.cat)) else ""
        lbSel.text = if selIdx > 0 then ("Tanlangan: " + (selIdx as string) + "-panel") else "Yangi panel uslubi"
    )
    fn applyStyleUI resetCat:false =
    (
        for t in #(styleTarget(), defStyle) do
        (
            if resetCat do t.cat = 0
            t.prof = ddProf.selection
            t.size = ddSize.selection
            t.corner = ddCorner.selection
            t.inner = ddFrames.selection - 1
        )
        loadStyle()
        redraw()
    )
    fn newPanel x y w h =
    (
        local p = copy defStyle
        p.x = x; p.y = y; p.w = w; p.h = h
        p
    )
    fn selectPanel i = (selIdx = i; loadStyle())

    -- ------------------------------------------------------------ yopishish (snap)
    fn candX skip =
    (
        local c = #(0.0, wallW)
        for i = 1 to MT_Panels.count where i != skip do (append c MT_Panels[i].x; append c (MT_Panels[i].x + MT_Panels[i].w))
        c
    )
    fn candY skip withRail =
    (
        local c = #(0.0, wallH)
        if chkBase.checked do append c baseH
        if chkCrown.checked do append c (wallH - crownH)
        if chkRail.checked and withRail do (append c railY; append c (railY + railH))
        for i = 1 to MT_Panels.count where i != skip do (append c MT_Panels[i].y; append c (MT_Panels[i].y + MT_Panels[i].h))
        c
    )
    fn snapEdge v cands =
    (
        local best = undefined
        local bd = 8.0 / viewS
        for c in cands do (local d = abs (v - c); if d < bd do (bd = d; best = c))
        if best == undefined then gridS v else best
    )
    fn snapMove v size cands center =
    (
        local bd = 8.0 / viewS
        local res = undefined
        for c in cands do
        (
            local d1 = abs (v - c)
            if d1 < bd do (bd = d1; res = c)
            local d2 = abs (v + size - c)
            if d2 < bd do (bd = d2; res = c - size)
        )
        local d3 = abs (v + size / 2.0 - center)
        if d3 < bd do res = center - size / 2.0
        if res == undefined then gridS v else res
    )

    -- ------------------------------------------------------------ topish (hit test)
    fn panelAt w =
    (
        local hit = 0
        for i = MT_Panels.count to 1 by -1 while hit == 0 do
        (
            local p = MT_Panels[i]
            if w.x >= p.x and w.x <= p.x + p.w and w.y >= p.y and w.y <= p.y + p.h do hit = i
        )
        hit
    )
    fn edgeTest i sx sy =
    (
        local p = MT_Panels[i]
        local a = toScr [p.x, p.y + p.h]
        local b = toScr [p.x + p.w, p.y]
        local tol = 5
        if sx < a.x - tol or sx > b.x + tol or sy < a.y - tol or sy > b.y + tol then undefined
        else
        (
            local l = abs (sx - a.x) <= tol
            local r = abs (sx - b.x) <= tol
            local t = abs (sy - a.y) <= tol
            local bo = abs (sy - b.y) <= tol
            if l or r or t or bo then #(i, l, r, bo, t) else undefined
        )
    )
    fn edgeAt sx sy =
    (
        local res = undefined
        if selIdx > 0 do res = edgeTest selIdx sx sy
        for i = MT_Panels.count to 1 by -1 while res == undefined do res = edgeTest i sx sy
        res
    )
    fn railAt sx sy =
    (
        if not chkRail.checked then false
        else
        (
            local y1 = (toScr [0, railY]).y
            local y2 = (toScr [0, railY + railH]).y
            local x0 = (toScr [0, 0]).x
            local x1 = (toScr [wallW, 0]).x
            sx > x0 and sx < x1 and (abs (sy - y1) < 4 or abs (sy - y2) < 4)
        )
    )
    fn dimAt sx sy =
    (
        local res = undefined
        for d in dimHits while res == undefined do
            if sx >= d[1] and sx <= d[3] and sy >= d[2] and sy <= d[4] do res = d[5]
        res
    )

    -- ------------------------------------------------------------ buyruqlar (menyu)
    fn cmdDup =
    (
        if selIdx > 0 do
        (
            local p = copy MT_Panels[selIdx]
            p.x += p.w + 100.0
            append MT_Panels p
            selectPanel MT_Panels.count; redraw()
        )
    )
    fn cmdMir =
    (
        if selIdx > 0 do
        (
            local p = copy MT_Panels[selIdx]
            p.x = wallW - p.x - p.w
            append MT_Panels p
            selectPanel MT_Panels.count; redraw()
        )
    )
    fn cmdDel =
    (
        if selIdx > 0 do
        (
            deleteItem MT_Panels selIdx
            selectPanel 0; redraw()
        )
    )
    fn cmdCenter = (if selIdx > 0 do (MT_Panels[selIdx].x = (wallW - MT_Panels[selIdx].w) / 2.0; redraw()))
    fn cmdFlip = (if selIdx > 0 do (MT_Panels[selIdx].flip = not MT_Panels[selIdx].flip; redraw()))
    -- ratios: masalan #(1,2,1); vertical = bo'yiga bo'lish. Oraliq 100 mm
    fn cmdSplit ratios vertical =
    (
        if selIdx > 0 do
        (
            local p = MT_Panels[selIdx]
            local gap = 100.0
            local n = ratios.count
            local sum = 0.0
            for r in ratios do sum += r
            local total = (if vertical then p.h else p.w) - gap * (n - 1)
            if total > n * 60.0 then
            (
                local news = #()
                local pos = if vertical then p.y + p.h else p.x
                for r in ratios do
                (
                    local q = copy p
                    local sz = total * r / sum
                    if vertical then (q.h = sz; q.y = pos - sz; pos -= sz + gap)
                    else (q.w = sz; q.x = pos; pos += sz + gap)
                    append news q
                )
                deleteItem MT_Panels selIdx
                local first = MT_Panels.count + 1
                join MT_Panels news
                selectPanel first; redraw()
            )
            else messageBox "Panel bo'lish uchun juda kichik." title:"Molding"
        )
    )
    fn cmdClear =
    (
        if MT_Panels.count > 0 and queryBox "Hamma panellar o'chirilsinmi?" title:"Molding" do
        (
            MT_Panels = #()
            selectPanel 0; redraw()
        )
    )
    fn editDim kind =
    (
        local p = if selIdx > 0 then MT_Panels[selIdx] else undefined
        local cap = ""
        local cur = 0.0
        case kind of
        (
            #pw:     (cap = "Panel eni";            cur = p.w)
            #ph:     (cap = "Panel bo'yi";          cur = p.h)
            #left:   (cap = "Chap chetgacha";       cur = p.x)
            #right:  (cap = "O'ng chetgacha";       cur = wallW - p.x - p.w)
            #bottom: (cap = "Polgacha";             cur = p.y)
            #top:    (cap = "Shiftgacha";           cur = wallH - p.y - p.h)
            #wallW:  (cap = "Devor eni";            cur = wallW)
            #wallH:  (cap = "Devor balandligi";     cur = wallH)
            #railY:  (cap = "Reyka balandligi (poldan)"; cur = railY)
        )
        local v = MT_askNumber cap cur
        if v != undefined do
        (
            case kind of
            (
                #pw:     p.w = amax #(50.0, v)
                #ph:     p.h = amax #(50.0, v)
                #left:   p.x = v
                #right:  p.x = wallW - v - p.w
                #bottom: p.y = v
                #top:    p.y = wallH - v - p.h
                #wallW:  wallW = amax #(100.0, v)
                #wallH:  wallH = amax #(100.0, v)
                #railY:  railY = v
            )
            redraw()
        )
    )
    fn cmdWallW = editDim #wallW
    fn cmdWallH = editDim #wallH

    fn addRowRatios y h ratios inner =
    (
        local gap = 100.0
        local sum = 0.0
        for r in ratios do sum += r
        local total = wallW - 200.0 - gap * (ratios.count - 1)
        local x = 100.0
        for r in ratios do
        (
            local p = newPanel x y (total * r / sum) h
            p.inner = inner
            append MT_Panels p
            x += p.w + gap
        )
    )

    fn setBaseCat i =
    (
        baseCat = i
        if i > 0 then (baseH = MT_Cat[i][3] as float; baseD = MT_Cat[i][4] as float; btnBaseCat.text = MT_Cat[i][2])
        else (baseH = 100.0; baseD = 16.0; btnBaseCat.text = "standart")
    )
    fn setCrownCat i =
    (
        crownCat = i
        if i > 0 then (crownH = MT_Cat[i][3] as float; crownD = MT_Cat[i][4] as float; btnCrownCat.text = MT_Cat[i][2])
        else (crownH = 120.0; crownD = 80.0; btnCrownCat.text = "standart")
    )

    -- ------------------------------------------------------------ saqlash
    fn saveLayout f =
    (
        local fs = createFile f
        if fs != undefined do
        (
            format "MOLDING 3\n" to:fs
            format "WALL % % % % % % % %\n" wallW wallH chkBase.checked chkCrown.checked chkRail.checked railY \
                (if baseCat > 0 then MT_Cat[baseCat][2] else "-") (if crownCat > 0 then MT_Cat[crownCat][2] else "-") to:fs
            for p in MT_Panels do
                format "PANEL % % % % % % % % % %\n" p.x p.y p.w p.h p.corner p.prof p.size p.flip p.inner (if p.cat > 0 then MT_Cat[p.cat][2] else "-") to:fs
            close fs
        )
    )
    fn loadLayout f =
    (
        local fs = openFile f
        if fs != undefined do
        (
            MT_Panels = #()
            while not eof fs do
            (
                local t = filterString (readLine fs) " \t"
                if t.count > 1 do case t[1] of
                (
                    "WALL": if t.count >= 7 do
                    (
                        wallW = t[2] as float; wallH = t[3] as float
                        chkBase.checked = (t[4] == "true"); chkCrown.checked = (t[5] == "true")
                        chkRail.checked = (t[6] == "true"); railY = t[7] as float
                        if t.count >= 9 do (setBaseCat (MT_catFind t[8]); setCrownCat (MT_catFind t[9]))
                    )
                    "PANEL": if t.count >= 10 do
                        append MT_Panels (MT_Panel x:(t[2] as float) y:(t[3] as float) w:(t[4] as float) h:(t[5] as float) \
                            corner:(t[6] as integer) prof:(t[7] as integer) size:(t[8] as integer) flip:(t[9] == "true") inner:(t[10] as integer) \
                            cat:(if t.count >= 11 then MT_catFind t[11] else 0))
                )
            )
            close fs
            selectPanel 0; redraw()
        )
    )

    -- ------------------------------------------------------------ yaratish
    fn doCreate =
    (
        if MT_Panels.count == 0 and not chkBase.checked and not chkCrown.checked and not chkRail.checked then
            messageBox "Yaratish uchun hech narsa yo'q." title:"Molding"
        else
        (
            local k = MT_mmK()
            local objs = #()
            undo "Molding yaratish" on
            (
                with redraw off
                (
                    for i = 1 to MT_Panels.count do
                    (
                        local p = MT_Panels[i]
                        local prof = MT_panelProfile p
                        local frs = MT_panelFrames p 8
                        for f = 1 to frs.count do
                        (
                            local o = MT_sweepFrame frs[f] prof (MT_pw p) (MT_pd p) k ("Molding_P" + (formattedPrint i format:"02d") + "_" + (f as string) + (if p.cat > 0 then ("_" + MT_Cat[p.cat][2]) else ""))
                            if o != undefined do append objs o
                        )
                    )
                    local o
                    if chkBase.checked do (o = MT_sweepRun 0.0 wallW 0.0 true (if baseCat > 0 then MT_catProfile baseCat false else MT_getProfile 8 false) baseH baseD k (if baseCat > 0 then ("Plintus_" + MT_Cat[baseCat][2]) else "Molding_Plintus"); if o != undefined do append objs o)
                    if chkCrown.checked do (o = MT_sweepRun 0.0 wallW wallH false (if crownCat > 0 then MT_catProfile crownCat false else MT_getProfile 9 false) crownH crownD k (if crownCat > 0 then ("Karniz_" + MT_Cat[crownCat][2]) else "Molding_Karniz"); if o != undefined do append objs o)
                    if chkRail.checked do (o = MT_sweepRun 0.0 wallW railY true (MT_getProfile 5 false) railH railD k "Molding_Reyka"; if o != undefined do append objs o)

                    local mat = MT_getMaterial()
                    for ob in objs do
                    (
                        addModifier ob (Uvwmap maptype:4 length:(300.0 * k) width:(300.0 * k) height:(300.0 * k))
                        ob.material = mat
                        ob.wirecolor = color 230 225 210
                    )
                    if objs.count > 1 then select (group objs name:(uniqueName "Molding_Devor_"))
                    else if objs.count == 1 do select objs[1]
                )
            )
            redrawViews()
        )
    )

    -- ------------------------------------------------------------ hodisalar
    on MT_Roll open do
    (
        penWall  = dotNetObject "System.Drawing.Pen" (MT_col 40 40 40) 2.0
        penBand  = dotNetObject "System.Drawing.Pen" (MT_col 130 130 130) 1.0
        penFrame = dotNetObject "System.Drawing.Pen" (MT_col 30 30 30) 1.3
        penInner = dotNetObject "System.Drawing.Pen" (MT_col 140 140 140) 1.0
        penSel   = dotNetObject "System.Drawing.Pen" (MT_col 20 90 220) 2.0
        penSelIn = dotNetObject "System.Drawing.Pen" (MT_col 110 160 240) 1.0
        penDim   = dotNetObject "System.Drawing.Pen" (MT_col 210 40 40) 1.0
        penRub   = dotNetObject "System.Drawing.Pen" (MT_col 20 150 60) 1.5
        penRub.DashStyle = (dotNetClass "System.Drawing.Drawing2D.DashStyle").Dash
        fntS  = dotNetObject "System.Drawing.Font" "Arial" 8.0
        fntD  = dotNetObject "System.Drawing.Font" "Arial" 9.0
        brTxt = dotNetObject "System.Drawing.SolidBrush" (MT_col 130 130 130)
        brDim = dotNetObject "System.Drawing.SolidBrush" (MT_col 210 40 40)
        pb.BackColor = MT_col 250 250 247
        ddProf.items = profItems()

        lbHelp.text = "SICHQONCHA:\n\n- Bo'sh joyda torting: yangi panel\n- Panelni suring: ko'chirish\n- Panel chetidan torting: o'lcham\n- Ctrl + surish: nusxa\n- Qizil raqamga 2 marta bosing:\n   aniq o'lcham kiritish\n- O'ng tugma: menyu (nusxa,\n   ko'zgu, bo'lish, o'chirish)\n- Reyka chizig'ini surish mumkin\n\nPanel tanlansa, chapdagi uslub\nunga qo'llanadi. Plintus/karniz\ntugmasi: katalogdan tanlash\n(o'ng tugma: standartga qaytish)."

        if MT_Panels.count == 0 do
        (
            addRowRatios 200.0 550.0 #(1, 3, 1) 0
            addRowRatios 1050.0 1450.0 #(1, 3, 1) 1
        )
        selectPanel 0
        redraw()
    )
    on MT_Roll close do (try (if pb.Image != undefined do pb.Image.Dispose()) catch ())

    on pb MouseDown s e do
    (
        local sx = e.X
        local sy = e.Y
        local w = toWall sx sy
        dragMode = #none
        if (e.Button.ToString()) == "Right" then
        (
            local hit = panelAt w
            selectPanel hit
            redraw()
            if hit > 0 then popUpMenu MT_PanelMenu else popUpMenu MT_WallMenu
        )
        else if (dimAt sx sy) == undefined do
        (
            local ed = edgeAt sx sy
            if railAt sx sy then
            (
                dragMode = #rail
                dragA = w
                dragOrig = [railY, 0]
            )
            else if ed != undefined then
            (
                selectPanel ed[1]
                local p = MT_Panels[selIdx]
                dragMode = #resize
                rzL = ed[2]; rzR = ed[3]; rzB = ed[4]; rzT = ed[5]
                dragA = w
                origRect = #(p.x, p.y, p.w, p.h)
            )
            else
            (
                local hit = panelAt w
                if hit > 0 then
                (
                    if keyboard.controlPressed do
                    (
                        append MT_Panels (copy MT_Panels[hit])
                        hit = MT_Panels.count
                    )
                    selectPanel hit
                    dragMode = #move
                    dragA = w
                    dragOrig = [MT_Panels[hit].x, MT_Panels[hit].y]
                )
                else
                (
                    selectPanel 0
                    dragMode = #draw
                    dragA = [snapEdge w.x (candX 0), snapEdge w.y (candY 0 true)]
                    dragB = dragA
                )
            )
            redraw()
        )
    )

    on pb MouseMove s e do
    (
        local sx = e.X
        local sy = e.Y
        local w = toWall sx sy
        local cur = dotNetClass "System.Windows.Forms.Cursors"
        if dragMode == #none then
        (
            local ed = edgeAt sx sy
            pb.Cursor = if (dimAt sx sy) != undefined then cur.Hand
                else if railAt sx sy then cur.SizeNS
                else if ed != undefined then
                (
                    if (ed[2] or ed[3]) and (ed[4] or ed[5]) then
                        (if (ed[2] and ed[4]) or (ed[3] and ed[5]) then cur.SizeNESW else cur.SizeNWSE)
                    else if ed[2] or ed[3] then cur.SizeWE else cur.SizeNS
                )
                else if (panelAt w) > 0 then cur.SizeAll
                else cur.Cross
        )
        else
        (
            case dragMode of
            (
                #move:
                (
                    local p = MT_Panels[selIdx]
                    p.x = snapMove (dragOrig.x + w.x - dragA.x) p.w (candX selIdx) (wallW / 2.0)
                    p.y = snapMove (dragOrig.y + w.y - dragA.y) p.h (candY selIdx true) (-1e9)
                )
                #resize:
                (
                    local p = MT_Panels[selIdx]
                    local dx = w.x - dragA.x
                    local dy = w.y - dragA.y
                    local x0 = origRect[1]
                    local x1 = origRect[1] + origRect[3]
                    local y0 = origRect[2]
                    local y1 = origRect[2] + origRect[4]
                    if rzL do x0 = amin #((snapEdge (x0 + dx) (candX selIdx)), x1 - 50.0)
                    if rzR do x1 = amax #((snapEdge (x1 + dx) (candX selIdx)), x0 + 50.0)
                    if rzB do y0 = amin #((snapEdge (y0 + dy) (candY selIdx true)), y1 - 50.0)
                    if rzT do y1 = amax #((snapEdge (y1 + dy) (candY selIdx true)), y0 + 50.0)
                    p.x = x0; p.w = x1 - x0; p.y = y0; p.h = y1 - y0
                )
                #rail: railY = snapEdge (dragOrig.x + w.y - dragA.y) (candY 0 false)
                #draw: dragB = [snapEdge w.x (candX 0), snapEdge w.y (candY 0 true)]
            )
            if (timestamp() - lastDraw) > 30 do (redraw(); lastDraw = timestamp())
        )
    )

    on pb MouseUp s e do
    (
        if dragMode == #draw do
        (
            local x0 = amin #(dragA.x, dragB.x)
            local y0 = amin #(dragA.y, dragB.y)
            local w = abs (dragB.x - dragA.x)
            local h = abs (dragB.y - dragA.y)
            if w >= 50 and h >= 50 do
            (
                append MT_Panels (newPanel x0 y0 w h)
                selectPanel MT_Panels.count
            )
        )
        dragMode = #none
        redraw()
    )

    on pb MouseDoubleClick s e do
    (
        local kind = dimAt e.X e.Y
        if kind != undefined do
        (
            dragMode = #none
            editDim kind
        )
    )

    on ddProf selected i do
    (
        if i == 10 do
        (
            local o = pickObject message:"Profil splaynini tanlang (Front ko'rinishida chizilgan)" filter:shapeFilt
            local pts = if isValidNode o then MT_readCustom o else undefined
            if pts != undefined then
            (
                MT_CustomNode = o
                MT_CustomPts = pts
                ddProf.items = profItems()
                ddProf.selection = 10
            )
            else if MT_CustomPts == undefined do
            (
                if isValidNode o do messageBox "Bu splayndan profil o'qib bo'lmadi." title:"Molding"
                ddProf.selection = (styleTarget()).prof
            )
        )
        applyStyleUI resetCat:true
    )
    on ddSize selected i do applyStyleUI resetCat:true
    on btnCat pressed do
    (
        local k = MT_pickCatalog 1 (styleTarget()).cat
        if k > 0 do
        (
            if MT_Cat[k][1] == 1 then
            (
                for t in #(styleTarget(), defStyle) do t.cat = k
                loadStyle(); redraw()
            )
            else if MT_Cat[k][1] == 2 then (setCrownCat k; chkCrown.checked = true; redraw())
            else (setBaseCat k; chkBase.checked = true; redraw())
        )
    )
    on btnBaseCat pressed do (local k = MT_pickCatalog 3 baseCat; if k > 0 and MT_Cat[k][1] == 3 do (setBaseCat k; chkBase.checked = true; redraw()))
    on btnCrownCat pressed do (local k = MT_pickCatalog 2 crownCat; if k > 0 and MT_Cat[k][1] == 2 do (setCrownCat k; chkCrown.checked = true; redraw()))
    on btnBaseCat rightclick do (setBaseCat 0; redraw())
    on btnCrownCat rightclick do (setCrownCat 0; redraw())
    on ddCorner selected i do applyStyleUI()
    on ddFrames selected i do applyStyleUI()
    on chkBase changed v do redraw()
    on chkCrown changed v do redraw()
    on chkRail changed v do redraw()

    on btnSave pressed do
    (
        local f = getSaveFileName caption:"Molding sxemasini saqlash" types:"Molding sxema (*.mld)|*.mld"
        if f != undefined do saveLayout f
    )
    on btnOpen pressed do
    (
        local f = getOpenFileName caption:"Molding sxemasini ochish" types:"Molding sxema (*.mld)|*.mld|Hammasi|*.*"
        if f != undefined do loadLayout f
    )
    on btnCreate pressed do doCreate()
)

rcmenu MT_PanelMenu
(
    menuItem miDup "Nusxa (o'ngga)"
    menuItem miMir "Ko'zgu nusxa (simmetrik)"
    menuItem miCenter "Devor o'rtasiga"
    separator sp1
    subMenu "Eniga bo'lish"
    (
        menuItem miS2 "2 ta teng"
        menuItem miS3 "3 ta teng"
        menuItem miS4 "4 ta teng"
        menuItem miS121 "3 ta  (1 : 2 : 1)"
        menuItem miS131 "3 ta  (1 : 3 : 1)"
    )
    subMenu "Bo'yiga bo'lish"
    (
        menuItem miV2 "2 ta teng"
        menuItem miV3 "3 ta teng"
    )
    menuItem miFlip "Profilni teskari aylantirish"
    separator sp2
    menuItem miDel "O'chirish"

    on miDup picked do MT_Roll.cmdDup()
    on miMir picked do MT_Roll.cmdMir()
    on miCenter picked do MT_Roll.cmdCenter()
    on miS2 picked do MT_Roll.cmdSplit #(1, 1) false
    on miS3 picked do MT_Roll.cmdSplit #(1, 1, 1) false
    on miS4 picked do MT_Roll.cmdSplit #(1, 1, 1, 1) false
    on miS121 picked do MT_Roll.cmdSplit #(1, 2, 1) false
    on miS131 picked do MT_Roll.cmdSplit #(1, 3, 1) false
    on miV2 picked do MT_Roll.cmdSplit #(1, 1) true
    on miV3 picked do MT_Roll.cmdSplit #(1, 1, 1) true
    on miFlip picked do MT_Roll.cmdFlip()
    on miDel picked do MT_Roll.cmdDel()
)

rcmenu MT_WallMenu
(
    menuItem miWW "Devor eni..."
    menuItem miWH "Devor balandligi..."
    separator sp1
    menuItem miClear "Hamma panellarni o'chirish"
    on miWW picked do MT_Roll.cmdWallW()
    on miWH picked do MT_Roll.cmdWallH()
    on miClear picked do MT_Roll.cmdClear()
)

createDialog MT_Roll

-- Asboblar paneliga qo'shish uchun macroScript (Customize > Customize User Interface > "Musobek Tools")
(
    local src = getSourceFileName()
    if src != undefined do
        try (execute ("macroScript MoldingTool category:\"Musobek Tools\" buttonText:\"Molding\" tooltip:\"Devor moldinglari yasovchi\" ( fileIn @\"" + src + "\" )")) catch ()
)
