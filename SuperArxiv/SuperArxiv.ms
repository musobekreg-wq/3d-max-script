/*
================================================================================
 SuperArxiv v1.0  -  tanlangan obyektlarni barcha fayllari bilan ZIP qilish
================================================================================
 Nima qiladi:
   Tanlangan obyektlarni alohida .max faylga saqlaydi, ular ishlatgan tekstura,
   proxy, IES va boshqa fayllarni topadi va hammasini bitta .zip ga yig'adi.
   Ochiq sahna va asl fayllar o'zgarmaydi.

 Nega Max arxivatoriga bog'liq emas:
   maxzip.exe umuman chaqirilmaydi. ZIP ni Windows ichidagi .NET yozadi (ZIP64:
   4 GB dan katta arxiv ham bo'ladi). Fayl topilmasa yoki o'qilmasa ish
   to'xtamaydi, hisobotga yoziladi.

 Nega tez:
   Butun sahna skanerlanmaydi, fayllar ro'yxati saqlangan .max ning o'zidan
   olinadi. Teksturalar oraliq papkaga ko'chirilmaydi, to'g'ridan-to'g'ri ZIP ga
   yoziladi. JPG/PNG/EXR kabi siqilgan fayllar qayta siqilmaydi.

 Ishga tushirish: Scripting > Run Script... > SuperArxiv.ms
================================================================================
*/

global SuperArxiv_Rollout
global SuperArxiv_Core
global SuperArxiv_NoUI     -- true bo'lsa oyna ochilmaydi (avtomatik test uchun)

