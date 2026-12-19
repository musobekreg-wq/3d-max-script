/*
================================================================================
 CeilingTool v2.3  —  3ds Max uchun potolok (shift) yasovchi
================================================================================
 Nima qiladi (v2 interfeysi, foydalanuvchi tanlagan 2-variant):
   To'q temali oyna: tepada xona o'lchamlari va rejimlar (Kontur / Spot /
   Lyustra / Chiziqli chiroq), chapda reja (tepadan), o'ngda "Sathlar"
   ro'yxati (ko'z, shakl, pasayish, LED, Karniz) va rasmli karniz katalogi,
   pastda razrez va YARATISH tugmasi. "YARATISH" hammasini
   Editable Poly (gipsokarton pog'onalar, LED nishalar, karnizlar) va
   Corona chiroqlari qilib yaratadi.

 Koordinatalar: tepadan ko'rinish, X = o'ngga, Y = yuqoriga (dunyo XY).
   Z = poldan balandlik (pol dunyoda CT_BaseZ balandlikda). Barcha o'lchamlar mm.

 v2.3: "Sahnadan" tugmasi - sahnadagi tayyor potolokni (masalan Archuz
   eksporti) o'qiydi: xona konturi, sathlar shakli, o'lchami va balandligi
   oynaga ko'chadi. YARATISH potolokni aynan o'sha joyga (X, Y, Z) qo'yadi.

 Tuzilishi:
   1) MT_ kutubxona (MoldingTool.ms dan olingan, bir xil): birliklar,
      profillar, miter, Evroplast katalogi va tanlash oynasi
   2) CT_ : potolok ma'lumotlari, geometriya, oyna

 Talablar: 3ds Max 2020+ (2023+ tavsiya), Corona 12 (chiroqlar uchun).
 Ishga tushirish: Scripting > Run Script... > CeilingTool.ms
================================================================================
*/

global MT_Cat
global MT_CustomPts

-- ============================================================================
-- 1. KUTUBXONA (MoldingTool.ms bilan bir xil)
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

fn MT_fmt v =
(
    local r = floor (v + 0.5)
    if abs (v - r) < 0.05 then (r as integer) as string else formattedPrint v format:".1f"
)

fn MT_col r g b = (dotNetClass "System.Drawing.Color").FromArgb r g b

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

-- ============================================================================
-- 2. POTOLOK MA'LUMOTLARI
-- ============================================================================
-- kind: 1 to'rtburchak, 2 yumaloq burchak, 3 oval, 4 erkin shakl (sahnadan olingan)
-- pts: erkin shakl nuqtalari, x/y/w/h ramkasiga nisbatan 0..1 (surish va o'lcham o'zgartirish shundoq ishlaydi)
-- lvl: plitadan pastga masofa (mm). 0 = plitaning o'zi. Shift balandligi = CT_SlabH - lvl
-- vis: ko'rinadimi (yashirilgani yaratilmaydi), crnCat: karniz katalog indeksi (0 = standart)
struct CT_Shape (kind = 1, x = 0.0, y = 0.0, w = 1000.0, h = 1000.0, lvl = 100.0, led = false, crn = false, vis = true, crnCat = 0, pts = undefined)
-- kind: 1 spot, 2 lyustra
struct CT_Light (kind = 1, x = 0.0, y = 0.0)
struct CT_Line (x0 = 0.0, y0 = 0.0, x1 = 1000.0, y1 = 0.0)

global CT_Roll
global CT_ShapeMenu
global CT_RoomMenu
global CT_LightMenu
global CT_Shapes
global CT_Lights
global CT_Lines
global CT_RoomPts
global CT_RoomFromSpline
global CT_SlabH
global CT_RootLvl
global CT_WallCrn
global CT_WallCat
global CT_NicheCat
global CT_NumVal
global CT_NumOK
global CT_NumCaption = ""

if CT_Shapes == undefined do CT_Shapes = #()
-- eski versiyadan (v1) xotirada qolgan sathlarni yangi tuzilishga o'tkazish
CT_Shapes = for s in CT_Shapes collect
(
    try (s.vis; s.crnCat; s.pts; s)
    catch
    (
        local ns = CT_Shape()
        for nm in #(#kind, #x, #y, #w, #h, #lvl, #led, #crn, #vis, #crnCat) do try (setProperty ns nm (getProperty s nm)) catch ()
        ns
    )
)
if CT_Lights == undefined do CT_Lights = #()
if CT_Lines == undefined do CT_Lines = #()
if CT_RoomPts == undefined do CT_RoomPts = #([0, 0], [4000, 0], [4000, 5000], [0, 5000])
if CT_RoomFromSpline == undefined do CT_RoomFromSpline = false
if CT_SlabH == undefined do CT_SlabH = 3000.0
if CT_RootLvl == undefined do CT_RootLvl = 150.0
if CT_WallCrn == undefined do CT_WallCrn = true
if CT_WallCat == undefined do CT_WallCat = 0
if CT_NicheCat == undefined do CT_NicheCat = 0
global CT_BaseZ
if CT_BaseZ == undefined do CT_BaseZ = 0.0   -- pol balandligi dunyoda (mm)

-- LED nisha o'lchamlari (mm)
global CT_Gap = 80.0      -- yashirin cho'ntak chuqurligi (gorizontal)
global CT_Lip = 40.0      -- pastki labning qalinligi (gipsokarton + profil)
global CT_Top = 20.0      -- plitadan yuqoriga qo'shimcha qalinlik (ko'rinmaydi)
global CT_RoundR = 250.0  -- yumaloq burchak radiusi
global CT_Seg
if CT_Seg == undefined do CT_Seg = 30   -- aylana joylarda: 90 gradusga nechta segment

fn CT_setp o nm v = (if o != undefined and hasProperty o nm do try (setProperty o nm v) catch ())

fn CT_ccw pts = if (MT_signedArea pts) < 0 then (for i = pts.count to 1 by -1 collect pts[i]) else pts
fn CT_rev pts = for i = pts.count to 1 by -1 collect pts[i]

fn CT_bbox pts =
(
    local mn = [1e9, 1e9]
    local mx = [-1e9, -1e9]
    for p in pts do
    (
        if p.x < mn.x do mn.x = p.x
        if p.y < mn.y do mn.y = p.y
        if p.x > mx.x do mx.x = p.x
        if p.y > mx.y do mx.y = p.y
    )
    #(mn, mx)
)

-- Kontur nuqtalari (soat strelkasiga teskari)
fn CT_shapePts s =
(
    local pts = #()
    case s.kind of
    (
        2: (
            local r = amin #(CT_RoundR, s.w / 3.0, s.h / 3.0)
            local cs = #([s.x + s.w - r, s.y + r], [s.x + s.w - r, s.y + s.h - r], [s.x + r, s.y + s.h - r], [s.x + r, s.y + r])
            local ns = amax #(2, CT_Seg as integer)
            for c = 1 to 4 do
                for i = 0 to ns do
                (
                    local a = -90.0 + (c - 1) * 90.0 + 90.0 * i / ns
                    append pts (cs[c] + [r * cos a, r * sin a])
                )
        )
        3: (
            local cx = s.x + s.w / 2.0
            local cy = s.y + s.h / 2.0
            local ns = amax #(8, (CT_Seg * 4) as integer)
            for i = 0 to ns - 1 do
            (
                local a = 360.0 * i / ns
                append pts [cx + s.w / 2.0 * cos a, cy + s.h / 2.0 * sin a]
            )
        )
        4: (
            if s.pts != undefined and s.pts.count >= 3 then
                pts = for u in s.pts collect [s.x + u.x * s.w, s.y + u.y * s.h]
            else
                pts = #([s.x, s.y], [s.x + s.w, s.y], [s.x + s.w, s.y + s.h], [s.x, s.y + s.h])
        )
        default: pts = #([s.x, s.y], [s.x + s.w, s.y], [s.x + s.w, s.y + s.h], [s.x, s.y + s.h])
    )
    MT_cleanPts pts
)

fn CT_ptIn p pts =
(
    local c = false
    local n = pts.count
    local j = n
    for i = 1 to n do
    (
        local a = pts[i]
        local b = pts[j]
        if ((a.y > p.y) != (b.y > p.y)) and (p.x < (b.x - a.x) * (p.y - a.y) / (b.y - a.y) + a.x) do c = not c
        j = i
    )
    c
)

-- a kontur b ning ichidami (bbox bo'yicha; erkin shakl uchun markaz ham ichida bo'lishi kerak)
fn CT_inside a b =
(
    local r = a.x >= b.x - 0.5 and a.y >= b.y - 0.5 and a.x + a.w <= b.x + b.w + 0.5 and a.y + a.h <= b.y + b.h + 0.5
    if r and b.kind == 4 do r = CT_ptIn [a.x + a.w / 2.0, a.y + a.h / 2.0] (CT_shapePts b)
    r
)

