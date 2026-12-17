/*
================================================================================
 ChizmaRender v1.0  —  Corona Renderer 12 uchun "ishchi chizma" uslubidagi render
================================================================================
 Nima qiladi:
   Bitta tugma bilan sahnani chizma (elevatsiya / razvertka) ko'rinishida
   render qiladi: qora konturlar + oq yoki yassi rangli to'ldirish.
   Ish tugagach sahnadagi materiallar, chiroqlar va Corona sozlamalari
   avvalgi holatiga qaytariladi.

 Qanday ishlaydi (ichki):
   1) ID pass      - har bir obyekt (va material ID) o'z rangida, yorug'liksiz
   2) Normal pass  - yuzalarning yo'nalishi rangda (qirralarni topish uchun)
   3) Chuqurlik    - kameragacha masofa (oldinma-ketin turgan yuzalar uchun)
   4) To'ldirish   - tanlangan rejimdagi asosiy render
   So'ng .NET (C#) yordamida chegaralar topiladi, chiziq qalinlashtiriladi
   va natija PNG qilib saqlanadi.

 Talablar: 3ds Max 2020+ (2023+ tavsiya), Corona Renderer 12, joriy renderer = Corona.
 Ishga tushirish: Scripting > Run Script... > ChizmaRender.ms
================================================================================
*/

global ChizmaRender_EdgeObj
global ChizmaRender_Rollout
global ChizmaRender_CS = @"using System;
using System.Drawing;
using System.Drawing.Imaging;
using System.Runtime.InteropServices;

namespace ChizmaRender
{
    public class Edge
    {
        public string LastError = string.Empty;

        static int[] Load(string path, out int w, out int h)
        {
            using (Bitmap src = new Bitmap(path))
            {
                w = src.Width; h = src.Height;
                using (Bitmap bmp = new Bitmap(w, h, PixelFormat.Format32bppArgb))
                {
                    using (Graphics g = Graphics.FromImage(bmp))
                    {
                        g.Clear(Color.White);
                        g.DrawImage(src, new Rectangle(0, 0, w, h));
                    }
                    BitmapData bd = bmp.LockBits(new Rectangle(0, 0, w, h), ImageLockMode.ReadOnly, PixelFormat.Format32bppArgb);
                    int[] px = new int[w * h];
                    Marshal.Copy(bd.Scan0, px, 0, w * h);
                    bmp.UnlockBits(bd);
                    return px;
                }
            }
        }

        static void Save(int[] px, int w, int h, string path)
        {
            using (Bitmap b = new Bitmap(w, h, PixelFormat.Format32bppArgb))
            {
                BitmapData bd = b.LockBits(new Rectangle(0, 0, w, h), ImageLockMode.WriteOnly, PixelFormat.Format32bppArgb);
                Marshal.Copy(px, 0, bd.Scan0, w * h);
                b.UnlockBits(bd);
                b.Save(path, ImageFormat.Png);
            }
        }

        static int R(int c) { return (c >> 16) & 255; }
        static int G(int c) { return (c >> 8) & 255; }
        static int B(int c) { return c & 255; }

        static int DiffMax(int a, int b)
        {
            int d = Math.Abs(R(a) - R(b));
            int t = Math.Abs(G(a) - G(b)); if (t > d) d = t;
            t = Math.Abs(B(a) - B(b)); if (t > d) d = t;
            return d;
        }

        static int DiffSum(int a, int b)
        {
            return Math.Abs(R(a) - R(b)) + Math.Abs(G(a) - G(b)) + Math.Abs(B(a) - B(b));
        }

        static int[] Resample(int[] src, int sw, int sh, int w, int h)
        {
            if (sw == w && sh == h) return src;
            int[] o = new int[w * h];
            for (int y = 0; y < h; y++)
            {
                int sy = Math.Min(sh - 1, (int)((long)y * sh / h));
                for (int x = 0; x < w; x++)
                {
                    int sx = Math.Min(sw - 1, (int)((long)x * sw / w));
                    o[y * w + x] = src[sy * sw + sx];
                }
            }
            return o;
        }