struct SuperArxiv_CoreStruct
(
    -- natija
    ok = false, message = "", zipPath = "", zipSize = 0.0, seconds = 0.0,
    missing = #(), failed = #(), renamed = #(), warnings = #(),
    -- arxivga kiradigan fayllar (parallel massivlar)
    keys = #(), paths = #(), names = #(), nameKeys = #(),
    -- sozlama va ichki holat
    searchDir = "", tempDir = "", tempCount = 0,
    indexReady = false, indexNames = #(), indexPaths = #(),
    shareKeys = #(), shareAlive = #(),
    cancelled = false, onProgress = undefined,

    fn step pct txt =
    (
        if onProgress != undefined do try (onProgress pct txt) catch ()
        try (windows.processPostedMessages()) catch ()
        not cancelled
    ),

    fn loadZip =
    (
        local cls = undefined
        local asm = #("System.IO.Compression", "System.IO.Compression.FileSystem", "System.IO.Compression.ZipFile",
                   "System.IO.Compression, Version=4.0.0.0, Culture=neutral, PublicKeyToken=b77a5c561934e089",
                   "System.IO.Compression.FileSystem, Version=4.0.0.0, Culture=neutral, PublicKeyToken=b77a5c561934e089")
        for a in asm while cls == undefined do
            (
                try (dotNet.loadAssembly a) catch ()
                try (cls = dotNetClass "System.IO.Compression.ZipFile") catch (cls = undefined)
            )
        cls != undefined
    ),

    -- ------------------------------------------------------------ yo'llar --
    fn slashes p = (substituteString p "/" "\\"),

    -- 260 belgidan uzun yo'llar uchun
    fn longPath p =
    (
        if p.count < 248 or (matchPattern p pattern:"\\\\?\\*") then p
        else if (substring p 1 2) == "\\\\" then "\\\\?\\UNC\\" + (substring p 3 -1)
        else "\\\\?\\" + p
    ),

    -- O'chiq server papkasi har bir fayl uchun qayta kutilmasin: bir marta tekshiriladi
    fn shareOk p =
    (
        if p.count < 3 or (substring p 1 2) != "\\\\" then true
        else
        (
            local parts = filterString p "\\"
            if parts.count < 3 then false
            else
            (
                local root = "\\\\" + parts[1] + "\\" + parts[2]
                local i = findItem shareKeys (toLower root)
                if i == 0 do
                (
                    local alive = false
                    try (alive = (dotNetClass "System.IO.Directory").Exists root) catch ()
                    append shareKeys (toLower root)
                    append shareAlive alive
                    i = shareKeys.count
                    if not alive do append warnings ("Tarmoq papkasi ochilmadi: " + root)
                )
                shareAlive[i]
            )
        )
    ),

    fn exists p =
    (
        local r = false
        if p != undefined and p != "" and (shareOk p) do
            try (r = (dotNetClass "System.IO.File").Exists (longPath p)) catch ()
        r
    ),

    fn isAbsolute p = (p.count > 2 and ((substring p 2 1) == ":" or (substring p 1 2) == "\\\\")),

    fn buildIndex =
    (
        indexReady = true
        if searchDir != "" and (doesFileExist searchDir) do
        (
            local queue = #(searchDir), q = 1
            while q <= queue.count and not cancelled do
            (
                local d = queue[q]
                if d[d.count] != "\\" do d += "\\"
                for f in (getFiles (d + "*")) do
                (
                    append indexNames (toLower (filenameFromPath f))
                    append indexPaths f
                )
                join queue (getDirectories (d + "*"))
                q += 1
                if (mod q 25) == 0 do step 20 ("Papkadan qidirilmoqda: " + (indexNames.count as string) + " ta fayl")
            )
        )
    ),

    fn resolve fname resolved baseDir =
    (
        local r = undefined
        local p = slashes fname
        local bare = filenameFromPath p
        local cand = #()
        if resolved != undefined and resolved != "" do append cand (slashes resolved)
        if isAbsolute p then append cand p
        else if baseDir != "" do append cand (baseDir + (if p[1] == "\\" then (substring p 2 -1) else p))
        if baseDir != "" do
        (
            append cand (baseDir + bare)
            append cand (baseDir + "maps\\" + bare)
            append cand (baseDir + "textures\\" + bare)
        )
        for c in cand while r == undefined where (exists c) do r = c
        if r == undefined and bare != "" do
        (
            local m = undefined
            try (m = mapPaths.getFullFilePath bare) catch ()
            if m != undefined and m != "" and (isAbsolute m) and (exists m) do r = m
        )
        if r == undefined and searchDir != "" and bare != "" do
        (
            if not indexReady do buildIndex()
            local i = findItem indexNames (toLower bare)
            if i > 0 do r = indexPaths[i]
        )
        r
    ),

    -- --------------------------------------------------- fayllar ro'yxati --
    -- Bir xil nomli, lekin boshqa papkadagi fayllar: nom_2.jpg, nom_3.jpg ...
    fn uniqueName nm =
    (
        local r = nm, n = 2
        while (toLower r) == "_hisobot.txt" or (findItem nameKeys (toLower r)) > 0 do
        (
            r = (getFilenameFile nm) + "_" + (n as string) + (getFilenameType nm)
            n += 1
        )
        r
    ),

    fn tempCopy src =
    (
        tempCount += 1
        local dst = tempDir + "\\" + (tempCount as string) + (getFilenameType src)
        (dotNetClass "System.IO.File").Copy (longPath src) dst true
        (dotNetClass "System.IO.File").SetAttributes dst (dotNetClass "System.IO.FileAttributes").Normal
        dst
    ),

    -- IFL ichidagi kadrlar ham arxivga olinadi, IFL nusxasida faqat fayl nomlari qoladi
    fn processIfl src =
    (
        local lines = #(), f = openFile src mode:"rt"
        if f != undefined do
        (
            while not (eof f) do append lines (trimRight (trimLeft (readLine f)))
            close f
        )
        tempCount += 1
        local dst = tempDir + "\\" + (tempCount as string) + ".ifl"
        local o = createFile dst
        for ln in lines where ln != "" do
        (
            local nm = ln, tail = "", tok = filterString ln " \t"
            if tok.count > 1 and (trimLeft tok[tok.count] "0123456789") == "" do
            (
                tail = " " + tok[tok.count]
                nm = trimRight (substring ln 1 (ln.count - tok[tok.count].count))
            )
            local full = resolve nm "" (getFilenamePath src)
            if full != undefined then nm = this.addFile full
            else appendIfUnique missing nm
            format "%%\n" nm tail to:o
        )
        close o
        dst
    ),

    fn addFile src forceName: =
    (
        local k = toLower src
        local i = findItem keys k
        if i == 0 do
        (
            local bare = if forceName == unsupplied then (filenameFromPath src) else forceName
            local nm = uniqueName bare
            append keys k
            append paths src
            append names nm
            append nameKeys (toLower nm)
            i = keys.count
            if (toLower nm) != (toLower (filenameFromPath src)) do append renamed (src + "  ->  " + nm)
            local ext = toLower (getFilenameType src)
            if ext == ".max" then
            (
                -- XRef sahna: nusxasi olinadi va uning ichidagi fayllar ham yig'iladi
                try
                (
                    local t = tempCopy src
                    paths[i] = t
                    this.processMax t (getFilenamePath src)
                )
                catch (append warnings ("XRef ichini o'qib bo'lmadi: " + src))
            )
            else if ext == ".ifl" do
                try (paths[i] = processIfl src) catch (append warnings ("IFL ichini o'qib bo'lmadi: " + src))
        )
        names[i]
    ),

    -- UDIM: "tosh_<UDIM>.jpg" -> hamma bo'laklari
    fn udimToken p =
    (
        local low = toLower p, r = undefined
        for t in #("<udim>", "%udim%", "<uvtile>", "%uvtile%") while r == undefined do
        (
            local i = findString low t
            if i != undefined do r = #(i, t.count)
        )
        r
    ),

    fn addUdim fname resolved baseDir =
    (
        local result = undefined
        local cand = #()
        for c in #(resolved, fname, baseDir + (filenameFromPath (slashes fname))) where c != undefined and c != "" do
            append cand (slashes c)
        for c in cand while result == undefined do
        (
            local t = udimToken c
            if t != undefined and (isAbsolute c) and (shareOk c) do
            (
                local pre = substring c 1 (t[1] - 1)
                local post = substring c (t[1] + t[2]) -1
                local barePre = filenameFromPath pre
                if pre[pre.count] == "\\" do barePre = ""
                local tiles = #(), mids = #()
                for f in (getFiles (pre + "*" + post)) do
                (
                    local mid = substring f (pre.count + 1) (f.count - pre.count - post.count)
                    if mid != "" and (trimLeft (toLower mid) "0123456789uv_") == "" do (append tiles f; append mids mid)
                )
                if tiles.count > 0 do
                (
                    -- to'plamning hamma bo'lagi bir xil prefiks oladi, aks holda UDIM buziladi
                    local pfx = "", n = 2, clash = true
                    while clash do
                    (
                        clash = false
                        for j = 1 to tiles.count while not clash do
                        (
                            local want = pfx + barePre + mids[j] + post
                            local a = findItem keys (toLower tiles[j])
                            if a > 0 then clash = (toLower names[a]) != (toLower want)
                            else clash = (findItem nameKeys (toLower want)) > 0
                        )
                        if clash do (pfx = "u" + (n as string) + "_"; n += 1)
                        if n > 200 do clash = false
                    )
                    for j = 1 to tiles.count do addFile tiles[j] forceName:(pfx + barePre + mids[j] + post)
                    result = pfx + barePre + (substring c t[1] t[2]) + post
                )
            )
        )
        result
    ),

    fn processMax maxFile baseDir nodes:#() =
    (
        local assets = undefined
        try (assets = getMAXFileAssetMetadata maxFile) catch (assets = undefined)
        if assets == undefined then
        (
            -- zaxira yo'l: ro'yxatni obyektlarning o'zidan olish
            append warnings "Fayl ro'yxati .max dan o'qilmadi, obyektlardan olindi. Yo'llar eski holida qoldi."
            local found = #()
            fn addFound f arr = (appendIfUnique arr f)
            for n in nodes where isValidNode n do try (enumerateFiles n addFound found) catch ()
            for f in found where f != "" do
            (
                local s = resolve f "" baseDir
                if s != undefined then addFile s else appendIfUnique missing f
            )
        )
        else
        (
            local changed = false, i = 0
            for a in assets while not cancelled do
            (
                i += 1
                local f = a.filename
                if f != undefined and f != "" and (toLower (a.type as string)) != "renderoutput" do
                (
                    step (15 + 10.0 * i / assets.count) ("Fayllar aniqlanmoqda: " + (i as string) + " / " + (assets.count as string))
                    local nm = undefined
                    if (udimToken f) != undefined then nm = addUdim f a.resolvedFilename baseDir
                    else
                    (
                        local s = resolve f a.resolvedFilename baseDir
                        if s != undefined do nm = addFile s
                    )
                    if nm == undefined then appendIfUnique missing f
                    else if nm != f do (a.filename = nm; changed = true)
                )
            )
            if changed and not cancelled do
                try (setMAXFileAssetMetadata maxFile assets)
                catch (append warnings ("Arxivdagi .max ichida yo'llar yangilanmadi, eski yo'llar qoldi: " + (getCurrentException())))
        )
    ),

    -- ---------------------------------------------------------------- ZIP --
    fn fileLength p =
    (
        local n = 0.0
        try (n = (dotNetObject "System.IO.FileInfo" (longPath p)).Length as double) catch ()
        n
    ),

    fn mb v = ((formattedPrint ((v / 1048576.0) as float) format:".1f") + " MB"),

    fn addToZip zip src nm =
    (
        local levels = dotNetClass "System.IO.Compression.CompressionLevel"
        local packed = #(".jpg", ".jpeg", ".png", ".exr", ".webp", ".zip", ".rar", ".7z", ".mp4", ".mov", ".mp3")
        local lev = if (findItem packed (toLower (getFilenameType nm))) > 0 then levels.NoCompression else levels.Fastest
        local fs = undefined, es = undefined, err = undefined
        try
        (
            -- ReadWrite: fayl Photoshop yoki Max da ochiq bo'lsa ham o'qiladi
            fs = dotNetObject "System.IO.FileStream" (longPath src) (dotNetClass "System.IO.FileMode").Open \
                 (dotNetClass "System.IO.FileAccess").Read (dotNetClass "System.IO.FileShare").ReadWrite
            local e = zip.CreateEntry nm lev
            es = e.Open()
            fs.CopyTo es 1048576
        )
        catch (err = getCurrentException())
        if es != undefined do try (es.Dispose()) catch (if err == undefined do err = getCurrentException())
        if fs != undefined do try (fs.Dispose()) catch ()
        err
    ),

    fn writeReport p nodeCount =
    (
        local o = createFile p encoding:#utf8
        format "SuperArxiv hisoboti\nSana: %\nObyektlar: %\nFayllar: %\n" localTime nodeCount names.count to:o
        for g in #(#("TOPILMAGAN FAYLLAR", missing), #("O'QIB BO'LMAGAN FAYLLAR", failed),
                   #("NOMI O'ZGARTIRILGANLAR (bir xil nomli fayllar)", renamed), #("OGOHLANTIRISHLAR", warnings)) where g[2].count > 0 do
        (
            format "\n% (%):\n" g[1] g[2].count to:o
            for x in g[2] do format "  %\n" x to:o
        )
        close o
    ),

    -- Arxivdagi har bir faylning hajmi asl fayl bilan solishtiriladi
    fn verify zipFile sizes =
    (
        local bad = undefined, z = undefined
        try
        (
            z = (dotNetClass "System.IO.Compression.ZipFile").OpenRead zipFile
            local seen = 0
            for i = 0 to z.Entries.Count - 1 while bad == undefined do
            (
                local e = z.Entries.Item[i]
                local k = findItem nameKeys (toLower e.FullName)
                if k > 0 and sizes[k] != undefined do
                (
                    seen += 1
                    if (e.Length as double) != sizes[k] do bad = "hajmi mos emas: " + e.FullName
                )
            )
            if bad == undefined and seen != (for s in sizes where s != undefined collect s).count do bad = "ba'zi fayllar yozilmagan"
        )
        catch (bad = getCurrentException())
        if z != undefined do try (z.Dispose()) catch ()
        bad
    ),

    fn doArchive nodes outZip =
    (
        local base = getFilenameFile outZip
        local part = outZip + "." + (filterString tempDir "_-")[(filterString tempDir "_-").count] + ".tmp"
        local mainMax = tempDir + "\\main.max"
        if (doesFileExist outZip) do throw "Bunday nomli arxiv allaqachon bor."
        if not (loadZip()) do throw ".NET ZIP kutubxonasi yuklanmadi."

        step 3 "Tanlangan obyektlar saqlanmoqda..."
        if not (saveNodes nodes mainMax quiet:true) or not (doesFileExist mainMax) do
            throw "Obyektlarni .max ga saqlab bo'lmadi (vaqtinchalik papkada joy yetarlimi?)."

        append keys "*main*"
        append paths mainMax
        append names (base + ".max")
        append nameKeys (toLower (base + ".max"))

        step 15 "Fayllar aniqlanmoqda..."
        processMax mainMax maxFilePath nodes:nodes

        local total = 0.0 as double, done = 0.0 as double
        local lens = for p in paths collect (local l = fileLength p; total += l; l)
        try
        (
            local free = (dotNetObject "System.IO.DriveInfo" (substring outZip 1 1)).AvailableFreeSpace as double
            if (substring outZip 2 1) == ":" and free < total do
                append warnings ("Diskda joy kam: fayllar " + (mb total) + ", bo'sh joy " + (mb free))
        )
        catch ()

        local zip = undefined, sizes = #(), err = undefined
        try
        (
            if not cancelled do
            (
                zip = (dotNetClass "System.IO.Compression.ZipFile").Open part (dotNetClass "System.IO.Compression.ZipArchiveMode").Create
                for i = 1 to paths.count while (step (25 + 70.0 * done / (total + 1)) ("Arxivlanmoqda " + (i as string) + " / " + (paths.count as string) + ":  " + names[i])) do
                (
                    local e = addToZip zip paths[i] names[i]
                    if e != undefined then
                    (
                        if i == 1 do throw ("Asosiy .max arxivga yozilmadi: " + e)
                        append failed (paths[i] + "  (" + e + ")")
                        sizes[i] = undefined
                    )
                    else sizes[i] = lens[i]
                    done += lens[i]
                )
                if not cancelled do
                (
                    local rep = tempDir + "\\_hisobot.txt"
                    try (writeReport rep nodes.count; addToZip zip rep "_hisobot.txt") catch ()
                )
            )
        )
        catch (err = getCurrentException())
        if zip != undefined do try (zip.Dispose()) catch (if err == undefined do err = getCurrentException())

        if err == undefined and not cancelled do
        (
            step 96 "Arxiv tekshirilmoqda..."
            while sizes.count < paths.count do append sizes undefined
            local bad = verify part sizes
            if bad != undefined do err = "Arxiv tekshiruvdan o'tmadi: " + bad
        )
        if err != undefined or cancelled then
        (
            deleteFile part
            throw (if cancelled then "Bekor qilindi." else err)
        )
        if not (renameFile part outZip) do throw ("Tayyor arxiv nomini o'zgartirib bo'lmadi: " + part)
        zipPath = outZip
        zipSize = fileLength outZip
    ),

    fn run nodeList outZip =
    (
        local t0 = timeStamp()
        local nodes = for n in nodeList where isValidNode n collect n
        if nodes.count == 0 then message = "Avval obyekt tanlang."
        else
        (
            tempDir = (getDir #temp) + "\\SuperArxiv_" + ((dotNetClass "System.Guid").NewGuid()).ToString()
            makeDir tempDir all:true
            try
            (
                doArchive nodes outZip
                ok = true
                message = "Tayyor"
            )
            catch (message = getCurrentException())
            message = substituteString message "-- Runtime error: " ""
            -- faqat shu skript yaratgan vaqtinchalik papka o'chiriladi
            try ((dotNetClass "System.IO.Directory").Delete tempDir true) catch ()
        )
        seconds = (timeStamp() - t0) / 1000.0
        step 100 message
        ok
    )
)