-- ota kontur (0 = xonaning o'zi)
fn CT_parentOf i =
(
    local s = CT_Shapes[i]
    local best = 0
    local bestA = 1e30
    for j = 1 to CT_Shapes.count where j != i and CT_Shapes[j].vis do
    (
        local t = CT_Shapes[j]
        local areaP = t.w * t.h
        local areaS = s.w * s.h
        if (CT_inside s t) and (areaP > areaS + 0.5 or (abs (areaP - areaS) <= 0.5 and j < i)) and areaP < bestA do (best = j; bestA = areaP)
    )
    best
)
fn CT_lvlOf i = if i == 0 then CT_RootLvl else CT_Shapes[i].lvl

-- nuqta qaysi konturda (eng kichigi)
fn CT_shapeAt p =
(
    local best = 0
    local bestA = 1e30
    for i = 1 to CT_Shapes.count do
    (
        local s = CT_Shapes[i]
        if s.vis and p.x >= s.x and p.x <= s.x + s.w and p.y >= s.y and p.y <= s.y + s.h and (s.w * s.h) < bestA and (CT_ptIn p (CT_shapePts s)) do
            (best = i; bestA = s.w * s.h)
    )
    best
)
-- nuqtadagi shift balandligi (poldan)
fn CT_ceilZ p = CT_SlabH - (CT_lvlOf (CT_shapeAt p))

fn CT_ledOK i =
(
    if i == 0 then false
    else
    (
        local s = CT_Shapes[i]
        s.led and abs (s.lvl - (CT_lvlOf (CT_parentOf i))) >= CT_Lip + 30.0
    )
)

-- ============================================================================
-- 3. GEOMETRIYA
-- ============================================================================

-- Gorizontal qatlam: tashqi kontur + teshiklar, z0..z1 (mm) oralig'ida Extrude
fn CT_layer polys z0 z1 k nm =
(
    local ss = SplineShape name:nm
    for pts in polys do
    (
        local si = addNewSpline ss
        for p in pts do addKnot ss si #corner #line ([p.x, p.y, 0.0] * k)
        close ss si
    )
    updateShape ss
    ss.pos = [0.0, 0.0, z0 * k]
    addModifier ss (Extrude amount:((z1 - z0) * k) segs:1 capStart:true capEnd:true capType:1 output:1)
    convertToPoly ss
    ss
)

fn CT_signedVol m =
(
    local v = 0.0
    for f = 1 to m.numfaces do
    (
        local fv = getFace m f
        local a = getVert m fv.x
        local b = getVert m fv.y
        local c = getVert m fv.z
        v += dot a (cross b c)
    )
    v
)

-- Shift karnizi: yopiq yo'l (devor tomoni), profil yo'lning chap tomoniga
-- (CCW yo'lda xona ichiga) chiqadi, z = shift sathi. u = devor bo'ylab pastga, v = shiftda.
fn CT_crown pts z prof pw pd k nm =
(
    local md = MT_miter pts
    local np = pts.count
    local nq = prof.count
    local verts = #()
    for i = 1 to np do
        for j = 1 to nq do
        (
            local q = prof[j]
            local P = pts[i] + md[1][i] * (md[2][i] * q.y * pd)
            append verts ([P.x, P.y, z - q.x * pw] * k)
        )
    local faces = #()
    for i = 1 to np do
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
    if (CT_signedVol m) < 0 do meshop.flipNormals m #{1..m.numfaces}
    for f = 1 to m.numfaces do setFaceSmoothGroup m f 0
    try (meshop.autoSmooth m #{1..m.numfaces} 35.0) catch ()
    update m
    convertToPoly m
    m
)

-- sahnadan olingan karniz profili: #(nuqtalar [u,v], devordagi balandligi, shiftdagi eni, nomi)
global CT_CustomCrn
global CT_SpotModel
global CT_ChandModel
fn CT_hasCustom = CT_CustomCrn != undefined and CT_CustomCrn.count >= 4
fn CT_crownProfile cat =
(
    if cat > 0 then MT_catProfile cat false
    else if cat == -1 and CT_hasCustom() then deepCopy CT_CustomCrn[1]
    else MT_builtinProfile 9
)
fn CT_crownSize cat def =
(
    if cat > 0 then [MT_Cat[cat][3] as float, MT_Cat[cat][4] as float]
    else if cat == -1 and CT_hasCustom() then [CT_CustomCrn[2], CT_CustomCrn[3]]
    else def
)
fn CT_crownName cat = if cat > 0 then ("_" + MT_Cat[cat][2]) else if cat == -1 and CT_hasCustom() then ("_" + CT_CustomCrn[4]) else ""

-- Sahnadagi splayndan karniz kesimi. Splaynni Front ko'rinishida chizing:
-- chap tomoni devor, yuqori tomoni shift (X = xonaga chiqishi, Y = balandlik).
fn CT_readProfile node =
(
    if not isValidNode node do return undefined
    local res = undefined
    local tmp = copy node
    try
    (
        convertToSplineShape tmp
        local inv = inverse node.transform
        local k = MT_mmK()
        local pts = #()
        for s = 1 to (numSegments tmp 1) do
            for j = 0 to 7 do
            (
                local lp = (interpBezier3D tmp 1 s (j / 8.0)) * inv
                append pts [lp.x, lp.y]
            )
        local bb = CT_bbox pts
        local dx = amax #(bb[2].x - bb[1].x, 1e-6)
        local dy = amax #(bb[2].y - bb[1].y, 1e-6)
        -- u = shiftdan pastga (0..1), v = devordan xonaga (0..1)
        local prof = MT_cleanPts (for p in pts collect [(bb[2].y - p.y) / dy, (p.x - bb[1].x) / dx])
        if prof.count >= 3 do res = #(prof, dy / k, dx / k, node.name)
    )
    catch (res = undefined)
    try (delete tmp) catch ()
    res
)

-- Sahnadagi modelni (guruh bo'lsa ham) instance qilib nuqtaga qo'yish
fn CT_allNodes n = (local r = #(n); for c in n.children do join r (CT_allNodes c); r)
fn CT_cloneAt m pos =
(
    local nn = #()
    if isValidNode m do
    (
        local src = CT_allNodes m
        maxOps.cloneNodes src cloneType:#instance newNodes:&nn
        local dlt = pos - m.pos
        for n in nn where n.parent == undefined or (findItem nn n.parent) == 0 do n.pos += dlt
    )
    nn
)

-- Gorizontal sirt (teshiklari bilan). down = true: pastga qaragan (shift yuzasi)
fn CT_flat polys z down k nm =
(
    local z0 = if down then z else z - 1.0
    local o = CT_layer polys z0 (z0 + 1.0) k nm
    local del = #{}
    for f = 1 to (polyop.getNumFaces o) do
    (
        local nz = (polyop.getFaceNormal o f).z
        if (down and nz > -0.9) or (not down and nz < 0.9) do del[f] = true
    )
    polyop.deleteFaces o del delIsoVerts:true
    polyop.setFaceSmoothGroup o #{1..(polyop.getNumFaces o)} 1
    o
)
-- Vertikal devor (yopiq kontur bo'ylab). inward = true: normal kontur ichiga qaraydi
fn CT_wall pts z0 z1 inward k nm =
(
    local np = pts.count
    local verts = #()
    for p in pts do (append verts ([p.x, p.y, z0] * k); append verts ([p.x, p.y, z1] * k))
    local faces = #()
    for i = 1 to np do
    (
        local j = if i == np then 1 else i + 1
        local a = 2 * i - 1
        local b = 2 * j - 1
        append faces [a, b, b + 1]
        append faces [a, b + 1, a + 1]
    )
    local m = mesh vertices:verts faces:faces name:nm
    for f = 1 to faces.count by 2 do (setEdgeVis m f 3 false; setEdgeVis m (f + 1) 1 false)
    -- birinchi qirra uchun kutilgan normal (CCW konturda ichkari = chap tomon)
    local e = MT_n2 (pts[2] - pts[1])
    local want = if inward then [-e.y, e.x] else [e.y, -e.x]
    local fnrm = getFaceNormal m 1
    if fnrm.x * want.x + fnrm.y * want.y < 0 do meshop.flipNormals m #{1..m.numfaces}
    for f = 1 to m.numfaces do setFaceSmoothGroup m f 0
    try (meshop.autoSmooth m #{1..m.numfaces} 30.0) catch ()
    update m
    convertToPoly m
    m
)

fn CT_findMat nm =
(
    local m = undefined
    for sm in sceneMaterials do if m == undefined and sm.name == nm do m = sm
    m
)
fn CT_whiteMat =
(
    local m = CT_findMat "Potolok_Oq"
    if m == undefined do try (m = CoronaPhysicalMtl name:"Potolok_Oq"; m.baseColor = color 238 237 233) catch (m = undefined)
    if m == undefined do try (m = CoronaMtl name:"Potolok_Oq"; m.colorDiffuse = color 238 237 233) catch (m = undefined)
    if m == undefined do m = StandardMaterial name:"Potolok_Oq" diffuse:(color 238 237 233)
    m
)
fn CT_lightMat nm col inten =
(
    local m = CT_findMat nm
    if m == undefined do
    (
        try (m = CoronaLightMtl name:nm) catch (m = undefined)
        if m != undefined then
        (
            CT_setp m #color col
            CT_setp m #intensity inten
            CT_setp m #emitLight true
            CT_setp m #twosidedEmission true
        )
        else m = StandardMaterial name:nm diffuse:col selfIllumAmount:100
    )
    m
)
fn CT_newCoronaLight nm shp =
(
    local L = undefined
    try (L = CoronaLight name:nm) catch (L = undefined)
    if L != undefined do CT_setp L #shape shp
    L
)

-- ============================================================================
-- 4. YARATISH (oynadan mustaqil)
-- ============================================================================
fn CT_create wallCrn lightsOn =
(
    local k = MT_mmK()
    local n = CT_Shapes.count
    local H = CT_SlabH
    local g = CT_Gap
    local lip = CT_Lip
    local zt = H + CT_Top
    local roomPts = CT_ccw CT_RoomPts
    local par = for i = 1 to n collect CT_parentOf i
    local warn = #()

    -- bir-birini kesib o'tgan konturlarni tekshirish
    for i = 1 to n do
        for j = i + 1 to n do
        (
            local a = CT_Shapes[i]
            local b = CT_Shapes[j]
            local ov = a.x < b.x + b.w - 0.5 and b.x < a.x + a.w - 0.5 and a.y < b.y + b.h - 0.5 and b.y < a.y + a.h - 0.5
            if ov and a.kind != 4 and b.kind != 4 and not (CT_inside a b) and not (CT_inside b a) do append warn ((i as string) + " va " + (j as string))
        )
    if warn.count > 0 and not (queryBox ("Ba'zi konturlar bir-birini kesib o'tgan (" + warn[1] + "). Ular ichma-ich yoki alohida bo'lishi kerak.\nBaribir yaratilsinmi?") title:"Potolok") do return false

    local solids = #()
    local leds = #()
    local crowns = #()
    local extras = #()
    undo "Potolok yaratish" on
    (
        with redraw off
        (
            -- 1) gipsokarton pog'onalar
            for i = 0 to n do
            (
                local outl = if i == 0 then roomPts else CT_ccw (CT_shapePts CT_Shapes[i])
                local d = CT_lvlOf i
                local pl = if i == 0 then d else CT_lvlOf par[i]
                local ledOn = CT_ledOK i
                local up = d < pl
                local zc = H - d
                local zp = H - pl
                local zb = zc
                local nm = if i == 0 then "Potolok_Asosiy" else ("Potolok_K" + (formattedPrint i format:"02d"))
                -- shift yuzasi (pastga qaragan), bolalari teshik bo'lib
                local outerF = if ledOn and up then MT_offsetPath outl (-g) else outl
                local holes = #()
                for j = 1 to n where par[j] == i do
                (
                    local cp = CT_ccw (CT_shapePts CT_Shapes[j])
                    local dj = CT_Shapes[j].lvl
                    if (CT_ledOK j) and dj > d then append holes (MT_offsetPath cp g) else append holes cp
                )
                append solids (CT_flat (#(outerF) + holes) zc true k nm)
                -- yon devorlar va LED cho'ntagi
                if i > 0 and abs (d - pl) > 0.5 do
                (
                    if not ledOn then
                        append solids (CT_wall outl (amin #(zc, zp)) (amax #(zc, zp)) up k nm)
                    else if up then
                    (
                        -- nisha: ota sathning labi, lab usti, orqa devor
                        append solids (CT_wall outl zp (zp + lip) true k nm)
                        append solids (CT_flat #(MT_offsetPath outl (-g), outl) (zp + lip) false k nm)
                        append solids (CT_wall (MT_offsetPath outl (-g)) (zp + lip) zc true k nm)
                    )
                    else
                    (
                        -- tushirilgan quti ("parящий"): lab, lab usti, ichki devor
                        append solids (CT_wall outl zc (zc + lip) false k nm)
                        append solids (CT_flat #(outl, MT_offsetPath outl g) (zc + lip) false k nm)
                        append solids (CT_wall (MT_offsetPath outl g) (zc + lip) zp false k nm)
                    )
                )

                -- LED lenta (cho'ntak ichida, lab ustida)
                if ledOn do
                (
                    local a1 = g - 25.0
                    local a2 = g - 13.0
                    local zl = if up then (H - pl + lip) else (zb + lip)
                    local ring = if up then #(MT_offsetPath outl (-a2), MT_offsetPath outl (-a1))
                                       else #(MT_offsetPath outl a1, MT_offsetPath outl a2)
                    append leds (CT_layer ring (zl + 0.5) (zl + 3.0) k ("Potolok_LED_K" + (formattedPrint i format:"02d")))
                )
                -- kontur karnizi
                if i > 0 and CT_Shapes[i].crn do
                (
                    local cc = CT_Shapes[i].crnCat
                    local cpro = CT_crownProfile cc
                    local csz = CT_crownSize cc [80.0, 50.0]
                    local cn = "Karniz_K" + (formattedPrint i format:"02d") + (CT_crownName cc)
                    if up then
                        append crowns (CT_crown (if ledOn then MT_offsetPath outl (-g) else outl) zb cpro csz.x csz.y k cn)
                    else if not ledOn do
                        append crowns (CT_crown (CT_rev outl) (H - pl) cpro csz.x csz.y k cn)
                )
            )

            -- 2) devor karnizi (asosiy shift sathida)
            if wallCrn do
            (
                local csz = CT_crownSize CT_WallCat [120.0, 80.0]
                append crowns (CT_crown roomPts (H - CT_RootLvl) (CT_crownProfile CT_WallCat) csz.x csz.y k \
                    ("Karniz_Devor" + (CT_crownName CT_WallCat)))
            )

            -- 3) bitta obyektga birlashtirish
            local cObj = solids[1]
            for j = 2 to solids.count do polyop.attach cObj solids[j]
            -- choklarni payvandlash: bitta yaxlit sirt
            try (cObj.weldThreshold = 0.5 * k) catch ()
            try (polyop.weldVertsByThreshold cObj #{1..(polyop.getNumVerts cObj)}) catch ()
            -- smoothing: hammasini tozalab, 30 gradusdan keskin qirralarni ajratish
            -- (tekis shift va tik devor bir guruhda qolib, qora dog'lar chiqmasligi uchun)
            try (polyop.setFaceSmoothGroup cObj #{1..(polyop.getNumFaces cObj)} 0) catch ()
            addModifier cObj (Smooth autoSmooth:true threshold:30.0)
            convertToPoly cObj
            cObj.name = uniqueName "Potolok_"
            cObj.material = CT_whiteMat()
            cObj.wirecolor = color 225 225 220
            addModifier cObj (Uvwmap maptype:4 length:(1000.0 * k) width:(1000.0 * k) height:(1000.0 * k))
            append extras cObj

            local crnObj = undefined
            if crowns.count > 0 do
            (
                crnObj = crowns[1]
                for j = 2 to crowns.count do polyop.attach crnObj crowns[j]
                addModifier crnObj (Smooth autoSmooth:true threshold:35.0)
                convertToPoly crnObj
                crnObj.name = uniqueName "Potolok_Karniz_"
                crnObj.material = CT_whiteMat()
                crnObj.wirecolor = color 230 225 210
                addModifier crnObj (Uvwmap maptype:4 length:(300.0 * k) width:(300.0 * k) height:(300.0 * k))
                append extras crnObj
            )
            if leds.count > 0 do
            (
                local ledObj = leds[1]
                for j = 2 to leds.count do polyop.attach ledObj leds[j]
                ledObj.name = uniqueName "Potolok_LED_"
                ledObj.material = CT_lightMat "Potolok_LED_lenta" (color 255 210 160) 25.0
                ledObj.wirecolor = color 255 200 60
                append extras ledObj
            )

            -- 4) spotlar (hammasi instance: bittasini o'zgartirsangiz hammasi o'zgaradi)
            local spotGeo = undefined
            local spotLed = undefined
            local spotLight = undefined
            local useSpotM = isValidNode CT_SpotModel
            for L in CT_Lights where L.kind == 1 and useSpotM do
                join extras (CT_cloneAt CT_SpotModel ([L.x, L.y, CT_ceilZ [L.x, L.y]] * k))
            for L in CT_Lights where L.kind == 1 and not useSpotM do
            (
                local z = CT_ceilZ [L.x, L.y]
                local rim
                local disc
                if spotGeo == undefined then
                (
                    rim = Cylinder radius:(45.0 * k) height:(6.0 * k) sides:24 heightsegs:1 name:(uniqueName "Spot_korpus_")
                    rim.material = CT_whiteMat()
                    disc = Cylinder radius:(32.0 * k) height:(1.0 * k) sides:24 heightsegs:1 name:(uniqueName "Spot_shisha_")
                    disc.material = CT_lightMat "Spot_shisha" (color 255 236 210) 5.0
                    spotGeo = rim
                    spotLed = disc
                )
                else
                (
                    rim = instance spotGeo
                    disc = instance spotLed
                )
                rim.pos = [L.x, L.y, z - 6.0] * k
                disc.pos = [L.x, L.y, z - 7.0] * k
                append extras rim
                append extras disc
                if lightsOn do
                (
                    local cl = if spotLight == undefined then CT_newCoronaLight (uniqueName "Spot_CoronaLight_") 2 else instance spotLight
                    if cl != undefined do
                    (
                        if spotLight == undefined do
                        (
                            spotLight = cl
                            CT_setp cl #width (30.0 * k)
                            CT_setp cl #height (30.0 * k)
                            CT_setp cl #directionality 0.6
                            CT_setp cl #visibleDirectly false
                            CT_setp cl #color (color 255 228 196)
                            CT_setp cl #intensity 300.0
                        )
                        cl.pos = [L.x, L.y, z - 12.0] * k
                        append extras cl
                    )
                )
            )
            -- 5) lyustralar
            for L in CT_Lights where L.kind == 2 and isValidNode CT_ChandModel do
                join extras (CT_cloneAt CT_ChandModel ([L.x, L.y, CT_ceilZ [L.x, L.y]] * k))
            for L in CT_Lights where L.kind == 2 and not (isValidNode CT_ChandModel) do
            (
                local z = CT_ceilZ [L.x, L.y]
                local pt = Point name:(uniqueName "Lyustra_joyi_") size:(200.0 * k) cross:true box:false
                pt.pos = [L.x, L.y, z] * k
                append extras pt
                if lightsOn do
                (
                    local cl = CT_newCoronaLight (uniqueName "Lyustra_CoronaLight_") 0
                    if cl != undefined do
                    (
                        CT_setp cl #width (120.0 * k)
                        CT_setp cl #color (color 255 222 180)
                        CT_setp cl #intensity 10.0
                        cl.pos = [L.x, L.y, z - 600.0] * k
                        append extras cl
                    )
                )
            )
            -- 6) chiziqli chiroqlar (trek / LED profil)
            for l in CT_Lines do
            (
                local a = [l.x0, l.y0]
                local b = [l.x1, l.y1]
                local len = MT_d2 a b
                if len > 10.0 do
                (
                    local mid = (a + b) / 2.0
                    local z = CT_ceilZ mid
                    local ang = atan2 (b.y - a.y) (b.x - a.x)
                    local tm = (rotateZMatrix ang)
                    local bx = Box width:(len * k) length:(35.0 * k) height:(40.0 * k) name:(uniqueName "Chiziqli_chiroq_")
                    bx.transform = tm * (transMatrix ([mid.x, mid.y, z - 40.0] * k))
                    bx.material = CT_findMat "Trek_qora"
                    if bx.material == undefined do bx.material = (try (CoronaPhysicalMtl name:"Trek_qora" baseColor:(color 25 25 25)) catch (StandardMaterial name:"Trek_qora" diffuse:(color 25 25 25)))
                    local st = Box width:((len - 10.0) * k) length:(25.0 * k) height:(1.0 * k) name:(uniqueName "Chiziqli_chiroq_LED_")
                    st.transform = tm * (transMatrix ([mid.x, mid.y, z - 41.0] * k))
                    st.material = CT_lightMat "Chiziqli_chiroq_LED" (color 255 240 225) 15.0
                    append extras bx
                    append extras st
                )
            )

            -- pol balandligi: hammasini dunyodagi joyiga ko'tarish (sahnadan olingan potolok)
            if CT_BaseZ != 0.0 do
                for o in extras where isValidNode o and (o.parent == undefined or (findItem extras o.parent) == 0) do
                    move o [0.0, 0.0, CT_BaseZ * k]
            if extras.count > 1 then select (group extras name:(uniqueName "Potolok_guruh_"))
            else if extras.count == 1 do select extras[1]
        )
    )
    redrawViews()
    true
)



-- yashirilgan sathlarsiz yaratish
fn CT_createVisible wallCrn lightsOn =
(
    local allS = CT_Shapes
    CT_Shapes = for s in allS where s.vis collect s
    local r = false
    try (r = CT_create wallCrn lightsOn)
    catch (CT_Shapes = allS; throw())
    CT_Shapes = allS
    r
)

-- ============================================================================
-- 5. OYNA (v2: to'q tema, sathlar ro'yxati, rasmli karniz katalogi, razrez)
-- ============================================================================
try (destroyDialog CT_NumRoll) catch ()
rollout CT_NumRoll "Aniq o'lcham" width:250 height:62
(
    label lbCap "" pos:[10, 6] width:230 align:#left
    spinner spV "mm:" pos:[10, 30] fieldwidth:90 range:[-100000, 100000, 0] type:#float
    button btnOk "OK" pos:[185, 28] width:55 height:24
    fn finish = (CT_NumVal = spV.value; CT_NumOK = true; destroyDialog CT_NumRoll)
    on CT_NumRoll open do (lbCap.text = CT_NumCaption; spV.value = CT_NumVal; setFocus spV)
    on spV entered inSpin inCancel do (if not inSpin and not inCancel do finish())
    on btnOk pressed do finish()
)
fn CT_askNumber caption v =
(
    CT_NumCaption = caption
    CT_NumVal = v
    CT_NumOK = false
    createDialog CT_NumRoll modal:true
    if CT_NumOK then CT_NumVal else undefined
)

fn CT_cA a r g b = (dotNetClass "System.Drawing.Color").FromArgb a r g b
fn CT_m v = (formattedPrint (v / 1000.0) format:".2f") + " m"
-- ============================================================================
-- 4b. SAHNADAN OLISH (Archuz va boshqa dasturlardan eksport qilingan potolok)
-- ============================================================================
-- G'oya: potolokning pastga qaragan yuzalari (gipsokarton sirtlari) olinadi,
-- balandligi (Z) bo'yicha guruhlanadi; har bir guruhdagi yuzalarning tashqi
-- chegarasi bitta sath konturi bo'ladi. Eng katta kontur - asosiy sath,
-- qolganlari - CT_Shapes (to'rtburchak yoki erkin shakl). Dunyo X/Y o'zgarmaydi,
-- pol balandligi CT_BaseZ ga yoziladi, shuning uchun YARATISH aynan joyiga tushadi.

-- 2D nuqta kaliti (0.5 mm aniqlik bilan payvandlash)
fn CT_vk p = (((floor (p.x * 2.0 + 0.5)) as integer) as string) + "_" + (((floor (p.y * 2.0 + 0.5)) as integer) as string)
fn CT_ekey a b = if a < b then ((a as string) + "_" + (b as string)) else ((b as string) + "_" + (a as string))
fn CT_cmpX a b = if a.x < b.x then -1 else if a.x > b.x then 1 else 0
fn CT_cmpZ a b zs: = (local d = zs[a] - zs[b]; if d < 0 then -1 else if d > 0 then 1 else 0)
fn CT_cmpReg a b = (local d = b[3] - a[3]; if d < 0 then -1 else if d > 0 then 1 else 0)
fn CT_r1 v = (floor (v * 10.0 + 0.5)) / 10.0
fn CT_dictInc d kk = if HasDictValue d kk then (PutDictValue d kk ((GetDictValue d kk) + 1); false) else (PutDictValue d kk 1; true)

-- uchburchaklar (#(p1, p2, p3), 2D) -> yopiq chegara konturlari
fn CT_boundaryLoops tris =
(
    local vIdx = Dictionary #string
    local vPos = #()
    local eCnt = Dictionary #string
    local eAB = #()
    for t in tris do
    (
        local ids = #()
        for p in t do
        (
            local kk = CT_vk p
            if not (HasDictValue vIdx kk) do (append vPos p; PutDictValue vIdx kk vPos.count)
            append ids (GetDictValue vIdx kk)
        )
        for j = 1 to 3 do
        (
            local a = ids[j]
            local b = ids[if j == 3 then 1 else j + 1]
            if a != b and (CT_dictInc eCnt (CT_ekey a b)) do append eAB #(a, b)
        )
    )
    -- bitta yuzaga tegishli qirralar = chegara nomzodlari
    local cand = for ab in eAB where (mod (GetDictValue eCnt (CT_ekey ab[1] ab[2])) 2) == 1 collect ab

    -- T-tutashuvlar: nomzod qirra ichida boshqa nomzodning uchi yotsa, qirrani bo'lamiz
    local cell = 250.0
    local gridD = Dictionary #string
    local cv = #{}
    for ab in cand do (cv[ab[1]] = true; cv[ab[2]] = true)
    for v in cv do
    (
        local gk = (((floor (vPos[v].x / cell)) as integer) as string) + "_" + (((floor (vPos[v].y / cell)) as integer) as string)
        if HasDictValue gridD gk then append (GetDictValue gridD gk) v else PutDictValue gridD gk #(v)
    )
    local sub = Dictionary #string
    local subAB = #()
    for ab in cand do
    (
        local pA = vPos[ab[1]]
        local pB = vPos[ab[2]]
        local dx = pB.x - pA.x
        local dy = pB.y - pA.y
        local L2 = dx * dx + dy * dy
        local splits = #()
        if L2 > 1e-6 do
        (
            local gx0 = (floor (((amin #(pA.x, pB.x)) - 1.0) / cell)) as integer
            local gx1 = (floor (((amax #(pA.x, pB.x)) + 1.0) / cell)) as integer
            local gy0 = (floor (((amin #(pA.y, pB.y)) - 1.0) / cell)) as integer
            local gy1 = (floor (((amax #(pA.y, pB.y)) + 1.0) / cell)) as integer
            for gx = gx0 to gx1 do
                for gy = gy0 to gy1 do
                (
                    local gk = (gx as string) + "_" + (gy as string)
                    if HasDictValue gridD gk do
                        for v in (GetDictValue gridD gk) do
                            if v != ab[1] and v != ab[2] do
                            (
                                local pP = vPos[v]
                                local tt = ((pP.x - pA.x) * dx + (pP.y - pA.y) * dy) / L2
                                if tt > 1e-4 and tt < 1.0 - 1e-4 do
                                    if (abs (pP.x - (pA.x + dx * tt))) < 0.6 and (abs (pP.y - (pA.y + dy * tt))) < 0.6 do
                                        append splits [tt, v]
                            )
                )
        )
        qsort splits CT_cmpX
        local chain = #(ab[1])
        for q in splits do append chain (q.y as integer)
        append chain ab[2]
        for j = 1 to chain.count - 1 do
            if chain[j] != chain[j + 1] and (CT_dictInc sub (CT_ekey chain[j] chain[j + 1])) do append subAB #(chain[j], chain[j + 1])
    )
    local bnd = for ab in subAB where (mod (GetDictValue sub (CT_ekey ab[1] ab[2])) 2) == 1 collect ab

    -- qirralarni zanjirga ulash
    local adj = for i = 1 to vPos.count collect #()
    for i = 1 to bnd.count do (append adj[bnd[i][1]] i; append adj[bnd[i][2]] i)
    local used = #{}
    local loops = #()
    for i = 1 to bnd.count do
    (
        if not used[i] do
        (
            used[i] = true
            local startV = bnd[i][1]
            local cur = bnd[i][2]
            local ids = #(startV)
            local closedOK = true
            local guard = 0
            while cur != startV and closedOK and guard < 200000 do
            (
                guard += 1
                append ids cur
                local nx = 0
                for ei in adj[cur] do if nx == 0 and not used[ei] do nx = ei
                if nx == 0 then closedOK = false
                else
                (
                    used[nx] = true
                    cur = if bnd[nx][1] == cur then bnd[nx][2] else bnd[nx][1]
                )
            )
            if closedOK and ids.count >= 3 do append loops (for v in ids collect vPos[v])
        )
    )
    loops
)

-- bir chiziqda yotgan ortiqcha nuqtalarni olib tashlash
fn CT_simplify pts tol =
(
    local res = MT_cleanPts pts
    local i = 1
    while i <= res.count and res.count > 3 do
    (
        local n = res.count
        local a = res[if i == 1 then n else i - 1]
        local b = res[i]
        local c = res[if i == n then 1 else i + 1]
        local L = MT_d2 a c
        local dist = if L < 1e-6 then 0.0 else (abs ((c.x - a.x) * (b.y - a.y) - (c.y - a.y) * (b.x - a.x))) / L
        if dist < tol then (deleteItem res i; if i > 1 do i -= 1) else i += 1
    )
    res
)

-- teshik bo'lmagan (tashqi) konturlar, minA mm2 dan kattalari
fn CT_outerLoops loops minA =
(
    local res = #()
    for i = 1 to loops.count do
    (
        local p = loops[i][1]
        local depth = 0
        for j = 1 to loops.count do if j != i and (CT_ptIn p loops[j]) do depth += 1
        if (mod depth 2) == 0 and (abs (MT_signedArea loops[i])) >= minA do append res (CT_ccw loops[i])
    )
    res
)

fn CT_isRect pts bb =
(
    local ok4 = pts.count == 4
    if ok4 do
        for p in pts do
            if not (((abs (p.x - bb[1].x)) < 1.0 or (abs (p.x - bb[2].x)) < 1.0) and ((abs (p.y - bb[1].y)) < 1.0 or (abs (p.y - bb[2].y)) < 1.0)) do ok4 = false
    ok4
)

-- obyekt -> dunyo koordinatalaridagi TriMesh.
-- Editable Poly / Mesh ichida poligonlar belgilangan bo'lsa, faqat ular olinadi.
fn CT_srcMesh node =
(
    local m = undefined
    if superClassOf node == GeometryClass and (canConvertTo node TriMeshGeometry) do
    (
        local fsel = #{}
        local bo = node.baseObject
        local isP = classOf bo == Editable_Poly
        local isM = classOf bo == Editable_mesh
        if selection.count == 1 and selection[1] == node and node.modifiers.count == 0 and (isP or isM) and \
           getCommandPanelTaskMode() == #modify and subObjectLevel != undefined and subObjectLevel >= 3 do
        (
            try (fsel = if isP then polyop.getFaceSelection node else getFaceSelection node) catch (fsel = #{})
        )
        if fsel.numberSet > 0 do
        (
            local tmp = copy node
            try
            (
                if isP then polyop.deleteFaces tmp (#{1..(polyop.getNumFaces tmp)} - fsel) delIsoVerts:true
                else meshop.deleteFaces tmp (#{1..(getNumFaces tmp)} - fsel) delIsoVerts:true
                m = snapshotAsMesh tmp
            )
            catch (m = undefined)
            try (delete tmp) catch ()
        )
        if m == undefined do m = snapshotAsMesh node
    )
    m
)

-- pol balandligini taxmin qilish: potolok ostidan pastga nur (eng past tegish, 1.5..4.5 m oralig'ida)
fn CT_guessFloor srcNodes roomPts lowZ k =
(
    local best = undefined
    local bb = CT_bbox roomPts
    local c = (bb[1] + bb[2]) / 2.0
    local probes = #(c)
    for f in #([0.25, 0.25], [0.75, 0.25], [0.75, 0.75], [0.25, 0.75]) do
        append probes [bb[1].x + (bb[2].x - bb[1].x) * f.x, bb[1].y + (bb[2].y - bb[1].y) * f.y]
    for p in probes where (CT_ptIn p roomPts) do
    (
        local hits = try (intersectRayScene (ray ([p.x, p.y, lowZ - 5.0] * k) [0, 0, -1])) catch #()
        if hits == undefined do hits = #()
        for h in hits do
        (
            local nd = h[1]
            if isValidNode nd and (findItem srcNodes nd) == 0 and not nd.isHidden do
            (
                local z = h[2].pos.z / k
                if z < lowZ - 1500.0 and z > lowZ - 4500.0 and (best == undefined or z < best) do best = z
            )
        )
    )
    best
)

-- asosiy funksiya: tanlangan obyektlardan CT_ ma'lumotlarini to'ldiradi
fn CT_importNodes nodes =
(
    local k = MT_mmK()
    local srcs = for o in nodes where isValidNode o and superClassOf o == GeometryClass and not o.isHidden collect o
    local tris = #()
    local zs = #()
    local topZ = -1e9
    local upTris = #()
    local upZs = #()
    for o in srcs do
    (
        local m = CT_srcMesh o
        if m != undefined do
        (
            for v = 1 to m.numverts do (local z = (getVert m v).z / k; if z > topZ do topZ = z)
            for f = 1 to m.numfaces do
            (
                local nrm = getFaceNormal m f
                if (abs nrm.z) > 0.94 do
                (
                    local fv = getFace m f
                    local a = (getVert m fv.x) / k
                    local b = (getVert m fv.y) / k
                    local c = (getVert m fv.z) / k
                    local t3 = #([a.x, a.y], [b.x, b.y], [c.x, c.y])
                    local zm = (a.z + b.z + c.z) / 3.0
                    if nrm.z < 0 then (append tris t3; append zs zm)
                    else (append upTris t3; append upZs zm)
                )
            )
            try (free m) catch ()
        )
    )
    -- bir tomonlama tekislik bo'lib, normali tepaga qaragan bo'lsa ham ishlasin
    if tris.count == 0 do (tris = upTris; zs = upZs)
    if tris.count == 0 then
    (
        messageBox "Tanlangan obyektda pastga qaragan (potolok) yuzalar topilmadi.\nPotolok obyektini yoki uning poligonlarini tanlang." title:"Potolok"
        false
    )
    else
    (
        -- balandlik bo'yicha guruhlash (3 mm aniqlik)
        local order = for i = 1 to zs.count collect i
        qsort order CT_cmpZ zs:zs
        local clId = for i = 1 to zs.count collect 0
        local clZ = #()
        local prevZ = undefined
        for i in order do
        (
            if prevZ == undefined or zs[i] - prevZ > 3.0 do append clZ #(0.0, 0)
            local cI = clZ.count
            clZ[cI][1] += zs[i]
            clZ[cI][2] += 1
            clId[i] = cI
            prevZ = zs[i]
        )
        -- har bir balandlikdagi tashqi konturlar = sathlar
        local regs = #()
        for cI = 1 to clZ.count do
        (
            local zc = clZ[cI][1] / clZ[cI][2]
            local ct = for i = 1 to tris.count where clId[i] == cI collect tris[i]
            local lps = for L in (CT_boundaryLoops ct) collect (CT_simplify L 0.5)
            for L in (CT_outerLoops lps 10000.0) do append regs #(L, zc, abs (MT_signedArea L))
        )
        if regs.count == 0 then
        (
            messageBox "Potolok konturlarini o'qib bo'lmadi (yuzalar juda kichik yoki yopiq emas)." title:"Potolok"
            false
        )
        else
        (
            qsort regs CT_cmpReg
            -- xona konturi: barcha pastki yuzalar birgalikda
            local room = undefined
            local uni = for L in (CT_boundaryLoops tris) collect (CT_simplify L 0.5)
            for L in (CT_outerLoops uni 10000.0) do
                if room == undefined or (abs (MT_signedArea L)) > (abs (MT_signedArea room)) do room = L
            if room == undefined or (abs (MT_signedArea room)) < regs[1][3] * 0.99 do room = regs[1][1]

            local hiZ = amax (for r in regs collect r[2])
            local loZ = amin (for r in regs collect r[2])
            local slabZ = amax #(topZ, hiZ)
            local guess = CT_guessFloor srcs room loZ k
            if guess == undefined do guess = if loZ < 4500.0 then 0.0 else loZ - 2700.0
            guess = floor (guess + 0.5)
            local fz = CT_askNumber ("Pol balandligi (Z), mm. Potolok: " + (CT_m (loZ - guess)) + " ... " + (CT_m (hiZ - guess))) guess
            if fz == undefined then false
            else if slabZ - fz < 1000.0 then
            (
                messageBox "Pol potolokdan kamida 1 m pastda bo'lishi kerak." title:"Potolok"
                false
            )
            else
            (
                CT_BaseZ = fz
                CT_SlabH = CT_r1 (slabZ - fz)
                CT_RoomPts = CT_ccw (for p in room collect [CT_r1 p.x, CT_r1 p.y])
                CT_RoomFromSpline = true
                CT_RootLvl = CT_r1 (slabZ - regs[1][2])
                local roomA = abs (MT_signedArea room)
                CT_Shapes = #()
                CT_Lights = #()
                CT_Lines = #()
                for i = 1 to regs.count do
                (
                    if not (i == 1 and regs[i][3] >= roomA * 0.95) do
                    (
                        local L = regs[i][1]
                        local bb = CT_bbox L
                        local w = bb[2].x - bb[1].x
                        local h = bb[2].y - bb[1].y
                        if w > 1.0 and h > 1.0 do
                        (
                            local s = CT_Shape x:(CT_r1 bb[1].x) y:(CT_r1 bb[1].y) w:(CT_r1 w) h:(CT_r1 h) lvl:(CT_r1 (slabZ - regs[i][2])) led:false crn:false
                            if not (CT_isRect L bb) do
                            (
                                s.kind = 4
                                s.pts = for p in L collect [(p.x - bb[1].x) / w, (p.y - bb[1].y) / h]
                            )
                            append CT_Shapes s
                        )
                    )
                )
                true
            )
        )
    )
)

fn CT_kindName k = case k of (2: "Yumaloq burchak"; 3: "Oval"; 4: "Erkin shakl"; default: "To'rtburchak")

try (destroyDialog CT_Roll) catch ()

rollout CT_Roll "Potolok v2.3" width:1120 height:700
(
    -- o'lchamlar
    local planW = 712
    local planH = 470
    local hdrH = 30
    local lvW = 390
    local lvH = 262
    local catW = 390
    local catH = 204
    local secW = 890
    local secH = 176
    local goW = 218
    local goH = 176
    local rowH = 50
    local rowGap = 4
    local rowTop = 36

    -- holat
    local mode = 0               -- 0 tanlash, 1 kontur, 2 spot, 3 lyustra, 4 chiziqli chiroq
    local selSet = #()           -- #(#(turi, indeks)) ko'p tanlash
    local newKind = 1
    local selKind = #none        -- #none = asosiy sath, #shape #light #line
    local selIdx = 0
    local dragMode = #none
    local dragA = [0, 0]
    local dragB = [0, 0]
    local origRect = #(0, 0, 0, 0)
    local rzL = false
    local rzR = false
    local rzB = false
    local rzT = false
    local moveSet = #()
    local lineEnd = 0
    local lastDraw = 0
    local viewS = 1.0
    local viewOX = 0.0
    local viewOY = 0.0
    local viewInit = false
    local bbMin = [0, 0]
    local bbMax = [4000, 5000]
    local panA = [0, 0]
    local panO = [0, 0]
    local dimHits = #()
    local headHits = #()
    local lvScroll = 0
    local lvHover = #(0, #none)
    local catItems = #()
    local catPage = 1
    local goHover = false
    local snapOn = true
    local guideX = #()
    local guideY = #()
    local skipL = #()
    local skipN = #()
    local secHits = #()
    local secDrag = undefined
    local secX0 = 130.0
    local secYS = 52.0
    local secPX = 0.1
    local secZS = 0.1

    -- rang va qalamlar
    local cBg, cPanel, cPanel2, cBorder, cText, cSub, cTeal, cWarm
    local brBg, brPanel, brPanel2, brText, brSub, brTeal, brWarm, brDim, brWhite, brGold, brRoom
    local pGuide
    local pBorder, pRoom, pShape, pSel, pDim, pDimW, pRub, pCut, pText, pSub, pTeal, pGold, pLedA, pLedB, pLedC, pLine
    local fT, fB, fNorm, fS, fBig

    dotNetControl pbMode "System.Windows.Forms.PictureBox" pos:[646, 6] width:468 height:30
    dotNetControl pb "System.Windows.Forms.PictureBox" pos:[6, 42] width:712 height:470
    dotNetControl pbL "System.Windows.Forms.PictureBox" pos:[724, 42] width:390 height:262
    dotNetControl pbC "System.Windows.Forms.PictureBox" pos:[724, 308] width:390 height:204
    dotNetControl pbS "System.Windows.Forms.PictureBox" pos:[6, 518] width:890 height:176
    dotNetControl pbGo "System.Windows.Forms.PictureBox" pos:[896, 518] width:218 height:176

    label lbX "Xona:" pos:[8, 14] align:#left
    label lbW "Kenglik:" pos:[44, 14] align:#left
    edittext edW "" pos:[86, 11] width:62
    label lbL "Uzunlik:" pos:[154, 14] align:#left
    edittext edL "" pos:[196, 11] width:62
    label lbH "Balandlik:" pos:[264, 14] align:#left
    edittext edH "" pos:[312, 11] width:62
    button btnOpen "Ochish" pos:[382, 9] width:54 height:24
    button btnSave "Saqlash" pos:[438, 9] width:58 height:24
    button btnImp "Sahnadan" pos:[498, 9] width:68 height:24 tooltip:"Sahnadagi tayyor potolokni (Archuz eksporti) o'qish: obyektni yoki uning poligonlarini tanlab bosing"
    checkbox chkLights "Corona" pos:[574, 13] checked:true tooltip:"Corona chiroqlarini ham yaratish"

    -- ------------------------------------------------------------ yordamchi chizish
    fn pen c w = dotNetObject "System.Drawing.Pen" c (w as float)
    fn brush c = dotNetObject "System.Drawing.SolidBrush" c
    fn newG bmp =
    (
        local g = (dotNetClass "System.Drawing.Graphics").FromImage bmp
        g.SmoothingMode = (dotNetClass "System.Drawing.Drawing2D.SmoothingMode").AntiAlias
        g.TextRenderingHint = (dotNetClass "System.Drawing.Text.TextRenderingHint").ClearTypeGridFit
        g
    )
    fn setImg ctl bmp =
    (
        local old = ctl.Image
        ctl.Image = bmp
        if old != undefined do old.Dispose()
    )
    fn ln g p a b = g.DrawLine p (a.x as integer) (a.y as integer) (b.x as integer) (b.y as integer)
    fn txt g s f br x y = g.DrawString s f br (x as float) (y as float)
    fn txtW g s f = (g.MeasureString s f).Width
    fn rrPath x y w h r =
    (
        local gp = dotNetObject "System.Drawing.Drawing2D.GraphicsPath"
        local d = (r * 2) as float
        x = x as float; y = y as float; w = w as float; h = h as float
        gp.AddArc x y d d 180.0 90.0
        gp.AddArc (x + w - d) y d d 270.0 90.0
        gp.AddArc (x + w - d) (y + h - d) d d 0.0 90.0
        gp.AddArc x (y + h - d) d d 90.0 90.0
        gp.CloseFigure()
        gp
    )
    fn fillRR g br x y w h r = (local gp = rrPath x y w h r; g.FillPath br gp; gp.Dispose())
    fn drawRR g p x y w h r = (local gp = rrPath x y w h r; g.DrawPath p gp; gp.Dispose())
    fn polyArr pts = dotNet.ValueToDotNetObject (for q in pts collect (dotNetObject "System.Drawing.PointF" (q.x as float) (q.y as float))) (dotNetClass "System.Drawing.PointF[]")
    fn fillPoly g br pts = (try (g.FillPolygon br (polyArr pts)) catch ())
    fn drawPoly g p pts = (try (g.DrawPolygon p (polyArr pts)) catch ())
    fn arrowDown g p x y = (ln g p [x, y - 5] [x, y + 5]; ln g p [x - 3, y + 2] [x, y + 5]; ln g p [x + 3, y + 2] [x, y + 5])
    fn arrowUp g p x y len = (ln g p [x, y] [x, y + len]; ln g p [x - 3, y + 4] [x, y]; ln g p [x + 3, y + 4] [x, y])
    -- panel sarlavhasi: ikonka turi va nom
    fn header g w title icon =
    (
        g.FillRectangle brPanel2 0 0 w hdrH
        g.DrawLine pBorder 0 (hdrH - 1) w (hdrH - 1)
        case icon of
        (
            #top: (drawPoly g pTeal #([12, 9], [20, 6], [27, 9], [27, 20], [20, 24], [12, 20]); ln g pTeal [12, 9] [20, 13]; ln g pTeal [20, 13] [27, 9]; ln g pTeal [20, 13] [20, 24])
            #layers: (drawPoly g pTeal #([11, 12], [20, 7], [29, 12], [20, 17]); drawPoly g pTeal #([11, 17], [20, 22], [29, 17]))
            #crown: (ln g pTeal [11, 8] [11, 22]; ln g pTeal [11, 8] [28, 8]; ln g pTeal [15, 22] [15, 14]; ln g pTeal [15, 14] [28, 12])
            #sec: (ln g pTeal [10, 21] [29, 21]; ln g pTeal [10, 21] [10, 14]; ln g pTeal [10, 14] [17, 14]; ln g pTeal [17, 14] [22, 9]; ln g pTeal [22, 9] [29, 9])
        )
        txt g title fT brText 36 6
    )
    fn toggle g x y isOn en =
    (
        fillRR g (if not en then brPanel else if isOn then brTeal else (brush (MT_col 85 85 85))) x y 32 16 8
        local kx = if isOn then x + 18 else x + 2
        g.FillEllipse (if en then brWhite else brSub) (kx as integer) ((y + 2) as integer) 12 12
    )
    fn shapeIcon g p kind x y w h =
    (
        case kind of
        (
            2: drawRR g p x y w h 6
            3: g.DrawEllipse p (x as integer) (y as integer) (w as integer) (h as integer)
            4: drawPoly g p #([x, y], [x + w, y], [x + w, y + h * 0.55], [x + w * 0.55, y + h * 0.55], [x + w * 0.55, y + h], [x, y + h])
            default: drawRR g p x y w h 2
        )
    )

    -- ------------------------------------------------------------ reja ko'rinishi
    fn gridS v = (floor (v / 10.0 + 0.5)) * 10.0
    fn fitView =
    (
        local bb = CT_bbox CT_RoomPts
        bbMin = bb[1]
        bbMax = bb[2]
        local rw = amax #(bbMax.x - bbMin.x, 100.0)
        local rh = amax #(bbMax.y - bbMin.y, 100.0)
        local s1 = (planW - 120.0) / rw
        local s2 = (planH - hdrH - 100.0) / rh
        viewS = if s1 < s2 then s1 else s2
        viewOX = (planW - rw * viewS) / 2.0 + 10.0
        viewOY = hdrH + (planH - hdrH + rh * viewS) / 2.0 + 5.0
        viewInit = true
    )
    fn updBB =
    (
        local bb = CT_bbox CT_RoomPts
        if not viewInit or (MT_d2 bb[1] bbMin) > 0.01 then fitView() else bbMax = bb[2]
    )
    fn toScr p = [viewOX + (p.x - bbMin.x) * viewS, viewOY - (p.y - bbMin.y) * viewS]
    fn toW sx sy = [(sx - viewOX) / viewS + bbMin.x, (viewOY - sy) / viewS + bbMin.y]
    fn zoomAt sx sy f =
    (
        local w = toW sx sy
        viewS = amax #(0.005, amin #(20.0, viewS * f))
        viewOX = sx - (w.x - bbMin.x) * viewS
        viewOY = sy + (w.y - bbMin.y) * viewS
    )
    fn lnW g p a b = ln g p (toScr a) (toScr b)
    fn polyW g p pts = (local n = pts.count; for i = 1 to n do lnW g p pts[i] pts[if i == n then 1 else i + 1])
    fn scrPts pts = for q in pts collect (toScr q)

    fn curShape = if selKind == #shape and selIdx > 0 and selIdx <= CT_Shapes.count then CT_Shapes[selIdx] else undefined
    fn sel k i = (selKind = k; selIdx = i; selSet = if k == #none then #() else #(#(k, i)))
    fn isSelected k i = (local r = false; for e in selSet while not r do if e[1] == k and e[2] == i do r = true; r)
    fn toggleSel k i =
    (
        local f = 0
        for j = 1 to selSet.count while f == 0 do if selSet[j][1] == k and selSet[j][2] == i do f = j
        if f > 0 then deleteItem selSet f else append selSet #(k, i)
        if selSet.count > 0 then (selKind = selSet[1][1]; selIdx = selSet[1][2]) else (selKind = #none; selIdx = 0)
    )
    fn levelName i = "Sath " + ((i + 1) as string)
    fn parentBox i =
    (
        local p = CT_parentOf i
        if p == 0 then #(bbMin.x, bbMin.y, bbMax.x, bbMax.y)
        else (local t = CT_Shapes[p]; #(t.x, t.y, t.x + t.w, t.y + t.h))
    )
    fn sectionY =
    (
        if selKind == #shape and selIdx > 0 and selIdx <= CT_Shapes.count then CT_Shapes[selIdx].y + CT_Shapes[selIdx].h / 2.0
        else if selKind == #light and selIdx > 0 and selIdx <= CT_Lights.count then CT_Lights[selIdx].y
        else (bbMin.y + bbMax.y) / 2.0
    )

    fn dimH g x0 x1 sy kind idx br p =
    (
        if abs (x1 - x0) > 0.5 do
        (
            local a = toScr [x0, bbMin.y]
            local b = toScr [x1, bbMin.y]
            ln g p [a.x, sy] [b.x, sy]
            ln g p [a.x, sy - 5] [a.x, sy + 5]
            ln g p [b.x, sy - 5] [b.x, sy + 5]
            local s = if kind == #roomW then CT_m (abs (x1 - x0)) else MT_fmt (abs (x1 - x0))
            local tw = txtW g s fNorm
            local tx = (a.x + b.x - tw) / 2.0
            local ty = sy - 17
            txt g s fNorm br tx ty
            append dimHits #(tx - 3, ty - 2, tx + tw + 3, ty + 16, kind, idx)
        )
    )
    fn dimV g y0 y1 sx kind idx br p =
    (
        if abs (y1 - y0) > 0.5 do
        (
            local a = toScr [bbMin.x, y0]
            local b = toScr [bbMin.x, y1]
            ln g p [sx, a.y] [sx, b.y]
            ln g p [sx - 5, a.y] [sx + 5, a.y]
            ln g p [sx - 5, b.y] [sx + 5, b.y]
            local s = if kind == #roomL then CT_m (abs (y1 - y0)) else MT_fmt (abs (y1 - y0))
            local tw = txtW g s fNorm
            local tx = if kind == #roomL then sx - tw - 4 else sx + 4
            local ty = (a.y + b.y) / 2.0 - 8
            txt g s fNorm br tx ty
            append dimHits #(tx - 3, ty - 2, tx + tw + 3, ty + 16, kind, idx)
        )
    )
    fn ledGlow g pts =
    (
        local sp = scrPts pts
        drawPoly g pLedA sp
        drawPoly g pLedB sp
        drawPoly g pLedC sp
    )
    fn modeHint =
    (
        case mode of
        (
            0: "Bosing: tanlash   Shift/Ctrl: qo'shish   Bo'sh joyda torting: ramka bilan tanlash   Delete: o'chirish"
            1: "Torting: yangi sath   Suring: ko'chirish   Chetidan: o'lcham   Ctrl: nusxa   O'ng tugma: menyu"
            2: "Bosing: spot   Suring: ko'chirish   O'ng tugma: o'chirish"
            3: "Bosing: lyustra   Suring: ko'chirish   O'ng tugma: o'chirish"
            4: "Torting: chiziqli chiroq (Shift: qiya)   Uchidan: uzunlik   O'ng tugma: o'chirish"
        )
    )

    fn drawPlan =
    (
        updBB()
        dimHits = #()
        headHits = #()
        local bmp = dotNetObject "System.Drawing.Bitmap" planW planH
        local g = newG bmp
        g.Clear cBg
        g.SetClip (dotNetObject "System.Drawing.Rectangle" 0 hdrH planW (planH - hdrH))

        -- xona (qo'sh chiziq)
        fillPoly g brRoom (scrPts CT_RoomPts)
        local rp = CT_ccw CT_RoomPts
        drawPoly g pRoom (scrPts rp)
        drawPoly g pShape (scrPts (MT_offsetPath rp (4.0 / viewS)))

        -- sathlar: kattasidan kichigiga
        local order = for i = 1 to CT_Shapes.count where CT_Shapes[i].vis collect i
        fn cmpA a b = (local sa = CT_Shapes[a]; local sb = CT_Shapes[b]; local d = sb.w * sb.h - sa.w * sa.h; if d > 0 then 1 else if d < 0 then -1 else 0)
        qsort order cmpA
        for i in order do
        (
            local s = CT_Shapes[i]
            local pts = CT_shapePts s
            local v = (62 + (amin #(s.lvl, 300.0)) * 0.05) as integer
            fillPoly g (brush (MT_col v v v)) (scrPts pts)
        )
        for i in order do
        (
            local s = CT_Shapes[i]
            local pts = CT_shapePts s
            if s.led then ledGlow g pts else drawPoly g pShape (scrPts pts)
            if s.crn do
            (
                local cw = (CT_crownSize s.crnCat [80.0, 50.0]).y
                if s.lvl >= (CT_lvlOf (CT_parentOf i)) do cw = -cw
                drawPoly g pSub (scrPts (MT_offsetPath pts cw))
            )
            if isSelected #shape i do drawPoly g pSel (scrPts pts)
            local tl = toScr [s.x, s.y + s.h]
            local t = (levelName i) + "  " + (CT_m s.lvl)
            txt g t fS brSub (tl.x + 6) (tl.y + 4)
            append dimHits #(tl.x + 4, tl.y + 2, tl.x + 8 + (txtW g t fS), tl.y + 18, #lvl, i)
        )
        -- yashirilganlar: shtrix chiziq
        for i = 1 to CT_Shapes.count where not CT_Shapes[i].vis do drawPoly g pRub (scrPts (CT_shapePts CT_Shapes[i]))
        if CT_WallCrn do drawPoly g pSub (scrPts (MT_offsetPath rp (CT_crownSize CT_WallCat [120.0, 80.0]).y))

        -- chiziqli chiroqlar
        for i = 1 to CT_Lines.count do
        (
            local l = CT_Lines[i]
            local a = toScr [l.x0, l.y0]
            local b = toScr [l.x1, l.y1]
            ln g pLedA a b
            ln g (if isSelected #line i then pSel else pLine) a b
        )
        -- spot va lyustra
        for i = 1 to CT_Lights.count do
        (
            local L = CT_Lights[i]
            local c = toScr [L.x, L.y]
            local isSel = isSelected #light i
            if L.kind == 2 then
            (
                g.FillEllipse (brush (CT_cA 50 255 200 120)) ((c.x - 26) as integer) ((c.y - 26) as integer) 52 52
                for k = 0 to 7 do
                (
                    local a = 45.0 * k
                    local e2 = [c.x + 16 * cos a, c.y + 16 * sin a]
                    ln g pGold c e2
                    g.FillEllipse brGold ((e2.x - 4) as integer) ((e2.y - 4) as integer) 8 8
                )
                g.FillEllipse brGold ((c.x - 4) as integer) ((c.y - 4) as integer) 8 8
                if isSel do g.DrawEllipse pSel ((c.x - 22) as integer) ((c.y - 22) as integer) 44 44
            )
            else
            (
                g.FillEllipse (brush (CT_cA 45 255 240 210)) ((c.x - 10) as integer) ((c.y - 10) as integer) 20 20
                g.FillEllipse brWhite ((c.x - 4) as integer) ((c.y - 4) as integer) 8 8
                if isSel do g.DrawEllipse pSel ((c.x - 8) as integer) ((c.y - 8) as integer) 16 16
            )
        )

        -- snapping yo'naltiruvchilari
        if dragMode != #none do
        (
            for gx in guideX do ln g pGuide (toScr [gx, bbMin.y - 100000.0]) (toScr [gx, bbMax.y + 100000.0])
            for gy in guideY do ln g pGuide (toScr [bbMin.x - 100000.0, gy]) (toScr [bbMax.x + 100000.0, gy])
        )
        -- kesim chizig'i
        (
            local yc = sectionY()
            ln g pCut (toScr [bbMin.x - 200.0, yc]) (toScr [bbMax.x + 200.0, yc])
        )

        -- o'lchamlar
        local cs = curShape()
        if cs != undefined do
        (
            local pb4 = parentBox selIdx
            local tl = toScr [cs.x, cs.y + cs.h]
            local mid = toScr [cs.x + cs.w / 2.0, cs.y + cs.h / 2.0]
            dimH g cs.x (cs.x + cs.w) (tl.y - 12) #sw selIdx brDim pDim
            dimV g cs.y (cs.y + cs.h) (tl.x - 16) #sh selIdx brDim pDim
            dimH g pb4[1] cs.x (mid.y + 18) #sl selIdx brDim pDim
            dimH g (cs.x + cs.w) pb4[3] (mid.y + 18) #sr selIdx brDim pDim
            dimV g pb4[2] cs.y (mid.x + 40) #sb selIdx brDim pDim
            dimV g (cs.y + cs.h) pb4[4] (mid.x + 40) #st selIdx brDim pDim
        )
        if selKind == #light and selIdx > 0 and selIdx <= CT_Lights.count do
        (
            local L = CT_Lights[selIdx]
            local c = toScr [L.x, L.y]
            dimH g bbMin.x L.x (c.y - 12) #lx selIdx brDim pDim
            dimV g bbMin.y L.y (c.x + 12) #ly selIdx brDim pDim
        )
        if selKind == #line and selIdx > 0 and selIdx <= CT_Lines.count do
        (
            local l = CT_Lines[selIdx]
            local c = toScr [(l.x0 + l.x1) / 2.0, (l.y0 + l.y1) / 2.0]
            local t = MT_fmt (MT_d2 [l.x0, l.y0] [l.x1, l.y1])
            txt g t fNorm brDim (c.x + 6) (c.y + 4)
            append dimHits #(c.x + 3, c.y + 2, c.x + 10 + (txtW g t fNorm), c.y + 20, #llen, selIdx)
        )
        dimH g bbMin.x bbMax.x ((toScr bbMax).y - 22) #roomW 0 brText pDimW
        dimV g bbMin.y bbMax.y ((toScr bbMin).x - 22) #roomL 0 brText pDimW

        if dragMode == #draw do
        (
            local tmp = CT_Shape kind:newKind x:(amin #(dragA.x, dragB.x)) y:(amin #(dragA.y, dragB.y)) w:(abs (dragB.x - dragA.x)) h:(abs (dragB.y - dragA.y))
            if tmp.w > 1 and tmp.h > 1 do polyW g pRub (CT_shapePts tmp)
            txt g ((MT_fmt tmp.w) + " x " + (MT_fmt tmp.h)) fNorm brDim ((toScr dragB).x + 10) ((toScr dragB).y + 8)
        )
        if dragMode == #marquee do
        (
            local a = toScr dragA
            local b = toScr dragB
            g.FillRectangle (brush (CT_cA 35 31 181 165)) ((amin #(a.x, b.x)) as integer) ((amin #(a.y, b.y)) as integer) ((abs (b.x - a.x)) as integer) ((abs (b.y - a.y)) as integer)
            drawPoly g pRub #([a.x, a.y], [b.x, a.y], [b.x, b.y], [a.x, b.y])
        )
        if dragMode == #drawLine do
        (
            lnW g pSel dragA dragB
            txt g (MT_fmt (MT_d2 dragA dragB)) fNorm brDim ((toScr dragB).x + 10) ((toScr dragB).y + 8)
        )
        txt g (modeHint()) fS brSub 10 (planH - 20)

        -- sarlavha (kesimdan tashqarida)
        g.ResetClip()
        header g planW "Yuqoridan ko'rinish (Top)" #top
        local hx = 250
        if mode == 2 or mode == 3 then
        (
            -- spot / lyustra modeli: sahnadan
            local m = if mode == 2 then CT_SpotModel else CT_ChandModel
            local mt = if isValidNode m then ("Model: " + m.name) else "Model: standart (sahnadan...)"
            if mt.count > 30 do mt = (substring mt 1 28) + ".."
            local tw = txtW g mt fS
            fillRR g brPanel hx 5 (tw + 16) 20 4
            drawRR g (if isValidNode m then pTeal else pBorder) hx 5 (tw + 16) 20 4
            txt g mt fS brText (hx + 8) 8
            append headHits #(hx, 5, hx + tw + 16, 25, #model, mode)
        )
        else
        (
            -- yangi shakl tanlovi
            txt g "Yangi shakl:" fS brSub hx 9
            hx += 70
            for k = 1 to 3 do
            (
                local x = hx + (k - 1) * 30
                if k == newKind do fillRR g brTeal x 5 26 20 4
                shapeIcon g (if k == newKind then pen cText 1.5 else pSub) k (x + 5) 9 16 12
                append headHits #(x, 5, x + 26, 25, #kind, k)
            )
        )
        -- snap va segment
        (
            local sx0 = 428
            fillRR g (if snapOn then brTeal else brPanel) sx0 5 50 20 4
            drawRR g (if snapOn then pTeal else pBorder) sx0 5 50 20 4
            txt g "Snap" fS (if snapOn then brWhite else brSub) (sx0 + 12) 8
            append headHits #(sx0, 5, sx0 + 50, 25, #snap, 0)
            local st = "Seg " + (CT_Seg as string)
            fillRR g brPanel (sx0 + 54) 5 58 20 4
            drawRR g pBorder (sx0 + 54) 5 58 20 4
            txt g st fS brText (sx0 + 54 + (58 - (txtW g st fS)) / 2.0) 8
            append headHits #(sx0 + 54, 5, sx0 + 112, 25, #seg, 0)
        )
        -- o'ng tomonda: Moslash, +, -, ?
        local bx = planW - 166
        local btns = #(#("Moslash", #fit, 60), #("+", #zin, 30), #("-", #zout, 30), #("?", #help, 30))
        for b in btns do
        (
            fillRR g brPanel bx 5 b[3] 20 4
            drawRR g pBorder bx 5 b[3] 20 4
            local tw = txtW g b[1] fS
            txt g b[1] fS brText (bx + (b[3] - tw) / 2.0) 8
            append headHits #(bx, 5, bx + b[3], 25, b[2], 0)
            bx += b[3] + 4
        )
        g.Dispose()
        setImg pb bmp
    )

    -- ------------------------------------------------------------ sathlar ro'yxati
    fn lvVisibleRows = ((lvH - rowTop) / (rowH + rowGap)) as integer
    fn lvRowY r = rowTop + (r - lvScroll) * (rowH + rowGap)
    fn drawLevels =
    (
        local bmp = dotNetObject "System.Drawing.Bitmap" lvW lvH
        local g = newG bmp
        g.Clear cPanel
        local n = CT_Shapes.count
        local maxS = amax #(0, n + 1 - lvVisibleRows())
        lvScroll = amax #(0, amin #(lvScroll, maxS))
        g.SetClip (dotNetObject "System.Drawing.Rectangle" 0 hdrH lvW (lvH - hdrH))
        for r = lvScroll to n do
        (
            local y = lvRowY r
            if y < lvH do
            (
                local isRoot = r == 0
                local s = if isRoot then undefined else CT_Shapes[r]
                local isSel = if isRoot then selKind == #none else (selKind == #shape and selIdx == r)
                fillRR g brPanel2 6 y (lvW - 14) rowH 5
                drawRR g (if isSel then pTeal else pBorder) 6 y (lvW - 14) rowH 5
                if isSel do drawRR g pTeal 7 (y + 1) (lvW - 16) (rowH - 2) 5
                local cy = y + rowH / 2
                -- ko'z
                local visOn = isRoot or s.vis
                local pe = if isRoot then (pen (MT_col 90 90 90) 1.2) else if visOn then (pen cText 1.4) else pSub
                g.DrawEllipse pe 12 (cy - 5) 18 10
                if visOn then g.FillEllipse (if isRoot then (brush (MT_col 90 90 90)) else brText) 18 (cy - 3) 6 6
                else ln g pSub [12, cy + 6] [30, cy - 6]
                -- shakl miniatyurasi
                shapeIcon g (if visOn then (pen cText 1.4) else pSub) (if isRoot then 1 else s.kind) 38 (cy - 9) 34 18
                -- nomi
                txt g (levelName r) fB brText 80 (y + 8)
                local sub = if isRoot then "Asosiy sath"
                    else
                    (
                        local d = (CT_lvlOf (CT_parentOf r)) - s.lvl
                        (CT_kindName s.kind) + (if d > 0 then ", nisha" else if d < 0 then ", quti" else "")
                    )
                txt g sub fS brSub 80 (y + 27)
                -- pasayish
                local lv = if isRoot then CT_RootLvl else s.lvl
                local hov = lvHover[1] == r and lvHover[2] == #drop
                if hov do fillRR g brPanel 178 (cy - 11) 64 22 4
                arrowDown g (if hov then pTeal else pText) 186 cy
                txt g (CT_m lv) fNorm (if hov then brTeal else brText) 192 (cy - 8)
                -- LED
                txt g "LED" fS (if isRoot then brSub else brText) 248 (cy - 7)
                toggle g 272 (cy - 8) ((not isRoot) and s.led) (not isRoot)
                -- karniz
                txt g "Karniz" fS brText 309 (cy - 7)
                toggle g 346 (cy - 8) (if isRoot then CT_WallCrn else s.crn) true
            )
        )
        g.ResetClip()
        header g lvW "Sathlar" #layers
        -- + / -
        fillRR g brPanel (lvW - 66) 5 26 20 4
        drawRR g pBorder (lvW - 66) 5 26 20 4
        txt g "+" fB brText (lvW - 58) 6
        fillRR g brPanel (lvW - 36) 5 26 20 4
        drawRR g pBorder (lvW - 36) 5 26 20 4
        txt g "-" fB brText (lvW - 27) 5
        -- aylantirish belgisi
        if maxS > 0 do
        (
            local trackH = lvH - hdrH - 8
            local th = amax #(16, (trackH * (lvVisibleRows()) / (n + 1)) as integer)
            local ty = hdrH + 4 + ((trackH - th) * lvScroll / maxS) as integer
            fillRR g brSub (lvW - 6) ty 4 th 2
        )
        g.Dispose()
        setImg pbL bmp
    )
    -- #(qator, qism)
    fn lvHit x y =
    (
        if y < hdrH then
        (
            if x >= lvW - 66 and x < lvW - 40 then #(-1, #plus)
            else if x >= lvW - 36 and x < lvW - 10 then #(-1, #minus)
            else #(-1, #none)
        )
        else
        (
            local r = lvScroll + ((y - rowTop) / (rowH + rowGap)) as integer
            local ry = lvRowY r
            if y < rowTop or r > CT_Shapes.count or y > ry + rowH then #(-1, #none)
            else
            (
                local part = if x < 34 then #eye
                    else if x < 76 then #thumb
                    else if x >= 176 and x < 244 then #drop
                    else if x >= 246 and x < 306 then #led
                    else if x >= 307 and x < 382 then #crn
                    else #row
                #(r, part)
            )
        )
    )

    -- ------------------------------------------------------------ karniz katalogi
    fn buildCat = (catItems = #(-1, 0); for i = 1 to MT_Cat.count where MT_Cat[i][1] == 2 do append catItems i)
    fn catPages = amax #(1, (catItems.count + 7) / 8)
    fn targetCat = (local s = curShape(); if s != undefined then s.crnCat else CT_WallCat)
    fn targetCrnOn = (local s = curShape(); if s != undefined then s.crn else CT_WallCrn)
    fn targetName = (local s = curShape(); if s != undefined then (levelName selIdx) else "Sath 1 (devor)")
    -- karniz kesimini 3D ko'rinishda chizish
    fn drawCrownThumb g idx x0 y0 cw ch =
    (
        local prof = CT_crownProfile idx
        local sz = CT_crownSize idx [120.0, 80.0]
        local a = sz.x
        local b = sz.y
        local dx = 16.0
        local dy = -10.0
        local s = amin #((cw - 18.0 - dx) / b, (ch - 8.0 + dy) / a)
        local ox = x0 + (cw - b * s - dx) / 2.0
        local oy = y0 + (ch - a * s - dy) / 2.0
        local fr = for q in prof collect [ox + q.y * b * s, oy + q.x * a * s]
        local bk = for q in fr collect (q + [dx, dy])
        fillPoly g (brush (MT_col 150 150 148)) bk
        local n = fr.count
        for i = 1 to n do
        (
            local j = if i == n then 1 else i + 1
            local e = MT_n2 (fr[j] - fr[i])
            local nrm = [e.y, -e.x]
            local lit = (175 + 60 * (nrm.x * -0.6 + nrm.y * -0.8)) as integer
            lit = amax #(110, amin #(245, lit))
            fillPoly g (brush (MT_col lit lit (lit - 3))) #(fr[i], fr[j], bk[j], bk[i])
        )
        fillPoly g (brush (MT_col 228 228 225)) fr
        drawPoly g (pen (MT_col 120 120 118) 1.0) fr
    )
    fn drawCat =
    (
        local bmp = dotNetObject "System.Drawing.Bitmap" catW catH
        local g = newG bmp
        g.Clear cPanel
        catPage = amax #(1, amin #(catPage, catPages()))
        local cur = targetCat()
        local cw = (catW - 14) / 4
        local ch = (catH - hdrH - 10) / 2
        for k = 1 to 8 do
        (
            local n = (catPage - 1) * 8 + k
            if n <= catItems.count do
            (
                local idx = catItems[n]
                local c = mod (k - 1) 4
                local r = (k - 1) / 4
                local x0 = 6 + c * cw
                local y0 = hdrH + 4 + r * (ch + 2)
                local isSel = idx == cur
                fillRR g brPanel2 x0 y0 (cw - 4) ch 5
                drawRR g (if isSel then pTeal else pBorder) x0 y0 (cw - 4) ch 5
                if isSel do drawRR g pTeal (x0 + 1) (y0 + 1) (cw - 6) (ch - 2) 5
                local code = "Standart"
                local szs = "120 x 80"
                if idx == -1 and not (CT_hasCustom()) then
                (
                    -- sahnadan olish plitkasi
                    local cx = x0 + (cw - 4) / 2
                    local cy = y0 + (ch - 30) / 2 + 2
                    local pp = pen cSub 2.0
                    ln g pp [cx - 10, cy] [cx + 10, cy]
                    ln g pp [cx, cy - 10] [cx, cy + 10]
                    code = "Sahnadan..."
                    szs = "splayn tanlang"
                )
                else
                (
                    drawCrownThumb g idx (x0 + 2) (y0 + 2) (cw - 8) (ch - 30)
                    if idx > 0 then (code = MT_Cat[idx][2]; szs = (MT_fmt MT_Cat[idx][3]) + " x " + (MT_fmt MT_Cat[idx][4]))
                    else if idx == -1 do
                    (
                        code = CT_CustomCrn[4]
                        if code.count > 12 do code = (substring code 1 11) + ".."
                        szs = (MT_fmt CT_CustomCrn[2]) + " x " + (MT_fmt CT_CustomCrn[3])
                    )
                )
                txt g code fS brText (x0 + (cw - 4 - (txtW g code fS)) / 2.0) (y0 + ch - 29)
                txt g szs fS brSub (x0 + (cw - 4 - (txtW g szs fS)) / 2.0) (y0 + ch - 16)
                if isSel do
                (
                    fillRR g (if targetCrnOn() then brTeal else brSub) (x0 + cw - 22) (y0 + 4) 14 14 3
                    local pk = pen cText 2.0
                    ln g pk [x0 + cw - 19, y0 + 11] [x0 + cw - 16, y0 + 14]
                    ln g pk [x0 + cw - 16, y0 + 14] [x0 + cw - 11, y0 + 7]
                )
            )
        )
        header g catW "Karniz profillari" #crown
        local info = targetName()
        txt g info fS brSub (catW - 150 - (txtW g info fS)) 9
        -- sahifalash
        local pg = (catPage as string) + "/" + ((catPages()) as string)
        txt g "<" fB brText (catW - 108) 6
        txt g pg fS brText (catW - 88) 9
        txt g ">" fB brText (catW - 30) 6
        g.Dispose()
        setImg pbC bmp
    )
    fn catHit x y =
    (
        if y < hdrH then
        (
            if x >= catW - 114 and x < catW - 92 then -1
            else if x >= catW - 38 then -2
            else 0
        )
        else
        (
            local cw = (catW - 14) / 4
            local ch = (catH - hdrH - 10) / 2
            local c = ((x - 6) / cw) as integer
            local r = ((y - hdrH - 4) / (ch + 2)) as integer
            local n = (catPage - 1) * 8 + r * 4 + c + 1
            if c >= 0 and c < 4 and r >= 0 and r < 2 and n <= catItems.count then n else 0
        )
    )

    -- ------------------------------------------------------------ razrez
    fn isAnc a b =
    (
        if a == 0 then true
        else
        (
            local p = CT_parentOf b
            local r = false
            local guard = 0
            while p != 0 and not r and guard < 100 do (if p == a then r = true else p = CT_parentOf p; guard += 1)
            r
        )
    )
    fn secY lv = secYS + lv * secZS
    -- razrezda karniz kesimi: xw = devor, yl = shift (ekran), dir = xonaga tomon
    fn secCrown g cat def xw yl dir =
    (
        local prof = CT_crownProfile cat
        local sz = CT_crownSize cat def
        local pts = for q in prof collect [xw + dir * q.y * sz.y * secPX, yl + q.x * sz.x * secZS]
        fillPoly g (brush (MT_col 225 225 222)) pts
        drawPoly g (pen (MT_col 120 120 118) 1.0) pts
    )
    fn glowLine g a b = (ln g pLedA a b; ln g pLedB a b; ln g pLedC a b)
    fn drawSec =
    (
        local bmp = dotNetObject "System.Drawing.Bitmap" secW secH
        local g = newG bmp
        g.Clear cPanel
        header g secW "Razrez (kesim)" #sec
        txt g "Nuqta / chiziqni suring: balandlik va o'lcham" fS brSub 160 9
        secHits = #()
        local yc = sectionY()
        local x0 = 130.0
        local x1 = secW - 24.0
        local ySlab = hdrH + 24.0
        local rw = amax #(bbMax.x - bbMin.x, 1.0)
        local gap = CT_Gap
        local lip = CT_Lip
        if secDrag == undefined do
        (
            local maxD = CT_RootLvl
            for s in CT_Shapes where s.vis do if s.lvl > maxD do maxD = s.lvl
            secX0 = x0
            secYS = ySlab
            secPX = (x1 - x0) / rw
            secZS = amin #(secPX, 70.0 / (amax #(maxD, 50.0)))
        )
        -- chap tomonda umumiy balandlik
        arrowUp g pText 100 (ySlab - 4) 4
        ln g pText [100, ySlab - 4] [100, secH - 10]
        ln g pText [95, secH - 10] [105, secH - 10]
        txt g (CT_m CT_SlabH) fNorm brText 14 (secH / 2 - 10)
        txt g "(Balandlik)" fS brSub 14 (secH / 2 + 8)
        -- plita (shtrix)
        local hb = dotNetObject "System.Drawing.Drawing2D.HatchBrush" (dotNetClass "System.Drawing.Drawing2D.HatchStyle").ForwardDiagonal (MT_col 170 170 170) cPanel
        g.FillRectangle hb (x0 as integer) ((ySlab - 12) as integer) ((x1 - x0) as integer) 12
        g.DrawRectangle pShape (x0 as integer) ((ySlab - 12) as integer) ((x1 - x0) as integer) 12
        -- ustunlar bo'yicha sath (eng ichkisi)
        local sp = for s in CT_Shapes collect (CT_shapePts s)
        local segs = #()
        local prevI = -2
        local segStart = x0
        local brC = brush (MT_col 72 72 72)
        for px = x0 to x1 by 1 do
        (
            local p = [bbMin.x + (px - x0) / secPX, yc]
            local idx = -1
            if CT_ptIn p CT_RoomPts do
            (
                idx = 0
                local bestA = 1e30
                for i = 1 to CT_Shapes.count do
                (
                    local s = CT_Shapes[i]
                    if s.vis and p.x >= s.x and p.x <= s.x + s.w and p.y >= s.y and p.y <= s.y + s.h and (s.w * s.h) < bestA and (CT_ptIn p sp[i]) do (idx = i; bestA = s.w * s.h)
                )
            )
            if idx != prevI do
            (
                if prevI != -2 do append segs #(segStart, px, prevI)
                segStart = px
            )
            if idx >= 0 do
            (
                local yz = secY (CT_lvlOf idx)
                g.FillRectangle brC (px as integer) (ySlab as integer) 1 (amax #(1, (yz - ySlab + 1) as integer))
            )
            prevI = idx
        )
        append segs #(segStart, x1, prevI)
        -- pog'ona chegaralari: #(x, C (chegara kimniki), P (narigi tomon), ichkari tomoni +1/-1)
        local bnds = #()
        for i = 2 to segs.count where segs[i - 1][3] >= 0 and segs[i][3] >= 0 do
        (
            local sideA = segs[i - 1][3]
            local sideB = segs[i][3]
            if sideB != 0 and (isAnc sideA sideB) then append bnds #(segs[i][1], sideB, sideA, 1) else append bnds #(segs[i][1], sideA, sideB, -1)
        )
        -- gorizontal chiziqlar
        for sg in segs where sg[3] >= 0 do
        (
            local yz = secY (CT_lvlOf sg[3])
            ln g pText [sg[1], yz] [sg[2], yz]
            if (sg[2] - sg[1]) > 16 do append secHits #(#seg, sg[1] + 6, sg[2] - 6, yz, sg[3])
        )
        -- vertikal pog'onalar
        for b in bnds do
        (
            local ya = secY (CT_lvlOf b[2])
            local yb = secY (CT_lvlOf b[3])
            ln g pText [b[1], ya] [b[1], yb]
        )
        -- LED cho'ntaklari
        for b in bnds where b[2] > 0 and (CT_ledOK b[2]) do
        (
            local xb = b[1]
            local dirIn = b[4]
            local d = CT_Shapes[b[2]].lvl
            local pl = CT_lvlOf b[3]
            local gp = gap * secPX
            if d < pl then
            (
                -- nisha: cho'ntak ota tomonda (tashqariga)
                local xk = xb - dirIn * gp
                local yt = secY d
                local yl = secY (pl - lip)
                g.FillRectangle brPanel ((amin #(xb, xk) - 1) as integer) (yt as integer) ((gp + 2) as integer) ((yl - yt) as integer)
                ln g pText [xb, yt] [xk, yt]
                ln g pText [xk, yt] [xk, yl]
                ln g pText [xk, yl] [xb, yl]
                ln g pText [xb, yl] [xb, secY pl]
                glowLine g [xb - dirIn * (gap - 25.0) * secPX, yl - 1] [xb - dirIn * (gap - 13.0) * secPX, yl - 1]
            )
            else
            (
                -- tushirilgan quti: cho'ntak ichkarida
                local xk = xb + dirIn * gp
                local yt = secY pl
                local yl = secY (d - lip)
                g.FillRectangle brPanel ((amin #(xb, xk) - 1) as integer) (yt as integer) ((gp + 2) as integer) ((yl - yt) as integer)
                ln g pText [xb, yt] [xk, yt]
                ln g pText [xk, yt] [xk, yl]
                ln g pText [xk, yl] [xb, yl]
                ln g pText [xb, yl] [xb, secY d]
                glowLine g [xb + dirIn * (gap - 25.0) * secPX, yl - 1] [xb + dirIn * (gap - 13.0) * secPX, yl - 1]
            )
        )
        -- karnizlar
        if CT_WallCrn and segs.count > 0 do
        (
            if segs[1][3] >= 0 do secCrown g CT_WallCat [120.0, 80.0] x0 (secY (CT_lvlOf segs[1][3])) 1
            if segs[segs.count][3] >= 0 do secCrown g CT_WallCat [120.0, 80.0] x1 (secY (CT_lvlOf segs[segs.count][3])) -1
        )
        for b in bnds where b[2] > 0 and CT_Shapes[b[2]].crn do
        (
            local s = CT_Shapes[b[2]]
            local pl = CT_lvlOf b[3]
            local lo = CT_ledOK b[2]
            if s.lvl < pl then secCrown g s.crnCat [80.0, 50.0] (b[1] - b[4] * (if lo then gap * secPX else 0.0)) (secY s.lvl) b[4]
            else if not lo do secCrown g s.crnCat [80.0, 50.0] b[1] (secY pl) (-b[4])
        )
        -- tutqichlar (nuqtalar)
        for b in bnds do
        (
            local side = if b[4] > 0 then #l else #r
            local sideA = if b[4] > 0 then b[3] else b[2]
            local sideB = if b[4] > 0 then b[2] else b[3]
            for owner in #(sideA, sideB) do
            (
                local y = secY (CT_lvlOf owner)
                g.FillRectangle brPanel2 ((b[1] - 3) as integer) ((y - 3) as integer) 7 7
                g.DrawRectangle pTeal ((b[1] - 3) as integer) ((y - 3) as integer) 7 7
                append secHits #(#pt, b[1], y, b[2], side, owner)
            )
            append secHits #(#edge, b[1], amin #(secY (CT_lvlOf sideA), secY (CT_lvlOf sideB)), amax #(secY (CT_lvlOf sideA), secY (CT_lvlOf sideB)), b[2], side)
        )
        -- yozuvlar
        for sg in segs where sg[3] >= 0 and (sg[2] - sg[1]) > 70 do
        (
            local yz = secY (CT_lvlOf sg[3])
            local cx = (sg[1] + sg[2]) / 2.0
            local ly = amax #(yz + 26, secH - 44.0)
            arrowUp g pText cx (yz + 3) (ly - yz - 6)
            local t1 = levelName sg[3]
            local t2 = CT_m (CT_lvlOf sg[3])
            txt g t1 fNorm brText (cx - (txtW g t1 fNorm) / 2.0) ly
            arrowDown g pText (cx - (txtW g t2 fNorm) / 2.0 - 6) (ly + 25)
            txt g t2 fNorm brText (cx - (txtW g t2 fNorm) / 2.0 + 2) (ly + 17)
        )
        g.Dispose()
        setImg pbS bmp
    )
    fn secHit x y =
    (
        local res = undefined
        for h in secHits while res == undefined do if h[1] == #pt and abs (x - h[2]) <= 6 and abs (y - h[3]) <= 6 do res = h
        for h in secHits while res == undefined do if h[1] == #seg and x >= h[2] and x <= h[3] and abs (y - h[4]) <= 4 do res = h
        for h in secHits while res == undefined do if h[1] == #edge and abs (x - h[2]) <= 4 and y >= h[3] - 2 and y <= h[4] + 2 do res = h
        res
    )

    -- ------------------------------------------------------------ rejim va YARATISH
    fn drawMode =
    (
        local w = 468
        local bmp = dotNetObject "System.Drawing.Bitmap" w 30
        local g = newG bmp
        g.Clear cBg
        local names = #("Tanlash", "Kontur", "Spot", "Lyustra", "Chiziqli chiroq")
        local ws = #(84, 84, 76, 84, 140)
        fillRR g brPanel2 0 0 (w - 1) 29 4
        local x = 0
        for i = 1 to 5 do
        (
            local bw = ws[i]
            local m = i - 1
            if m == mode do fillRR g brTeal (x + 1) 1 (bw - 2) 27 4
            if i > 1 and m != mode and m - 1 != mode do ln g pBorder [x, 5] [x, 24]
            local tw = txtW g names[i] fNorm
            txt g names[i] fNorm (if m == mode then brWhite else brText) (x + (bw - tw) / 2.0) 6
            x += bw
        )
        drawRR g pBorder 0 0 (w - 1) 29 4
        g.Dispose()
        setImg pbMode bmp
    )
    fn drawGo =
    (
        local bmp = dotNetObject "System.Drawing.Bitmap" goW goH
        local g = newG bmp
        g.Clear cPanel
        local bx = 14
        local yBtn = (goH - 64) / 2
        local bw = goW - 28
        fillRR g (if goHover then (brush (MT_col 40 205 188)) else brTeal) bx yBtn bw 64 6
        local tx = bx + 34
        fillPoly g brWhite #([tx, yBtn + 21], [tx + 16, yBtn + 32], [tx, yBtn + 43])
        txt g "YARATISH" fBig brWhite (tx + 26) (yBtn + 18)
        g.Dispose()
        setImg pbGo bmp
    )
    fn syncTop =
    (
        edW.text = CT_m (bbMax.x - bbMin.x)
        edL.text = CT_m (bbMax.y - bbMin.y)
        edH.text = CT_m CT_SlabH
        edW.enabled = not CT_RoomFromSpline
        edL.enabled = not CT_RoomFromSpline
    )
    fn redrawAll =
    (
        drawPlan()
        drawSec()
        drawLevels()
        drawCat()
        syncTop()
    )
    -- sudrash paytida faqat reja va razrez
    fn redrawDrag = (drawPlan(); drawSec())

    fn setMode m = (mode = m; drawMode(); drawPlan())

    -- ------------------------------------------------------------ yopishish
    -- YAGONA SNAPPING: xona chetlari va o'rtasi, sathlarning chetlari va o'rtasi,
    -- spotlar, chiziqli chiroqlar uchlari va o'rtasi. Yopishganda yo'naltiruvchi chiziq chiziladi.
    fn candAxis skipSet isX =
    (
        local c = if isX then #(bbMin.x, bbMax.x, (bbMin.x + bbMax.x) / 2.0) else #(bbMin.y, bbMax.y, (bbMin.y + bbMax.y) / 2.0)
        for p in CT_RoomPts do append c (if isX then p.x else p.y)
        for i = 1 to CT_Shapes.count where (findItem skipSet i) == 0 and CT_Shapes[i].vis do
        (
            local s = CT_Shapes[i]
            if isX then (append c s.x; append c (s.x + s.w); append c (s.x + s.w / 2.0))
            else (append c s.y; append c (s.y + s.h); append c (s.y + s.h / 2.0))
        )
        for j = 1 to CT_Lights.count where (findItem skipL j) == 0 do append c (if isX then CT_Lights[j].x else CT_Lights[j].y)
        for j = 1 to CT_Lines.count where (findItem skipN j) == 0 do
        (
            local l = CT_Lines[j]
            if isX then (append c l.x0; append c l.x1; append c ((l.x0 + l.x1) / 2.0))
            else (append c l.y0; append c l.y1; append c ((l.y0 + l.y1) / 2.0))
        )
        c
    )
    fn candX skipSet = candAxis skipSet true
    fn candY skipSet = candAxis skipSet false
    fn addGuide v isX = if isX then (if (findItem guideX v) == 0 do append guideX v) else (if (findItem guideY v) == 0 do append guideY v)
    fn snapEdge v cands isX =
    (
        if not snapOn then gridS v
        else
        (
            local best = undefined
            local bd = 10.0 / viewS
            for c in cands do (local d = abs (v - c); if d < bd do (bd = d; best = c))
            if best == undefined then gridS v else (addGuide best isX; best)
        )
    )
    -- ko'chayotgan narsa: chap/past cheti, o'ng/yuqori cheti yoki o'rtasi yopishadi
    fn snapMove v size cands isX =
    (
        if not snapOn then gridS v
        else
        (
            local bd = 10.0 / viewS
            local res = undefined
            local gv = 0.0
            for c in cands do
            (
                local d1 = abs (v - c)
                if d1 < bd do (bd = d1; res = c; gv = c)
                local d2 = abs (v + size - c)
                if d2 < bd do (bd = d2; res = c - size; gv = c)
                local d3 = abs (v + size / 2.0 - c)
                if d3 < bd do (bd = d3; res = c - size / 2.0; gv = c)
            )
            if res == undefined then gridS v else (addGuide gv isX; res)
        )
    )
    fn snapPt w skip =
    (
        local old = skipL
        if skip > 0 and (findItem skipL skip) == 0 do skipL = skipL + #(skip)
        local r = [snapEdge w.x (candX #()) true, snapEdge w.y (candY #()) false]
        skipL = old
        r
    )

    -- ------------------------------------------------------------ topish
    fn lightAt sx sy =
    (
        local hit = 0
        for i = CT_Lights.count to 1 by -1 while hit == 0 do
        (
            local c = toScr [CT_Lights[i].x, CT_Lights[i].y]
            local r = if CT_Lights[i].kind == 2 then 20 else 8
            if abs (sx - c.x) <= r and abs (sy - c.y) <= r do hit = i
        )
        hit
    )
    fn segDist p a b =
    (
        local ab = b - a
        local l2 = ab.x * ab.x + ab.y * ab.y
        local t = if l2 < 1e-9 then 0.0 else ((p.x - a.x) * ab.x + (p.y - a.y) * ab.y) / l2
        t = amax #(0.0, amin #(1.0, t))
        MT_d2 p (a + ab * t)
    )
    fn lineAt sx sy =
    (
        local res = #(0, 0)
        local p = [sx, sy]
        for i = CT_Lines.count to 1 by -1 while res[1] == 0 do
        (
            local a = toScr [CT_Lines[i].x0, CT_Lines[i].y0]
            local b = toScr [CT_Lines[i].x1, CT_Lines[i].y1]
            if (MT_d2 p a) < 7 then res = #(i, 1)
            else if (MT_d2 p b) < 7 then res = #(i, 2)
            else if (segDist p a b) < 5 do res = #(i, 0)
        )
        res
    )
    fn edgeTest i sx sy =
    (
        local s = CT_Shapes[i]
        local a = toScr [s.x, s.y + s.h]
        local b = toScr [s.x + s.w, s.y]
        local tol = 5
        if not s.vis or sx < a.x - tol or sx > b.x + tol or sy < a.y - tol or sy > b.y + tol then undefined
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
        if selKind == #shape and selIdx > 0 and selIdx <= CT_Shapes.count do res = edgeTest selIdx sx sy
        local order = for i = 1 to CT_Shapes.count collect i
        fn cmpS a b = (local sa = CT_Shapes[a]; local sb = CT_Shapes[b]; local d = sa.w * sa.h - sb.w * sb.h; if d > 0 then 1 else if d < 0 then -1 else 0)
        qsort order cmpS
        for i in order while res == undefined do res = edgeTest i sx sy
        res
    )
    fn hitList lst sx sy =
    (
        local res = undefined
        for d in lst while res == undefined do
            if sx >= d[1] and sx <= d[3] and sy >= d[2] and sy <= d[4] do res = d
        res
    )

    -- ------------------------------------------------------------ buyruqlar
    fn newLevelFor parentIdx =
    (
        -- ota sathdan 100 mm yuqoriga (nisha, LED bilan) yoki pastga (quti)
        local pl = CT_lvlOf parentIdx
        if pl >= 100.0 then #(pl - 100.0, true) else #(pl + 100.0, false)
    )
    fn cmdAddLevel =
    (
        local pIdx = if selKind == #shape and selIdx > 0 then selIdx else 0
        local b = if pIdx == 0 then #(bbMin.x, bbMin.y, bbMax.x, bbMax.y) else (local t = CT_Shapes[pIdx]; #(t.x, t.y, t.x + t.w, t.y + t.h))
        local m = amin #(500.0, (b[3] - b[1]) / 4.0, (b[4] - b[2]) / 4.0)
        local ns = CT_Shape kind:newKind x:(b[1] + m) y:(b[2] + m) w:(b[3] - b[1] - 2 * m) h:(b[4] - b[2] - 2 * m)
        local lv = newLevelFor pIdx
        ns.lvl = lv[1]
        ns.led = lv[2]
        append CT_Shapes ns
        sel #shape CT_Shapes.count
        lvScroll = CT_Shapes.count
        redrawAll()
    )
    fn cmdLevel delta = (local s = curShape(); if s != undefined do (s.lvl = amax #(0.0, s.lvl - delta); redrawAll()))
    fn editDrop r =
    (
        local cur = if r == 0 then CT_RootLvl else CT_Shapes[r].lvl
        local v = CT_askNumber ((levelName r) + ": plitadan pastga, mm") cur
        if v != undefined do
        (
            if r == 0 then CT_RootLvl = amax #(0.0, v) else CT_Shapes[r].lvl = amax #(0.0, v)
            redrawAll()
        )
    )
    fn cmdLevelExact = (if selKind == #shape and selIdx > 0 then editDrop selIdx else editDrop 0)
    fn cmdLed = (local s = curShape(); if s != undefined do (s.led = not s.led; redrawAll()))
    fn cmdCrn = (local s = curShape(); if s != undefined then s.crn = not s.crn else CT_WallCrn = not CT_WallCrn; redrawAll())
    fn cmdKind k = (local s = curShape(); if s != undefined do (s.kind = k; redrawAll()))
    fn cmdCenter =
    (
        local s = curShape()
        if s != undefined do
        (
            local p = parentBox selIdx
            s.x = (p[1] + p[3] - s.w) / 2.0
            s.y = (p[2] + p[4] - s.h) / 2.0
            redrawAll()
        )
    )
    fn cmdDup =
    (
        local s = curShape()
        if s != undefined do
        (
            local c = copy s
            c.x += 200.0
            c.y -= 200.0
            append CT_Shapes c
            sel #shape CT_Shapes.count
            redrawAll()
        )
    )
    fn cmdDelete =
    (
        for k in #(#shape, #light, #line) do
        (
            local ids = for e in selSet where e[1] == k collect e[2]
            sort ids
            local arr = case k of (#shape: CT_Shapes; #light: CT_Lights; default: CT_Lines)
            for j = ids.count to 1 by -1 where ids[j] > 0 and ids[j] <= arr.count do deleteItem arr ids[j]
        )
        sel #none 0
        redrawAll()
    )
    -- tanlanganlarni ko'chirish uchun ro'yxat (sath ichidagilar ham)
    fn addMove e =
    (
        local f = false
        for m in moveSet while not f do if m[1] == e[1] and m[2] == e[2] do f = true
        if not f do append moveSet e
    )
    fn startMoveSel w =
    (
        moveSet = #()
        local shp = for e in selSet where e[1] == #shape collect e[2]
        for hit in shp do
        (
            local h = CT_Shapes[hit]
            addMove #(#shape, hit, h.x, h.y)
            for j = 1 to CT_Shapes.count where j != hit and (CT_inside CT_Shapes[j] h) and (CT_Shapes[j].w * CT_Shapes[j].h) < (h.w * h.h) do
                addMove #(#shape, j, CT_Shapes[j].x, CT_Shapes[j].y)
            for j = 1 to CT_Lights.count do
            (
                local L = CT_Lights[j]
                if L.x >= h.x and L.x <= h.x + h.w and L.y >= h.y and L.y <= h.y + h.h do addMove #(#light, j, L.x, L.y)
            )
            for j = 1 to CT_Lines.count do
            (
                local l = CT_Lines[j]
                if l.x0 >= h.x and l.x0 <= h.x + h.w and l.y0 >= h.y and l.y0 <= h.y + h.h and l.x1 >= h.x and l.x1 <= h.x + h.w and l.y1 >= h.y and l.y1 <= h.y + h.h do
                    addMove #(#line, j, l.x0, l.y0, l.x1, l.y1)
            )
        )
        for e in selSet where e[1] == #light do addMove #(#light, e[2], CT_Lights[e[2]].x, CT_Lights[e[2]].y)
        for e in selSet where e[1] == #line do (local l = CT_Lines[e[2]]; addMove #(#line, e[2], l.x0, l.y0, l.x1, l.y1))
        dragMode = #move
        dragA = w
    )
    fn marqueeSelect a b addMode =
    (
        local x0 = amin #(a.x, b.x)
        local x1 = amax #(a.x, b.x)
        local y0 = amin #(a.y, b.y)
        local y1 = amax #(a.y, b.y)
        if not addMode do sel #none 0
        fn inR p x0 y0 x1 y1 = p.x >= x0 and p.x <= x1 and p.y >= y0 and p.y <= y1
        for i = 1 to CT_Shapes.count where CT_Shapes[i].vis do
        (
            local s = CT_Shapes[i]
            if (inR [s.x, s.y] x0 y0 x1 y1) and (inR [s.x + s.w, s.y + s.h] x0 y0 x1 y1) and not (isSelected #shape i) do append selSet #(#shape, i)
        )
        for i = 1 to CT_Lights.count where (inR [CT_Lights[i].x, CT_Lights[i].y] x0 y0 x1 y1) and not (isSelected #light i) do append selSet #(#light, i)
        for i = 1 to CT_Lines.count do
        (
            local l = CT_Lines[i]
            if (inR [l.x0, l.y0] x0 y0 x1 y1) and (inR [l.x1, l.y1] x0 y0 x1 y1) and not (isSelected #line i) do append selSet #(#line, i)
        )
        if selSet.count > 0 then (selKind = selSet[1][1]; selIdx = selSet[1][2]) else (selKind = #none; selIdx = 0)
    )
    fn addSpot x y kind =
    (
        local dup = false
        for L in CT_Lights do if (MT_d2 [L.x, L.y] [x, y]) < 50.0 do dup = true
        if not dup do append CT_Lights (CT_Light kind:kind x:x y:y)
        not dup
    )
    fn spotsRect x0 y0 x1 y1 m step =
    (
        local a = [x0 + m, y0 + m]
        local b = [x1 - m, y1 - m]
        if b.x - a.x < 1 or b.y - a.y < 1 then addSpot ((x0 + x1) / 2.0) ((y0 + y1) / 2.0) 1
        else
        (
            local nx = amax #(1, (ceil ((b.x - a.x) / step)) as integer)
            local ny = amax #(1, (ceil ((b.y - a.y) / step)) as integer)
            for i = 0 to nx do
            (
                local x = a.x + (b.x - a.x) * i / nx
                addSpot x a.y 1
                addSpot x b.y 1
            )
            for j = 1 to ny - 1 do
            (
                local y = a.y + (b.y - a.y) * j / ny
                addSpot a.x y 1
                addSpot b.x y 1
            )
        )
    )
    fn cmdSpotsEdge =
    (
        local s = curShape()
        if s != undefined then spotsRect s.x s.y (s.x + s.w) (s.y + s.h) 300.0 800.0
        else spotsRect bbMin.x bbMin.y bbMax.x bbMax.y 300.0 800.0
        redrawAll()
    )
    fn cmdSpotsGrid n =
    (
        local s = curShape()
        local b = if s != undefined then #(s.x, s.y, s.x + s.w, s.y + s.h) else #(bbMin.x, bbMin.y, bbMax.x, bbMax.y)
        for i = 1 to n do
            for j = 1 to n do
                addSpot (gridS (b[1] + (b[3] - b[1]) * (i - 0.5) / n)) (gridS (b[2] + (b[4] - b[2]) * (j - 0.5) / n)) 1
        redrawAll()
    )
    fn cmdChand =
    (
        local s = curShape()
        if s != undefined then addSpot (s.x + s.w / 2.0) (s.y + s.h / 2.0) 2
        else addSpot ((bbMin.x + bbMax.x) / 2.0) ((bbMin.y + bbMax.y) / 2.0) 2
        redrawAll()
    )
    fn cmdDelSpots =
    (
        CT_Lights = for L in CT_Lights where L.kind != 1 collect L
        sel #none 0
        redrawAll()
    )
    fn setRoomRect w l =
    (
        CT_RoomPts = #([bbMin.x, bbMin.y], [bbMin.x + w, bbMin.y], [bbMin.x + w, bbMin.y + l], [bbMin.x, bbMin.y + l])
        CT_RoomFromSpline = false
    )
    fn setSlab v =
    (
        -- shift balandliklari (poldan) joyida qoladi
        local d = amax #(1000.0, v) - CT_SlabH
        CT_SlabH += d
        CT_RootLvl = amax #(0.0, CT_RootLvl + d)
        for s in CT_Shapes do s.lvl = amax #(0.0, s.lvl + d)
    )
    -- "5.00 m", "5,2", "5200" -> mm
    fn parseLen t =
    (
        local s = substituteString (substituteString t "," ".") "m" ""
        local v = (trimLeft (trimRight s)) as float
        if v == undefined then undefined else if v < 100.0 then v * 1000.0 else v
    )
    fn editDim d =
    (
        local kind = d[5]
        local i = d[6]
        local cap = ""
        local cur = 0.0
        local s = if i > 0 and i <= CT_Shapes.count then CT_Shapes[i] else undefined
        local L = if i > 0 and i <= CT_Lights.count then CT_Lights[i] else undefined
        local pb4 = if kind == #sl or kind == #sr or kind == #sb or kind == #st then parentBox i else #(0, 0, 0, 0)
        case kind of
        (
            #sw:    (cap = "Sath eni, mm";               cur = s.w)
            #sh:    (cap = "Sath bo'yi, mm";             cur = s.h)
            #sl:    (cap = "Chapgacha, mm";              cur = s.x - pb4[1])
            #sr:    (cap = "O'ngacha, mm";               cur = pb4[3] - s.x - s.w)
            #sb:    (cap = "Pastgacha, mm";              cur = s.y - pb4[2])
            #st:    (cap = "Yuqorigacha, mm";            cur = pb4[4] - s.y - s.h)
            #lvl:   (cap = (levelName i) + ": plitadan pastga, mm"; cur = s.lvl)
            #lx:    (cap = "Chap devordan, mm";          cur = L.x - bbMin.x)
            #ly:    (cap = "Pastki devordan, mm";        cur = L.y - bbMin.y)
            #llen:  (cap = "Chiroq uzunligi, mm";        cur = MT_d2 [CT_Lines[i].x0, CT_Lines[i].y0] [CT_Lines[i].x1, CT_Lines[i].y1])
            #roomW: (cap = "Xona kengligi, mm";          cur = bbMax.x - bbMin.x)
            #roomL: (cap = "Xona uzunligi, mm";          cur = bbMax.y - bbMin.y)
        )
        if kind == #roomW or kind == #roomL do
            if CT_RoomFromSpline and not (queryBox "Xona sahnadagi splayndan olingan. To'rtburchak xonaga almashtirilsinmi?" title:"Potolok") do kind = #none
        local v = if kind != #none then CT_askNumber cap cur else undefined
        if v != undefined do
        (
            case kind of
            (
                #sw:    s.w = amax #(50.0, v)
                #sh:    s.h = amax #(50.0, v)
                #sl:    s.x = pb4[1] + v
                #sr:    s.x = pb4[3] - v - s.w
                #sb:    s.y = pb4[2] + v
                #st:    s.y = pb4[4] - v - s.h
                #lvl:   s.lvl = amax #(0.0, v)
                #lx:    L.x = bbMin.x + v
                #ly:    L.y = bbMin.y + v
                #llen:
                (
                    local l = CT_Lines[i]
                    local dir = MT_n2 [l.x1 - l.x0, l.y1 - l.y0]
                    if dir.x == 0 and dir.y == 0 do dir = [1, 0]
                    l.x1 = l.x0 + dir.x * v
                    l.y1 = l.y0 + dir.y * v
                )
                #roomW: setRoomRect (amax #(500.0, v)) (bbMax.y - bbMin.y)
                #roomL: setRoomRect (bbMax.x - bbMin.x) (amax #(500.0, v))
            )
            redrawAll()
        )
    )
    fn shapeFilt o = superClassOf o == shape
    fn cmdRoomSpline =
    (
        local o = pickObject message:"Xona konturi splaynini tanlang (yopiq, tepadan chizilgan)" filter:shapeFilt
        if isValidNode o do
        (
            local k = MT_mmK()
            local pts = #()
            local tmp = copy o
            try
            (
                convertToSplineShape tmp
                for s = 1 to (numSegments tmp 1) do
                (
                    local straight = (getSegmentType tmp 1 s) == #line
                    local nn = if straight then 1 else (amax #(8, (CT_Seg / 2) as integer))
                    for j = 0 to nn - 1 do
                    (
                        local p = interpBezier3D tmp 1 s (j / (nn as float))
                        append pts [p.x / k, p.y / k]
                    )
                )
            )
            catch (pts = #())
            try (delete tmp) catch ()
            pts = MT_cleanPts pts
            if pts.count >= 3 then
            (
                CT_RoomPts = CT_ccw pts
                CT_RoomFromSpline = true
                sel #none 0
                fitView()
                redrawAll()
            )
            else messageBox "Bu splayndan xona konturini o'qib bo'lmadi." title:"Potolok"
        )
    )
    fn geoFilt o = superClassOf o == GeometryClass
    fn cmdImport =
    (
        local nodes = for o in selection where superClassOf o == GeometryClass collect o
        if nodes.count == 0 do
        (
            local o = pickObject message:"Potolok obyektini tanlang" filter:geoFilt
            if isValidNode o do nodes = #(o)
        )
        if nodes.count > 0 and (CT_importNodes nodes) do
        (
            sel #none 0
            fitView()
            redrawAll()
        )
    )
    fn cmdClear =
    (
        if queryBox "Hamma sathlar va chiroqlar o'chirilsinmi?" title:"Potolok" do
        (
            CT_Shapes = #()
            CT_Lights = #()
            CT_Lines = #()
            sel #none 0
            redrawAll()
        )
    )
    fn helpText = "SICHQONCHA (reja):\n- G'ildirak: zoom, o'rta tugma bilan torting: surish, 'Moslash': butun xona\n\nTANLASH rejimi:\n- Bosing: tanlash, Shift/Ctrl + bosish: qo'shish yoki olib tashlash\n- Bo'sh joyda torting: ramka bilan tanlash, tanlanganlarni surib ko'chirish\n- Delete: o'chirish, Esc: tanlovni bekor qilish\n\nRAZREZ: kvadrat nuqtani suring (balandlik + o'lcham), gorizontal chiziqni suring (balandlik), pog'ona chizig'ini suring (o'lcham).\n\nSPOT / LYUSTRA modeli: rejimni yoqib, sarlavhadagi 'Model' ni bosing va sahnadan obyekt tanlang (o'ng tugma: standartga qaytish).\n\nKONTUR rejimi:\n- Bo'sh joyda torting: yangi sath (shakli tepada 'Yangi shakl')\n- Suring: ko'chirish (ichidagi sathlar va chiroqlar ham)\n- Chetidan torting: o'lcham, Ctrl + surish: nusxa\n- Qizil o'lchamga 2 marta bosing: aniq raqam\n\nSPOT / LYUSTRA: bosing - qo'yiladi, suring - ko'chadi.\nCHIZIQLI CHIROQ: torting (Shift bilan qiya).\n\nSATHLAR ro'yxati:\n- Ko'z: yashirish (yashirilgan sath yaratilmaydi)\n- Miniatyura: shaklni almashtirish\n- '0.12 m' ni bosing: aniq qiymat, ustida g'ildirak: 10 mm (Shift: 50 mm)\n- LED, Karniz: yoqish / o'chirish\n- '+': tanlangan sath ichiga yangi sath, '-': o'chirish\n\nKARNIZ PROFILLARI: plitkani bosing - tanlangan sathga biriktiriladi.\nSath 1 karnizi devor bo'ylab yuradi.\n\nO'ng tugma: LED, karniz, spotlar, shakl, o'chirish.\n\nSAHNADAN (Archuz potoloki):\n- Sahnada potolok obyektini tanlang (yoki Editable Poly ichida faqat potolok poligonlarini belgilang) va 'Sahnadan' ni bosing\n- Pol balandligini tasdiqlang: shakl, o'lcham va sathlar oynaga ko'chadi\n- YARATISH potolokni aynan o'sha joyga qo'yadi (asl obyektni keyin yashiring)."

    -- ------------------------------------------------------------ saqlash
    fn catCode c = if c > 0 then MT_Cat[c][2] else if c == -1 then "CUSTOM" else "-"
    fn catFromCode t = if t == "CUSTOM" then -1 else MT_catFind t
    fn saveLayout f =
    (
        local fs = createFile f
        if fs != undefined do
        (
            format "CEILING 2\n" to:fs
            format "LEVELS % %\n" CT_SlabH CT_RootLvl to:fs
            format "SEG %\n" CT_Seg to:fs
            format "BASEZ %\n" CT_BaseZ to:fs
            format "CROWN % % -\n" CT_WallCrn (catCode CT_WallCat) to:fs
            format "ROOM %" CT_RoomFromSpline to:fs
            for p in CT_RoomPts do format " % %" p.x p.y to:fs
            format "\n" to:fs
            if CT_hasCustom() do
            (
                format "CUSTOMCRN % % %" CT_CustomCrn[2] CT_CustomCrn[3] (substituteString CT_CustomCrn[4] " " "_") to:fs
                for q in CT_CustomCrn[1] do format " % %" q.x q.y to:fs
                format "\n" to:fs
            )
            for s in CT_Shapes do
            (
                format "SHAPE % % % % % % % % % %\n" s.kind s.x s.y s.w s.h s.lvl s.led s.crn s.vis (catCode s.crnCat) to:fs
                if s.pts != undefined and s.pts.count >= 3 do
                (
                    format "SHPTS" to:fs
                    for u in s.pts do format " % %" u.x u.y to:fs
                    format "\n" to:fs
                )
            )
            for L in CT_Lights do format "LIGHT % % %\n" L.kind L.x L.y to:fs
            for l in CT_Lines do format "LINE % % % %\n" l.x0 l.y0 l.x1 l.y1 to:fs
            close fs
        )
    )
    fn loadLayout f =
    (
        local fs = openFile f
        if fs != undefined do
        (
            CT_Shapes = #()
            CT_Lights = #()
            CT_Lines = #()
            local oldNiche = 0
            CT_BaseZ = 0.0
            while not eof fs do
            (
                local t = filterString (readLine fs) " \t"
                if t.count > 1 do case t[1] of
                (
                    "LEVELS": if t.count >= 3 do (CT_SlabH = t[2] as float; CT_RootLvl = t[3] as float)
                    "SEG": CT_Seg = amax #(2, t[2] as integer)
                    "BASEZ": CT_BaseZ = t[2] as float
                    "SHPTS": if t.count >= 7 and CT_Shapes.count > 0 do
                        CT_Shapes[CT_Shapes.count].pts = for j = 2 to t.count - 1 by 2 collect [t[j] as float, t[j + 1] as float]
                    "CROWN": if t.count >= 4 do (CT_WallCrn = (t[2] == "true"); CT_WallCat = catFromCode t[3]; oldNiche = MT_catFind t[4])
                    "ROOM": if t.count >= 8 do
                    (
                        CT_RoomFromSpline = (t[2] == "true")
                        CT_RoomPts = for j = 3 to t.count - 1 by 2 collect [t[j] as float, t[j + 1] as float]
                    )
                    "SHAPE": if t.count >= 9 do
                        append CT_Shapes (CT_Shape kind:(t[2] as integer) x:(t[3] as float) y:(t[4] as float) w:(t[5] as float) h:(t[6] as float) \
                            lvl:(t[7] as float) led:(t[8] == "true") crn:(t[9] == "true") \
                            vis:(if t.count >= 10 then t[10] == "true" else true) crnCat:(if t.count >= 11 then catFromCode t[11] else oldNiche))
                    "CUSTOMCRN": if t.count >= 10 do
                        CT_CustomCrn = #((for j = 5 to t.count - 1 by 2 collect [t[j] as float, t[j + 1] as float]), t[2] as float, t[3] as float, t[4])
                    "LIGHT": if t.count >= 4 do append CT_Lights (CT_Light kind:(t[2] as integer) x:(t[3] as float) y:(t[4] as float))
                    "LINE": if t.count >= 5 do append CT_Lines (CT_Line x0:(t[2] as float) y0:(t[3] as float) x1:(t[4] as float) y1:(t[5] as float))
                )
            )
            close fs
            sel #none 0
            fitView()
            redrawAll()
        )
    )

    -- ------------------------------------------------------------ hodisalar
    on CT_Roll open do
    (
        cBg     = MT_col 43 43 43
        cPanel  = MT_col 51 51 51
        cPanel2 = MT_col 60 60 60
        cBorder = MT_col 74 74 74
        cText   = MT_col 228 228 228
        cSub    = MT_col 150 150 150
        cTeal   = MT_col 31 181 165
        cWarm   = MT_col 255 196 120
        brBg = brush cBg
        brPanel = brush cPanel
        brPanel2 = brush cPanel2
        brText = brush cText
        brSub = brush cSub
        brTeal = brush cTeal
        brWarm = brush cWarm
        brDim = brush (MT_col 255 140 100)
        brWhite = brush (MT_col 255 255 255)
        brGold = brush (MT_col 222 182 100)
        brRoom = brush (MT_col 58 58 58)
        pBorder = pen cBorder 1.0
        pRoom = pen (MT_col 235 235 235) 2.0
        pShape = pen (MT_col 175 175 175) 1.3
        pSel = pen cTeal 2.5
        pDim = pen (MT_col 255 140 100) 1.0
        pDimW = pen (MT_col 200 200 200) 1.0
        pRub = pen (MT_col 120 200 160) 1.5
        pRub.DashStyle = (dotNetClass "System.Drawing.Drawing2D.DashStyle").Dash
        pGuide = pen (MT_col 60 230 210) 1.0
        pGuide.DashStyle = (dotNetClass "System.Drawing.Drawing2D.DashStyle").Dash
        pCut = pen (MT_col 150 150 150) 1.0
        pCut.DashStyle = (dotNetClass "System.Drawing.Drawing2D.DashStyle").DashDot
        pText = pen cText 1.3
        pSub = pen cSub 1.0
        pTeal = pen cTeal 1.5
        pGold = pen (MT_col 222 182 100) 1.5
        pLedA = pen (CT_cA 55 255 190 110) 10.0
        pLedB = pen (CT_cA 120 255 205 140) 4.5
        pLedC = pen (MT_col 255 236 205) 1.6
        pLine = pen (MT_col 255 225 180) 2.5
        fT = dotNetObject "System.Drawing.Font" "Segoe UI" 10.5
        fB = dotNetObject "System.Drawing.Font" "Segoe UI" 9.5 (dotNetClass "System.Drawing.FontStyle").Bold
        fNorm = dotNetObject "System.Drawing.Font" "Segoe UI" 9.0
        fS = dotNetObject "System.Drawing.Font" "Segoe UI" 8.0
        fBig = dotNetObject "System.Drawing.Font" "Segoe UI" 15.0 (dotNetClass "System.Drawing.FontStyle").Bold
        for c in #(pb, pbL, pbC, pbS, pbGo, pbMode) do c.BackColor = cBg
        buildCat()

        -- birinchi ochilganda namuna: perimetr qutisi + o'rtada LED nisha
        if CT_Shapes.count == 0 and CT_Lights.count == 0 and CT_Lines.count == 0 do
        (
            fitView()
            append CT_Shapes (CT_Shape kind:2 x:(bbMin.x + 600.0) y:(bbMin.y + 600.0) w:(bbMax.x - bbMin.x - 1200.0) h:(bbMax.y - bbMin.y - 1200.0) lvl:(amax #(0.0, CT_RootLvl - 100.0)) led:true)
            spotsRect bbMin.x bbMin.y bbMax.x bbMax.y 300.0 800.0
            addSpot ((bbMin.x + bbMax.x) / 2.0) ((bbMin.y + bbMax.y) / 2.0) 2
        )
        sel #none 0
        fitView()
        drawMode()
        drawGo()
        redrawAll()
    )
    on CT_Roll close do
    (
        for c in #(pb, pbL, pbC, pbS, pbGo, pbMode) do try (if c.Image != undefined do c.Image.Dispose()) catch ()
    )

    -- yuqori panel
    on edW entered t do (local v = parseLen t; if v != undefined and not CT_RoomFromSpline do setRoomRect (amax #(500.0, v)) (bbMax.y - bbMin.y); redrawAll())
    on edL entered t do (local v = parseLen t; if v != undefined and not CT_RoomFromSpline do setRoomRect (bbMax.x - bbMin.x) (amax #(500.0, v)); redrawAll())
    on edH entered t do (local v = parseLen t; if v != undefined do setSlab v; redrawAll())
    on btnSave pressed do
    (
        local f = getSaveFileName caption:"Potolok sxemasini saqlash" types:"Potolok sxema (*.ptl)|*.ptl"
        if f != undefined do saveLayout f
    )
    on btnImp pressed do cmdImport()
    on btnOpen pressed do
    (
        local f = getOpenFileName caption:"Potolok sxemasini ochish" types:"Potolok sxema (*.ptl)|*.ptl|Hammasi|*.*"
        if f != undefined do loadLayout f
    )
    on pbMode MouseDown s e do
    (
        local ws = #(84, 84, 76, 84, 140)
        local x = 0
        local m = -1
        for i = 1 to 5 do (if m < 0 and e.X < x + ws[i] do m = i - 1; x += ws[i])
        if m >= 0 do setMode m
    )

    -- YARATISH
    on pbGo MouseMove s e do (if not goHover do (goHover = true; drawGo()))
    on pbGo MouseLeave s e do (goHover = false; drawGo())
    on pbGo MouseUp s e do
    (
        if (e.Button.ToString()) == "Left" do
        (
            if CT_RoomPts.count < 3 then messageBox "Xona konturi yo'q." title:"Potolok"
            else CT_createVisible CT_WallCrn chkLights.checked
        )
    )

    -- sathlar ro'yxati
    on pbL MouseEnter s e do (try (pbL.Focus()) catch ())
    on pbL MouseDown s e do
    (
        local h = lvHit e.X e.Y
        local r = h[1]
        if (e.Button.ToString()) == "Right" then
        (
            if r >= 0 do
            (
                if r == 0 then sel #none 0 else sel #shape r
                redrawAll()
                if r == 0 then popUpMenu CT_RoomMenu else popUpMenu CT_ShapeMenu
            )
        )
        else if r == -1 then
        (
            case h[2] of
            (
                #plus: cmdAddLevel()
                #minus: if selKind == #shape do cmdDelete()
            )
        )
        else
        (
            local s = if r > 0 then CT_Shapes[r] else undefined
            case h[2] of
            (
                #eye: (if s != undefined do s.vis = not s.vis; if s != undefined and not s.vis and selKind == #shape and selIdx == r do sel #none 0)
                #thumb: (if s != undefined do (s.kind = if s.kind == 3 and s.pts != undefined then 4 else if s.kind >= 3 then 1 else s.kind + 1); if r == 0 then sel #none 0 else sel #shape r)
                #drop: (if r == 0 then sel #none 0 else sel #shape r; redrawAll(); editDrop r)
                #led: (if s != undefined do (s.led = not s.led; sel #shape r))
                #crn: (if s != undefined then (s.crn = not s.crn; sel #shape r) else (CT_WallCrn = not CT_WallCrn; sel #none 0))
                default: (if r == 0 then sel #none 0 else sel #shape r)
            )
            redrawAll()
        )
    )
    on pbL MouseMove s e do
    (
        local h = lvHit e.X e.Y
        local nh = if h[2] == #drop then #(h[1], #drop) else #(0, #none)
        if nh[1] != lvHover[1] or nh[2] != lvHover[2] do (lvHover = nh; drawLevels())
        pbL.Cursor = if h[2] == #none or h[2] == #row then (dotNetClass "System.Windows.Forms.Cursors").Default else (dotNetClass "System.Windows.Forms.Cursors").Hand
    )
    on pbL MouseLeave s e do (lvHover = #(0, #none); drawLevels())
    on pbL MouseWheel s e do
    (
        local h = lvHit e.X e.Y
        if h[2] == #drop and h[1] >= 0 then
        (
            -- g'ildirak bilan pasayishni o'zgartirish
            local st = if keyboard.shiftPressed then 50.0 else 10.0
            local dv = if e.Delta > 0 then -st else st
            if h[1] == 0 then CT_RootLvl = amax #(0.0, CT_RootLvl + dv)
            else CT_Shapes[h[1]].lvl = amax #(0.0, CT_Shapes[h[1]].lvl + dv)
            drawPlan(); drawSec(); drawLevels()
        )
        else
        (
            lvScroll += if e.Delta > 0 then -1 else 1
            drawLevels()
        )
    )

    -- karniz katalogi
    on pbC MouseEnter s e do (try (pbC.Focus()) catch ())
    on pbC MouseDown s e do
    (
        local n = catHit e.X e.Y
        if n == -1 then (catPage -= 1; if catPage < 1 do catPage = catPages(); drawCat())
        else if n == -2 then (catPage += 1; if catPage > catPages() do catPage = 1; drawCat())
        else if n > 0 do
        (
            local idx = catItems[n]
            -- sahnadagi splayndan profil (o'ng tugma: qaytadan tanlash)
            if idx == -1 and (not (CT_hasCustom()) or (e.Button.ToString()) == "Right") do
            (
                local o = pickObject message:"Karniz kesimi splaynini tanlang (Front: chap = devor, tepa = shift)" filter:shapeFilt
                local r = if isValidNode o then CT_readProfile o else undefined
                if r != undefined then CT_CustomCrn = r
                else if isValidNode o do messageBox "Bu splayndan profil o'qib bo'lmadi." title:"Potolok"
            )
            if idx == -1 and not (CT_hasCustom()) do return ok
            local cs = curShape()
            if cs != undefined then (cs.crnCat = idx; cs.crn = true)
            else (CT_WallCat = idx; CT_WallCrn = true)
            redrawAll()
        )
    )
    on pbC MouseWheel s e do
    (
        catPage += if e.Delta > 0 then -1 else 1
        if catPage < 1 do catPage = catPages()
        if catPage > catPages() do catPage = 1
        drawCat()
    )

    -- razrez: nuqta, chiziq va pog'onani surish
    on pbS MouseDown s e do
    (
        local h = secHit e.X e.Y
        if h != undefined and (e.Button.ToString()) == "Left" do
        (
            local st = [e.X, e.Y]
            case h[1] of
            (
                #pt:
                (
                    local c = CT_Shapes[h[4]]
                    secDrag = #(#pt, st, h[4], h[5], h[6], c.x, c.w, CT_lvlOf h[6])
                )
                #seg: secDrag = #(#seg, st, 0, #none, h[5], 0, 0, CT_lvlOf h[5])
                #edge:
                (
                    local c = CT_Shapes[h[5]]
                    secDrag = #(#edge, st, h[5], h[6], -1, c.x, c.w, 0)
                )
            )
        )
    )
    on pbS MouseMove s e do
    (
        if secDrag == undefined then
        (
            local h = secHit e.X e.Y
            local cur = dotNetClass "System.Windows.Forms.Cursors"
            pbS.Cursor = if h == undefined then cur.Default else case h[1] of (#pt: cur.SizeAll; #seg: cur.SizeNS; default: cur.SizeWE)
        )
        else
        (
            local st = secDrag[2]
            local dx = gridS ((e.X - st.x) / secPX)
            local dz = gridS ((e.Y - st.y) / secZS)
            local typ = secDrag[1]
            if typ == #pt or typ == #edge do
            (
                local c = CT_Shapes[secDrag[3]]
                if secDrag[4] == #l then (local nw = amax #(50.0, secDrag[7] - dx); c.x = secDrag[6] + secDrag[7] - nw; c.w = nw)
                else c.w = amax #(50.0, secDrag[7] + dx)
            )
            if typ == #pt or typ == #seg do
            (
                local nl = amax #(0.0, secDrag[8] + dz)
                if secDrag[5] == 0 then CT_RootLvl = nl else if secDrag[5] > 0 do CT_Shapes[secDrag[5]].lvl = nl
            )
            if (timestamp() - lastDraw) > 30 do (redrawDrag(); lastDraw = timestamp())
        )
    )
    on pbS MouseUp s e do
    (
        if secDrag != undefined do (secDrag = undefined; redrawAll())
    )

    -- reja
    on pb MouseEnter s e do (try (pb.Focus()) catch ())
    on pb MouseWheel s e do
    (
        zoomAt e.X e.Y (if e.Delta > 0 then 1.2 else (1.0 / 1.2))
        drawPlan()
    )
    on pb MouseDown s e do
    (
        local sx = e.X
        local sy = e.Y
        local w = toW sx sy
        dragMode = #none
        try (pb.Focus()) catch ()
        local btn = e.Button.ToString()
        if btn == "Middle" do
        (
            dragMode = #pan
            panA = [sx, sy]
            panO = [viewOX, viewOY]
            return ok
        )
        if sy < hdrH do
        (
            local hh = hitList headHits sx sy
            if hh != undefined and hh[5] == #model do
            (
                if btn == "Right" then
                (
                    if hh[6] == 2 then CT_SpotModel = undefined else CT_ChandModel = undefined
                )
                else
                (
                    local o = pickObject message:(if hh[6] == 2 then "Spot modelini tanlang" else "Lyustra modelini tanlang")
                    if isValidNode o do
                    (
                        -- guruh a'zosi tanlansa, guruhning o'zi olinadi
                        while o.parent != undefined and isGroupMember o do o = o.parent
                        if hh[6] == 2 then CT_SpotModel = o else CT_ChandModel = o
                    )
                )
                drawPlan()
                return ok
            )
            if hh != undefined and btn == "Left" do
            (
                case hh[5] of
                (
                    #kind: (newKind = hh[6]; local cs = curShape(); if cs != undefined do cs.kind = newKind; redrawAll())
                    #fit: (fitView(); drawPlan())
                    #snap: (snapOn = not snapOn; drawPlan())
                    #seg:
                    (
                        local v = CT_askNumber "Aylana joylar silliqligi: 90 gradusga segment" CT_Seg
                        if v != undefined do (CT_Seg = amax #(2, amin #(200, v as integer)); redrawAll())
                    )
                    #zin: (zoomAt (planW / 2.0) ((planH + hdrH) / 2.0) 1.25; drawPlan())
                    #zout: (zoomAt (planW / 2.0) ((planH + hdrH) / 2.0) 0.8; drawPlan())
                    #help: messageBox (helpText()) title:"Potolok v2"
                )
            )
            return ok
        )
        local li = lightAt sx sy
        local ln2 = lineAt sx sy
        if btn == "Right" then
        (
            if li > 0 then (sel #light li; redrawAll(); popUpMenu CT_LightMenu)
            else if ln2[1] > 0 then (sel #line ln2[1]; redrawAll(); popUpMenu CT_LightMenu)
            else
            (
                local hit = CT_shapeAt w
                if hit > 0 then (sel #shape hit; redrawAll(); popUpMenu CT_ShapeMenu)
                else (sel #none 0; redrawAll(); popUpMenu CT_RoomMenu)
            )
        )
        else if (hitList dimHits sx sy) == undefined do
        (
            local addK = keyboard.shiftPressed or keyboard.controlPressed
            local hitS = CT_shapeAt w
            if mode == 0 and addK and (li > 0 or ln2[1] > 0 or hitS > 0) then
            (
                if li > 0 then toggleSel #light li else if ln2[1] > 0 then toggleSel #line ln2[1] else toggleSel #shape hitS
                startMoveSel w
            )
            else if li > 0 and (isSelected #light li) and selSet.count > 1 then startMoveSel w
            else if ln2[1] > 0 and (isSelected #line ln2[1]) and selSet.count > 1 then startMoveSel w
            else if li > 0 then
            (
                sel #light li
                dragMode = #moveLight
                dragA = w
                moveSet = #(#(#light, li, CT_Lights[li].x, CT_Lights[li].y))
            )
            else if ln2[1] > 0 then
            (
                sel #line ln2[1]
                local l = CT_Lines[ln2[1]]
                lineEnd = ln2[2]
                dragMode = #moveLine
                dragA = w
                moveSet = #(#(#line, ln2[1], l.x0, l.y0, l.x1, l.y1))
            )
            else case mode of
            (
                0:
                (
                    local ed = edgeAt sx sy
                    if ed != undefined and selSet.count <= 1 then
                    (
                        sel #shape ed[1]
                        local p = CT_Shapes[selIdx]
                        dragMode = #resize
                        rzL = ed[2]; rzR = ed[3]; rzB = ed[4]; rzT = ed[5]
                        dragA = w
                        origRect = #(p.x, p.y, p.w, p.h)
                    )
                    else if hitS > 0 then
                    (
                        if not (isSelected #shape hitS) do sel #shape hitS
                        startMoveSel w
                    )
                    else
                    (
                        sel #none 0
                        dragMode = #marquee
                        dragA = w
                        dragB = w
                    )
                )
                2: (local p = snapPt w 0; if addSpot p.x p.y 1 do (sel #light CT_Lights.count; dragMode = #moveLight; dragA = w; moveSet = #(#(#light, CT_Lights.count, p.x, p.y))))
                3: (local p = snapPt w 0; if addSpot p.x p.y 2 do (sel #light CT_Lights.count; dragMode = #moveLight; dragA = w; moveSet = #(#(#light, CT_Lights.count, p.x, p.y))))
                4: (sel #none 0; dragMode = #drawLine; dragA = snapPt w 0; dragB = dragA)
                default:
                (
                    local ed = edgeAt sx sy
                    if ed != undefined then
                    (
                        sel #shape ed[1]
                        local p = CT_Shapes[selIdx]
                        dragMode = #resize
                        rzL = ed[2]; rzR = ed[3]; rzB = ed[4]; rzT = ed[5]
                        dragA = w
                        origRect = #(p.x, p.y, p.w, p.h)
                    )
                    else
                    (
                        local hit = CT_shapeAt w
                        if hit > 0 then
                        (
                            local ctrl = keyboard.controlPressed
                            if ctrl do
                            (
                                append CT_Shapes (copy CT_Shapes[hit])
                                hit = CT_Shapes.count
                            )
                            sel #shape hit
                            dragMode = #move
                            dragA = w
                            local h = CT_Shapes[hit]
                            moveSet = #(#(#shape, hit, h.x, h.y))
                            if not ctrl do
                            (
                                for j = 1 to CT_Shapes.count where j != hit and (CT_inside CT_Shapes[j] h) and (CT_Shapes[j].w * CT_Shapes[j].h) < (h.w * h.h) do
                                    append moveSet #(#shape, j, CT_Shapes[j].x, CT_Shapes[j].y)
                                for j = 1 to CT_Lights.count do
                                (
                                    local L = CT_Lights[j]
                                    if L.x >= h.x and L.x <= h.x + h.w and L.y >= h.y and L.y <= h.y + h.h do append moveSet #(#light, j, L.x, L.y)
                                )
                                for j = 1 to CT_Lines.count do
                                (
                                    local l = CT_Lines[j]
                                    if l.x0 >= h.x and l.x0 <= h.x + h.w and l.y0 >= h.y and l.y0 <= h.y + h.h and l.x1 >= h.x and l.x1 <= h.x + h.w and l.y1 >= h.y and l.y1 <= h.y + h.h do
                                        append moveSet #(#line, j, l.x0, l.y0, l.x1, l.y1)
                                )
                            )
                        )
                        else
                        (
                            sel #none 0
                            dragMode = #draw
                            dragA = [snapEdge w.x (candX #()) true, snapEdge w.y (candY #()) false]
                            dragB = dragA
                        )
                    )
                )
            )
            redrawAll()
        )
    )

    on pb MouseMove s e do
    (
        local sx = e.X
        local sy = e.Y
        local w = toW sx sy
        local cur = dotNetClass "System.Windows.Forms.Cursors"
        if dragMode == #none then
        (
            local ln2 = lineAt sx sy
            pb.Cursor = if sy < hdrH then (if (hitList headHits sx sy) != undefined then cur.Hand else cur.Default)
                else if (hitList dimHits sx sy) != undefined then cur.Hand
                else if (lightAt sx sy) > 0 then cur.SizeAll
                else if ln2[1] > 0 then (if ln2[2] > 0 then cur.Cross else cur.SizeAll)
                else if mode == 1 then
                (
                    local ed = edgeAt sx sy
                    if ed != undefined then
                    (
                        if (ed[2] or ed[3]) and (ed[4] or ed[5]) then
                            (if (ed[2] and ed[4]) or (ed[3] and ed[5]) then cur.SizeNESW else cur.SizeNWSE)
                        else if ed[2] or ed[3] then cur.SizeWE else cur.SizeNS
                    )
                    else if (CT_shapeAt w) > 0 then cur.SizeAll
                    else cur.Cross
                )
                else cur.Cross
        )
        else
        (
            -- yo'naltiruvchilarni yangilash; ko'chayotgan chiroqlar o'ziga yopishmasin
            guideX = #()
            guideY = #()
            local moving = dragMode == #move or dragMode == #moveLight or dragMode == #moveLine
            skipL = if moving then (for m in moveSet where m[1] == #light collect m[2]) else #()
            skipN = if moving then (for m in moveSet where m[1] == #line collect m[2]) else #()
            case dragMode of
            (
                #pan:
                (
                    viewOX = panO.x + sx - panA.x
                    viewOY = panO.y + sy - panA.y
                )
                #marquee: dragB = w
                #move:
                (
                    local dx = gridS (w.x - dragA.x)
                    local dy = gridS (w.y - dragA.y)
                    if moveSet[1][1] == #shape do
                    (
                        local h = CT_Shapes[moveSet[1][2]]
                        local skip = for m in moveSet where m[1] == #shape collect m[2]
                        local pbx = parentBox moveSet[1][2]
                        local nx = snapMove (moveSet[1][3] + w.x - dragA.x) h.w (candX skip) true
                        local ny = snapMove (moveSet[1][4] + w.y - dragA.y) h.h (candY skip) false
                        dx = nx - moveSet[1][3]
                        dy = ny - moveSet[1][4]
                    )
                    if moveSet[1][1] == #light do
                    (
                        local sp = snapPt [moveSet[1][3] + w.x - dragA.x, moveSet[1][4] + w.y - dragA.y] 0
                        dx = sp.x - moveSet[1][3]
                        dy = sp.y - moveSet[1][4]
                    )
                    for m in moveSet do
                        case m[1] of
                        (
                            #shape: (CT_Shapes[m[2]].x = m[3] + dx; CT_Shapes[m[2]].y = m[4] + dy)
                            #light: (CT_Lights[m[2]].x = m[3] + dx; CT_Lights[m[2]].y = m[4] + dy)
                            #line:  (local l = CT_Lines[m[2]]; l.x0 = m[3] + dx; l.y0 = m[4] + dy; l.x1 = m[5] + dx; l.y1 = m[6] + dy)
                        )
                )
                #moveLight:
                (
                    local m = moveSet[1]
                    local p = snapPt [m[3] + w.x - dragA.x, m[4] + w.y - dragA.y] m[2]
                    CT_Lights[m[2]].x = p.x
                    CT_Lights[m[2]].y = p.y
                )
                #moveLine:
                (
                    local m = moveSet[1]
                    local l = CT_Lines[m[2]]
                    local p = snapPt w 0
                    case lineEnd of
                    (
                        1: (if not keyboard.shiftPressed do (if abs (p.x - m[5]) > abs (p.y - m[6]) then p.y = m[6] else p.x = m[5]); l.x0 = p.x; l.y0 = p.y)
                        2: (if not keyboard.shiftPressed do (if abs (p.x - m[3]) > abs (p.y - m[4]) then p.y = m[4] else p.x = m[3]); l.x1 = p.x; l.y1 = p.y)
                        default:
                        (
                            local dx = gridS (w.x - dragA.x)
                            local dy = gridS (w.y - dragA.y)
                            l.x0 = m[3] + dx; l.y0 = m[4] + dy; l.x1 = m[5] + dx; l.y1 = m[6] + dy
                        )
                    )
                )
                #resize:
                (
                    local p = CT_Shapes[selIdx]
                    local dx = w.x - dragA.x
                    local dy = w.y - dragA.y
                    local x0 = origRect[1]
                    local x1 = origRect[1] + origRect[3]
                    local y0 = origRect[2]
                    local y1 = origRect[2] + origRect[4]
                    if rzL do x0 = amin #((snapEdge (x0 + dx) (candX #(selIdx)) true), x1 - 50.0)
                    if rzR do x1 = amax #((snapEdge (x1 + dx) (candX #(selIdx)) true), x0 + 50.0)
                    if rzB do y0 = amin #((snapEdge (y0 + dy) (candY #(selIdx)) false), y1 - 50.0)
                    if rzT do y1 = amax #((snapEdge (y1 + dy) (candY #(selIdx)) false), y0 + 50.0)
                    p.x = x0; p.w = x1 - x0; p.y = y0; p.h = y1 - y0
                )
                #draw: dragB = [snapEdge w.x (candX #()) true, snapEdge w.y (candY #()) false]
                #drawLine:
                (
                    local p = snapPt w 0
                    if not keyboard.shiftPressed do (if abs (p.x - dragA.x) > abs (p.y - dragA.y) then p.y = dragA.y else p.x = dragA.x)
                    dragB = p
                )
            )
            if (timestamp() - lastDraw) > 30 do
            (
                if dragMode == #pan then drawPlan() else redrawDrag()
                lastDraw = timestamp()
            )
        )
    )

    on pb MouseUp s e do
    (
        if dragMode == #marquee do marqueeSelect dragA dragB (keyboard.shiftPressed or keyboard.controlPressed)
        if dragMode == #draw do
        (
            local x0 = amin #(dragA.x, dragB.x)
            local y0 = amin #(dragA.y, dragB.y)
            local w = abs (dragB.x - dragA.x)
            local h = abs (dragB.y - dragA.y)
            if w >= 100 and h >= 100 do
            (
                local ns = CT_Shape kind:newKind x:x0 y:y0 w:w h:h
                append CT_Shapes ns
                local lv = newLevelFor (CT_parentOf CT_Shapes.count)
                ns.lvl = lv[1]
                ns.led = lv[2]
                sel #shape CT_Shapes.count
                lvScroll = CT_Shapes.count
            )
        )
        if dragMode == #drawLine do
        (
            if (MT_d2 dragA dragB) >= 100 do
            (
                append CT_Lines (CT_Line x0:dragA.x y0:dragA.y x1:dragB.x y1:dragB.y)
                sel #line CT_Lines.count
            )
        )
        guideX = #()
        guideY = #()
        local wasPan = dragMode == #pan
        dragMode = #none
        if wasPan then drawPlan() else redrawAll()
    )

    on pb KeyDown s e do
    (
        local kc = e.KeyCode.ToString()
        if kc == "Delete" then cmdDelete()
        else if kc == "Escape" do (sel #none 0; redrawAll())
    )
    on pb MouseDoubleClick s e do
    (
        local d = hitList dimHits e.X e.Y
        if d != undefined and e.Y >= hdrH do
        (
            dragMode = #none
            editDim d
        )
    )
)

rcmenu CT_ShapeMenu
(
    menuItem miLed "LED yorug'lik (yoqish / o'chirish)"
    menuItem miCrn "Karniz (yoqish / o'chirish)"
    subMenu "Sath"
    (
        menuItem miUp50 "50 mm yuqoriga"
        menuItem miUp100 "100 mm yuqoriga"
        menuItem miDn50 "50 mm pastga"
        menuItem miDn100 "100 mm pastga"
        menuItem miLvl "Aniq qiymat..."
    )
    subMenu "Shakl"
    (
        menuItem miK1 "To'rtburchak"
        menuItem miK2 "Yumaloq burchak"
        menuItem miK3 "Oval"
    )
    separator sp1
    menuItem miSpE "Spotlar chet bo'ylab"
    menuItem miSp2 "Spotlar to'r 2 x 2"
    menuItem miSp3 "Spotlar to'r 3 x 3"
    menuItem miCh "O'rtasiga lyustra"
    separator sp2
    menuItem miCenter "O'rtaga joylash"
    menuItem miDup "Nusxa"
    menuItem miDel "O'chirish"

    on miLed picked do CT_Roll.cmdLed()
    on miCrn picked do CT_Roll.cmdCrn()
    on miUp50 picked do CT_Roll.cmdLevel 50.0
    on miUp100 picked do CT_Roll.cmdLevel 100.0
    on miDn50 picked do CT_Roll.cmdLevel (-50.0)
    on miDn100 picked do CT_Roll.cmdLevel (-100.0)
    on miLvl picked do CT_Roll.cmdLevelExact()
    on miK1 picked do CT_Roll.cmdKind 1
    on miK2 picked do CT_Roll.cmdKind 2
    on miK3 picked do CT_Roll.cmdKind 3
    on miSpE picked do CT_Roll.cmdSpotsEdge()
    on miSp2 picked do CT_Roll.cmdSpotsGrid 2
    on miSp3 picked do CT_Roll.cmdSpotsGrid 3
    on miCh picked do CT_Roll.cmdChand()
    on miCenter picked do CT_Roll.cmdCenter()
    on miDup picked do CT_Roll.cmdDup()
    on miDel picked do CT_Roll.cmdDelete()
)

rcmenu CT_RoomMenu
(
    menuItem miRoot "Asosiy sath: plitadan pastga..."
    menuItem miCrn "Devor karnizi (yoqish / o'chirish)"
    menuItem miSpl "Xona shaklini sahnadan olish (splayn)..."
    menuItem miImp "Butun potolokni sahnadan olish (Archuz)..."
    separator sp1
    menuItem miAdd "Yangi sath qo'shish"
    menuItem miSpE "Spotlar chet bo'ylab (butun xona)"
    menuItem miCh "O'rtasiga lyustra"
    menuItem miDelSp "Hamma spotlarni o'chirish"
    separator sp2
    menuItem miClear "Hammasini o'chirish"
    on miRoot picked do CT_Roll.editDrop 0
    on miCrn picked do CT_Roll.cmdCrn()
    on miSpl picked do CT_Roll.cmdRoomSpline()
    on miImp picked do CT_Roll.cmdImport()
    on miAdd picked do CT_Roll.cmdAddLevel()
    on miSpE picked do CT_Roll.cmdSpotsEdge()
    on miCh picked do CT_Roll.cmdChand()
    on miDelSp picked do CT_Roll.cmdDelSpots()
    on miClear picked do CT_Roll.cmdClear()
)

rcmenu CT_LightMenu
(
    menuItem miDel "O'chirish"
    menuItem miDelSp "Hamma spotlarni o'chirish"
    on miDel picked do CT_Roll.cmdDelete()
    on miDelSp picked do CT_Roll.cmdDelSpots()
)

createDialog CT_Roll

-- Asboblar paneliga qo'shish uchun macroScript (Customize > Customize User Interface > "Musobek Tools")
(
    local src = getSourceFileName()
    if src != undefined do
        try (execute ("macroScript CeilingTool category:\"Musobek Tools\" buttonText:\"Potolok\" tooltip:\"Potolok (shift) yasovchi\" ( fileIn @\"" + src + "\" )")) catch ()
)