        // idPath / nrmPath / depPath: aux passes rendered at (w*scale, h*scale). Empty string = skip.
        // fillPath: fill image (any size, resampled to w x h). Empty string = white paper.
        public bool Run(string idPath, string nrmPath, string depPath, string fillPath,
                        string outPath, string linesPath,
                        int w, int h, int scale, float lineWidth,
                        int idTol, int nrmTol, int depTol,
                        int lr, int lg, int lb, float wash, bool gray)
        {
            LastError = string.Empty;
            try
            {
                if (scale < 1) scale = 1;
                int W = w * scale, H = h * scale;
                int[] id = null, nr = null, dp = null;
                int tw, th;
                if (idPath.Length > 0) { id = Load(idPath, out tw, out th); id = Resample(id, tw, th, W, H); }
                if (nrmPath.Length > 0) { nr = Load(nrmPath, out tw, out th); nr = Resample(nr, tw, th, W, H); }
                if (depPath.Length > 0) { dp = Load(depPath, out tw, out th); dp = Resample(dp, tw, th, W, H); }

                // 1) edge detection at aux resolution
                bool[] E = new bool[W * H];
                for (int y = 0; y < H; y++)
                {
                    for (int x = 0; x < W; x++)
                    {
                        int i = y * W + x;
                        bool e = false;
                        if (id != null)
                        {
                            if (x + 1 < W && DiffMax(id[i], id[i + 1]) > idTol) e = true;
                            else if (y + 1 < H && DiffMax(id[i], id[i + W]) > idTol) e = true;
                        }
                        if (!e && nr != null)
                        {
                            if (x + 1 < W && DiffSum(nr[i], nr[i + 1]) * 3 > nrmTol) e = true;
                            else if (y + 1 < H && DiffSum(nr[i], nr[i + W]) * 3 > nrmTol) e = true;
                        }
                        if (!e && dp != null)
                        {
                            // second derivative: finds depth jumps, ignores smooth slopes (floors, ceilings)
                            if (x > 0 && x + 1 < W && Math.Abs(R(dp[i - 1]) - 2 * R(dp[i]) + R(dp[i + 1])) > depTol) e = true;
                            else if (y > 0 && y + 1 < H && Math.Abs(R(dp[i - W]) - 2 * R(dp[i]) + R(dp[i + W])) > depTol) e = true;
                        }
                        E[i] = e;
                    }
                }

                // 2) thicken lines (dilate)
                float rr = Math.Max(0f, (lineWidth * scale - 1f) / 2f);
                int ri = (int)Math.Ceiling(rr);
                int maxK = (2 * ri + 1) * (2 * ri + 1);
                int[] kx = new int[maxK]; int[] ky = new int[maxK]; int kn = 0;
                for (int dy = -ri; dy <= ri; dy++)
                    for (int dx = -ri; dx <= ri; dx++)
                        if (dx * dx + dy * dy <= rr * rr + 0.3f) { kx[kn] = dx; ky[kn] = dy; kn++; }
                if (kn == 0) { kx[0] = 0; ky[0] = 0; kn = 1; }

                bool[] D = new bool[W * H];
                for (int y = 0; y < H; y++)
                {
                    for (int x = 0; x < W; x++)
                    {
                        if (!E[y * W + x]) continue;
                        for (int k = 0; k < kn; k++)
                        {
                            int xx = x + kx[k], yy = y + ky[k];
                            if (xx < 0 || yy < 0 || xx >= W || yy >= H) continue;
                            D[yy * W + xx] = true;
                        }
                    }
                }

                // 3) downsample to output size (anti-aliased lines)
                float[] A = new float[w * h];
                float inv = 1f / (scale * scale);
                for (int y = 0; y < h; y++)
                {
                    for (int x = 0; x < w; x++)
                    {
                        int c = 0;
                        for (int sy = 0; sy < scale; sy++)
                        {
                            int row = (y * scale + sy) * W + x * scale;
                            for (int sx = 0; sx < scale; sx++) if (D[row + sx]) c++;
                        }
                        A[y * w + x] = c * inv;
                    }
                }

                // 4) fill + composite
                int[] fill = null;
                if (fillPath.Length > 0) { fill = Load(fillPath, out tw, out th); fill = Resample(fill, tw, th, w, h); }

                int[] o = new int[w * h];
                int[] ln = new int[w * h];
                int opaque = unchecked((int)0xFF000000);
                for (int i = 0; i < w * h; i++)
                {
                    int r = 255, g = 255, b = 255;
                    if (fill != null) { r = R(fill[i]); g = G(fill[i]); b = B(fill[i]); }
                    if (gray) { int l = (r * 299 + g * 587 + b * 114) / 1000; r = l; g = l; b = l; }
                    if (wash > 0f)
                    {
                        r = (int)(r + (255 - r) * wash);
                        g = (int)(g + (255 - g) * wash);
                        b = (int)(b + (255 - b) * wash);
                    }
                    float a = A[i];
                    r = (int)(r * (1f - a) + lr * a + 0.5f);
                    g = (int)(g * (1f - a) + lg * a + 0.5f);
                    b = (int)(b * (1f - a) + lb * a + 0.5f);
                    if (r > 255) r = 255; if (g > 255) g = 255; if (b > 255) b = 255;
                    o[i] = opaque | (r << 16) | (g << 8) | b;
                    int al = (int)(a * 255f + 0.5f);
                    ln[i] = (al << 24) | (lr << 16) | (lg << 8) | lb;
                }
                Save(o, w, h, outPath);
                if (linesPath.Length > 0) Save(ln, w, h, linesPath);
                return true;
            }
            catch (Exception ex)
            {
                LastError = ex.ToString();
                return false;
            }
        }
    }
}
"