-- ================================================================== Oyna ==
(
    try (destroyDialog SuperArxiv_Rollout) catch ()

    rollout SuperArxiv_Rollout "SuperArxiv v1.0" width:460
    (
        local running = false
        local ini = (getDir #plugcfg) + "\\SuperArxiv.ini"

        label lblSel "" align:#left offset:[0,4]
        edittext edName "Arxiv nomi:" labelOnTop:true width:430 align:#left
        edittext edDir "Saqlash papkasi:" labelOnTop:true width:390 align:#left across:2
        button btDir "..." width:32 height:18 align:#right offset:[4,18]
        edittext edFind "Topilmagan teksturalarni shu papkadan izlash (ixtiyoriy):" labelOnTop:true width:390 align:#left across:2
        button btFind "..." width:32 height:18 align:#right offset:[4,18]
        checkbox cbOpen "Tugagach papkani ochish" checked:true offset:[0,4]
        button btGo "ARXIVLASH" width:320 height:36 across:2 align:#left
        button btStop "Bekor" width:100 height:36 align:#right enabled:false
        progressBar pb width:430 height:12 align:#left
        label lblState "" align:#left
        edittext edLog "" height:170 width:434 align:#left offset:[-4,0] readOnly:true
        timer tm interval:500

        fn cleanName s =
        (
            local r = ""
            for i = 1 to s.count do r += (if (findString "\\/:*?\"<>|" s[i]) != undefined then "_" else s[i])
            trimRight (trimLeft r) " ."
        )

        fn defaultName =
        (
            local s = if maxFileName != "" then (getFilenameFile maxFileName) else "sahna"
            if selection.count > 0 do s += "_" + selection[1].name
            cleanName s
        )

        fn showProgress pct txt =
        (
            SuperArxiv_Rollout.pb.value = pct
            SuperArxiv_Rollout.lblState.text = if txt.count > 75 then (substring txt 1 72) + "..." else txt
        )

        fn showResult c =
        (
            local s = ""
            if c.ok then
            (
                s = "TAYYOR: " + c.zipPath + "\r\n"
                s += "Fayllar: " + ((c.names.count - c.failed.count) as string) + ",  hajmi " + (c.mb c.zipSize)
                s += ",  vaqt " + (formattedPrint c.seconds format:".1f") + " s\r\n"
            )
            else s = "ARXIV YARATILMADI: " + c.message + "\r\n"
            for g in #(#("Topilmagan fayllar", c.missing), #("O'qib bo'lmagan fayllar", c.failed),
                       #("Nomi o'zgartirilgan (bir xil nomlilar)", c.renamed), #("Ogohlantirish", c.warnings)) where g[2].count > 0 do
            (
                s += "\r\n" + g[1] + " (" + (g[2].count as string) + "):\r\n"
                for x in g[2] do s += "  " + x + "\r\n"
            )
            edLog.text = s
        )

        fn refreshSel =
        (
            local t = "Tanlangan obyektlar: " + (selection.count as string)
            if lblSel.text != t do
            (
                lblSel.text = t
                if not running do edName.text = defaultName()
            )
        )

        on tm tick do refreshSel()

        on btDir pressed do
        (
            local d = getSavePath caption:"Arxiv saqlanadigan papka" initialDir:edDir.text
            if d != undefined do edDir.text = d
        )
        on btFind pressed do
        (
            local d = getSavePath caption:"Teksturalar papkasi" initialDir:edFind.text
            if d != undefined do edFind.text = d
        )
        on btStop pressed do if SuperArxiv_Core != undefined do SuperArxiv_Core.cancelled = true

        on btGo pressed do if not running do
        (
            local d = trimRight edDir.text "\\ ", nm = cleanName edName.text
            if selection.count == 0 then messageBox "Avval obyekt tanlang." title:"SuperArxiv"
            else if d == "" or not (makeDir (d + "\\") all:true) then messageBox "Saqlash papkasini tanlang." title:"SuperArxiv"
            else
            (
                if nm == "" do nm = defaultName()
                -- mavjud arxiv ustiga hech qachon yozilmaydi
                local out = d + "\\" + nm + ".zip", n = 2
                while doesFileExist out do (out = d + "\\" + nm + "_" + (n as string) + ".zip"; n += 1)
                setINISetting ini "Main" "Dir" d
                setINISetting ini "Main" "Find" edFind.text
                setINISetting ini "Main" "Open" (cbOpen.checked as string)

                running = true
                btGo.enabled = false
                btStop.enabled = true
                edLog.text = ""
                SuperArxiv_Core = SuperArxiv_CoreStruct searchDir:(trimRight edFind.text "\\ ") onProgress:showProgress
                try (SuperArxiv_Core.run (selection as array) out)
                catch (SuperArxiv_Core.message = getCurrentException())
                try
                (
                    btGo.enabled = true
                    btStop.enabled = false
                    pb.value = 0
                    showResult SuperArxiv_Core
                )
                catch ()
                running = false
                if SuperArxiv_Core.ok and cbOpen.checked do
                    shellLaunch "explorer.exe" ("/select,\"" + SuperArxiv_Core.zipPath + "\"")
            )
        )

        on SuperArxiv_Rollout close do if running and SuperArxiv_Core != undefined do SuperArxiv_Core.cancelled = true

        on SuperArxiv_Rollout open do
        (
            local d = getINISetting ini "Main" "Dir"
            edDir.text = if d != "" then d else if maxFilePath != "" then (trimRight maxFilePath "\\") else (getDir #export)
            edFind.text = getINISetting ini "Main" "Find"
            cbOpen.checked = (getINISetting ini "Main" "Open") != "false"
            refreshSel()
            edName.text = defaultName()
        )
    )

    if SuperArxiv_NoUI != true do createDialog SuperArxiv_Rollout
)

-- Asboblar paneliga qo'shish uchun macroScript (Customize > Customize User Interface > "Musobek Tools")
(
    local src = getSourceFileName()
    if src != undefined do
        try (execute ("macroScript SuperArxiv category:\"Musobek Tools\" buttonText:\"SuperArxiv\" tooltip:\"Tanlangan obyektlarni ZIP qilish\" ( fileIn @\"" + src + "\" )")) catch ()
)