struct ChizmaRenderCore
(
    statusCtrl = undefined,
    srcMats = #(), dstMats = #(),
    settingNames = #(#progressive_passLimit, #progressive_timeLimit, #adaptivity_targetError,
                     #denoise_filterType, #mtlOverride_enabled, #overrideMtl_enabled),


    fn status txt =
    (
        if statusCtrl != undefined do try (statusCtrl.text = txt) catch ()
        format "[ChizmaRender] %\n" txt
        windows.processPostedMessages()
    ),

    -- ---------------------------------------------------------------- C# --
    fn getEdgeObj =
    (
        if ChizmaRender_EdgeObj != undefined do return ChizmaRender_EdgeObj
        local provider = dotNetObject "Microsoft.CSharp.CSharpCodeProvider"
        local cp = dotNetObject "System.CodeDom.Compiler.CompilerParameters"
        cp.ReferencedAssemblies.Add "System.dll"
        cp.ReferencedAssemblies.Add "System.Drawing.dll"
        cp.GenerateInMemory = true
        cp.CompilerOptions = "/optimize"
        local res = provider.CompileAssemblyFromSource cp #(ChizmaRender_CS)
        if res.Errors.HasErrors then
        (
            local msg = "C# kodini kompilyatsiya qilib bo'lmadi:\n"
            for i = 0 to res.Errors.Count - 1 do msg += (res.Errors.Item[i].ToString()) + "\n"
            messageBox msg title:"ChizmaRender"
            return undefined
        )
        ChizmaRender_EdgeObj = res.CompiledAssembly.CreateInstance "ChizmaRender.Edge"
        ChizmaRender_EdgeObj
    ),

    -- ------------------------------------------------------- Corona props --
    fn setRP r p v = (if isProperty r p do try (setProperty r p v) catch ()),
    fn getRP r p = (if isProperty r p then (try (getProperty r p) catch (undefined)) else undefined),

    fn saveSettings r = (for p in settingNames collect (getRP r p)),

    fn restoreSettings r vals =
    (
        for i = 1 to settingNames.count where vals[i] != undefined do setRP r settingNames[i] vals[i]
    ),

    fn setPassSettings r passes denoise:false =
    (
        setRP r #progressive_passLimit passes
        setRP r #progressive_timeLimit 0
        setRP r #adaptivity_targetError 0.0
        if not denoise do setRP r #denoise_filterType 0
        setRP r #mtlOverride_enabled false
        setRP r #overrideMtl_enabled false
    ),

    -- ---------------------------------------------------------- materials --
    fn makeFlat col tex =
    (
        local m = CoronaLightMtl()
        try (m.color = col) catch ()
        try (m.intensity = 1.0) catch ()
        try (m.emitLight = false) catch ()
        if tex != undefined do
        (
            local slot = #texmap
            if not (isProperty m slot) do
            (
                slot = undefined
                for p in (getPropNames m) while slot == undefined do
                (
                    local s = toLower (p as string)
                    if (matchPattern s pattern:"*texmap*") and not (matchPattern s pattern:"*opacity*") and not (matchPattern s pattern:"*on") do slot = p
                )
            )
            if slot != undefined do try (setProperty m slot tex) catch ()
            try (m.texmapOn = true) catch ()
        )
        m
    ),

    -- original material -> #(diffuseColor, diffuseTexmap)
    fn getDiffuse m =
    (
        local col = color 200 200 200
        local tex = undefined
        local pairs = #(#(#baseColor, #baseTexmap),            -- CoronaPhysicalMtl
                        #(#colorDiffuse, #texmapDiffuse),      -- CoronaMtl (legacy)
                        #(#base_color, #base_color_map),       -- Physical Material
                        #(#diffuse, #texmap_diffuse),          -- VRayMtl
                        #(#diffuse, #diffuseMap),              -- Standard
                        #(#color, #texmap))                    -- CoronaLightMtl
        local found = false
        for p in pairs while not found do
        (
            if isProperty m p[1] do
            (
                local c = try (getProperty m p[1]) catch (undefined)
                if classof c == Color do col = c
                if isProperty m p[2] do
                (
                    tex = try (getProperty m p[2]) catch (undefined)
                    local onName = ((p[2] as string) + "On") as name
                    if isProperty m onName and (try (getProperty m onName) catch (true)) == false do tex = undefined
                )
                found = true
            )
        )
        #(col, tex)
    ),

    fn convertFlat m =
    (
        if m == undefined do return makeFlat (color 200 200 200) undefined
        local k = findItem srcMats m
        if k > 0 do return dstMats[k]
        local res = undefined
        if classof m == Multimaterial then
        (
            res = Multimaterial numsubs:m.numsubs
            res.materialIDList = deepCopy m.materialIDList
            for i = 1 to m.numsubs do res.materialList[i] = convertFlat m.materialList[i]
        )
        else
        (
            -- wrapper materials: use their base material
            for p in #(#baseMtl, #originalMaterial, #map1, #giMtl) while res == undefined do
            (
                if isProperty m p do
                (
                    local s = try (getProperty m p) catch (undefined)
                    if s != undefined and superclassof s == Material do res = convertFlat s
                )
            )
            if res == undefined do
            (
                local d = getDiffuse m
                res = makeFlat d[1] d[2]
            )
        )
        append srcMats m
        append dstMats res
        res
    ),

    fn randCol = (color (random 15 200) (random 15 200) (random 15 200)),

    fn makeIdMtl origM =
    (
        if classof origM == Multimaterial then
        (
            local mm = Multimaterial numsubs:origM.numsubs
            mm.materialIDList = deepCopy origM.materialIDList
            for i = 1 to origM.numsubs do mm.materialList[i] = makeFlat (randCol()) undefined
            mm
        )
        else makeFlat (randCol()) undefined
    ),

    fn makeNormalMtl =
    (
        -- world X/Y/Z facing ratios -> R/G/B
        fn fo dir col = (local f = Falloff(); f.type = 0; f.direction = dir; f.color1 = col; f.color2 = black; f)
        local mx1 = Mix()
        mx1.map1 = fo 5 red
        mx1.map2 = fo 6 green
        mx1.mixAmount = 50.0
        local mx2 = Mix()
        mx2.map1 = mx1
        mx2.map2 = fo 7 blue
        mx2.mixAmount = 33.333
        makeFlat white mx2
    ),

    fn makeDepthMtl farDist =
    (
        local f = Falloff()
        f.type = 4
        f.nearDistance = 0.0
        f.farDistance = farDist
        f.color1 = white
        f.color2 = black
        makeFlat white f
    ),

    fn makeClayMtl =
    (
        try (CoronaPhysicalMtl baseColor:(color 235 235 235))
        catch (CoronaMtl colorDiffuse:(color 235 235 235))
    ),

    fn isGlass m =
    (
        if m == undefined do return false
        local v = getRP m #refractionAmount          -- CoronaPhysicalMtl
        if v != undefined and v > 0.01 do return true
        v = getRP m #levelRefract                    -- CoronaMtl
        if v != undefined and v > 0.01 do return true
        false
    ),

    -- ------------------------------------------------------------- render --
    fn doRender w h cam outFile =
    (
        local b = if cam != undefined then
            render camera:cam outputSize:[w, h] vfb:false progressBar:true
        else
            render outputSize:[w, h] vfb:false progressBar:true
        if b == undefined do return false
        b.filename = outFile
        save b
        close b
        true
    ),

    fn timeStamp =
    (
        ((dotNetClass "System.DateTime").Now).ToString "yyyyMMdd_HHmmss"
    ),

    -- ---------------------------------------------------------------- main --
    -- fillMode: 1 faqat chiziq, 2 yassi rang, 3 oq maket + yorug'lik, 4 asl render
    fn run fillMode:2 wash:0.3 gray:false lineWidth:1.5 lineCol:black sens:60 \
           useId:true useCrease:true useDepth:true ss:2 fillPasses:30 outDir:"" saveLines:true =
    (
        local r = renderers.current
        if not (matchPattern ((classof r) as string) pattern:"*corona*") do
        (
            messageBox "Joriy renderer Corona emas.\nRender Setup > Renderer: Corona ni tanlang." title:"ChizmaRender"
            return false
        )
        local edge = getEdgeObj()
        if edge == undefined do return false

        local W = renderWidth
        local H = renderHeight
        local cam = getActiveCamera()
        local tmp = (getDir #temp) + "\\ChizmaRender\\"
        makeDir tmp all:true
        if outDir == "" or not (doesFileExist outDir) do outDir = getDir #renderoutput
        local base = getFilenameFile maxFileName
        if base == "" do base = "Chizma"
        local stamp = timeStamp()
        local outFile = outDir + "\\" + base + "_chizma_" + stamp + ".png"
        local linesFile = if saveLines then (outDir + "\\" + base + "_chiziqlar_" + stamp + ".png") else ""

        local idFile = tmp + "id.bmp"
        local nrmFile = tmp + "nrm.bmp"
        local depFile = tmp + "dep.bmp"
        local fillFile = tmp + "fill.bmp"
        for f in #(idFile, nrmFile, depFile, fillFile) where doesFileExist f do deleteFile f

        -- remember scene state
        status "Sahna xotiraga olinmoqda (Hold)..."
        holdMaxFile()
        local geo = for o in geometry where classof o != TargetObject collect o
        local origMats = for o in geo collect o.material
        local lts = for l in lights where isProperty l #on collect l
        local ltOn = for l in lts collect (try (l.on) catch (true))
        local saved = saveSettings r
        srcMats = #(); dstMats = #()

        local ok = true
        local errMsg = ""
        try
        (
            with undo off
            (
                local auxW = W * ss
                local auxH = H * ss
                setPassSettings r 3
                for l in lts do try (l.on = false) catch ()

                -- 1) ID pass
                if useId do
                (
                    status "1/4  Obyektlar (ID) pass..."
                    seed 7777
                    for o in geo do try (o.material = makeIdMtl o.material) catch ()
                    if not (doRender auxW auxH cam idFile) do throw "ID render bekor qilindi"
                    for i = 1 to geo.count do try (geo[i].material = origMats[i]) catch ()
                )

                -- 2) Normal pass
                if useCrease do
                (
                    status "2/4  Qirralar (normal) pass..."
                    local nm = makeNormalMtl()
                    for o in geo do try (o.material = nm) catch ()
                    if not (doRender auxW auxH cam nrmFile) do throw "Normal render bekor qilindi"
                )

                -- 3) Depth pass
                if useDepth do
                (
                    status "3/4  Chuqurlik pass..."
                    local camPos = if cam != undefined then cam.pos else (inverse (getViewTM())).row4
                    local bbMin = [1e9, 1e9, 1e9]
                    local bbMax = [-1e9, -1e9, -1e9]
                    for o in geo do
                    (
                        local bb = nodeGetBoundingBox o (matrix3 1)
                        bbMin = [amin bbMin.x bb[1].x, amin bbMin.y bb[1].y, amin bbMin.z bb[1].z]
                        bbMax = [amax bbMax.x bb[2].x, amax bbMax.y bb[2].y, amax bbMax.z bb[2].z]
                    )
                    local farD = 1.0
                    for cx in #(bbMin.x, bbMax.x) do for cy in #(bbMin.y, bbMax.y) do for cz in #(bbMin.z, bbMax.z) do
                        farD = amax farD (distance camPos [cx, cy, cz])
                    local dm = makeDepthMtl (farD * 1.05)
                    for o in geo do try (o.material = dm) catch ()
                    if not (doRender auxW auxH cam depFile) do throw "Chuqurlik render bekor qilindi"
                )

                -- 4) Fill pass
                for i = 1 to geo.count do try (geo[i].material = origMats[i]) catch ()
                case fillMode of
                (
                    2: (
                        status "4/4  Yassi rang pass..."
                        setPassSettings r (amax 4 (fillPasses / 4))
                        for i = 1 to geo.count do try (geo[i].material = convertFlat origMats[i]) catch ()
                        if not (doRender W H cam fillFile) do throw "Rang render bekor qilindi"
                       )
                    3: (
                        status "4/4  Oq maket render..."
                        for i = 1 to lts.count do try (lts[i].on = ltOn[i]) catch ()
                        restoreSettings r saved
                        setPassSettings r fillPasses denoise:true
                        local clay = makeClayMtl()
                        for i = 1 to geo.count where not (isGlass origMats[i]) do try (geo[i].material = clay) catch ()
                        if not (doRender W H cam fillFile) do throw "Maket render bekor qilindi"
                       )
                    4: (
                        status "4/4  Asl render..."
                        for i = 1 to lts.count do try (lts[i].on = ltOn[i]) catch ()
                        restoreSettings r saved
                        setPassSettings r fillPasses denoise:true
                        if not (doRender W H cam fillFile) do throw "Render bekor qilindi"
                       )
                    default: ()
                )
            )
        )
        catch
        (
            ok = false
            errMsg = getCurrentException()
        )

        -- restore scene
        for i = 1 to geo.count do try (geo[i].material = origMats[i]) catch ()
        for i = 1 to lts.count do try (lts[i].on = ltOn[i]) catch ()
        restoreSettings r saved
        srcMats = #(); dstMats = #()

        if not ok do
        (
            status "To'xtatildi."
            messageBox ("Render to'xtatildi:\n" + errMsg + "\n\nSahna avvalgi holatiga qaytarildi.\n(Kerak bo'lsa: Edit > Fetch)") title:"ChizmaRender"
            return false
        )

        -- composite
        status "Chiziqlar hisoblanmoqda..."
        local nrmTol = 6 + ((100 - sens) * 1.2) as integer
        local idTol = 8
        local depTol = 3
        local lc = lineCol
        local res = edge.Run \
            (if useId and doesFileExist idFile then idFile else "") \
            (if useCrease and doesFileExist nrmFile then nrmFile else "") \
            (if useDepth and doesFileExist depFile then depFile else "") \
            (if fillMode > 1 and doesFileExist fillFile then fillFile else "") \
            outFile linesFile W H ss (lineWidth as float) idTol nrmTol depTol \
            (lc.r as integer) (lc.g as integer) (lc.b as integer) \
            (if fillMode > 1 then (wash as float) else 0.0) gray

        if not res do
        (
            status "Xato."
            messageBox ("Chiziqlarni hisoblashda xato:\n" + edge.LastError) title:"ChizmaRender"
            return false
        )

        status ("Tayyor: " + (filenameFromPath outFile))
        local bm = openBitMap outFile
        if bm != undefined do display bm
        true
    )
)

global ChizmaRender = ChizmaRenderCore()

try (destroyDialog ChizmaRender_Rollout) catch ()

rollout ChizmaRender_Rollout "Chizma Render  (Corona 12)" width:290
(
    group "To'ldirish (fon)"
    (
        dropdownList ddlFill "" items:#("Faqat chiziq (oq qog'oz)", "Yassi rang (material ranglari)", "Oq maket + yorug'lik", "Asl render (Corona)") selection:2
        spinner spnWash "Rangni oqartirish %:" range:[0, 100, 30] type:#integer fieldWidth:45
        checkbox chkGray "Oq-qora (rangsiz)" checked:false
    )
    group "Chiziqlar"
    (
        spinner spnWidth "Qalinlik (px):" range:[0.5, 10.0, 1.5] type:#float scale:0.1 fieldWidth:45
        colorPicker cpLine "Rangi:" color:(color 0 0 0) width:110 align:#right
        spinner spnSens "Qirra sezgirligi:" range:[1, 100, 60] type:#integer fieldWidth:45
        checkbox chkId "Obyekt chegaralari" checked:true
        checkbox chkCrease "Qirralar (burchaklar)" checked:true
        checkbox chkDepth "Oldinma-ketin yuzalar (chuqurlik)" checked:true
    )
    group "Sifat"
    (
        dropdownList ddlSS "Chiziq silliqligi:" items:#("1x (tez)", "2x (tavsiya)", "3x (eng silliq)") selection:2
        spinner spnPasses "Render passlar (3-4 rejim):" range:[1, 1000, 30] type:#integer fieldWidth:45
    )
    group "Saqlash"
    (
        editText edtDir "" width:200 across:2
        button btnDir "..." width:40 align:#right
        checkbox chkLines "Chiziqlarni alohida PNG (shaffof)" checked:true
    )
    button btnRender "CHIZMA RENDER" width:270 height:40
    label lblStatus "Kamera yoki Front/Left ko'rinishni tanlang." align:#left

    on ChizmaRender_Rollout open do
    (
        edtDir.text = getDir #renderoutput
        ChizmaRender.statusCtrl = lblStatus
    )

    on btnDir pressed do
    (
        local d = getSavePath caption:"Natija papkasi" initialDir:edtDir.text
        if d != undefined do edtDir.text = d
    )

    on btnRender pressed do
    (
        ChizmaRender.statusCtrl = lblStatus
        ChizmaRender.run fillMode:ddlFill.selection wash:(spnWash.value / 100.0) gray:chkGray.checked \
            lineWidth:spnWidth.value lineCol:cpLine.color sens:spnSens.value \
            useId:chkId.checked useCrease:chkCrease.checked useDepth:chkDepth.checked \
            ss:ddlSS.selection fillPasses:spnPasses.value outDir:edtDir.text saveLines:chkLines.checked
    )
)

createDialog ChizmaRender_Rollout

-- Asboblar paneliga qo'shish uchun macroScript (Customize > Customize User Interface > "Musobek Tools")
(
    local src = getSourceFileName()
    if src != undefined do
        try (execute ("macroScript ChizmaRender category:\"Musobek Tools\" buttonText:\"Chizma Render\" tooltip:\"Corona: chizma uslubida render\" ( fileIn @\"" + src + "\" )")) catch ()
)
