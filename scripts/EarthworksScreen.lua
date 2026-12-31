-- =====================================================================================================================
-- EarthworksScreen: het werkscherm in de cabine als lichtgevende laag, met dezelfde techniek als LoadAssist.
--
-- Vanuit de binnencamera tekent Earthworks het scherm zelf, precies over het 3D-scherm heen en met perspectief. Het
-- licht in het spel heeft daar geen invloed op, dus het scherm licht op, ook 's nachts. Van buitenaf zie je het
-- 3D-scherm van het voertuig.
--
-- Het schermvlak wordt bij het eerste tekenen bepaald uit mainScreenNode (of uit de hoek-nodes); de uitkomst staat in
-- log.txt. Met <screen> in de xml van het voertuig is alles bij te stellen; zie README.md.
--
-- Het werkscherm zelf (onderaan dit bestand) is opgebouwd uit effen vlakken, lijnen, vier vormen
-- (textures/shapes.png) en de letters (Archivo, textures/font_*.png). Alle plekken zijn pixels van het voorbeeldscherm (571 x 365).
-- =====================================================================================================================

EarthworksScreen = {}
local Screen = EarthworksScreen

Screen.MOD_DIR    = g_currentModDirectory or ""
Screen.PIXEL_FILE = "textures/pixel.png"  -- wit vlakje voor alle effen vlakken
Screen.SHAPE_FILE = "textures/shapes.png" -- witte vormen van 64 x 64: schijf, driehoek (punt omlaag), afgerond vierkant, bak
Screen.TRIANGLE_FILE = "textures/triangle.png" -- een rechthoekige driehoek met ruime lege randen, voor gevulde vlakken
Screen.ICON_FILE  = "textures/icons.png"  -- de pictogrammen van de nieuwe stijl (EarthworksModern.lua): vakjes van 64 x 64, 8 per rij
Screen.images     = {}                    -- bestandsnaam -> overlay (of false)
Screen.fonts      = {}                    -- "regular" / "bold" -> de letters (of false)

Screen.REF_W, Screen.REF_H = 571, 365 -- het voorbeeldscherm: alle plekken en maten van het werkscherm zijn pixels hierin
Screen.REACH    = 9    -- m: straal van de stippelcirkel om de machine (groter als de bak verder komt)
Screen.BAR_STEP = 0.05 -- m per blokje van de lichtbalk
Screen.TOL_MAX  = 0.5  -- m: de grootste grens voor groen die het menu toestaat

-- Het venster van elke vorm in shapes.png (s0, t0, s1, t1), 3 pixels binnen zijn vakje
local DISC, TRIANGLE, ROUNDED, BUCKET = 1, 2, 3, 4
local SHAPES = {}
for i = 1, 4 do
    SHAPES[i] = { ((i - 1) * 64 + 3) / 256, 3 / 64, (i * 64 - 3) / 256, 61 / 64 }
end

-- "rrggbb" -> kleur zoals setOverlayColor hem wil (lineair)
local function hex(str, alpha)
    local c = {}
    for i = 1, 3 do
        c[i] = (tonumber(string.sub(str, 2 * i - 1, 2 * i), 16) / 255) ^ 2.2
    end
    c[4] = alpha or 1
    return c
end

local C = {
    black    = hex("000000"), white   = hex("ffffff"), dark  = hex("26262b"), label = hex("c4c4cc"),
    yellow   = hex("f5b21a"), panel   = hex("3d3d45"), strip = hex("48484f"), button = hex("5a5a64"),
    sand     = hex("8f7140"), sandDark = hex("7c6136"), ground = hex("6a5230"), line = hex("3a2c18"),
    green    = hex("3cc24a"), blue    = hex("2f80ed"), red   = hex("e23b30"), glass = hex("1e2a33"),
    barOff   = hex("6d7079"), machine = hex("f2c21b"), machineDark = hex("c79a12"),
    edge     = hex("b06cf0"), orange  = hex("f08a1c"), debug = { 1, 0, 1, 1 },
    trackDark = hex("2b2c30"), steel = hex("5c5f66"), cyan = hex("29c5e6"),
    cylinder = hex("2b2c30"), rod = hex("c9ccd2"), counter = hex("50535b"), grille = hex("1c1d20"),
    mapRed = hex("e23b30", 0.55), mapGreen = hex("3cc24a", 0.55), mapBlue = hex("2f80ed", 0.55), mapGrey = hex("c4c4cc", 0.35),
    -- in het gele scherm gelijk aan een kleur hierboven, in de nieuwe stijl een eigen kleur
    sky = hex("8f7140"), side = hex("7c6136"), grid = hex("7c6136"), design = hex("3a2c18"), ring = hex("ffffff"), ink = hex("ffffff"),
    hover = { 1, 1, 1, 0.15 },
}
Screen.hex, Screen.C, Screen.SHAPE = hex, C, { disc = DISC, triangle = TRIANGLE, rounded = ROUNDED, bucket = BUCKET }

-- De kleuren van het gele scherm, met die van own (de nieuwe stijl) eroverheen; nil = alleen geel. soil (de gevulde
-- grond onder een doorsnede) heeft alleen de nieuwe stijl.
local CLASSIC = {}
for key, color in pairs(C) do
    CLASSIC[key] = color
end
function Screen.setPalette(own)
    for key, color in pairs(CLASSIC) do
        C[key] = own ~= nil and own[key] or color
    end
    C.soil = own ~= nil and own.soil or nil
end

-- Kiest de speler de nieuwe stijl (licht of donker), dan de module die hem tekent (EarthworksModern), anders nil
function Screen.modern()
    return Screen.settings.style ~= "classic" and EarthworksModern or nil
end

-- Staat dit onderdeel uit? In de nieuwe stijl de overlays, in beide stijlen de soorten piepjes (above, on, below)
function Screen.isOff(key)
    return Screen.settings.off[key] == true
end

-- De vakken van dit beeld: de indeling uit het menu, of een vak op het hele beeld (Screen.full); slot = welk aanzicht
Screen.full = nil
function Screen.panels()
    local M, layout, list = Screen.modern(), Screen.settings.layout, {}
    if M ~= nil and Screen.full ~= nil and Screen.full <= #Screen.LAYOUTS[layout] then
        return { { x = M.VIEWS.x, y = M.VIEWS.y, w = M.VIEWS.w, h = M.VIEWS.h, slot = Screen.full } }
    end
    for i, r in ipairs(Screen.LAYOUTS[layout]) do
        if M ~= nil then -- dezelfde indeling in het grotere vlak van de nieuwe stijl
            local kx, ky = M.VIEWS.w / 477, M.VIEWS.h / 227
            list[i] = { x = M.VIEWS.x + (r.x - 38) * kx, y = M.VIEWS.y + (r.y - 80) * ky, w = r.w * kx, h = r.h * ky, slot = i }
        else
            list[i] = { x = r.x, y = r.y, w = r.w, h = r.h, slot = i }
        end
    end
    return list
end

-- De vakken van het werkscherm per indeling (1, 2 of 3 vakken); name staat in het menu
Screen.LAYOUTS = {
    { { x = 38, y = 80, w = 477, h = 227, name = "VAK" } },
    { { x = 38, y = 80, w = 237, h = 227, name = "LINKS" }, { x = 278, y = 80, w = 237, h = 227, name = "RECHTS" } },
    { { x = 181, y = 80, w = 334, h = 227, name = "RECHTS" }, { x = 38, y = 80, w = 140, h = 110, name = "LINKSBOVEN" },
      { x = 38, y = 193, w = 140, h = 114, name = "LINKSONDER" } },
}
-- De aanzichten: in deze volgorde bladert het menu erdoor; per aanzicht de functie die hem tekent en de naam
Screen.VIEW_ORDER = { "plan", "profile", "section", "cutfill", "view3d" }
Screen.VIEW_INFO = {
    plan = { "drawPlan", "BOVENAANZICHT" }, profile = { "drawProfile", "ZIJAANZICHT" },
    section = { "drawSection", "DWARSPROFIEL" }, view3d = { "drawView3d", "3D" }, cutfill = { "drawCutFill", "CUT / FILL" },
}
-- De keuzes uit het menu, voor alle savegames bewaard (modSettings). above / below: groen van zoveel m boven tot
-- zoveel m onder het doel; daarboven rood, daaronder blauw. yaw / tilt: de camera van het 3D-aanzicht (graden rond de
-- kraan vanaf achter, + = naar rechts; graden boven de grond), in het menu met slepen. zooms: per aanzicht hoeveel meter
-- in beeld (x de standaard, kleiner = dichterbij), in het menu met het muiswiel.
-- beep / volume: piepjes en hun volume (0,1-1). point: het meetpunt op de bak voor de lichtbalk en de piepjes.
-- overcut: waarschuwen als een punt van de bak onder het groen zit. map: de kaart in het bovenaanzicht. line: sturen
-- langs de lijn A-B. lang: de taal. pin: de pincode van het inlogscherm (4 cijfers). brightness: helderheid van het glas.
-- style: het gele scherm (classic) of de nieuwe Earthworks, licht of donker. ribbon: de acht tegels daarvan (twee keer
-- vier). off: wat uit staat (overlays en soorten piepjes). offsets: bewaarde offsets (m).
-- rotator: wat er tussen steel en bak zit (Screen.COUPLERS); het beeld tekent het, en de bak kantelt (en draait) mee.
Screen.settings = { layout = 3, slots = { "plan", "section", "profile" }, above = 0.02, below = 0.02, yaw = 0, tilt = 42,
    zooms = { plan = 1, profile = 1, section = 1, view3d = 1, cutfill = 1 },
    style = "classic", off = {}, offsets = {}, ribbon = { "cutLeft", "cutCenter", "cutRight", "elevation", "offline", "slope", "roll", "bucket" },
    beep = false, volume = 0.7, point = "center", overcut = true, map = true, line = false, lang = "en", pin = "0000", brightness = 1,
    corner = "br", size = "medium", rotator = "fixed" }
-- Van buitenaf (third person): het werkscherm als venster in een hoek van het beeld; breedte = deel van het beeld
Screen.CORNERS = { "br", "tr", "tl", "bl", "off" }
Screen.CORNER_NAMES = { br = "RECHTSONDER", tr = "RECHTSBOVEN", tl = "LINKSBOVEN", bl = "LINKSONDER", off = "UIT" }
Screen.SIZES = { "small", "medium", "large" }
Screen.SIZE_NAMES = { small = "KLEIN", medium = "MIDDEL", large = "GROOT" }
Screen.STYLES = { "classic", "light", "dark" }
Screen.STYLE_NAMES = { classic = "GEEL", light = "NIEUW LICHT", dark = "NIEUW DONKER" }
Screen.COUPLERS = { "fixed", "tilt", "rotator" }
Screen.COUPLER_NAMES = { fixed = "VASTE BAK", tilt = "KANTELSTUK", rotator = "DKS" }
Screen.COUPLER_HINTS = { fixed = "DE BAK STAAT VAST AAN DE STEEL", tilt = "DE BAK KANTELT MEE", rotator = "DE BAK DRAAIT EN KANTELT MEE" }
Screen.COUPLER_HEIGHT = { fixed = 0, tilt = 0.4, rotator = 0.6 } -- de hoogte tussen steel en bak (m)
Screen.SIZE_WIDTH = { small = 0.2, medium = 0.28, large = 0.38 }
Screen.POINTS = { "left", "center", "right", "two" }
Screen.POINT_NAMES = { left = "LINKS", center = "MIDDEN", right = "RECHTS", two = "2 PUNTEN" }
-- De talen van het scherm. De teksten in de code zijn Nederlands; g.text zoekt ze hier op in de gekozen taal (een
-- tekst die er niet in staat, zoals een naam of een getal, blijft zoals hij is).
Screen.LANGUAGES = { "en", "nl", "de" }
Screen.LANGUAGE_NAMES = { en = "ENGLISH", nl = "NEDERLANDS", de = "DEUTSCH" }
Screen.TEXT = { nl = {}, en = {}, de = {} }
for _, row in ipairs({ -- Nederlands, Engels, Duits
    { "VAK", "PANEL", "FELD" }, { "LINKS", "LEFT", "LINKS" }, { "RECHTS", "RIGHT", "RECHTS" }, { "MIDDEN", "CENTER", "MITTE" },
    { "LINKSBOVEN", "TOP LEFT", "LINKS OBEN" }, { "LINKSONDER", "BOTTOM LEFT", "LINKS UNTEN" },
    { "BOVENAANZICHT", "TOP VIEW", "DRAUFSICHT" }, { "ZIJAANZICHT", "SIDE VIEW", "SEITENANSICHT" },
    { "DWARSPROFIEL", "CROSS SECTION", "QUERPROFIL" }, { "2 PUNTEN", "2 POINTS", "2 PUNKTE" },
    { "TE DIEP", "TOO DEEP", "ZU TIEF" }, { "AFGRAVEN", "CUT", "ABTRAG" }, { "OPHOGEN", "FILL", "AUFTRAG" },
    { "NAAM VAN DE BAK", "ATTACHMENT NAME", "ANBAUGERÄT" }, { "LIJN", "LINE", "LINIE" },
    { "GEEN BAK HERKEND", "NO BUCKET FOUND", "KEIN LÖFFEL ERKANNT" }, { "A GEZET", "A SET", "A GESETZT" },
    { "B GEZET", "B SET", "B GESETZT" }, { "PUNTEN GEWIST", "POINTS CLEARED", "PUNKTE GELÖSCHT" },
    { "NOG EEN KEER KLIKKEN OM TE WISSEN", "CLICK AGAIN TO CLEAR", "ZUM LÖSCHEN NOCHMAL KLICKEN" },
    { "KAART GEWIST", "MAP CLEARED", "KARTE GELÖSCHT" },
    { "ZET EERST A EN B, MINSTENS 1 M UIT ELKAAR", "SET A AND B FIRST, AT LEAST 1 M APART", "ERST A UND B SETZEN, MIND. 1 M AUSEINANDER" },
    { "Vlak hier", "Flat here", "Ebene hier" }, { "Helling A-B", "Slope A-B", "Gefälle A-B" },
    { "VLAK HIER GEMAAKT", "FLAT HERE CREATED", "EBENE HIER ERSTELLT" },
    { "HELLING A-B GEMAAKT", "SLOPE A-B CREATED", "GEFÄLLE A-B ERSTELLT" },
    { "KAN NIET IN DEZE TERRAFARM", "NOT POSSIBLE IN THIS TERRAFARM", "IN DIESEM TERRAFARM NICHT MÖGLICH" },
    { "DE LIJST IS VOL", "THE LIST IS FULL", "DIE LISTE IST VOLL" },
    { "MISLUKT", "FAILED", "FEHLGESCHLAGEN" }, { "AAN", "ON", "AN" }, { "UIT", "OFF", "AUS" },
    { "AUTOMATISCH (ONDER DE BAK)", "AUTOMATIC (UNDER THE BUCKET)", "AUTOMATISCH (UNTER DEM LÖFFEL)" },
    { "GROEN OP HOOGTE", "GREEN ON GRADE", "GRÜN AUF HÖHE" }, { "BOVEN", "ABOVE", "OBEN" }, { "ONDER", "BELOW", "UNTEN" },
    { "ERBOVEN ROOD, ERONDER BLAUW", "ABOVE RED, BELOW BLUE", "DARÜBER ROT, DARUNTER BLAU" },
    { "INDELING", "LAYOUT", "AUFTEILUNG" }, { "AANZICHTEN", "VIEWS", "ANSICHTEN" }, { "GELUID", "SOUND", "TON" },
    { "PIEPJES", "BEEPS", "PIEPTÖNE" }, { "VOLUME", "VOLUME", "LAUTSTÄRKE" },
    { "SNEL = HOOG   TOON = GOED   TRAAG = LAAG", "FAST = HIGH   TONE = GOOD   SLOW = LOW", "SCHNELL = HOCH   TON = GUT   LANGSAM = TIEF" },
    { "KAART VAN DE BAK (BOVENAANZICHT)", "BUCKET MAP (TOP VIEW)", "LÖFFELKARTE (DRAUFSICHT)" },
    { "TONEN", "SHOW", "ANZEIGEN" }, { "ZEKER?", "SURE?", "SICHER?" }, { "WISSEN", "CLEAR", "LÖSCHEN" },
    { "ROOD = HOOG   GROEN = GOED   BLAUW = LAAG", "RED = HIGH   GREEN = GOOD   BLUE = LOW", "ROT = HOCH   GRÜN = GUT   BLAU = TIEF" },
    { "MEETPUNT OP DE BAK", "GUIDANCE POINT ON THE BUCKET", "MESSPUNKT AM LÖFFEL" }, { "PUNT", "POINT", "PUNKT" },
    { "LICHTBALK EN PIEPJES VOLGEN DIT PUNT", "LIGHTBAR AND BEEPS FOLLOW THIS POINT", "LICHTLEISTE UND PIEPTÖNE FOLGEN DIESEM PUNKT" },
    { "PUNTEN MET DE BAK", "POINTS WITH THE BUCKET", "PUNKTE MIT DEM LÖFFEL" }, { "A HIER", "A HERE", "A HIER" },
    { "B HIER", "B HERE", "B HIER" }, { "AFSTAND", "DISTANCE", "ABSTAND" }, { "HOOGTEVERSCHIL", "HEIGHT DIFFERENCE", "HÖHENUNTERSCHIED" },
    { "HELLING", "SLOPE", "GEFÄLLE" }, { "LIJN A-B", "LINE A-B", "LINIE A-B" },
    { "ONTWERP IN TERRAFARM", "DESIGN IN TERRAFARM", "ENTWURF IN TERRAFARM" }, { "VLAK HIER", "FLAT HERE", "EBENE HIER" },
    { "HELLING A-B", "SLOPE A-B", "GEFÄLLE A-B" }, { "TAAL", "LANGUAGE", "SPRACHE" },
    { "INLOGGEN", "LOG IN", "ANMELDEN" }, { "NIEUWE PINCODE", "NEW PIN", "NEUE PIN" },
    { "VOER JE PINCODE IN", "ENTER YOUR PIN", "PIN EINGEBEN" }, { "VERKEERDE PINCODE", "WRONG PIN", "FALSCHE PIN" },
    { "VOER 4 CIJFERS IN", "ENTER 4 DIGITS", "4 ZIFFERN EINGEBEN" }, { "PINCODE GEWIJZIGD", "PIN CHANGED", "PIN GEÄNDERT" },
    { "OPEN HET MENU OM IN TE LOGGEN", "OPEN THE MENU TO LOG IN", "ZUM ANMELDEN DAS MENÜ ÖFFNEN" },
    { "STANDAARD PINCODE", "DEFAULT PIN", "STANDARD-PIN" }, { "SCHERM", "SCREEN", "BILDSCHIRM" },
    { "HELDERHEID", "BRIGHTNESS", "HELLIGKEIT" }, { "PINCODE WIJZIGEN", "CHANGE PIN", "PIN ÄNDERN" },
    { "UITLOGGEN", "LOG OUT", "ABMELDEN" }, { "VAN BUITEN (THIRD PERSON)", "FROM OUTSIDE (THIRD PERSON)", "VON AUSSEN (THIRD PERSON)" },
    { "HOEK", "CORNER", "ECKE" }, { "GROOTTE", "SIZE", "GRÖSSE" },
    { "RECHTSONDER", "BOTTOM RIGHT", "UNTEN RECHTS" }, { "RECHTSBOVEN", "TOP RIGHT", "OBEN RECHTS" },
    { "LINKSBOVEN", "TOP LEFT", "OBEN LINKS" }, { "LINKSONDER", "BOTTOM LEFT", "UNTEN LINKS" },
    { "KLEIN", "SMALL", "KLEIN" }, { "MIDDEL", "MEDIUM", "MITTEL" }, { "GROOT", "LARGE", "GROSS" },
    { "BAK IN 3D", "BUCKET IN 3D", "LÖFFEL IN 3D" }, { "DKS", "TILTROTATOR", "TILTROTATOR" },
    { "DE BAK DRAAIT EN KANTELT MEE", "THE BUCKET ROTATES AND TILTS ALONG", "DER LÖFFEL DREHT UND KIPPT MIT" },
    { "STEEL", "STICK", "STIEL" }, { "VASTE BAK", "FIXED BUCKET", "FESTER LÖFFEL" }, { "KANTELSTUK", "TILT COUPLER", "SCHWENKADAPTER" },
    { "DE BAK KANTELT MEE", "THE BUCKET TILTS ALONG", "DER LÖFFEL KIPPT MIT" },
    { "DE BAK STAAT VAST AAN DE STEEL", "THE BUCKET IS FIXED TO THE STICK", "DER LÖFFEL SITZT FEST AM STIEL" },
    { "CUT / FILL", "CUT / FILL", "ABTRAG / AUFTRAG" }, { "STIJL", "STYLE", "STIL" }, { "GEEL", "YELLOW", "GELB" },
    { "NIEUW LICHT", "NEW LIGHT", "NEU HELL" }, { "NIEUW DONKER", "NEW DARK", "NEU DUNKEL" },
    { "HOOG", "HIGH", "HOCH" }, { "GOED", "GOOD", "GUT" }, { "LAAG", "LOW", "TIEF" },
}) do
    Screen.TEXT.en[row[1]], Screen.TEXT.de[row[1]] = row[2], row[3]
end

-- Een tekst in de gekozen taal. shortcut: een naam (bak, ontwerp) die toevallig gelijk is aan een tekst hierboven
-- wordt mee vertaald; pas aan als dat ooit stoort.
function Screen.tr(str)
    return Screen.TEXT[Screen.settings.lang][str] or str
end
-- per toestand de tijd tussen twee piepjes in seconden en het eigen geluid
Screen.BEEP = { above = 0.25, on = 0.28, below = 0.8, overcut = 0.12,
    files = { above = "sounds/hoog.ogg", on = "sounds/goed.ogg", below = "sounds/laag.ogg", overcut = "sounds/diep.ogg" } } -- tools/maak-geluiden.ps1
Screen.OFFSETS_MAX = 5 -- zoveel bewaarde offsets
Screen.TILT_MIN, Screen.TILT_MAX, Screen.ZOOM_MIN, Screen.ZOOM_MAX = 10, 85, 0.5, 2
Screen.LIGHTBAR = { x = 13, mid = 194, w = 21, seg = 10, gap = 2, n = 9 } -- n blokjes boven en n onder het midden

local function exists(node)
    return node ~= nil and node ~= 0 and entityExists(node)
end

local function normalize(x, y, z)
    local len = math.sqrt(x * x + y * y + z * z)
    if len < 0.000001 then
        return 0, 0, 0, 0
    end
    return x / len, y / len, z / len, len
end

-- =====================================================================================================================
-- AFBEELDINGEN EN LETTERS
-- =====================================================================================================================
-- Een afbeelding als overlay, één keer per bestand (gedeeld door alle voertuigen)
function Screen.getImage(filename)
    local cached = Screen.images[filename]
    if cached == nil then
        local id = (createImageOverlay ~= nil and fileExists(filename)) and createImageOverlay(filename) or 0
        if id == nil or id == 0 then
            Logging.warning("Earthworks: afbeelding '%s' niet gevonden.", filename)
        end
        cached = (id ~= nil and id ~= 0) and id or false
        Screen.images[filename] = cached
    end
    return cached or nil
end

function Screen.getPixel()
    return Screen.getImage(Screen.MOD_DIR .. Screen.PIXEL_FILE)
end

-- De letters (Archivo, overgenomen uit EarthAssist): de afbeelding met alle letters en de maten per getekende grootte
-- (EarthworksFontData). key = "regular" of "bold". nil als ze er niet zijn: dan geen tekst.
function Screen.loadFont(key)
    local font = Screen.fonts[key]
    if font == nil then
        font = false
        local data, dir = EarthworksFontData, Screen.MOD_DIR
        if type(data) == "table" and type(data.sets) == "table" and type(data.sets[key]) == "table" and #data.sets[key] > 0
            and type(data.textures) == "table" and type(data.textures[key]) == "string" and type(dir) == "string"
            and type(data.width) == "number" and type(data.height) == "number" then
            local overlay = Screen.getImage(dir .. data.textures[key])
            if overlay ~= nil then
                font = { overlay = overlay, sets = data.sets[key], width = data.width, height = data.height, glyphs = {} }
            end
        end
        if not font then
            Logging.warning("Earthworks: de letters (%s) zijn niet gevonden; het scherm blijft zonder tekst.", key)
        end
        Screen.fonts[key] = font
    end
    return font or nil
end

-- De tekens van de kleinste getekende grootte waarvan de hoofdletters minstens capPx pixels hoog zijn (de groottes
-- staan van klein naar groot), en die hoogte. Per teken: w, h, ox, bottom, adv (pixels) en tex (venster in de afbeelding).
function Screen.pickGlyphs(font, capPx)
    local set = font.sets[#font.sets]
    for i = 1, #font.sets do
        if (font.sets[i].cap or 0) >= capPx then
            set = font.sets[i]
            break
        end
    end
    local glyphs = font.glyphs[set]
    if glyphs == nil then
        glyphs = {}
        if type(set.data) == "string" then
            for cp, x, y, w, h, ox, top, adv in string.gmatch(set.data, "(%d+),(%d+),(%d+),(%d+),(%d+),(%-?%d+),(%-?%d+),([%d%.]+);") do
                x, y, w, h = tonumber(x), tonumber(y), tonumber(w), tonumber(h)
                glyphs[tonumber(cp)] = { w = w, h = h, ox = tonumber(ox), bottom = tonumber(top) - h, adv = tonumber(adv),
                    tex = { x / font.width, 1 - (y + h) / font.height, (x + w) / font.width, 1 - y / font.height } }
            end
        end
        font.glyphs[set] = glyphs
    end
    return glyphs, math.max(set.cap or 1, 1)
end

-- Een tekst als lijst van tekens (UTF-8 -> nummers)
function Screen.codepoints(str)
    local list, i, n = {}, 1, string.len(str)
    while i <= n do
        local c = string.byte(str, i)
        local cp, len = c, 1
        if c >= 240 and i + 3 <= n then
            cp = (c - 240) * 262144 + (string.byte(str, i + 1) - 128) * 4096 + (string.byte(str, i + 2) - 128) * 64 + (string.byte(str, i + 3) - 128)
            len = 4
        elseif c >= 224 and i + 2 <= n then
            cp = (c - 224) * 4096 + (string.byte(str, i + 1) - 128) * 64 + (string.byte(str, i + 2) - 128)
            len = 3
        elseif c >= 192 and i + 1 <= n then
            cp = (c - 192) * 64 + (string.byte(str, i + 1) - 128)
            len = 2
        end
        list[#list + 1] = cp
        i = i + len
    end
    return list
end

-- Kaart dicht: alle overlays weg
function Screen:deleteMap()
    for _, id in pairs(Screen.images) do
        if id then
            delete(id)
        end
    end
    for _, id in pairs(Screen.samples) do
        if id then
            delete(id)
        end
    end
    Screen.images, Screen.fonts, Screen.samples = {}, {}, {}
    Screen.tape, Screen.targets = {}, {}
end

-- =====================================================================================================================
-- INSTELLINGEN: één bestand voor alle savegames
-- =====================================================================================================================
function Screen.settingsPath()
    if getUserProfileAppPath == nil then
        return nil
    end
    return getUserProfileAppPath() .. "modSettings/FS25_0_EarthWorks_Terra.xml"
end

-- Een grens voor groen: in hele cm, tussen 0 en TOL_MAX
local function tolerance(value, default)
    value = tonumber(value)
    if value == nil or value ~= value then
        return default
    end
    return math.floor(math.clamp(value, 0, Screen.TOL_MAX) * 100 + 0.5) / 100
end

-- Een getal uit het bestand, tussen lo en hi
local function number(value, default, lo, hi)
    value = tonumber(value)
    if value == nil or value ~= value then
        return default
    end
    return math.clamp(value, lo, hi)
end

function Screen.loadSettings()
    local path = Screen.settingsPath()
    if path == nil or XMLFile == nil or fileExists == nil or not fileExists(path) then
        return
    end
    local S = Screen.settings
    pcall(function()
        local xml = XMLFile.load("EarthworksSettings", path)
        if xml == nil then
            return
        end
        local layout = tonumber(xml:getString("earthworks.layout"))
        if Screen.LAYOUTS[layout] ~= nil then
            S.layout = layout
        end
        for i = 1, 3 do
            local key = xml:getString("earthworks.slot" .. i)
            if Screen.VIEW_INFO[key] ~= nil then
                S.slots[i] = key
            end
        end
        S.above = tolerance(xml:getString("earthworks.greenAbove"), S.above)
        S.below = tolerance(xml:getString("earthworks.greenBelow"), S.below)
        S.yaw = number(xml:getString("earthworks.view3dYaw"), S.yaw, -180, 180)
        S.tilt = number(xml:getString("earthworks.view3dTilt"), S.tilt, Screen.TILT_MIN, Screen.TILT_MAX)
        for view, zoom in pairs(S.zooms) do -- view3dZoom, planZoom, ...
            S.zooms[view] = number(xml:getString("earthworks." .. view .. "Zoom"), zoom, Screen.ZOOM_MIN, Screen.ZOOM_MAX)
        end
        S.volume = number(xml:getString("earthworks.beepVolume"), S.volume, 0.1, 1)
        if Screen.POINT_NAMES[xml:getString("earthworks.guidePoint")] ~= nil then
            S.point = xml:getString("earthworks.guidePoint")
        end
        if Screen.LANGUAGE_NAMES[xml:getString("earthworks.language")] ~= nil then
            S.lang = xml:getString("earthworks.language")
        end
        local pin = xml:getString("earthworks.pin")
        if pin ~= nil and string.find(pin, "^%d%d%d%d$") then
            S.pin = pin
        end
        S.brightness = number(xml:getString("earthworks.brightness"), S.brightness, 0.3, 1.5)
        if Screen.CORNER_NAMES[xml:getString("earthworks.outsideCorner")] ~= nil then
            S.corner = xml:getString("earthworks.outsideCorner")
        end
        if Screen.SIZE_NAMES[xml:getString("earthworks.outsideSize")] ~= nil then
            S.size = xml:getString("earthworks.outsideSize")
        end
        local coupler = xml:getString("earthworks.tiltRotator") -- vroeger aan / uit (true = draaikantelstuk)
        if coupler == "true" or Screen.COUPLER_NAMES[coupler] ~= nil then
            S.rotator = coupler == "true" and "rotator" or coupler
        end
        if Screen.STYLE_NAMES[xml:getString("earthworks.style")] ~= nil then
            S.style = xml:getString("earthworks.style")
        end
        for key in string.gmatch(xml:getString("earthworks.off") or "", "%w+") do
            S.off[key] = true
        end
        for value in string.gmatch(xml:getString("earthworks.offsets") or "", "[%-%.%d]+") do
            if #S.offsets < Screen.OFFSETS_MAX and tonumber(value) ~= nil then
                S.offsets[#S.offsets + 1] = tonumber(value)
            end
        end
        local tile = 0
        for key in string.gmatch(xml:getString("earthworks.ribbon") or "", "%w+") do -- een onbekende naam toont een lege tegel
            tile = tile + 1
            if tile <= 8 then
                S.ribbon[tile] = key
            end
        end
        for key, name in pairs({ beep = "beep", overcut = "overcut", map = "showMap", line = "lineGuidance" }) do
            local v = xml:getString("earthworks." .. name)
            if v == "true" or v == "false" then
                S[key] = v == "true"
            end
        end
        xml:delete()
    end)
end

function Screen.saveSettings()
    local path = Screen.settingsPath()
    if path == nil or XMLFile == nil then
        return
    end
    local S = Screen.settings
    pcall(function()
        if createFolder ~= nil then
            createFolder(getUserProfileAppPath() .. "modSettings/")
        end
        local xml = XMLFile.create("EarthworksSettings", path, "earthworks")
        if xml ~= nil then
            xml:setString("earthworks.layout", tostring(S.layout))
            for i = 1, 3 do
                xml:setString("earthworks.slot" .. i, S.slots[i])
            end
            xml:setString("earthworks.greenAbove", string.format("%.2f", S.above))
            xml:setString("earthworks.greenBelow", string.format("%.2f", S.below))
            xml:setString("earthworks.view3dYaw", string.format("%.1f", S.yaw))
            xml:setString("earthworks.view3dTilt", string.format("%.1f", S.tilt))
            for view, zoom in pairs(S.zooms) do
                xml:setString("earthworks." .. view .. "Zoom", string.format("%.2f", zoom))
            end
            xml:setString("earthworks.beepVolume", string.format("%.1f", S.volume))
            xml:setString("earthworks.guidePoint", S.point)
            xml:setString("earthworks.language", S.lang)
            xml:setString("earthworks.pin", S.pin)
            xml:setString("earthworks.brightness", string.format("%.1f", S.brightness))
            xml:setString("earthworks.outsideCorner", S.corner)
            xml:setString("earthworks.outsideSize", S.size)
            xml:setString("earthworks.tiltRotator", S.rotator)
            xml:setString("earthworks.style", S.style)
            xml:setString("earthworks.ribbon", table.concat(S.ribbon, ","))
            xml:setString("earthworks.offsets", table.concat(S.offsets, ","))
            local off = {}
            for key, v in pairs(S.off) do
                off[#off + 1] = v and key or nil
            end
            xml:setString("earthworks.off", table.concat(off, ","))
            for key, name in pairs({ beep = "beep", overcut = "overcut", map = "showMap", line = "lineGuidance" }) do
                xml:setString("earthworks." .. name, tostring(S[key] == true))
            end
            xml:save()
            xml:delete()
        end
    end)
end

Screen.loadSettings()

-- Hoe ver d (m, + = boven het doel) buiten het groen ligt: 0 = op hoogte. nil zonder waarde.
function Screen.offGrade(d)
    if d == nil then
        return nil
    end
    return math.max(d > 0 and d - Screen.settings.above or -d - Screen.settings.below, 0)
end

-- De waarde van het meetpunt (cut = Earthworks.measure().cut). Bij twee punten het laagste van links en rechts, zodat
-- de kant die het eerst te diep gaat telt.
function Screen.guide(cut, point)
    if point ~= "two" then
        return cut[point]
    elseif cut.left ~= nil and cut.right ~= nil then
        return math.min(cut.left, cut.right)
    end
    return cut.left or cut.right
end

-- Te diep: een punt van de snijkant zit onder het groen
function Screen.isOvercut(cut)
    for _, key in ipairs({ "left", "center", "right" }) do
        if cut[key] ~= nil and cut[key] < -Screen.settings.below then
            return true
        end
    end
    return false
end

-- Seconden tussen twee piepjes en welk geluid, of nil = stil: snel en hoog te hoog, een doorlopende toon op hoogte,
-- traag en laag te laag, een snel alarm te diep. Alleen binnen het bereik van de lichtbalk.
function Screen.beepInterval(s)
    local B = Screen.BEEP
    if not Screen.settings.beep or s.m == nil then
        return nil
    elseif s.overcut then
        return B.overcut, "overcut"
    end
    local off = Screen.offGrade(s.guide)
    if off == nil or off > Screen.LIGHTBAR.n * Screen.BAR_STEP then
        return nil
    end
    local kind = off == 0 and "on" or s.guide > 0 and "above" or "below"
    if Screen.isOff(kind) then
        return nil
    end
    return B[kind], kind
end

Screen.samples = {} -- per soort het geladen geluid, of false als het niet laadde
function Screen.playBeep(kind)
    if Screen.samples[kind] == nil then
        Screen.samples[kind] = false
        local file = Screen.MOD_DIR .. Screen.BEEP.files[kind]
        local id = createSample ~= nil and createSample("earthworksBeep") or 0
        if id ~= 0 and loadSample(id, file, false) then
            setSampleGroup(id, AudioGroup.GUI)
            Screen.samples[kind] = id
        else
            Logging.warning("Earthworks: het piepje '%s' kon niet worden geladen.", file)
            if id ~= 0 then
                delete(id)
            end
        end
    end
    if Screen.samples[kind] then
        playSample(Screen.samples[kind], 1, Screen.settings.volume, 0, 0, 0)
    end
end

-- Elk beeld van het voertuig waar de speler in zit, ook zonder getekend scherm: bij een nieuwe meting (fresh) de kaart
-- bijhouden, en piepen
function Screen.listen(s, fresh)
    if fresh and s.m ~= nil then
        Earthworks.recordPass(s.m.edge, s.terrain)
    end
    local interval, kind = Screen.beepInterval(s)
    local now = getTimeSec()
    if interval ~= nil and now - (Screen.lastBeep or -math.huge) >= interval then
        Screen.playBeep(kind)
        Screen.lastBeep = now
    end
end

-- =====================================================================================================================
-- SCHERMVLAK (overgenomen van LoadAssist)
-- Alles in het assenstelsel van mainScreenNode, zodat het meebeweegt met de cabine. Twee manieren:
--   * hoek-nodes (<screen topLeftNode topRightNode bottomLeftNode>): drie lege nodes die in de GIANTS Editor op de
--     hoeken van het beeld zijn gezet. Midden, stand en maat komen dan precies daaruit.
--   * anders automatisch:
--       - midden en maat: de omsluitende bol van de vorm van mainScreenNode (straal = halve diagonaal) en de
--         verhouding breedte/hoogte, of <screen size>
--       - normaal (naar de bestuurder) en omhoog: de Z- en Y-as van alignNode, zonder alignNode die van mainScreenNode
-- Daarna draait roll het vlak en schuift offset het op (rechts, omhoog en naar de bestuurder).
-- =====================================================================================================================
-- Wereld-meters per eenheid langs (dx, dy, dz) in node: de node of zijn ouders kunnen geschaald zijn
function Screen.worldLength(node, dx, dy, dz)
    local ax, ay, az = localToWorld(node, 0, 0, 0)
    local bx, by, bz = localToWorld(node, dx, dy, dz)
    local len = math.sqrt((bx - ax) ^ 2 + (by - ay) ^ 2 + (bz - az) ^ 2)
    return len > 0.000001 and len or 1
end

-- -1 als node gespiegeld in de wereld staat (een oneven aantal negatieve schalen in de node en zijn ouders), anders 1.
-- Dan wijst rechts x omhoog, in de node uitgerekend, naar de achterkant van het beeld.
function Screen.handedness(node)
    local ox, oy, oz = localToWorld(node, 0, 0, 0)
    local ax, ay, az = localToWorld(node, 1, 0, 0)
    local bx, by, bz = localToWorld(node, 0, 1, 0)
    local cx, cy, cz = localToWorld(node, 0, 0, 1)
    ax, ay, az, bx, by, bz, cx, cy, cz = ax - ox, ay - oy, az - oz, bx - ox, by - oy, bz - oz, cx - ox, cy - oy, cz - oz
    local det = ax * (by * cz - bz * cy) - ay * (bx * cz - bz * cx) + az * (bx * cy - by * cx)
    return det < 0 and -1 or 1
end

-- Het vlak uit de drie hoek-nodes: rechts = linksboven -> rechtsboven, omhoog = linksonder -> linksboven (loodrecht op
-- rechts gemaakt), normaal = rechts x omhoog (naar de bestuurder), midden = halverwege rechtsboven en linksonder.
-- nil als er geen hoek-nodes zijn, of (met een waarschuwing) als ze niet bruikbaar zijn.
function Screen.frameFromCorners(cfg, node)
    local corners = cfg.corners or {}
    local tl, tr, bl = corners[1], corners[2], corners[3]
    if tl == nil and tr == nil and bl == nil then
        return nil
    end
    if not (exists(tl) and exists(tr) and exists(bl)) then
        Logging.warning("Earthworks: <screen> heeft topLeftNode, topRightNode en bottomLeftNode alle drie nodig; de hoek-nodes worden niet gebruikt.")
        return nil
    end
    local ax, ay, az = worldToLocal(node, getWorldTranslation(tl))
    local bx, by, bz = worldToLocal(node, getWorldTranslation(tr))
    local lx, ly, lz = worldToLocal(node, getWorldTranslation(bl))
    local rx, ry, rz, w = normalize(bx - ax, by - ay, bz - az)
    local vx, vy, vz = ax - lx, ay - ly, az - lz
    local d = vx * rx + vy * ry + vz * rz
    local ux, uy, uz, h = normalize(vx - d * rx, vy - d * ry, vz - d * rz)
    if w < 0.001 or h < 0.001 then
        Logging.warning("Earthworks: de hoek-nodes van <screen> liggen te dicht op elkaar of op één lijn; ze worden niet gebruikt.")
        return nil
    end
    local hand = Screen.handedness(node) -- in een gespiegelde node wijst rechts x omhoog van het beeld af
    local f = { cx = (bx + lx) * 0.5, cy = (by + ly) * 0.5, cz = (bz + lz) * 0.5,
                nx = hand * (ry * uz - rz * uy), ny = hand * (rz * ux - rx * uz), nz = hand * (rx * uy - ry * ux),
                rx = rx, ry = ry, rz = rz, ux = ux, uy = uy, uz = uz, w = w, h = h, source = "de hoek-nodes" }
    -- Zit de camera achter het vlak, dan zijn links en rechts (of boven en onder) verwisseld en staat het beeld gespiegeld
    local camera = getCamera ~= nil and getCamera() or 0
    if exists(camera) then
        local cx, cy, cz = worldToLocal(node, getWorldTranslation(camera))
        if (cx - f.cx) * f.nx + (cy - f.cy) * f.ny + (cz - f.cz) * f.nz < 0 then
            Logging.warning("Earthworks: de hoek-nodes van <screen> lijken verwisseld (links en rechts, of boven en onder); het beeld staat gespiegeld.")
        end
    end
    return f
end

-- Het vlak automatisch: midden en maat uit de vorm van het hoofdscherm, de stand uit alignNode of het hoofdscherm zelf
function Screen.frameFromShape(vehicle, node)
    local cfg = vehicle.spec_earthworks.screen
    if getShapeGeometryBoundingSphere == nil then
        return nil
    end
    local ok, cx, cy, cz, radius = pcall(getShapeGeometryBoundingSphere, node)
    if not ok or radius == nil or radius <= 0 then
        Logging.warning("Earthworks: het hoofdscherm heeft geen vorm; zet hoek-nodes in <screen>, anders wordt het scherm niet als lichtgevende laag getekend.")
        return nil
    end

    -- Normaal: de Z-as van alignNode, zonder alignNode die van het hoofdscherm zelf. Zit de schuine stand in de vorm
    -- (en niet in de node), dan klopt dat niet: zet dan hoek-nodes of een alignNode.
    local align = exists(cfg.alignNode) and cfg.alignNode or node
    local source = align == node and "mainScreenNode" or "alignNode"
    local nx, ny, nz = normalize(localDirectionToLocal(align, node, 0, 0, 1))
    if nx == 0 and ny == 0 and nz == 0 then
        Logging.warning("Earthworks: de stand van het scherm is niet te bepalen; zet hoek-nodes of alignNode in <screen>.")
        return nil
    end
    -- De camera in de cabine (binnen 3 m) zit altijd vóór het scherm
    local camera = getCamera ~= nil and getCamera() or 0
    if exists(camera) then
        local wx, wy, wz = getWorldTranslation(camera)
        local mx, my, mz = localToWorld(node, cx, cy, cz)
        local lx, ly, lz = worldToLocal(node, wx, wy, wz)
        local dx, dy, dz = lx - cx, ly - cy, lz - cz
        if (wx - mx) ^ 2 + (wy - my) ^ 2 + (wz - mz) ^ 2 < 9 and dx * nx + dy * ny + dz * nz < 0 then
            nx, ny, nz = -nx, -ny, -nz
        end
    end

    -- Omhoog: Y van dezelfde node, anders omhoog van het voertuig (ligt het scherm plat: vooruit), in het vlak gelegd
    local function inPlane(x, y, z)
        local d = x * nx + y * ny + z * nz
        return normalize(x - d * nx, y - d * ny, z - d * nz)
    end
    local ux, uy, uz, ulen = inPlane(localDirectionToLocal(align, node, 0, 1, 0))
    if ulen < 0.2 then
        ux, uy, uz, ulen = inPlane(localDirectionToLocal(vehicle.rootNode, node, 0, 1, 0))
    end
    if ulen < 0.2 then
        ux, uy, uz, ulen = inPlane(localDirectionToLocal(vehicle.rootNode, node, 0, 0, 1))
    end
    if ulen < 0.000001 then
        Logging.warning("Earthworks: kan 'omhoog' van het scherm niet bepalen; het scherm wordt niet als lichtgevende laag getekend.")
        return nil
    end
    -- Rechts = omhoog x normaal; in een gespiegelde node andersom, anders staat het beeld in spiegelschrift
    local hand = Screen.handedness(node)
    local rx, ry, rz = normalize(hand * (uy * nz - uz * ny), hand * (uz * nx - ux * nz), hand * (ux * ny - uy * nx))

    -- Maat: <screen size> in meter, anders uit de straal (halve diagonaal) en de verhouding breedte/hoogte
    local w, h
    if cfg.size ~= nil then
        w, h = cfg.size[1] / Screen.worldLength(node, rx, ry, rz), cfg.size[2] / Screen.worldLength(node, ux, uy, uz)
    else
        local a = math.max(cfg.aspect, 0.01)
        w, h = 2 * radius * a / math.sqrt(1 + a * a), 2 * radius / math.sqrt(1 + a * a)
    end
    return { cx = cx, cy = cy, cz = cz, nx = nx, ny = ny, nz = nz, rx = rx, ry = ry, rz = rz, ux = ux, uy = uy, uz = uz,
             w = w, h = h, source = string.format("de vorm (straal %.4f), stand uit %s", radius, source) }
end

function Screen.computeFrame(vehicle)
    local spec = vehicle.spec_earthworks
    local cfg = spec.screen
    cfg.frameDone, cfg.frame = true, nil
    local node = spec.mainScreenNode
    if not exists(node) or localDirectionToLocal == nil then
        Logging.warning("Earthworks: <earthworks mainScreenNode> ontbreekt; het scherm wordt niet getekend.")
        return
    end
    local f = Screen.frameFromCorners(cfg, node) or Screen.frameFromShape(vehicle, node)
    if f == nil then
        return
    end
    local cx, cy, cz, nx, ny, nz = f.cx, f.cy, f.cz, f.nx, f.ny, f.nz
    local rx, ry, rz, ux, uy, uz = f.rx, f.ry, f.rz, f.ux, f.uy, f.uz
    if cfg.roll ~= 0 then -- rechts en omhoog samen in het vlak draaien
        local c, s = math.cos(math.rad(cfg.roll)), math.sin(math.rad(cfg.roll))
        rx, ry, rz, ux, uy, uz = rx * c + ux * s, ry * c + uy * s, rz * c + uz * s, ux * c - rx * s, uy * c - ry * s, uz * c - rz * s
    end
    if cfg.offset ~= nil then -- in meter, ook als de node geschaald is
        local o1 = cfg.offset[1] / Screen.worldLength(node, rx, ry, rz)
        local o2 = cfg.offset[2] / Screen.worldLength(node, ux, uy, uz)
        local o3 = (cfg.offset[3] or 0) / Screen.worldLength(node, nx, ny, nz)
        cx, cy, cz = cx + o1 * rx + o2 * ux + o3 * nx, cy + o1 * ry + o2 * uy + o3 * ny, cz + o1 * rz + o2 * uz + o3 * nz
    end

    -- Wereld-meters per eenheid van het vlak, voor de lettergrootte en de maat in de log
    local wpuU, wpuV = Screen.worldLength(node, rx, ry, rz), Screen.worldLength(node, ux, uy, uz)
    cfg.frame = { node = node, cx = cx, cy = cy, cz = cz, nx = nx, ny = ny, nz = nz, rx = rx, ry = ry, rz = rz,
                  ux = ux, uy = uy, uz = uz, meshW = f.w, meshH = f.h, wpuU = wpuU, wpuV = wpuV }
    Logging.info("Earthworks: scherm %.4f x %.4f m uit %s; midden %.4f %.4f %.4f, normaal %.3f %.3f %.3f, omhoog %.3f %.3f %.3f",
        f.w * wpuU, f.h * wpuV, f.source, cx, cy, cz, nx, ny, nz, ux, uy, uz)
end

-- =====================================================================================================================
-- TEKENVLAK
-- Punten op het schermvlak (u = rechts, v = omhoog, vanuit het midden) gaan via een homografie door de vier
-- geprojecteerde hoeken naar het beeld. Elk vlak wordt een paar gedraaide overlays (setOverlayRotation); grote vlakken
-- worden in tegels geknipt zodat elke tegel op minder dan 0,3 pixel na recht is. Afbeeldingen krijgen per hoek de
-- exacte texturecoördinaat. Overgenomen van LoadAssist (createCanvas). Geeft nil als het scherm niet in beeld is.
-- Zit de camera zo dicht op het scherm dat een hoek ernaast of erachter valt, dan komt de homografie uit een kleiner vak
-- van het scherm dat er wel helemaal voor ligt: die geldt voor het hele vlak. Wat achter de camera ligt valt weg.
-- =====================================================================================================================
local CORNERS = { { 1, 1 }, { 1, -1 }, { -1, 1 }, { -1, -1 } }
local TOLERANCE = 0.3 -- pixels
local Q_MIN = 0.02     -- zo dicht (deel van de grootste diepte) bij het vlak van de camera wordt niets meer getekend
local SPLIT_MAX = 6    -- zo vaak wordt een vlak gehalveerd dat deels achter de camera ligt

-- flat = { x, y, w, h } in pixels op het beeld (linksonder, y omhoog): een plat vak zonder schermvlak (het menu)
function Screen.createCanvas(frame, brightness, flat)
    local W, H = g_screenWidth, g_screenHeight
    local cw, ch, x0, y0, x1, y1, x2, y2, x3, y3
    local part, u0, v0 = 1, nil, nil -- de vier punten hieronder: een vak van part x het scherm met (u0, v0) linksonder
    if flat ~= nil then
        cw, ch = flat.w, flat.h
        x0, y0, x1, y1, x2, y2, x3, y3 = flat.x, flat.y, flat.x + cw, flat.y, flat.x + cw, flat.y + ch, flat.x, flat.y + ch
    else
        cw, ch = frame.meshW, frame.meshH
        local function projectPx(u, v)
            local wx, wy, wz = localToWorld(frame.node, frame.cx + u * frame.rx + v * frame.ux, frame.cy + u * frame.ry + v * frame.uy,
                                            frame.cz + u * frame.rz + v * frame.uz)
            local sx, sy, sz = project(wx, wy, wz)
            if sx == nil or sz == nil or sz <= 0 or sz >= 1 then
                return nil
            end
            return sx * W, sy * H
        end
        local function corners(k, u, v) -- het vak van k x het scherm met (u, v) linksonder
            part, u0, v0 = k, u, v
            x0, y0 = projectPx(u, v)
            x1, y1 = projectPx(u + k * cw, v)
            x2, y2 = projectPx(u + k * cw, v + k * ch)
            x3, y3 = projectPx(u, v + k * ch)
            return x0 ~= nil and x1 ~= nil and x2 ~= nil and x3 ~= nil
        end
        local found = corners(1, -cw * 0.5, -ch * 0.5)
        for _, k in ipairs({ 0.5, 0.25, 0.125 }) do
            for _, c in ipairs(CORNERS) do
                found = found or corners(k, c[1] * cw * 0.5 - (c[1] > 0 and k * cw or 0), c[2] * ch * 0.5 - (c[2] > 0 and k * ch or 0))
            end
        end
        if not found then
            return nil
        end
    end
    u0, v0 = u0 or -cw * 0.5, v0 or -ch * 0.5
    local minX, maxX = math.min(x0, x1, x2, x3), math.max(x0, x1, x2, x3)
    local minY, maxY = math.min(y0, y1, y2, y3), math.max(y0, y1, y2, y3)
    if part == 1 and (maxX < 0 or minX > W or maxY < 0 or minY > H or math.max(maxX - minX, maxY - minY) < 24) then
        return nil -- buiten beeld, of te klein om iets te lezen
    end

    -- Homografie van het eenheidsvierkant (s, t) naar de vier hoeken (Heckbert); s = (u - u0) / (part * cw), t = (v - v0) / (part * ch)
    local sumX, sumY = x0 - x1 + x2 - x3, y0 - y1 + y2 - y3
    local dx1, dx2, dy1, dy2 = x1 - x2, x3 - x2, y1 - y2, y3 - y2
    local den = dx1 * dy2 - dx2 * dy1
    if math.abs(den) < 0.000001 then
        return nil
    end
    local hg = (sumX * dy2 - sumY * dx2) / den
    local hh = (dx1 * sumY - dy1 * sumX) / den
    local ha, hb, hc = x1 - x0 + hg * x1, x3 - x0 + hh * x3, x0
    local hd, he, hf = y1 - y0 + hg * y1, y3 - y0 + hh * y3, y0
    local invW, invH = 1 / (part * cw), 1 / (part * ch)
    local function toPx(u, v)
        local s, t = (u - u0) * invW, (v - v0) * invH
        local q = hg * s + hh * t + 1 -- de diepte: groter dan 0 is voor de camera
        return (ha * s + hb * t + hc) / q, (hd * s + he * t + hf) / q, q
    end
    -- Van heel dichtbij is alles groot: dan mag een tegel 1 pixel en een strook 2 pixels afwijken, dat scheelt veel vlakken
    local fine = math.max(H / 1080, 1) -- op 4K is een pixel half zo groot: even fijn als full HD is genoeg
    local tolerance, step, overlap = TOLERANCE * fine, 0.75 * fine, 0.35 * fine
    if part < 1 then
        tolerance, step, overlap = fine, 2 * fine, fine
    end
    local qMin = 0
    for _, k in ipairs(CORNERS) do
        local _, _, q = toPx(k[1] * cw * 0.5, k[2] * ch * 0.5)
        qMin = math.max(qMin, q * Q_MIN)
    end
    local allVisible = part == 1 and minX >= 0 and maxX <= W and minY >= 0 and maxY <= H -- het hele glas is in beeld
    -- Het vak om (u, v) met de zijden e1 en e2: hidden = helemaal buiten beeld of achter de camera, cut = deels erachter
    local function visible(u, v, e1u, e1v, e2u, e2v)
        local left, right, below, above, behind = 0, 0, 0, 0, 0
        for _, k in ipairs(CORNERS) do
            local x, y, q = toPx(u + (k[1] * e1u + k[2] * e2u) * 0.5, v + (k[1] * e1v + k[2] * e2v) * 0.5)
            x, y = x * q, y * q -- zonder de deling klopt de vergelijking ook achter de camera
            left, right = left + (x < 0 and 1 or 0), right + (x > W * q and 1 or 0)
            below, above = below + (y < 0 and 1 or 0), above + (y > H * q and 1 or 0)
            behind = behind + (q < qMin and 1 or 0)
        end
        return left == 4 or right == 4 or below == 4 or above == 4 or behind == 4, behind > 0
    end

    local rotated = {}
    local pixels, count, red, green, blue, alpha = nil, 0, 1, 1, 1, 1 -- zie cv.record

    -- Texturecoördinaten van de huidige tegel: punt op het beeld -> (s, t) via de omgekeerde (affiene) afbeelding
    local tCx, tCy, tAx, tAy, tBx, tBy, tDet, tS0, tS1, tT0, tT1 = 0, 0, 1, 0, 0, 1, 1, 0, 1, 0, 1
    local hasTex = false
    local function texAt(px, py)
        local dx, dy = px - tCx, py - tCy
        local a = (dx * tBy - dy * tBx) / tDet
        local b = (tAx * dy - tAy * dx) / tDet
        return tS0 + (a + 0.5) * (tS1 - tS0), tT0 + (b + 0.5) * (tT1 - tT0)
    end

    -- Eén rechthoek op het beeld: midden (cx, cy), richting (ex, ey), lengte L langs die richting en dikte T (pixels).
    -- setOverlayRotation draait tegen de klok in om het opgegeven punt (hier het midden).
    local function rectPx(ovl, cx, cy, ex, ey, L, T)
        local pw, ph = L / W, T / H
        local rx, ry = (math.abs(ex) * L + math.abs(ey) * T) * 0.5, (math.abs(ey) * L + math.abs(ex) * T) * 0.5
        if cx + rx < 0 or cx - rx > W or cy + ry < 0 or cy - ry > H then
            return -- buiten beeld
        end
        local s1, t1, s2, t2, s3, t3, s4, t4 = false, nil, nil, nil, nil, nil, nil, nil
        if hasTex then
            -- hoeken: linksonder, linksboven, rechtsonder, rechtsboven (na het draaien)
            local hx, hy = ex * L * 0.5, ey * L * 0.5
            local vx, vy = -ey * T * 0.5, ex * T * 0.5
            s1, t1 = texAt(cx - hx - vx, cy - hy - vy)
            s2, t2 = texAt(cx - hx + vx, cy - hy + vy)
            s3, t3 = texAt(cx + hx - vx, cy + hy - vy)
            s4, t4 = texAt(cx + hx + vx, cy + hy + vy)
            setOverlayUVs(ovl, s1, t1, s2, t2, s3, t3, s4, t4)
        end
        local rot, x, y = math.atan2(ey, ex), cx / W - pw * 0.5, cy / H - ph * 0.5
        setOverlayRotation(ovl, rot, pw * 0.5, ph * 0.5)
        rotated[ovl] = true
        renderOverlay(ovl, x, y, pw, ph)
        if pixels ~= nil then
            local P, n = pixels, count
            P[n + 1], P[n + 2], P[n + 3], P[n + 4], P[n + 5], P[n + 6], P[n + 7], P[n + 8], P[n + 9], P[n + 10] = ovl, red, green, blue, alpha, rot, x, y, pw, ph
            P[n + 11], P[n + 12], P[n + 13], P[n + 14], P[n + 15], P[n + 16], P[n + 17], P[n + 18] = s1, t1 or 0, s2 or 0, t2 or 0, s3 or 0, t3 or 0, s4 or 0, t4 or 0
            count = n + 18
        end
    end

    -- Een parallellogram met midden C en zijden A en B (pixels), gedraaid langs de langste zijde. Loopt het scheef, dan
    -- in stroken: bij een echte rand (edgeA / edgeB) verspringen die hooguit 0,75 pixel; bij letters (texSafe) mag een
    -- strook hooguit dat deel van het lettervak buiten het vlak laten zien, anders komt er een stukje buurletter mee.
    -- Een dekkende tegel binnen een groot vlak wordt zoveel langer dat hij zijn schuine kanten helemaal dekt; de buurtegel
    -- tekent daar dezelfde inhoud, en zonder dat bleven er driehoekjes open naast de stroken van de randtegels.
    local function para(ovl, Cx, Cy, Ax, Ay, Bx, By, edgeA, edgeB, opaque, texSafe, texSafeB, wide)
        local la2, lb2 = Ax * Ax + Ay * Ay, Bx * Bx + By * By
        if la2 < 0.09 or lb2 < 0.09 then
            return -- kleiner dan een derde pixel
        end
        local Lx, Ly, Sx, Sy, edge = Ax, Ay, Bx, By, edgeA
        if lb2 > la2 then
            Lx, Ly, Sx, Sy, edge, texSafe = Bx, By, Ax, Ay, edgeB, texSafeB
        end
        local lenL = math.sqrt(Lx * Lx + Ly * Ly)
        local ex, ey = Lx / lenL, Ly / lenL
        local sPar = Sx * ex + Sy * ey            -- deel van S langs L (= scheefheid)
        local thick = math.abs(Sx * ey - Sy * ex) -- deel van S loodrecht op L (= echte dikte)
        if thick < 0.3 then
            return
        end
        local m = 1
        if wide then -- de lege rand is zo ruim dat een strook zijn scheve kanten helemaal mag dekken
            m = math.ceil(math.abs(sPar) / (texSafe * lenL))
            lenL = lenL + math.abs(sPar) / math.clamp(m, 1, 200)
        elseif texSafe ~= nil then
            m = math.ceil(math.abs(sPar) / (2 * texSafe * lenL))
        elseif edge then
            m = math.ceil(math.abs(sPar) / step)
        end
        m = math.clamp(m, 1, 200)
        local T = thick / m + ((m > 1 and (opaque or wide)) and 0.2 or 0)
        if m == 1 and opaque and not edge and texSafe == nil then
            lenL = lenL + math.abs(sPar)
        end
        for j = 0, m - 1 do
            local f = (j + 0.5) / m - 0.5
            rectPx(ovl, Cx + f * Sx, Cy + f * Sy, ex, ey, lenL, T)
        end
    end

    -- Een rechthoek op het schermvlak: midden (u, v), breedte w, hoogte h, gedraaid over rot. tex = {s0, t0, s1, t1}:
    -- de texture van linksonder tot rechtsboven (in de eigen stand van de rechthoek), of nil voor een effen vlak.
    -- soft = een letter (rond de letter is de afbeelding leeg en er liggen andere letters naast). wide = de driehoek: leeg
    -- tot een halve breedte buiten het vakje.
    local item
    function item(ovl, u, v, w, h, rot, tex, soft, opaque, level, wide)
        local c, s = math.cos(rot or 0), math.sin(rot or 0)
        local e1u, e1v = w * c, w * s
        local e2u, e2v = -h * s, h * c
        local hidden, cut = false, false
        if not allVisible then
            hidden, cut = visible(u, v, e1u, e1v, e2u, e2v)
        end
        if hidden then
            return
        end
        if cut then -- in vieren, tot elk stuk er helemaal voor of achter ligt; de stukken overlappen een fractie tegen naadjes
            level = level or 0
            if level < SPLIT_MAX then
                local o = (opaque or tex ~= nil) and 0.004 or 0
                for _, k in ipairs(CORNERS) do
                    local a, b = k[1] * (0.25 - o * 0.5), k[2] * (0.25 - o * 0.5) -- het midden van dit stuk
                    local half = 0.25 + o * 0.5
                    local part4 = tex and { tex[1] + (0.5 + a - half) * (tex[3] - tex[1]), tex[2] + (0.5 + b - half) * (tex[4] - tex[2]),
                                            tex[1] + (0.5 + a + half) * (tex[3] - tex[1]), tex[2] + (0.5 + b + half) * (tex[4] - tex[2]) }
                    item(ovl, u + a * e1u + b * e2u, v + a * e1v + b * e2v, w * half * 2, h * half * 2, rot, part4, soft, opaque, level + 1, wide)
                end
            end
            return
        end
        local n = 1
        local cx, cy = toPx(u, v)
        local ax1, ay1 = toPx(u + e1u * 0.5, v + e1v * 0.5)
        local ax0, ay0 = toPx(u - e1u * 0.5, v - e1v * 0.5)
        local bx1, by1 = toPx(u + e2u * 0.5, v + e2v * 0.5)
        local bx0, by0 = toPx(u - e2u * 0.5, v - e2v * 0.5)
        local Ax, Ay, Bx, By = (ax1 - ax0) * 0.5, (ay1 - ay0) * 0.5, (bx1 - bx0) * 0.5, (by1 - by0) * 0.5
        local err = 0
        for _, k in ipairs(CORNERS) do
            local qx, qy = toPx(u + (k[1] * e1u + k[2] * e2u) * 0.5, v + (k[1] * e1v + k[2] * e2v) * 0.5)
            local ex, ey = qx - (cx + k[1] * Ax + k[2] * Bx), qy - (cy + k[1] * Ay + k[2] * By)
            err = math.max(err, math.sqrt(ex * ex + ey * ey))
        end
        local nb = 1 -- n tegels langs e1, nb langs e2
        if err > tolerance then
            n = math.min(10, math.ceil(math.sqrt(err / tolerance)))
            -- de afwijking langs elke zijde apart, en die van de hoeken: langs de korte zijde (een lijn) zijn er minder nodig
            local ea = math.sqrt((ax1 + ax0 - 2 * cx) ^ 2 + (ay1 + ay0 - 2 * cy) ^ 2) * 0.5
            local eb = math.sqrt((bx1 + bx0 - 2 * cx) ^ 2 + (by1 + by0 - 2 * cy) ^ 2) * 0.5
            local across = Ax * Ax + Ay * Ay < Bx * Bx + By * By -- e1 is de korte zijde
            if across then
                ea, eb = eb, ea
            end
            local corner = math.max(err - ea - eb, 0)
            while nb < n and ea / (n * n) + eb / (nb * nb) + corner / (n * nb) > tolerance do
                nb = nb + 1
            end
            if across then
                n, nb = nb, n
            end
        end
        hasTex = tex ~= nil
        -- Buiten het venster van een letter is minstens 2% leeg: boven de rand van het vakje, onder het stukje rand
        -- dat over is plus de lege bovenkant van het vakje eronder
        local safe = wide and 0.45 or (soft and hasTex) and 0.02 or nil
        local grow = (n > 1 or nb > 1) and overlap or 0                  -- tegels een fractie laten overlappen tegen naadjes
        local h1u, h1v, h2u, h2v = e1u * 0.5 / n, e1v * 0.5 / n, e2u * 0.5 / nb, e2v * 0.5 / nb
        for i = 0, n - 1 do
            for j = 0, nb - 1 do
                local fa, fb = (i + 0.5) / n - 0.5, (j + 0.5) / nb - 0.5
                local tu, tv = u + fa * e1u + fb * e2u, v + fa * e1v + fb * e2v
                local Cx, Cy = toPx(tu, tv)
                local px1, py1 = toPx(tu + h1u, tv + h1v)
                local px0, py0 = toPx(tu - h1u, tv - h1v)
                local qx1, qy1 = toPx(tu + h2u, tv + h2v)
                local qx0, qy0 = toPx(tu - h2u, tv - h2v)
                local TAx, TAy, TBx, TBy = px1 - px0, py1 - py0, qx1 - qx0, qy1 - qy0
                local ok = true
                if hasTex then
                    tCx, tCy, tAx, tAy, tBx, tBy = Cx, Cy, TAx, TAy, TBx, TBy
                    tDet = TAx * TBy - TAy * TBx
                    ok = math.abs(tDet) > 0.000001
                    tS0 = tex[1] + (i / n) * (tex[3] - tex[1])
                    tS1 = tex[1] + ((i + 1) / n) * (tex[3] - tex[1])
                    tT0 = tex[2] + (j / nb) * (tex[4] - tex[2])
                    tT1 = tex[2] + ((j + 1) / nb) * (tex[4] - tex[2])
                end
                if ok then
                    if grow > 0 then
                        local la, lb = math.sqrt(TAx * TAx + TAy * TAy), math.sqrt(TBx * TBx + TBy * TBy)
                        if la > 0 and lb > 0 then
                            TAx, TAy = TAx * (1 + 2 * grow / la), TAy * (1 + 2 * grow / la)
                            TBx, TBy = TBx * (1 + 2 * grow / lb), TBy * (1 + 2 * grow / lb)
                        end
                    end
                    para(ovl, Cx, Cy, TAx, TAy, TBx, TBy, i == 0 or i == n - 1, j == 0 or j == nb - 1, opaque, safe and safe * n, safe and safe * nb, wide)
                end
            end
        end
        hasTex = false
    end

    brightness = brightness or 1
    local function light(x)
        return math.min(x * brightness, 1)
    end
    local pixel = Screen.getPixel()
    local bx, by = toPx(u0 + part * cw * 0.5, v0)
    local tx, ty = toPx(u0 + part * cw * 0.5, v0 + part * ch)
    -- pixelHeight = de hoogte van het scherm op het beeld, voor de keuze van de lettergrootte en de dunste lijn
    local cv = { width = cw, height = ch, pixelHeight = math.sqrt((tx - bx) ^ 2 + (ty - by) ^ 2) / part, corners = { x0, y0, x1, y1, x2, y2, x3, y3, part } }

    -- Een rechthoek in kleur { r, g, b, a } op het schermvlak: midden (u, v), breedte w, hoogte h, gedraaid over rot.
    -- Zonder ovl een effen vlak; met ovl en tex = { s0, t0, s1, t1 } dat stuk van de afbeelding (een vorm of een letter).
    -- tex.wide: de driehoek van g.fill, met ruime lege randen.
    function cv.draw(color, u, v, w, h, rot, ovl, tex)
        local a = color[4] or 1
        ovl = ovl or pixel
        if ovl == nil or a <= 0 then
            return
        end
        red, green, blue, alpha = light(color[1]), light(color[2]), light(color[3]), a
        setOverlayColor(ovl, red, green, blue, a)
        item(ovl, u, v, w, h, rot or 0, tex, tex ~= nil, tex == nil and a >= 1, nil, tex ~= nil and tex.wide)
    end

    -- Zolang het glas op dezelfde plek op het beeld ligt, hoeft het omrekenen naar pixels maar één keer: record(list) onthoudt
    -- vanaf nu elke rechthoek (18 waarden) in list, record(nil) stopt en geeft het aantal waarden; play tekent ze opnieuw.
    function cv.record(list)
        local n = count
        pixels, count = list, 0
        return n
    end
    function cv.play(P, n)
        for i = 1, n, 18 do
            local o, j = P[i], i - 18 -- de stroken van één vlak hebben dezelfde kleur
            if i == 1 or P[j] ~= o or P[j + 1] ~= P[i + 1] or P[j + 2] ~= P[i + 2] or P[j + 3] ~= P[i + 3] or P[j + 4] ~= P[i + 4] then
                setOverlayColor(o, P[i + 1], P[i + 2], P[i + 3], P[i + 4])
            end
            if P[i + 10] then
                setOverlayUVs(o, P[i + 10], P[i + 11], P[i + 12], P[i + 13], P[i + 14], P[i + 15], P[i + 16], P[i + 17])
            end
            setOverlayRotation(o, P[i + 5], P[i + 8] * 0.5, P[i + 9] * 0.5)
            rotated[o] = true
            renderOverlay(o, P[i + 6], P[i + 7], P[i + 8], P[i + 9])
        end
    end

    -- Draaiing staat per overlay; terugzetten zodat een volgend gebruik weer recht begint
    function cv.finish()
        for ovl, _ in pairs(rotated) do
            setOverlayRotation(ovl, 0, 0, 0)
        end
    end

    return cv
end

-- =====================================================================================================================
-- TEKENGEREEDSCHAP: alles in pixels van het voorbeeldscherm (linksboven = 0 0, y naar beneden)
-- =====================================================================================================================
local function clipEdge(p, q, t0, t1)
    if p == 0 then
        return q >= 0, t0, t1
    end
    local t = q / p
    if p < 0 then
        if t > t1 then
            return false, t0, t1
        end
        return true, math.max(t0, t), t1
    end
    if t < t0 then
        return false, t0, t1
    end
    return true, t0, math.min(t1, t)
end

-- Het stuk van het lijnstuk (xa, ya)-(xb, yb) binnen het vak (x0, y0)-(x1, y1), of nil als het er helemaal buiten valt
-- (Liang-Barsky). De overlays kennen geen uitsnede, dus elke lijn in een aanzicht wordt zo op zijn vak afgeknipt.
function Screen.clip(xa, ya, xb, yb, x0, y0, x1, y1)
    local dx, dy = xb - xa, yb - ya
    local ok, t0, t1 = clipEdge(-dx, xa - x0, 0, 1)
    if ok then
        ok, t0, t1 = clipEdge(dx, x1 - xa, t0, t1)
    end
    if ok then
        ok, t0, t1 = clipEdge(-dy, ya - y0, t0, t1)
    end
    if ok then
        ok, t0, t1 = clipEdge(dy, y1 - ya, t0, t1)
    end
    if not ok then
        return nil
    end
    return xa + t0 * dx, ya + t0 * dy, xa + t1 * dx, ya + t1 * dy
end

-- Het deel van de bolle veelhoek pts = { x1, y1, x2, y2, ... } binnen het vak (x0, y0)-(x1, y1) (Sutherland-Hodgman)
function Screen.clipPoly(pts, x0, y0, x1, y1)
    local inside = true -- meestal valt er niets te knippen
    for i = 1, #pts, 2 do
        if pts[i] < x0 or pts[i] > x1 or pts[i + 1] < y0 or pts[i + 1] > y1 then
            inside = false
            break
        end
    end
    if inside then
        return pts
    end
    for _, e in ipairs({ { 1, x0, 1 }, { 1, x1, -1 }, { 0, y0, 1 }, { 0, y1, -1 } }) do
        local off, bound, sign = e[1], e[2], e[3] -- off 1: de x (op 2i - 1), off 0: de y (op 2i); sign: welke kant blijft
        local out, n = {}, #pts / 2
        for i = 1, n do
            local j = i % n + 1
            local a, b = pts[2 * i - off], pts[2 * j - off]
            local ain, bin = (a - bound) * sign >= 0, (b - bound) * sign >= 0
            if ain then
                out[#out + 1] = pts[2 * i - 1]
                out[#out + 1] = pts[2 * i]
            end
            if ain ~= bin then
                local f = (bound - a) / (b - a)
                out[#out + 1] = pts[2 * i - 1] + (pts[2 * j - 1] - pts[2 * i - 1]) * f
                out[#out + 1] = pts[2 * i] + (pts[2 * j] - pts[2 * i]) * f
            end
        end
        pts = out
        if #pts < 6 then
            return pts
        end
    end
    return pts
end

-- De elleboog van een arm van twee delen (55% en 45%) tussen het draaipunt (px, py) en de punt (tx, ty), boven de
-- rechte lijn ertussen. De echte maten van giek en lepelsteel zijn niet bekend; zo knikt de arm op het scherm wel mee.
-- arm: giek en steel samen minstens zo lang (standaard drie kwart van REACH).
function Screen.elbow(px, py, tx, ty, arm)
    local dx, dy = tx - px, ty - py
    local d = math.max(math.sqrt(dx * dx + dy * dy), 0.01)
    local total = math.max(d * 1.05, arm or Screen.REACH * 0.75)
    local l1, l2 = total * 0.55, total * 0.45
    local a = math.min((l1 * l1 - l2 * l2 + d * d) / (2 * d), l1)
    local h = math.sqrt(math.max(l1 * l1 - a * a, 0))
    local nx, ny = -dy / d, dx / d
    if ny < 0 then
        nx, ny = -nx, -ny
    end
    return px + dx / d * a + nx * h, py + dy / d * a + ny * h
end

-- Zelfcontrole van het knippen en de elleboog (zuiver rekenwerk; een fout hier stopt het laden met een duidelijke regel)
do
    local a, b, c, d = Screen.clip(-5, 5, 15, 5, 0, 0, 10, 10)
    assert(a == 0 and b == 5 and c == 10 and d == 5, "Earthworks: Screen.clip knipt een lijn door het vak verkeerd af")
    assert(Screen.clip(-5, -5, -1, 20, 0, 0, 10, 10) == nil, "Earthworks: Screen.clip laat een lijn buiten het vak door")
    local ex, ey = Screen.elbow(0, 0, 5, 0)
    local l1 = Screen.REACH * 0.75 * 0.55
    assert(ey > 0 and math.abs(math.sqrt(ex * ex + ey * ey) - l1) < 0.0001, "Earthworks: Screen.elbow klopt niet")
    local p = Screen.clipPoly({ -5, -5, 5, -5, 5, 5, -5, 5 }, 0, 0, 10, 10)
    assert(#p == 8 and math.min(p[1], p[3], p[5], p[7]) == 0 and math.max(p[2], p[4], p[6], p[8]) == 5, "Earthworks: Screen.clipPoly knipt verkeerd")
end

-- Het tekengereedschap voor één beeld. Maten in pixels van het voorbeeldscherm; rot in radialen, tegen de klok in.
function Screen.createPen(cv)
    -- Het beeld vult het hele glas: heeft dat niet precies 571 : 365, dan rekt het beeld mee (geen zwarte randen)
    local sx, sy = cv.width / Screen.REF_W, cv.height / Screen.REF_H
    local ox, oy = cv.width * 0.5, cv.height * 0.5
    local scale = cv.pixelHeight / cv.height * sy -- pixels op het beeld per pixel van het voorbeeldscherm
    local hair = 1.2 / math.max(scale, 0.01)    -- een dunnere lijn valt weg
    local shapes = Screen.getImage(Screen.MOD_DIR .. Screen.SHAPE_FILE)
    local g = {}

    -- Rechthoek om het midden (cx, cy); met shape (DISC, TRIANGLE of ROUNDED) die vorm in plaats van een effen vlak
    function g.box(cx, cy, w, h, color, rot, shape)
        local tex = (shape ~= nil and shapes ~= nil) and SHAPES[shape] or nil
        cv.draw(color, cx * sx - ox, oy - cy * sy, w * sx, h * sy, rot, tex ~= nil and shapes or nil, tex)
    end

    -- Rechthoek vanaf linksboven (x, y)
    function g.rect(x, y, w, h, color)
        g.box(x + w * 0.5, y + h * 0.5, w, h, color)
    end

    -- Lijn van dikte t; een halve dikte langer aan elk eind, zodat een geknikte lijn dicht blijft
    function g.line(xa, ya, xb, yb, t, color)
        t = math.max(t, hair)
        local du, dv = (xb - xa) * sx, (ya - yb) * sy
        cv.draw(color, (xa + xb) * 0.5 * sx - ox, oy - (ya + yb) * 0.5 * sy,
                math.sqrt(du * du + dv * dv) + t * sy, t * sy, math.atan2(dv, du))
    end

    -- Gevulde bolle veelhoek pts = { x1, y1, x2, y2, ... }; met v alleen het deel binnen dat vak. Getekend als stroken
    -- langs de langste zijde, zo dun dat de schuine randen hooguit een paar tiende pixel verspringen; zijn dat er veel, dan
    -- als driehoeken (g.fill).
    local pxu = cv.pixelHeight / cv.height -- pixels op het beeld per eenheid van het tekenvlak
    function g.poly(pts, color, v)
        if v ~= nil then
            pts = Screen.clipPoly(pts, v.x, v.y, v.x + v.w, v.y + v.h)
        end
        local n = #pts / 2
        if n < 3 then
            return
        end
        local u, w = {}, {}
        for i = 1, n do -- naar het tekenvlak (midden = 0 0, y omhoog)
            u[i], w[i] = pts[2 * i - 1] * sx - ox, oy - pts[2 * i] * sy
        end
        local ex, ey, best = 1, 0, 0
        for i = 1, n do
            local j = i % n + 1
            local du, dv = u[j] - u[i], w[j] - w[i]
            if du * du + dv * dv > best then
                best, ex, ey = du * du + dv * dv, du, dv
            end
        end
        if best <= 0 then
            return
        end
        best = math.sqrt(best)
        ex, ey = ex / best, ey / best
        local s, t, t0, t1 = {}, {}, math.huge, -math.huge -- s langs de langste zijde, t loodrecht erop
        for i = 1, n do
            s[i], t[i] = u[i] * ex + w[i] * ey, w[i] * ex - u[i] * ey
            t0, t1 = math.min(t0, t[i]), math.max(t1, t[i])
        end
        local H, slope = t1 - t0, 0
        if H * pxu < 0.3 then
            return
        end
        for i = 1, n do
            local j = i % n + 1
            local dt = math.abs(t[j] - t[i])
            if dt > 1e-9 then
                slope = math.max(slope, math.abs(s[j] - s[i]) / dt)
            end
        end
        local m = math.clamp(math.ceil(H * pxu * slope / 0.75), 1, math.clamp(math.floor(H * pxu), 1, 100))
        if m > 3 * (n - 2) and (color[4] or 1) >= 1 then
            g.fill(pts, color)
            return
        end
        local T = H / m
        for k = 0, m - 1 do
            local tc, lo, hi = t0 + (k + 0.5) * T, math.huge, -math.huge
            for i = 1, n do
                local j = i % n + 1
                if t[i] ~= t[j] and (t[i] - tc) * (t[j] - tc) <= 0 then
                    local sc = s[i] + (s[j] - s[i]) * (tc - t[i]) / (t[j] - t[i])
                    lo, hi = math.min(lo, sc), math.max(hi, sc)
                end
            end
            if hi > lo then -- terug: s langs (ex, ey), t langs (-ey, ex)
                local sm = (lo + hi) * 0.5
                cv.draw(color, sm * ex - tc * ey, sm * ey + tc * ex, hi - lo, T + (m > 1 and 1 / pxu or 0), math.atan2(ey, ex))
            end
        end
    end

    -- Gevulde bolle veelhoek zoals g.poly, maar als driehoeken uit een afbeelding: elke driehoek is hooguit twee plaatjes,
    -- hoe groot hij ook is (g.poly heeft dan honderd stroken nodig). Voor de grote vlakken van de nieuwe stijl.
    local triangle = Screen.getImage(Screen.MOD_DIR .. Screen.TRIANGLE_FILE)
    local RIGHT, LEFT = { 0.25, 0.25, 0.75, 0.75, wide = true }, { 0.75, 0.25, 0.25, 0.75, wide = true }
    local function corner(ax, ay, bx, by, hx, hy, h, rot, color, tex) -- rechte hoek op (ax, ay), been naar (bx, by), h omhoog
        local w, o = math.sqrt((bx - ax) ^ 2 + (by - ay) ^ 2), 0.5 / pxu -- aan elke kant een halve pixel groter: geen naden
        local kw, kh = w > 0 and o / w * 0.5 or 0, o / h * 0.5
        cv.draw(color, (ax + bx + hx) * 0.5 + (bx - ax) * kw + hx * kh, (ay + by + hy) * 0.5 + (by - ay) * kw + hy * kh, w + 3 * o, h + 3 * o, rot, triangle, tex)
    end
    function g.fill(pts, color, v)
        if v ~= nil then
            pts = Screen.clipPoly(pts, v.x, v.y, v.x + v.w, v.y + v.h)
        end
        local u, w, n = {}, {}, #pts / 2
        for i = 1, n do -- naar het tekenvlak (midden = 0 0, y omhoog)
            u[i], w[i] = pts[2 * i - 1] * sx - ox, oy - pts[2 * i] * sy
        end
        for i = 2, triangle ~= nil and n - 1 or 0 do
            local a, b, c, best = 1, i, i + 1, 0
            for _, e in ipairs({ { 1, i, i + 1 }, { i, i + 1, 1 }, { i + 1, 1, i } }) do -- a-b wordt de langste zijde
                local len = (u[e[1]] - u[e[2]]) ^ 2 + (w[e[1]] - w[e[2]]) ^ 2
                if len > best then
                    a, b, c, best = e[1], e[2], e[3], len
                end
            end
            if (u[b] - u[a]) * (w[c] - w[a]) - (w[b] - w[a]) * (u[c] - u[a]) < 0 then
                a, b = b, a -- c links van a-b
            end
            local len = math.sqrt(math.max(best, 1e-12)) -- drie gelijke punten: delen door nul is in het spel een fout
            local ex, ey = (u[b] - u[a]) / len, (w[b] - w[a]) / len
            local t, h = (u[c] - u[a]) * ex + (w[c] - w[a]) * ey, (w[c] - w[a]) * ex - (u[c] - u[a]) * ey
            if h * pxu > 0.3 then
                local fx, fy, rot = u[a] + ex * t, w[a] + ey * t, math.atan2(ey, ex) -- de voet van de hoogtelijn uit c
                corner(fx, fy, u[b], w[b], -ey * h, ex * h, h, rot, color, RIGHT)
                corner(fx, fy, u[a], w[a], -ey * h, ex * h, h, rot, color, LEFT)
            end
        end
    end

    -- Pictogram n uit icons.png (EarthworksModern.ICONS), om het midden (cx, cy)
    local icons = Screen.getImage(Screen.MOD_DIR .. Screen.ICON_FILE)
    function g.icon(n, cx, cy, size, color, rot)
        if icons ~= nil then
            local x, y = (n - 1) % 8 * 64, math.floor((n - 1) / 8) * 64
            cv.draw(color, cx * sx - ox, oy - cy * sy, size * sx, size * sy, rot, icons, { (x + 3) / 512, 1 - (y + 61) / 256, (x + 61) / 512, 1 - (y + 3) / 256 })
        end
    end

    -- Lijn binnen het vak v
    function g.vline(v, xa, ya, xb, yb, t, color)
        local a, b, c, d = Screen.clip(xa, ya, xb, yb, v.x, v.y, v.x + v.w, v.y + v.h)
        if a ~= nil then
            g.line(a, b, c, d, t, color)
        end
    end

    -- Lijn door n + 1 punten binnen het vak v: at(i) geeft het punt (x, y), of nil: daar is de lijn onderbroken
    function g.curve(v, n, at, t, color)
        local px, py = nil, nil
        for i = 0, n do
            local x, y = at(i)
            if x ~= nil and px ~= nil then
                g.vline(v, px, py, x, y, t, color)
            end
            px, py = x, y
        end
    end

    -- Stippelcirkel binnen het vak v
    function g.circle(v, cx, cy, r, dashes, t, color)
        for i = 0, dashes - 1 do
            local a0 = i / dashes * 2 * math.pi
            local a1 = a0 + math.pi / dashes
            g.vline(v, cx + math.cos(a0) * r, cy + math.sin(a0) * r, cx + math.cos(a1) * r, cy + math.sin(a1) * r, t, color)
        end
    end

    -- Tekst op de schrijflijn (x, y). cap = hoogte van de hoofdletters, align = 0 links, 0.5 midden, 1 rechts,
    -- maxW = de tekst breekt af voor hij breder wordt. Tekens die het lettertype niet heeft, vallen weg. Geeft de breedte.
    function g.text(str, x, y, cap, color, bold, align, maxW)
        local font = Screen.loadFont(bold and "bold" or "regular")
        if font == nil then
            return 0
        end
        local glyphs, setCap = Screen.pickGlyphs(font, cap * scale)
        local k = cap / setCap
        local list, width = {}, 0
        for _, cp in ipairs(Screen.codepoints(Screen.tr(str))) do
            local gl = glyphs[cp]
            if gl ~= nil then
                if maxW ~= nil and width + gl.adv * k > maxW then
                    break
                end
                list[#list + 1] = gl
                width = width + gl.adv * k
            end
        end
        local pen = x - width * (align or 0)
        for _, gl in ipairs(list) do
            if gl.w > 0 then
                local w, h = gl.w * k, gl.h * k
                cv.draw(color, (pen + gl.ox * k + w * 0.5) * sx - ox, oy - (y - gl.bottom * k - h * 0.5) * sy,
                        w * sx, h * sy, 0, font.overlay, gl.tex)
            end
            pen = pen + gl.adv * k
        end
        return width
    end

    return g
end

-- =====================================================================================================================
-- TEKENEN
-- =====================================================================================================================
-- Tekent het werkscherm van dit voertuig over het schermvlak, als de speler het vanuit de cabine ziet
-- Van buitenaf: het werkscherm plat in een hoek van het beeld (niet als het menu open is, dat toont het al groot).
-- shortcut: de afstand tot de rand is geschat om de HUD van het spel (klok, snelheidsmeter) vrij te laten; kies anders
-- een andere hoek in het menu.
function Screen.drawOutside()
    local S = Screen.settings
    if S.corner == "off" or Screen.menu ~= nil or Screen.getPixel() == nil then
        return
    end
    local W, H = g_screenWidth, g_screenHeight
    local w = W * Screen.SIZE_WIDTH[S.size]
    local h = w * Screen.REF_H / Screen.REF_W
    local left, top = S.corner == "tl" or S.corner == "bl", S.corner == "tl" or S.corner == "tr"
    local x = left and H * 0.03 or W - w - H * 0.03
    local y = top and H * 0.88 - h or H * 0.25 -- y telt van onder
    local cv = Screen.createCanvas(nil, S.brightness, { x = x, y = y, w = w, h = h })
    cv.draw(C.black, 0, 0, w, h, 0)
    Screen.replay(cv, Screen.tape)
    cv.finish()
end

-- Meten en het beeld opbouwen kost veel rekentijd, dus dat gebeurt hooguit REDRAW keer per seconde, en in stappen
-- (Screen.steps): elk beeld van het spel één, anders hapert het spel bij elke opbouw. De tekenopdrachten gaan op een band
-- (tape); elk beeld van het spel legt die opnieuw op het glas, zodat het scherm vast in de cabine blijft zitten. Tot de
-- nieuwe band klaar is blijft de oude in beeld.
Screen.REDRAW = 15
Screen.STILL = 0.3 -- pixels: zo ver mag een hoek van het glas verschuiven voor alles opnieuw naar pixels omgerekend wordt
-- vehicle; time en state: de laatste meting; steps, step, new en size: de opbouw daarvan; list, count en shown: de band in
-- beeld (steeds 8 waarden, die van cv.draw) en zijn meting; w, h
Screen.tape = {}

-- Een nieuwe meting als het tijd is (wait: na zoveel opbouwtijden). Een opbouw die bezig is gaat voor, tenzij hij stilligt
-- (het scherm is uit beeld). Geeft true na een nieuwe meting.
function Screen.refresh(T, vehicle, wait)
    local now = getTimeSec()
    if T.vehicle == vehicle and now >= T.time then
        local age = now - T.time
        if age < wait / Screen.REDRAW or (T.steps ~= nil and T.step > 1 and age < 0.5) then
            return false
        end
    else
        T.vehicle, T.count = vehicle, nil
    end
    T.time, T.state = now, Screen.getState(vehicle)
    T.steps, T.step, T.size, T.new = Screen.steps(T.state), 1, 0, T.new or {}
    return true
end

-- T: de band, van het glas (Screen.tape) of van het menu
function Screen.replay(cv, T)
    local draw = cv.draw
    if T.count == nil or T.w ~= cv.width or T.h ~= cv.height then -- nog niets om te laten zien (of van glas naar venster): alles nu
        T.count, T.w, T.h = nil, cv.width, cv.height
        T.steps, T.step, T.size, T.new = Screen.steps(T.state), 1, 0, T.new or {}
    end
    if T.steps ~= nil then
        local n, new = T.size, T.new
        cv.draw = function(color, u, v, w, h, rot, ovl, tex)
            new[n + 1], new[n + 2], new[n + 3], new[n + 4], new[n + 5], new[n + 6], new[n + 7], new[n + 8] = color, u, v, w, h, rot or 0, ovl or false, tex or false
            n = n + 8
        end
        local g = Screen.createPen(cv)
        repeat
            -- een fout mag niet elk beeld opnieuw opbouwen (en een regel in log.txt) kosten: de rest gaat gewoon door
            local ok, err = pcall(Screen.paintStep, g, T.state, T.steps[T.step])
            if not ok and Screen.paintError ~= err then
                Screen.paintError = err
                Logging.error("Earthworks: tekenen mislukt: %s", tostring(err))
            end
            T.step = T.step + 1
        until T.count ~= nil or T.step > #T.steps
        cv.draw, T.size = draw, n
        if T.step > #T.steps then
            T.list, T.new, T.count, T.shown, T.steps, T.pixelCount = new, T.list, n, T.state, nil, nil
        end
    end
    local still = T.corners ~= nil
    for i, c in ipairs(cv.corners) do
        still = still and math.abs(c - T.corners[i]) < Screen.STILL
    end
    if not still then
        T.corners, T.pixelCount = cv.corners, nil
    end
    if T.pixelCount ~= nil then
        cv.play(T.pixels, T.pixelCount)
        return
    end
    if still then
        T.pixels = T.pixels or {}
        cv.record(T.pixels)
    end
    local L = T.list
    for i = 1, T.count, 8 do
        draw(L[i], L[i + 1], L[i + 2], L[i + 3], L[i + 4], L[i + 5], L[i + 6] or nil, L[i + 7] or nil)
    end
    if still then
        T.pixelCount = cv.record(nil)
    end
end

function Screen.draw(vehicle)
    local spec = vehicle.spec_earthworks
    local cfg = spec.screen
    if g_gui ~= nil and g_gui:getIsGuiVisible() then
        return
    end
    local T = Screen.tape
    local fresh = Screen.refresh(T, vehicle, 1)
    local s = T.state
    if s.keypad ~= "login" then -- uitgelogd: geen piepjes en geen kaart
        Screen.listen(s, fresh)
    end
    if not cfg.enabled or project == nil or renderOverlay == nil or setOverlayRotation == nil then
        return
    end
    local camera = vehicle.spec_enterable ~= nil and vehicle.spec_enterable.activeCamera or nil
    if camera ~= nil and camera.isInside == false then
        Screen.drawOutside() -- op het glas zou de laag over de kraan heen liggen; daarom een venster in een hoek
        return
    end
    if not cfg.frameDone then
        Screen.computeFrame(vehicle)
    end
    if cfg.frame == nil or not exists(cfg.frame.node) or Screen.getPixel() == nil then
        return
    end
    local cv = Screen.createCanvas(cfg.frame, Screen.settings.brightness)
    if cv == nil then
        return
    end
    cv.draw(C.black, 0, 0, cv.width, cv.height, 0) -- het hele glas, ook naast het beeld
    Screen.replay(cv, Screen.tape)
    if cfg.debug then -- de rand van het schermvlak (het glas), om het af te stellen
        local w, h = cv.width, cv.height
        local t = 2 * h / Screen.REF_H
        cv.draw(C.debug, 0, (h - t) * 0.5, w, t, 0)
        cv.draw(C.debug, 0, (t - h) * 0.5, w, t, 0)
        cv.draw(C.debug, (t - w) * 0.5, 0, t, h, 0)
        cv.draw(C.debug, (w - t) * 0.5, 0, t, h, 0)
    end
    cv.finish()
end

-- =====================================================================================================================
-- KRAANMODEL: één model voor het zij-, boven- en 3D-aanzicht, per soort machine (machine="..." in de tag). Elk deel is
-- een doorsnede (langs, hoogte in m, vanaf het terrein onder het midden) die over de breedte van zij0 tot zij1 loopt
-- (+ = rechts). Frames: "track" = het onderstel (vooruit van het voertuig), "house" = de bovenwagen (draait mee naar de
-- bak), "front" = de voorwagen van een knikmachine (van het knikpunt naar de bak). De arm en de bak worden per beeld uit
-- de snijkant berekend. De delen raken elkaar wel maar overlappen zo min mogelijk, zodat het sorteren klopt (Screen.paintOrder).
-- =====================================================================================================================
-- Een schijf (veelhoek met n hoeken, standaard 8) om (a, u) met straal r: een wiel of een pen van opzij
local function disc(a, u, r, n)
    local p = {}
    n = n or 8
    for i = 0, n - 1 do
        local t = (i + 0.5) / n * 2 * math.pi
        p[#p + 1], p[#p + 2] = a + math.cos(t) * r, u + math.sin(t) * r
    end
    return p
end

-- Een plaatje van 3 cm op de zijkant van een deel, op side (+ = rechts): ramen, roosters, velgen
local function plate(frame, poly, side, color)
    return { frame, poly, side < 0 and side - 0.03 or side, side < 0 and side or side + 0.03, color }
end

-- Een wiel op de grond met de as op a: de band tussen s0 en s1, met de velg en de naaf op de buitenkant (s1)
local function addWheel(parts, frame, a, r, s0, s1)
    parts[#parts + 1] = { frame, disc(a, r, r, 12), math.min(s0, s1), math.max(s0, s1), "trackDark" }
    parts[#parts + 1] = plate(frame, disc(a, r, r * 0.55), s1, "rod")
    parts[#parts + 1] = plate(frame, disc(a, r, r * 0.2), s1 + (s1 < 0 and -0.03 or 0.03), "trackDark")
end

-- Dezelfde delen, dh m hoger
local function raised(parts, dh)
    local out = {}
    for _, p in ipairs(parts) do
        local poly = {}
        for i = 1, #p[2], 2 do
            poly[i], poly[i + 1] = p[2][i], p[2][i + 1] + dh
        end
        out[#out + 1] = { p[1], poly, p[3], p[4], p[5] }
    end
    return out
end

local function concat(...)
    local out = {}
    for _, list in ipairs({ ... }) do
        for _, p in ipairs(list) do
            out[#out + 1] = p
        end
    end
    return out
end

-- De bovenwagen van een graafmachine van 30 ton, met de vloer op 0,95 m (op rupsen). De cabine staat links; de giek
-- loopt tussen de cabine en de tank door. Ramen, roosters en lampen zijn plaatjes op de romp.
local HOUSE = {
    { "house", { -2.2, 0.95, 1.6, 0.95, 1.6, 1.25, -2.2, 1.25 }, -1.45, 1.45, "trackDark" },                                -- vloer
    { "house", { -2.2, 0.95, -2.8, 0.95, -3.0, 1.15, -3.05, 1.6, -3.0, 2.2, -2.78, 2.45, -2.2, 2.45 }, -1.45, 1.45, "counter" }, -- contragewicht
    { "house", { -2.2, 1.25, -0.3, 1.25, -0.3, 2.25, -0.6, 2.35, -2.2, 2.35 }, -1.45, 1.45, "machine" },                    -- motorkap
    { "house", { -0.3, 1.25, 1.6, 1.25, 1.6, 1.75, 1.2, 2.0, -0.3, 2.0 }, 0.45, 1.45, "machine" },                          -- tank rechts
    { "house", { -0.3, 1.25, 1.6, 1.25, 1.6, 1.45, -0.3, 1.45 }, -0.45, 0.45, "machineDark" },                              -- dek onder de giek
    { "house", { 1.6, 0.95, 1.9, 0.95, 1.9, 1.3, 1.6, 1.5 }, -0.6, 0.6, "machineDark" },                                    -- neus: voet van de hefcilinders
    { "house", { 0.5, 1.45, 1.3, 1.45, 1.08, 2.12, 0.72, 2.12 }, -0.45, -0.37, "machine" },                                 -- giekvoet links
    { "house", { 0.5, 1.45, 1.3, 1.45, 1.08, 2.12, 0.72, 2.12 }, 0.37, 0.45, "machine" },                                   -- giekvoet rechts
    { "house", { -0.2, 1.25, 1.5, 1.25, 1.58, 1.9, 1.38, 3.05, -0.2, 3.05 }, -1.45, -0.45, "machine" },                     -- cabine
    plate("house", { 0.62, 1.95, 1.5, 1.95, 1.33, 2.95, 0.62, 2.95 }, -1.45, "glass"),                                      -- deurraam
    plate("house", { 0.62, 1.35, 1.42, 1.35, 1.47, 1.85, 0.62, 1.85 }, -1.45, "glass"),                                     -- deurraam onder
    plate("house", { -0.1, 1.95, 0.52, 1.95, 0.52, 2.95, -0.1, 2.95 }, -1.45, "glass"),                                     -- raam links achter
    { "house", { -0.1, 1.95, 1.5, 1.95, 1.33, 2.95, -0.1, 2.95 }, -0.45, -0.42, "glass" },                                   -- raam rechts
    { "house", { 1.57, 1.958, 1.6, 1.963, 1.42, 2.998, 1.39, 2.993 }, -1.38, -0.52, "glass" },                              -- voorruit
    { "house", { -0.23, 2.42, -0.2, 2.42, -0.2, 2.95, -0.23, 2.95 }, -1.38, -0.52, "glass" },                               -- achterruit
    { "house", { -0.28, 3.05, 1.42, 3.05, 1.38, 3.17, -0.24, 3.17 }, -1.5, -0.4, "machine" },                               -- dak
    { "house", { 1.26, 3.17, 1.4, 3.17, 1.4, 3.28, 1.26, 3.28 }, -1.38, -1.18, "white" },                                   -- werklamp links
    { "house", { 1.26, 3.17, 1.4, 3.17, 1.4, 3.28, 1.26, 3.28 }, -0.72, -0.52, "white" },                                   -- werklamp rechts
    plate("house", { -2.05, 1.45, -0.55, 1.45, -0.55, 2.15, -2.05, 2.15 }, 1.45, "grille"),                                 -- rooster rechts
    plate("house", { -2.05, 1.45, -0.55, 1.45, -0.55, 2.15, -2.05, 2.15 }, -1.45, "grille"),                                -- rooster links
    { "house", { -1.3, 2.35, -1.12, 2.35, -1.12, 2.85, -1.3, 2.85 }, 0.75, 0.93, "trackDark" },                             -- uitlaat
    { "house", { -0.25, 2.0, 1.15, 2.0, 1.15, 2.06, -0.25, 2.06 }, 1.36, 1.42, "trackDark" },                               -- reling op de tank
}

-- Het onderstel op rupsen: de banden met ronde uiteinden, en op de buitenkant het frame met het aandrijfwiel, het
-- spanwiel en de looprollen
local TRACK = { -2.05, 0, 2.05, 0, 2.33, 0.12, 2.45, 0.38, 2.45, 0.6, 2.33, 0.85, 2.05, 0.95, -2.05, 0.95, -2.33, 0.85, -2.45, 0.6, -2.45, 0.38, -2.33, 0.12 }
local TRACKS = { { "track", TRACK, -1.6, -1.0, "trackDark" }, { "track", TRACK, 1.0, 1.6, "trackDark" },
    { "track", { -1.0, 0.35, 1.0, 0.35, 1.0, 0.95, -1.0, 0.95 }, -1.0, 1.0, "steel" } }
for _, side in ipairs({ -1.6, 1.6 }) do
    local out = side < 0 and side - 0.03 or side + 0.03
    TRACKS[#TRACKS + 1] = plate("track", { -1.95, 0.2, 1.95, 0.2, 1.95, 0.74, -1.95, 0.74 }, side, "steel")
    TRACKS[#TRACKS + 1] = plate("track", disc(-2.0, 0.48, 0.34), out, "rod")
    TRACKS[#TRACKS + 1] = plate("track", disc(2.0, 0.48, 0.34), out, "rod")
    for i = -2, 2 do
        TRACKS[#TRACKS + 1] = plate("track", disc(i * 0.62, 0.2, 0.13), out, "trackDark")
    end
end

-- Het onderstel van een mobiele kraan: vier dubbele wielen, voor een schuifblad, achter twee ingeklapte stempels
local MOBILE = {
    { "track", { -2.1, 0.75, 2.1, 0.75, 2.1, 1.3, -2.1, 1.3 }, -0.65, 0.65, "steel" },             -- onderwagen
    { "track", { -1.55, 0.35, -1.15, 0.35, -1.15, 0.75, -1.55, 0.75 }, -0.7, 0.7, "trackDark" },    -- achteras
    { "track", { 1.15, 0.35, 1.55, 0.35, 1.55, 0.75, 1.15, 0.75 }, -0.7, 0.7, "trackDark" },        -- vooras
    { "track", { 2.45, 0.2, 2.58, 0.2, 2.66, 0.9, 2.5, 0.95 }, -1.25, 1.25, "machine" },            -- schuifblad
}
for _, side in ipairs({ -1, 1 }) do
    local s0, s1 = math.min(side * 0.45, side * 0.6), math.max(side * 0.45, side * 0.6)
    MOBILE[#MOBILE + 1] = { "track", { 2.1, 0.8, 2.455, 0.45, 2.465, 0.62, 2.1, 1.0 }, s0, s1, "machineDark" }          -- arm van het blad
    s0, s1 = math.min(side * 0.75, side * 1.2), math.max(side * 0.75, side * 1.2)
    MOBILE[#MOBILE + 1] = { "track", { -2.5, 0.55, -2.1, 0.55, -2.1, 1.25, -2.5, 1.25 }, s0, s1, "machine" }            -- stempel
    MOBILE[#MOBILE + 1] = { "track", { -2.6, 0.45, -2.05, 0.45, -2.05, 0.55, -2.6, 0.55 }, s0 - 0.05, s1 + 0.05, "trackDark" } -- voet
    addWheel(MOBILE, "track", -1.35, 0.55, side * 0.7, side * 1.25)
    addWheel(MOBILE, "track", 1.35, 0.55, side * 0.7, side * 1.25)
end

-- De achterwagen van een wiellader (met de cabine), vanaf het midden van het voertuig; het knikpunt ligt op 0,4 m
local LOADER_REAR = {
    { "track", { -3.3, 0.6, 0.35, 0.6, 0.35, 1.45, -3.3, 1.45 }, -0.95, 0.95, "trackDark" },                        -- achterwagen
    { "track", { -3.6, 1.45, -1.0, 1.45, -1.0, 2.45, -3.25, 2.35, -3.6, 2.05 }, -0.9, 0.9, "machine" },             -- motorkap
    { "track", { -3.3, 0.6, -3.3, 1.45, -3.6, 1.45, -3.85, 1.3, -3.85, 0.75 }, -1.1, 1.1, "counter" },              -- contragewicht
    { "track", { -3.63, 1.55, -3.6, 1.55, -3.6, 2.0, -3.63, 2.0 }, -0.75, 0.75, "grille" },                         -- rooster achter
    plate("track", { -3.2, 1.6, -1.9, 1.6, -1.9, 2.2, -3.2, 2.2 }, 0.9, "grille"),                                  -- rooster rechts
    plate("track", { -3.2, 1.6, -1.9, 1.6, -1.9, 2.2, -3.2, 2.2 }, -0.9, "grille"),                                 -- rooster links
    { "track", { -2.0, 2.42, -1.85, 2.42, -1.85, 2.9, -2.0, 2.9 }, 0.3, 0.45, "trackDark" },                        -- uitlaat
    { "track", { -1.0, 1.45, 0.3, 1.45, 0.38, 2.0, 0.22, 3.25, -0.92, 3.25, -1.0, 3.0 }, -0.85, 0.85, "machine" },  -- cabine
    { "track", { 0.372, 2.063, 0.402, 2.067, 0.258, 3.192, 0.228, 3.188 }, -0.78, 0.78, "glass" },                  -- voorruit
    { "track", { -1.03, 2.55, -1.0, 2.55, -1.0, 2.95, -1.03, 2.95 }, -0.78, 0.78, "glass" },                        -- achterruit
    { "track", { -1.0, 3.25, 0.3, 3.25, 0.26, 3.38, -0.96, 3.38 }, -0.9, 0.9, "machine" },                          -- dak
    { "track", { 0.12, 3.38, 0.26, 3.38, 0.26, 3.48, 0.12, 3.48 }, -0.8, -0.6, "white" },                           -- werklamp links
    { "track", { 0.12, 3.38, 0.26, 3.38, 0.26, 3.48, 0.12, 3.48 }, 0.6, 0.8, "white" },                             -- werklamp rechts
}
-- De voorwagen, vanaf het knikpunt: smal, zodat de hefarmen erlangs kunnen
local LOADER_FRONT = {
    { "front", { 0, 0.6, 2.3, 0.6, 2.3, 1.5, 0, 1.5 }, -0.5, 0.5, "machineDark" },                                  -- voorwagen
    { "front", { 0.3, 1.5, 1.3, 1.5, 1.1, 2.45, 0.6, 2.45 }, -0.5, 0.5, "machine" },                                -- toren voor de hefarmen
}
for _, side in ipairs({ -1, 1 }) do
    LOADER_REAR[#LOADER_REAR + 1] = plate("track", { -0.3, 2.05, 0.3, 2.05, 0.17, 3.15, -0.3, 3.15 }, side * 0.85, "glass")  -- zijraam voor
    LOADER_REAR[#LOADER_REAR + 1] = plate("track", { -0.9, 2.05, -0.4, 2.05, -0.4, 3.15, -0.9, 3.15 }, side * 0.85, "glass") -- zijraam achter
    local s0, s1 = math.min(side * 0.95, side * 1.4), math.max(side * 0.95, side * 1.4)
    LOADER_REAR[#LOADER_REAR + 1] = { "track", { -2.7, 1.62, -1.0, 1.62, -1.0, 1.7, -2.7, 1.7 }, s0, s1, "machine" }         -- spatbord
    addWheel(LOADER_REAR, "track", -1.85, 0.8, side * 1.0, side * 1.4)
    s0, s1 = math.min(side * 0.82, side * 1.4), math.max(side * 0.82, side * 1.4)
    LOADER_FRONT[#LOADER_FRONT + 1] = { "front", { 0.85, 1.62, 2.35, 1.62, 2.35, 1.7, 0.85, 1.7 }, s0, s1, "machine" }       -- spatbord
    s0, s1 = math.min(side * 0.5, side * 1.0), math.max(side * 0.5, side * 1.0)
    LOADER_FRONT[#LOADER_FRONT + 1] = { "front", { 1.4, 0.5, 1.8, 0.5, 1.8, 0.95, 1.4, 0.95 }, s0, s1, "trackDark" }         -- vooras
    addWheel(LOADER_FRONT, "front", 1.6, 0.8, side * 1.0, side * 1.4)
end

-- parts: de vaste delen. boom: het draaipunt van de giek (langs, hoogte) op de bovenwagen. joint: het knikpunt (m voor het
-- midden) en lift: het draaipunt van de hefarmen op de voorwagen. bucket, pin: de bak van opzij, u vanaf de snijkant terug
-- (tegen de tanden in), v haaks daarop; het draaipunt aan de steel of de hefarmen. link: waar de stang van de
-- bakcilinder aan de bak zit.
local DIG_BUCKET = { 0, 0, 0.35, 0.25, 0.8, 0.38, 1.15, 0.3, 1.3, 0.05, 1.2, -0.3, 0.3, -0.12 }
Screen.MODELS = {
    excavator = { parts = concat(TRACKS, HOUSE), boom = { 0.9, 1.9 }, bucket = DIG_BUCKET, pin = { 1.15, -0.15 }, link = { 1.25, 0.25 } },
    -- een mobiele kraan: de bovenwagen staat 0,35 m hoger
    wheeledExcavator = { parts = concat(MOBILE, raised(HOUSE, 0.35)), boom = { 0.9, 2.25 }, bucket = DIG_BUCKET, pin = { 1.15, -0.15 }, link = { 1.25, 0.25 } },
    wheelLoader = {
        parts = concat(LOADER_REAR, LOADER_FRONT), joint = 0.4, lift = { 0.8, 2.3 },
        bucket = { 0, 0, 1.15, -0.05, 1.35, 0.35, 1.25, 1.05, 0.95, 1.25, 0.75, 1.15 }, pin = { 1.2, 0.55 }, link = { 1.15, 1.1 },
    },
}

-- Een balk om de lijn (a0, u0)-(a1, u1), half zo dik als h0 aan het begin en h1 aan het eind
local function beam(a0, u0, a1, u1, h0, h1)
    local da, du = a1 - a0, u1 - u0
    local l = math.max(math.sqrt(da * da + du * du), 0.01)
    local na, nu = -du / l, da / l
    return { a0 + na * h0, u0 + nu * h0, a1 + na * h1, u1 + nu * h1, a1 - na * h1, u1 - nu * h1, a0 - na * h0, u0 - nu * h0 }
end

-- Een kantelstuk of draaikantelstuk (in het menu): de bak in zijn echte stand, uit de snijkant: de tanden (forward) en
-- links-rechts. plane: het vlak van de giek (zie machineFaces). Geeft het assenstelsel van de bak voor machineFaces (o, a,
-- u, r zoals daar) en de halve breedte, of nil (vaste bak, of de snijkant geeft geen stand). Zonder draai of kanteling
-- is dit precies de bak in het vlak van de giek. Een kantelstuk draait niet: de bak kantelt alleen om de kantelas, die
-- haaks op de steel in het vlak van de giek ligt (u van plane); de draai uit de snijkant valt dan weg.
function Screen.rotatorFrame(e, plane)
    local kind = Screen.settings.rotator
    if kind ~= "tilt" and kind ~= "rotator" then
        return nil
    end
    local f, r = e.forward, { e.right[1] - e.left[1], e.right[2] - e.left[2], e.right[3] - e.left[3] }
    local fl, width = math.sqrt(f[1] ^ 2 + f[2] ^ 2 + f[3] ^ 2), math.sqrt(r[1] ^ 2 + r[2] ^ 2 + r[3] ^ 2)
    if kind == "tilt" then
        f = plane.u -- de kantelas: rechts komt haaks daarop, en de bak volgt uit rechts en de as
    elseif fl < 0.1 then
        return nil
    else
        f = { f[1] / fl, f[2] / fl, f[3] / fl }
    end
    local d = r[1] * f[1] + r[2] * f[2] + r[3] * f[3] -- rechts haaks op de tanden (of de kantelas)
    r = { r[1] - f[1] * d, r[2] - f[2] * d, r[3] - f[3] * d }
    local rl = math.sqrt(r[1] ^ 2 + r[2] ^ 2 + r[3] ^ 2)
    if rl < 0.1 then
        return nil
    end
    r = { r[1] / rl, r[2] / rl, r[3] / rl }
    local hw = math.max(width * 0.5, 0.3)
    if kind == "tilt" then -- het profiel: terug = rechts x as, omhoog = de as (zo is ongekanteld gelijk aan plane)
        return { o = e.center, a = { r[2] * f[3] - r[3] * f[2], r[3] * f[1] - r[1] * f[3], r[1] * f[2] - r[2] * f[1] }, u = f, r = r }, hw
    end
    -- het profiel van de bak loopt van de snijkant terug (-f) en omhoog (r x f, zoals in het vlak van de giek)
    local up = { r[2] * f[3] - r[3] * f[2], r[3] * f[1] - r[1] * f[3], r[1] * f[2] - r[2] * f[1] }
    return { o = e.center, a = { -f[1], -f[2], -f[3] }, u = up, r = r }, hw
end

-- Het kantelstuk of draaikantelstuk tussen steel en bak, als delen voor machineFaces. plane: het vlak van de giek (vast
-- aan de steel), own: de stand van de bak (kantelt en draait mee); in beide u vanaf de snijkant terug en v haaks daarop,
-- net als het profiel van de bak. pin, link: waar steel en bakstang aan de bak zouden zitten; H: de hoogte.
-- Van onder naar boven: het snelwisselplaatje met vergrendeling op de bak (bij een kantelstuk met bouten), bij een
-- draaikantelstuk de draaikrans met bouten en het ronde draaihuis met flens, de kantelwieg met kantelas en twee
-- kantelcilinders, vier slangen, en de beugel aan de steel met de pennen (bus, pen en moer) van de steel en de bakstang.
function Screen.rotatorParts(parts, plane, own, pin, link, H, kind)
    local p, q = pin[1], pin[2]
    local b = p + H - 0.2 -- de onderkant van de beugel: daaronder kantelt (en draait) alles met de bak mee
    local n, c = 32, 0.03 -- zijden van een rond deel, afschuining van de hoeken
    local function box(u0, u1, v0, v1)
        return { u0 + c, v0, u1 - c, v0, u1, v0 + c, u1, v1 - c, u1 - c, v1, u0 + c, v1, u0, v1 - c, u0, v0 + c }
    end
    local function tube(u0, u1, v, side, r, sides, color) -- een staaf langs de draai-as (a van de bak wordt 'opzij')
        local o = { own.o[1] + own.u[1] * v + own.r[1] * side, own.o[2] + own.u[2] * v + own.r[2] * side, own.o[3] + own.u[3] * v + own.r[3] * side }
        parts[#parts + 1] = { { o = o, a = own.r, u = own.u, r = own.a }, disc(0, 0, r, sides), u0, u1, color }
    end
    local wedge = kind == "rotator" and b - 0.1 or p + 0.06 -- de onderkant van de kantelwieg
    parts[#parts + 1] = { own, box(p - 0.06, p + 0.06, q - 0.34, q + 0.3), -0.4, 0.4, "trackDark" } -- snelwissel
    parts[#parts + 1] = { own, disc(p, q + 0.33, 0.04, 12), -0.34, 0.34, "cylinder" }                 -- vergrendeling
    if kind == "rotator" then
        tube(p + 0.06, p + 0.14, q, 0, 0.33, n, "rod")                                                   -- draaikrans
        for i = 1, 20 do
            local t = (i - 0.5) / 20 * 2 * math.pi
            tube(p + 0.14, p + 0.165, q + math.sin(t) * 0.3, math.cos(t) * 0.3, 0.018, 6, "trackDark")
        end
        tube(p + 0.14, wedge, q, 0, 0.27, n, "steel")                                                   -- draaihuis
        tube(wedge - 0.03, wedge, q, 0, 0.3, n, "counter")
    else -- bouten op de snelwissel, voor en achter de wieg
        for _, side in ipairs({ -0.3, -0.1, 0.1, 0.3 }) do
            for _, v in ipairs({ q - 0.32, q + 0.28 }) do
                tube(p + 0.06, p + 0.085, v, side, 0.015, 6, "rod")
            end
        end
    end
    for _, s in ipairs({ 0.42, -0.42 }) do -- de kantelcilinders: het huis, de kop en de blanke stang naar de beugel
        tube(wedge, wedge + 0.18, q + 0.16, s, 0.055, n / 2, "cylinder")
        tube(wedge + 0.16, wedge + 0.19, q + 0.16, s, 0.065, n / 2, "steel")
        tube(wedge + 0.19, p + H - 0.04, q + 0.16, s, 0.025, n / 4, "rod")
    end
    for _, side in ipairs({ -0.16, -0.06, 0.06, 0.16 }) do                                           -- slangen
        tube(wedge, p + H + 0.05, q + 0.3, side, 0.014, 6, "grille")
    end
    parts[#parts + 1] = { own, box(wedge, b, q - 0.3, q + 0.26), -0.36, 0.36, kind == "rotator" and "trackDark" or "steel" } -- kantelwieg
    local o = { own.o[1] + own.a[1] * (b - 0.05), own.o[2] + own.a[2] * (b - 0.05), own.o[3] + own.a[3] * (b - 0.05) }
    parts[#parts + 1] = { { o = o, a = own.r, u = own.a, r = own.u }, disc(0, 0, 0.07, n / 2), q - 0.36, q + 0.32, "rod" } -- kantelas
    local ear = { b, q - 0.34, p + H, q - 0.34, p + H + 0.12, q - 0.22, link[1] + H + 0.12, link[2] + 0.04, link[1] + H + 0.04, link[2] + 0.12, b, link[2] + 0.06 }
    parts[#parts + 1] = { plane, ear, 0.24, 0.32, "steel" }                                           -- beugel
    parts[#parts + 1] = { plane, ear, -0.32, -0.24, "steel" }
    parts[#parts + 1] = { plane, box(b, b + 0.08, q - 0.3, q + 0.1), -0.24, 0.24, "trackDark" }
    for _, at in ipairs({ { p + H, q, 0.09 }, { link[1] + H, link[2], 0.08 } }) do                    -- pennen
        parts[#parts + 1] = { plane, disc(at[1], at[2], at[3] + 0.03, n / 2), 0.32, 0.36, "steel" }
        parts[#parts + 1] = { plane, disc(at[1], at[2], at[3] + 0.03, n / 2), -0.36, -0.32, "steel" }
        parts[#parts + 1] = { plane, disc(at[1], at[2], at[3] - 0.03, n / 2), -0.4, 0.4, "rod" }
        parts[#parts + 1] = { plane, disc(at[1], at[2], 0.04, 6), 0.4, 0.43, "trackDark" }
        parts[#parts + 1] = { plane, disc(at[1], at[2], 0.04, 6), -0.43, -0.4, "trackDark" }
    end
end

-- De vlakken van de kraan in de wereld: { pts = { {x, y, z}, ... }, n = normaal naar buiten, c = midden, color, solid }.
-- solid is het deel: i (volgnummer), frame (een vast deel van dit frame, anders nil), al zijn hoekpunten en zijn vlakken.
-- Eén keer per beeld (s), voor alle aanzichten.
function Screen.machineFaces(s)
    if s.faces ~= nil then
        return s.faces
    end
    local M = Screen.MODELS[s.machine] or Screen.MODELS.excavator
    -- de voorwagen van een knikmachine wijst van het knikpunt naar de bak.
    -- shortcut: de achterwagen staat zoals de rootNode; is die bij een lader de voorwagen, dan knikt het beeld niet.
    local front = { x = s.mx + s.fx * (M.joint or 0), z = s.mz + s.fz * (M.joint or 0), dx = s.fx, dz = s.fz }
    if s.hand ~= nil and M.joint ~= nil then
        local hx, hz = s.hand[1] - front.x, s.hand[3] - front.z
        local l = math.sqrt(hx * hx + hz * hz)
        if l > 0.5 then
            front.dx, front.dz = hx / l, hz / l
        end
    end
    local parts = concat(M.parts)
    if s.hand ~= nil then -- de arm in het vlak van de bak: giek, steel en bak, of hefarmen en bak
        -- zonder bak: de arm tot het koppelpunt, met de bakstang in de ruststand
        local e = s.m ~= nil and s.m.edge or { left = s.hand, center = s.hand, right = s.hand, forward = { 0, 0, 0 } }
        local pin = s.m ~= nil and M.pin or { 0, 0 }
        local link = s.m ~= nil and M.link or { M.link[1] - M.pin[1], M.link[2] - M.pin[2] }
        local frame, ox, oz, ax, az = "house", s.mx, s.mz, s.dx, s.dz
        if M.lift ~= nil then
            frame, ox, oz, ax, az = "front", front.x, front.z, front.dx, front.dz
        end
        local fd, fy = e.forward[1] * ax + e.forward[3] * az, e.forward[2]
        local fl = math.sqrt(fd * fd + fy * fy)
        if fl < 0.1 then -- zonder richting: een graafbak wijst omlaag, een laadbak vooruit
            fd, fy, fl = M.lift ~= nil and 1 or 0, M.lift ~= nil and 0 or -1, 1
        end
        fd, fy = fd / fl, fy / fl
        -- het vlak van de giek: o = de snijkant (in het vlak), a = terug langs de bak, u = omhoog daarop, r = rechts
        local plane = { a = { -ax * fd, -fy, -az * fd }, u = { -ax * fy, fd, -az * fy }, r = { -az, 0, ax } }
        -- een (draai)kantelstuk (niet bij een lader) zit tussen steel en bak: de steel en de bakstang pakken er bovenop aan
        local rotator = M.lift == nil and s.m ~= nil and Screen.COUPLER_HEIGHT[Screen.settings.rotator] or 0
        local own, ownHw = Screen.rotatorFrame(e, plane)
        local center = e.center
        if own ~= nil and rotator > 0 then
            -- de kantelas zit vast aan de steel: de arm wijst naar die plek op de bak, en de bak hangt eraan (opzij in
            -- het vlak van de giek geschoven). Zo blijft de bak aan de steel, hoe hij ook draait of kantelt.
            local k, q = M.pin[1] + rotator - 0.25, M.pin[2]
            local K = { own.o[1] + own.a[1] * k + own.u[1] * q, own.o[2] + own.a[2] * k + own.u[2] * q, own.o[3] + own.a[3] * k + own.u[3] * q }
            local side = (K[1] - ox) * plane.r[1] + (K[3] - oz) * plane.r[3]
            own.o = { own.o[1] - plane.r[1] * side, own.o[2], own.o[3] - plane.r[3] * side }
            K = { K[1] - plane.r[1] * side, K[2], K[3] - plane.r[3] * side }
            center = { K[1] - plane.a[1] * k - plane.u[1] * q, K[2] - plane.a[2] * k - plane.u[2] * q, K[3] - plane.a[3] * k - plane.u[3] * q }
        end
        local ta, tu = (center[1] - ox) * ax + (center[3] - oz) * az, center[2] - s.ground
        plane.o = { ox + ax * ta, s.ground + tu, oz + az * ta }
        local function bucket(bu, bv)
            return ta - fd * bu - fy * bv, tu - fy * bu + fd * bv
        end
        local function inPlane(list) -- een doorsnede van de bak (u, v) in het vlak van de giek
            local out = {}
            for i = 1, #list, 2 do
                out[i], out[i + 1] = bucket(list[i], list[i + 1])
            end
            return out
        end
        local poly = inPlane(M.bucket)
        local ba, bu = bucket(pin[1] + rotator, pin[2])
        local hw = math.max(math.sqrt((e.right[1] - e.left[1]) ^ 2 + (e.right[3] - e.left[3]) ^ 2) * 0.5, 0.3)
        local function unit(da, du)
            local l = math.max(math.sqrt(da * da + du * du), 0.01)
            return da / l, du / l, l
        end
        -- een stuk arm tussen twee doorsneden, elk met zijn eigen normaal en halve dikte (zo sluit een knik precies)
        local function span(a0, u0, na0, nu0, h0, a1, u1, na1, nu1, h1)
            return { a0 + na0 * h0, u0 + nu0 * h0, a1 + na1 * h1, u1 + nu1 * h1, a1 - na1 * h1, u1 - nu1 * h1, a0 - na0 * h0, u0 - nu0 * h0 }
        end
        local function cylinder(a0, u0, a1, u1, s0, s1) -- het huis (donker) en de stang (blank)
            local ma, mu = a0 + (a1 - a0) * 0.55, u0 + (u1 - u0) * 0.55
            parts[#parts + 1] = { frame, beam(a0, u0, ma, mu, 0.1, 0.1), s0, s1, "cylinder" }
            parts[#parts + 1] = { frame, beam(ma, mu, a1, u1, 0.045, 0.045), s0 + 0.04, s1 - 0.04, "rod" }
        end
        local ga, gu = bucket(link[1] + rotator, link[2]) -- waar de stang aan de bak (of het draaikantelstuk) zit
        if M.lift ~= nil then -- twee hefarmen met een knik omlaag, de hefcilinders eronder en de kantelstangen in het midden
            local pa, pu = M.lift[1], M.lift[2]
            local da, du, l = unit(ba - pa, bu - pu)
            local ka, ku = pa + (ba - pa) * 0.55 + du * 0.1 * l, pu + (bu - pu) * 0.55 - da * 0.1 * l
            local d1a, d1u = unit(ka - pa, ku - pu)
            local d2a, d2u = unit(ba - ka, bu - ku)
            local nma, nmu = unit(-d1u - d2u, d1a + d2a) -- de doorsnede in de knik, naar boven
            for _, side in ipairs({ -0.8, 0.55 }) do
                parts[#parts + 1] = { frame, span(pa, pu, -d1u, d1a, 0.2, ka, ku, nma, nmu, 0.26), side, side + 0.25, "machine" }
                parts[#parts + 1] = { frame, span(ka, ku, nma, nmu, 0.26, ba, bu, -d2u, d2a, 0.15), side, side + 0.25, "machine" }
                cylinder(1.0, 1.0, ka - nma * 0.26, ku - nmu * 0.26, side + 0.04, side + 0.21)
                parts[#parts + 1] = plate(frame, disc(pa, pu, 0.14), side < 0 and side or side + 0.25, "trackDark") -- pen
            end
            local xa, xu = ka + nma * 0.85, ku + nmu * 0.85 -- de bovenkant van de kantelhefboom
            cylinder(0.85, 2.55, xa, xu, -0.09, 0.09)
            parts[#parts + 1] = { frame, beam(xa, xu, ka - nma * 0.2, ku - nmu * 0.2, 0.07, 0.07), -0.06, 0.06, "machineDark" }
            parts[#parts + 1] = { frame, beam(ka - nma * 0.2, ku - nmu * 0.2, ga, gu, 0.05, 0.05), -0.05, 0.05, "machineDark" }
        else -- giek met een knik, steel met een staart voorbij de elleboog, en de drie cilinders
            local pa, pu = M.boom[1], M.boom[2]
            -- de arm houdt de langste lengte die hij gehad heeft: intrekken knikt hem dan, in plaats van hem te laten krimpen
            local arm = s.arm or { length = Screen.REACH * 0.75 }
            arm.length = math.max(arm.length, math.sqrt((ba - pa) ^ 2 + (bu - pu) ^ 2) * 1.05)
            local ea, eu = Screen.elbow(pa, pu, ba, bu, arm.length)
            local da, du, bl = unit(ea - pa, eu - pu)
            local ka, ku = pa + (ea - pa) * 0.45 - du * 0.12 * bl, pu + (eu - pu) * 0.45 + da * 0.12 * bl -- de knik, boven de lijn
            local d1a, d1u = unit(ka - pa, ku - pu)
            local d2a, d2u = unit(ea - ka, eu - ku)
            local nma, nmu = unit(-d1u - d2u, d1a + d2a) -- de doorsnede in de knik: tussen de twee helften in
            parts[#parts + 1] = { frame, span(pa, pu, -d1u, d1a, 0.26, ka, ku, nma, nmu, 0.42), -0.35, 0.35, "machine" }
            parts[#parts + 1] = { frame, span(ka, ku, nma, nmu, 0.42, ea, eu, -d2u, d2a, 0.24), -0.35, 0.35, "machine" }
            local sa, su = unit(ba - ea, bu - eu)
            local ta2, tu2 = ea - sa * 0.75, eu - su * 0.75 -- de staart van de steel
            parts[#parts + 1] = { frame, beam(ta2, tu2, ea, eu, 0.15, 0.3), -0.25, 0.25, "machine" }
            parts[#parts + 1] = { frame, beam(ea, eu, ba, bu, 0.3, 0.14), -0.25, 0.25, "machine" }
            local oa, ou = -su, sa -- de buitenkant van de steel: van de machine af
            if oa * (ea - pa) + ou * (eu - pu) < 0 then
                oa, ou = -oa, -ou
            end
            cylinder(pa + 0.85, pu - 0.6, ka - nma * 0.2, ku - nmu * 0.2, 0.37, 0.53)   -- hefcilinders, naast de giek
            cylinder(pa + 0.85, pu - 0.6, ka - nma * 0.2, ku - nmu * 0.2, -0.53, -0.37)
            cylinder(ka + nma * 0.53, ku + nmu * 0.53, ta2, tu2, -0.1, 0.1)             -- steelcilinder, boven op de giek
            local la, lu = ba - sa * 0.45 + oa * 0.4, bu - su * 0.45 + ou * 0.4         -- het scharnier boven de bak
            cylinder(ea + sa * 0.35 + oa * 0.4, eu + su * 0.35 + ou * 0.4, la, lu, -0.09, 0.09) -- bakcilinder
            for _, side in ipairs({ -0.31, 0.25 }) do -- de stangen van het scharnier naar de steel en de bak
                parts[#parts + 1] = { frame, beam(la, lu, ba - sa * 0.8, bu - su * 0.8, 0.04, 0.04), side, side + 0.06, "machineDark" }
                parts[#parts + 1] = { frame, beam(la, lu, ga, gu, 0.04, 0.04), side, side + 0.06, "machineDark" }
            end
            for _, pin in ipairs({ { pa, pu, 0.16, 0.35 }, { ea, eu, 0.15, 0.35 }, { ba, bu, 0.1, 0.25 } }) do -- de pennen
                parts[#parts + 1] = plate(frame, disc(pin[1], pin[2], pin[3]), pin[4], "trackDark")
                parts[#parts + 1] = plate(frame, disc(pin[1], pin[2], pin[3]), -pin[4], "trackDark")
            end
        end
        if rotator > 0 then -- boven vast aan de steel, onder kantelt (en draait) het met de bak mee
            Screen.rotatorParts(parts, plane, own or plane, M.pin, M.link, rotator, Screen.settings.rotator)
        end
        if s.m ~= nil then
            parts[#parts + 1] = own and { own, M.bucket, -ownHw, ownHw, "machineDark" } or { frame, poly, -hw, hw, "machineDark" }
        end
    end
    local faces = {}
    for index, part in ipairs(parts) do
        local poly, s0, s1, color = part[2], part[3], part[4], C[part[5]]
        local solid = { i = index, frame = index <= #M.parts and part[1] or nil, pts = {}, faces = {} }
        -- het assenstelsel van het deel: O + A * langs + U * omhoog + R * opzij (R = rechts)
        local O, A, U, R = { s.mx, s.ground, s.mz }, { s.dx, 0, s.dz }, { 0, 1, 0 }, nil
        if type(part[1]) == "table" then -- een eigen stand (de bak aan een draaikantelstuk)
            O, A, U, R = part[1].o, part[1].a, part[1].u, part[1].r
        elseif part[1] == "track" then
            A = { s.fx, 0, s.fz }
        elseif part[1] == "front" then
            O, A = { front.x, s.ground, front.z }, { front.dx, 0, front.dz }
        end
        R = R or { -A[3], 0, A[1] }
        local function at(i, side)
            local a, u = poly[2 * i - 1], poly[2 * i]
            return { O[1] + A[1] * a + U[1] * u + R[1] * side, O[2] + A[2] * a + U[2] * u + R[2] * side, O[3] + A[3] * a + U[3] * u + R[3] * side }
        end
        local function add(pts, nx, ny, nz)
            local c = { 0, 0, 0 }
            for _, p in ipairs(pts) do
                c[1], c[2], c[3] = c[1] + p[1] / #pts, c[2] + p[2] / #pts, c[3] + p[3] / #pts
            end
            local face = { pts = pts, n = { nx, ny, nz }, c = c, color = color, solid = solid }
            faces[#faces + 1], solid.faces[#solid.faces + 1] = face, face
        end
        local n, area = #poly / 2, 0
        local cap0, cap1 = {}, {}
        for i = 1, n do
            local j = i % n + 1
            area = area + poly[2 * i - 1] * poly[2 * j] - poly[2 * j - 1] * poly[2 * i]
            cap0[i], cap1[i] = at(i, s0), at(i, s1)
            solid.pts[2 * i - 1], solid.pts[2 * i] = cap0[i], cap1[i]
        end
        add(cap0, -R[1], -R[2], -R[3])
        add(cap1, R[1], R[2], R[3])
        local o = area > 0 and 1 or -1 -- naar buiten: rechts van de rand als de doorsnede met de klok mee loopt
        for i = 1, n do
            local j = i % n + 1
            local da, du = poly[2 * j - 1] - poly[2 * i - 1], poly[2 * j] - poly[2 * i]
            local l = math.sqrt(da * da + du * du)
            if l > 1e-6 then
                local na, nu = o * du / l, -o * da / l
                add({ at(i, s0), at(j, s0), at(j, s1), at(i, s1) }, A[1] * na + U[1] * nu, A[2] * na + U[2] * nu, A[3] * na + U[3] * nu)
            end
        end
    end
    s.faces = faces
    return faces
end

-- Hoe ver het deel buiten het vlak f blijft (m); negatief = er doorheen
local function gap(f, solid)
    local n, c, least = f.n, f.c, math.huge
    local nx, ny, nz = n[1], n[2], n[3]
    local d = nx * c[1] + ny * c[2] + nz * c[3]
    for _, p in ipairs(solid.pts) do
        least = math.min(least, nx * p[1] + ny * p[2] + nz * p[3] - d)
    end
    return least
end

-- Het vlak van een van beide delen met het andere deel helemaal aan de buitenkant, en van wie het is. Delen die door
-- elkaar steken: het vlak waar ze het minst doorheen gaan. known onthoudt de keuze per paar: van twee delen die vast aan
-- elkaar zitten voor altijd, van de andere zolang hij nog klopt.
local function divider(a, b, known)
    if a.i > b.i then
        a, b = b, a
    end
    local key = a.i * 1000 + b.i
    local old = known[key]
    if old ~= nil then
        local owner, other = old.first and a or b, old.first and b or a
        local f = owner.faces[old.face]
        if f ~= nil and ((a.frame ~= nil and a.frame == b.frame) or gap(f, other) > old.gap - 0.002) then
            return f, owner, old.gap
        end
    end
    local best = { gap = -math.huge }
    for _, first in ipairs({ true, false }) do
        for i, f in ipairs((first and a or b).faces) do
            local d = best.gap < 0 and math.min(gap(f, first and b or a), 0) or -math.huge -- 0 = helemaal los: goed genoeg
            if d > best.gap then
                best = { gap = d > -0.0001 and 0 or d, first = first, face = i }
            end
        end
    end
    known[key] = best
    local owner = best.first and a or b
    return owner.faces[best.face], owner, best.gap
end

-- Vallen twee delen op het scherm echt niet over elkaar heen? Dan loopt er langs een rand van een van beide een lijn ertussen.
local function apart(a, b, project)
    for _, it in ipairs({ a, b }) do
        if it.dots == nil then -- de hoekpunten op het scherm, elk één keer
            it.dots = {}
            for _, p in ipairs(it.solid.pts) do
                local x, y = project(p)
                if x ~= nil then
                    it.dots[#it.dots + 1], it.dots[#it.dots + 2] = x, y
                end
            end
        end
    end
    local A, B = a.dots, b.dots
    for _, it in ipairs({ a, b }) do
        for _, face in ipairs(it.faces) do
            local p = face.pts
            for i = 1, #p, 2 do
                local j = (i + 1) % #p + 1
                local nx, ny = p[j + 1] - p[i + 1], p[i] - p[j]
                local lo, hi = math.huge, -math.huge
                for k = 1, #A, 2 do
                    local d = A[k] * nx + A[k + 1] * ny
                    if d < lo then lo = d end
                    if d > hi then hi = d end
                end
                local below, above = true, true -- ligt b er helemaal onder of boven?
                for k = 1, #B, 2 do
                    local d = B[k] * nx + B[k + 1] * ny
                    below, above = below and d <= lo + 1e-6, above and d >= hi - 1e-6
                    if not below and not above then
                        break
                    end
                end
                if below or above then
                    return true
                end
            end
        end
    end
    return false
end

-- De zichtbare vlakken van de kraan van achter naar voor: { pts = plek op het scherm, f }. project en toViewer: zie
-- drawMachine. Op afstand sorteren is niet genoeg: het midden van een ruit ligt vaak verder weg dan dat van de wand
-- eronder. Van twee delen die over elkaar heen vallen beslist daarom het vlak ertussen: het deel aan de kant van de
-- kijker komt later.
-- tiny: delen die op het scherm kleiner zijn vallen weg
function Screen.paintOrder(s, project, toViewer, tiny)
    local list, item = {}, nil
    for _, f in ipairs(Screen.machineFaces(s)) do
        local tx, ty, tz = toViewer(f.c)
        f.front = f.n[1] * tx + f.n[2] * ty + f.n[3] * tz > 1e-6
        if f.front then
            if item == nil or item.solid ~= f.solid then
                item = { solid = f.solid, faces = {}, x0 = math.huge, x1 = -math.huge, y0 = math.huge, y1 = -math.huge, p0 = math.huge, p1 = -math.huge, q0 = math.huge, q1 = -math.huge, d0 = math.huge, d1 = -math.huge, depth = 0, behind = {} }
            end
            local pts, depth = {}, 0
            for i, p in ipairs(f.pts) do
                local x, y, d = project(p)
                if x == nil then
                    pts = nil
                    break
                end
                pts[2 * i - 1], pts[2 * i], depth = x, y, depth + d
                item.x0, item.x1 = math.min(item.x0, x), math.max(item.x1, x)
                item.y0, item.y1 = math.min(item.y0, y), math.max(item.y1, y)
                item.p0, item.p1 = math.min(item.p0, x + y), math.max(item.p1, x + y)
                item.q0, item.q1 = math.min(item.q0, x - y), math.max(item.q1, x - y)
                item.d0, item.d1 = math.min(item.d0, d), math.max(item.d1, d)
            end
            if pts ~= nil then
                if #item.faces == 0 then
                    list[#list + 1] = item
                end
                item.faces[#item.faces + 1] = { pts = pts, depth = depth / #f.pts, f = f }
                item.depth = item.depth + depth / #f.pts
            end
        end
    end
    local function farFirst(a, b) return a.depth > b.depth end
    for i = tiny ~= nil and #list or 0, 1, -1 do -- te klein om te zien (een bout in het bovenaanzicht): niet sorteren en niet tekenen
        local it = list[i]
        if it.x1 - it.x0 < tiny and it.y1 - it.y0 < tiny then
            table.remove(list, i)
        end
    end
    for _, it in ipairs(list) do
        it.depth = it.depth / #it.faces
        table.sort(it.faces, farFirst)
    end
    table.sort(list, farFirst)
    local M = Screen.MODELS[s.machine] or Screen.MODELS.excavator
    M.known = M.known or {}
    for i, a in ipairs(list) do -- behind: wat eerst getekend moet zijn
        for j = i + 1, #list do
            local b = list[j]
            if a.x0 < b.x1 and b.x0 < a.x1 and a.y0 < b.y1 and b.y0 < a.y1
                and a.p0 < b.p1 and b.p0 < a.p1 and a.q0 < b.q1 and b.q0 < a.q1 then
                local first, depth = a, 0 -- a ligt verder weg
                if a.d0 < b.d1 then
                    local f, owner, through = divider(a.solid, b.solid, M.known)
                    first, depth = (owner == a.solid) == f.front and a or b, through
                end
                local later = first == a and b or a
                later.behind[#later.behind + 1] = { first = first, gap = depth }
            end
        end
    end
    local out = {}
    -- Eerst alles wat achter een deel hoort, dan het deel zelf. Een kring (a achter b achter c achter a) komt bijna altijd
    -- van twee delen die net niet over elkaar vallen, anders van twee die door elkaar steken: die regel vervalt, en
    -- put geeft false: opnieuw beginnen.
    local function put(it)
        if it.done then
            return true
        elseif it.busy then
            local node, weakest, least = it, nil, math.huge
            repeat
                local rule = node.via
                if rule.apart == nil then -- per beeld één keer per paar: dit is het duurste rekenwerk
                    rule.apart = apart(node, rule.first, project)
                end
                local value = rule.apart and -math.huge or rule.gap
                if value < least then
                    weakest, least = rule, value
                end
                node = rule.first
            until node == it or least == -math.huge
            weakest.void = true
            return false
        end
        it.busy = true
        for _, rule in ipairs(it.behind) do
            it.via = rule
            if not rule.void and not put(rule.first) then
                it.busy = false
                return false
            end
        end
        it.done = true
        for _, face in ipairs(it.faces) do
            out[#out + 1] = face
        end
        return true
    end
    for _, it in ipairs(list) do
        while not put(it) do
        end
    end
    return out
end

-- Tekent de kraan in het vak v. project(p) geeft x, y (pixels van het voorbeeldscherm) en de diepte (groter = verder
-- weg), of nil achter de camera; toViewer(p) de richting naar de kijker; light de richting naar het licht (lengte 1).
-- Alleen vlakken naar de kijker toe, van achter naar voor, en hoe meer naar het licht hoe lichter.
function Screen.drawMachine(g, v, s, project, toViewer, light)
    if Screen.modern() ~= nil and Screen.isOff("machine") then
        return
    end
    for _, item in ipairs(Screen.paintOrder(s, project, toViewer, 0.4)) do
        local n, c = item.f.n, item.f.color
        local k = 0.5 + 0.5 * math.max(0, n[1] * light[1] + n[2] * light[2] + n[3] * light[3])
        g.poly(item.pts, { c[1] * k, c[2] * k, c[3] * k, 1 }, v)
    end
end

-- Richting naar het licht: vooral van boven, wat van achter (-d) en links (-r) van de giek
local function lightFrom(s, back, left, up)
    local x, y, z = -s.dx * back - s.rx * left, up, -s.dz * back - s.rz * left
    local l = math.sqrt(x * x + y * y + z * z)
    return { x / l, y / l, z / l }
end

-- Het werkscherm in pixels van het voorbeeldscherm, in stappen: { functie(g, s, vak), vak }. Op het glas en in het menu
-- precies hetzelfde.
function Screen.steps(s)
    if s.keypad then
        return { { Screen.drawLogin } }
    end
    local M = Screen.modern()
    local frame = M or Screen
    local steps = { { function(g)
        frame.drawFrame(g, s)
        frame.drawLightbar(g, s)
        Screen.machineFaces(s) -- voor de aanzichten hierna
    end } }
    for _, v in ipairs(Screen.panels()) do
        local name = Screen.VIEW_INFO[Screen.settings.slots[v.slot]][1]
        steps[#steps + 1] = { M ~= nil and M[name] or Screen[name], v }
    end
    steps[#steps + 1] = { function(g)
        frame.drawValues(g, s)
        Screen.drawWarning(g, s)
    end }
    return steps
end

function Screen.paintStep(g, s, step)
    local M = Screen.modern()
    Screen.setPalette(M ~= nil and (s.keypad and M.menuColors() or M.COLORS) or nil)
    step[1](g, s, step[2])
end

function Screen.drawWarning(g, s)
    if s.overcut and (getTimeSec() * 4) % 2 < 1.3 then -- te diep: een knipperende rode rand om de vakken
        local x, y, w, h = 38, 80, 477, 227
        if Screen.modern() ~= nil then
            local V = Screen.modern().VIEWS
            x, y, w, h = V.x, V.y, V.w, V.h
        end
        for _, r in ipairs({ { x - 3, y - 3, w + 6, 3 }, { x - 3, y + h, w + 6, 3 }, { x - 3, y - 3, 3, h + 6 }, { x + w, y - 3, 3, h + 6 } }) do
            g.rect(r[1], r[2], r[3], r[4], C.red)
        end
        g.rect(x + 198, y, 82, 16, C.red)
        g.text("TE DIEP", x + 239, y + 12, 7, C.white, true, 0.5)
    end
end

-- Het koppelpunt van de bak aan het eind van de arm ({ x, y, z } in de wereld), of nil.
-- shortcut: het eerste koppelpunt voor een bak; staat een schuifblad eerder in de xml van de machine, dan wijst de arm daarheen.
function Screen.couplerPoint(vehicle)
    local spec = vehicle.spec_attacherJoints
    for _, joint in ipairs(spec ~= nil and spec.attacherJoints or {}) do
        if joint.jointType == AttacherJoints.JOINTTYPE_WHEELLOADER and entityExists(joint.jointTransform) then
            return { getWorldTranslation(joint.jointTransform) }
        end
    end
    return nil
end

-- Alles wat de aanzichten van de machine moeten weten, één keer per beeld:
--   m            de meting (Earthworks.measure), of nil zonder herkende bak
--   mx, mz       het midden van de machine in de wereld; ground = het terrein daar
--   fx, fz       vooruit van het onderstel
--   dx, dz       de richting van de giek (van de machine naar de snijkant); rx, rz = rechts daarvan
--   hand         waar de arm naartoe wijst: het midden van de snijkant, zonder bak het koppelpunt, of nil (dan geen arm)
--   tip          zo ver ligt hand van de machine, langs de giek gemeten
--   terrain      function(x, z): de hoogte van het terrein
--   designY      function(x, z): de hoogte van het doel (ontwerp + offset), of nil buiten het ontwerp
--   offset, feet de offset in meter, en true als het spel op mijlen staat (dan toont het scherm voet)
function Screen.getState(vehicle)
    local spec = vehicle.spec_earthworks
    local s = { m = Earthworks.measure(vehicle), offset = spec.offset, feet = g_i18n ~= nil and g_i18n.useMiles == true, tip = 0, machine = spec.machine, autos = spec.autos }
    -- het cijferblok in plaats van het werkscherm: niet ingelogd, of in het menu een nieuwe pincode kiezen
    s.keypad = spec.loggedIn ~= true and "login" or (Screen.menu ~= nil and Screen.menu.newPin and "new") or nil
    local mx, _, mz = getWorldTranslation(vehicle.rootNode)
    local fx, _, fz = localDirectionToWorld(vehicle.rootNode, 0, 0, 1)
    local flen = math.sqrt(fx * fx + fz * fz)
    if flen > 0.01 then
        fx, fz = fx / flen, fz / flen
    else
        fx, fz = 0, 1
    end
    s.mx, s.mz, s.fx, s.fz, s.dx, s.dz = mx, mz, fx, fz, fx, fz
    function s.terrain(x, z)
        if g_terrainNode == nil or g_terrainNode == 0 then
            return 0
        end
        return getTerrainHeightAtWorldPos(g_terrainNode, x, 0, z)
    end
    function s.designY(x, z)
        local y = (s.m ~= nil and s.m.design ~= nil) and Earthworks.heightAt(s.m.design, x, z) or nil
        return y ~= nil and y + s.offset or nil
    end
    s.hand = s.m ~= nil and s.m.edge.center or Screen.couplerPoint(vehicle)
    if s.hand ~= nil then
        local ex, ez = s.hand[1] - mx, s.hand[3] - mz
        local len = math.sqrt(ex * ex + ez * ez)
        if len > 0.5 then -- hangt de bak recht boven het midden, dan blijft de richting die van het onderstel
            s.dx, s.dz = ex / len, ez / len
        end
        s.tip = ex * s.dx + ez * s.dz
    end
    -- zo ver moeten de aanzichten reiken: REACH, of verder als de bak verder komt (een long reach). Groeit alleen, zodat
    -- het beeld niet bij elke beweging verspringt; hooguit 25 m, zodat een rare meting het beeld niet leeg maakt.
    spec.reach = math.max(spec.reach or Screen.REACH, math.min(s.tip + 1.5, 25))
    s.reach = spec.reach
    spec.arm = spec.arm or { length = Screen.REACH * 0.75 } -- de langste arm tot nu toe (machineFaces)
    s.arm = spec.arm
    local S = Screen.settings
    if s.m ~= nil then
        s.guide = Screen.guide(s.m.cut, S.point)
        s.overcut = S.overcut and Screen.isOvercut(s.m.cut)
        local c, axis = s.m.edge.center, s.m.shown ~= nil and s.m.shown.axis or nil
        s.line = S.line and Earthworks.lineOffset(c[1], c[3], nil, s.dx, s.dz) or nil
        if s.line == nil and axis ~= nil and Screen.modern() ~= nil then -- nieuwe stijl: anders het hart van het pad of de sloot
            s.line = Earthworks.lineOffset(c[1], c[3], axis, s.dx, s.dz)
        end
    end
    s.rx, s.rz = -s.dz, s.dx -- rechts van de richting (dx, dz)
    s.ground = s.terrain(mx, mz)
    return s
end

-- Het cijferblok van het inlogscherm: 1-9, dan wissen, 0 en OK
function Screen.keypadKeys()
    local keys = {}
    for i, key in ipairs({ "1", "2", "3", "4", "5", "6", "7", "8", "9", "back", "0", "ok" }) do
        keys[i] = { key = key, x = 204 + (i - 1) % 3 * 56, y = 146 + math.floor((i - 1) / 3) * 36, w = 50, h = 30 }
    end
    return keys
end

-- Het inlogscherm (of een nieuwe pincode kiezen): de titelbalk, vier vakjes voor de cijfers en het cijferblok. Intoetsen
-- gaat met de muis in het menu; op het glas staat daarom een aanwijzing.
function Screen.drawLogin(g, s)
    Screen.drawTitle(g)
    local m = Screen.menu
    local digits = m ~= nil and m.digits or ""
    g.text(s.keypad == "new" and "NIEUWE PINCODE" or "INLOGGEN", 285.5, 86, 9, C.white, true, 0.5)
    g.text("VOER JE PINCODE IN", 285.5, 100, 5.5, C.label, false, 0.5)
    for i = 1, 4 do
        local x = 285.5 + (i - 2.5) * 24
        g.rect(x - 9, 108, 18, 26, C.dark)
        if i <= #digits then
            g.box(x, 121, 8, 8, C.white, 0, DISC)
        end
    end
    for _, k in ipairs(Screen.keypadKeys()) do
        g.rect(k.x, k.y, k.w, k.h, k.key == "ok" and C.green or C.button)
        if k.key == "back" then -- een pijl naar links (de letters hebben geen ←)
            g.box(k.x + k.w * 0.5, k.y + k.h * 0.5, 10, 9, C.white, -math.pi * 0.5, TRIANGLE)
        else
            g.text(k.key == "ok" and "OK" or k.key, k.x + k.w * 0.5, k.y + 19.5, 8, C.white, true, 0.5)
        end
    end
    if m ~= nil and m.message ~= nil then
        g.text(m.message, 285.5, 304, 6, C.yellow, true, 0.5)
    end
    if m == nil then
        g.text("OPEN HET MENU OM IN TE LOGGEN", 285.5, 322, 6, C.label, false, 0.5)
    elseif s.keypad == "login" and Screen.settings.pin == "0000" then
        g.text(Screen.tr("STANDAARD PINCODE") .. ": 0000", 285.5, 322, 5, C.label, false, 0.5)
    end
end

-- Een toets van het cijferblok: inloggen, of (m.newPin) de nieuwe pincode instellen. Leeg wissen = terug.
function Screen.pressKey(m, key)
    m.digits = m.digits or ""
    if key == "back" then
        if m.digits == "" and m.newPin then
            m.newPin, m.popup = nil, "lang"
        end
        m.digits = string.sub(m.digits, 1, -2)
    elseif key ~= "ok" then
        m.digits, m.message = string.sub(m.digits .. key, 1, 4), nil
    elseif #m.digits < 4 then
        m.message = "VOER 4 CIJFERS IN"
    elseif m.newPin then
        Screen.settings.pin, m.digits, m.newPin, m.popup, m.message = m.digits, "", nil, "lang", "PINCODE GEWIJZIGD"
    elseif m.digits == Screen.settings.pin then
        m.vehicle.spec_earthworks.loggedIn, m.digits, m.message = true, "", nil
    else
        m.digits, m.message = "", "VERKEERDE PINCODE"
    end
end

-- De titelbalk: geel tot de rand van het glas, met de tijd, het merkteken en vier pictogrammen (scherm, bel, taal, kaart)
function Screen.drawTitle(g)
    if Screen.modern() ~= nil then
        Screen.modern().drawTitle(g)
        return
    end
    g.rect(0, 16, 571, 31, C.yellow) -- tot de rand van het glas: geen zwart opzij
    g.rect(0, 47, 571, 318, C.panel)

    -- statusbalk: de tijd in het spel
    local env = g_currentMission ~= nil and g_currentMission.environment or nil
    if env ~= nil and env.currentHour ~= nil then
        g.text(string.format("%d:%02d", env.currentHour, env.currentMinute or 0), 558, 13, 6, C.white, false, 1)
    end

    -- titelbalk: merkteken, naam en vier pictogrammen (post, bel, gebruiker, menu)
    g.box(24, 31.5, 17, 17, C.dark, 0, DISC)
    -- een schep schuin in de schijf: blad linksonder, steel met handgreep naar rechtsboven
    g.box(21.2, 34.3, 5, 6, C.yellow, -math.pi / 4, ROUNDED)
    g.box(25.6, 29.9, 1.6, 7, C.yellow, -math.pi / 4)
    g.box(28.3, 27.2, 4.5, 1.6, C.yellow, -math.pi / 4)
    g.text("Trimble Earthworks", 38, 36, 8.5, C.dark, true)
    g.rect(467, 27, 12, 9, C.dark)
    g.rect(469, 29, 8, 5, C.yellow)
    g.box(500, 30, 9, 9, C.dark, 0, DISC)
    g.rect(495, 31, 10, 5, C.dark)
    g.box(525, 28, 7, 7, C.dark, 0, DISC)
    g.box(525, 36, 12, 6, C.dark, 0, ROUNDED)
    for i = 0, 8 do
        g.rect(543 + (i % 3) * 4.5, 26 + math.floor(i / 3) * 4.5, 3, 3, C.dark)
    end
end

-- De vaste delen: titelbalk, de regel met het ontwerp en de offset, en de knoppen rechts (alleen beeld)
function Screen.drawFrame(g, s)
    Screen.drawTitle(g)
    g.rect(0, 47, 518, 31, C.strip)

    -- de regel onder de titelbalk: de naam van het ontwerp, de offset en de lagen
    local shown = s.m ~= nil and s.m.shown or nil
    local width = g.text(shown ~= nil and tostring(shown.name) or "- - -", 40, 68, 10, C.white, true, 0, 250)
    s.spots = { name = { 36, 52, width + 25, 24 } } -- de naam: in het menu aan te klikken
    g.rect(48 + width, 56, 9, 12, C.white)
    for i = 0, 2 do
        g.rect(50 + width, 59 + i * 3, 5, 1, C.strip)
    end
    local factor, unit = s.feet and 3.28084 or 1, s.feet and "FT" or "M"
    width = g.text(string.format("%.2f", s.offset * factor), 335, 68, 9.5, C.white, true)
    g.text(unit, 339 + width, 68, 6.5, C.white, true)
    s.spots.up, s.spots.down = { 364 + width, 51, 18, 11 }, { 364 + width, 62, 18, 11 } -- de pijlen: in het menu aan te klikken
    g.rect(366 + width, 62, 14, 1.5, C.white)
    g.box(373 + width, 57.5, 7, 6, C.white, math.pi, TRIANGLE)
    g.box(373 + width, 67.5, 7, 6, C.white, 0, TRIANGLE)
    if s.line ~= nil then -- langs de lijn A-B: zoveel zit de bak links (L) of rechts (R) van de lijn
        g.text(string.format("%s %.2f %s", Screen.tr("LIJN"), math.abs(s.line) * factor, s.line > 0 and "R" or "L"), 392 + width, 67, 7, C.cyan, true, 0, 490 - 392 - width)
    end
    for i = 0, 2 do
        g.box(500, 58 + i * 4.5, 16 - i * 2, 2, C.white)
    end

    -- de knoppen rechts: weergave, bericht, bak en instellingen
    g.box(541, 71, 38, 34, C.button, 0, ROUNDED)
    g.rect(532, 63, 18, 13, C.white)
    g.rect(534, 65, 14, 9, C.button)
    g.box(547, 78, 9, 9, C.white, 0, DISC)
    g.box(551, 96, 16, 16, C.blue, 0, DISC)
    for i = -1, 1 do
        g.box(551 + i * 4, 96, 2.4, 2.4, C.white, 0, DISC)
    end
    g.box(541, 200, 38, 44, C.strip, 0, ROUNDED)
    g.rect(533, 191, 16, 10, C.white)
    g.box(541, 205, 16, 12, C.white, 0, TRIANGLE)
    g.box(541, 333, 38, 34, C.button, 0, ROUNDED)
    g.box(541, 333, 16, 16, C.white, 0, DISC)
    g.box(541, 333, 6, 6, C.button, 0, DISC)
end

-- De lichtbalk links: rood erboven als de snijkant te hoog zit, blauw eronder als hij te laag zit, steeds donkerder naar
-- buiten. In het midden twee pijlen naar elkaar toe, allebei groen op hoogte.
function Screen.drawLightbar(g, s)
    local L = Screen.LIGHTBAR
    local step = L.seg + L.gap
    local d = s.guide -- het meetpunt uit het menu
    local off = Screen.offGrade(d)
    local lit = off ~= nil and math.min(L.n, math.ceil(off / Screen.BAR_STEP)) or 0
    for i = 1, L.n do
        local f = 1 - 0.75 * (i - 1) / (L.n - 1) -- lineair licht: het buitenste blokje is ongeveer half zo helder
        local on = i <= lit
        local red, blue = C.barOff, C.barOff
        if on and d > 0 then
            red = { C.red[1] * f, C.red[2] * f, C.red[3] * f, 1 }
        elseif on then
            blue = { C.blue[1] * f, C.blue[2] * f, C.blue[3] * f, 1 }
        end
        g.rect(L.x, L.mid - 6 - i * step, L.w, L.seg, red)
        g.rect(L.x, L.mid + 6 + i * step - L.seg, L.w, L.seg, blue)
    end
    local level = off == 0 and C.green or C.barOff
    g.box(L.x + L.w * 0.5, L.mid - 4, L.w, 7, level, 0, TRIANGLE)      -- wijst omlaag
    g.box(L.x + L.w * 0.5, L.mid + 4, L.w, 7, level, math.pi, TRIANGLE) -- wijst omhoog
end

-- Dwarsprofiel: de bak van achteren gezien, met het terrein en het doel onder de snijkant
function Screen.drawSection(g, s, v)
    local M = Screen.modern()
    g.rect(v.x, v.y, v.w, v.h, C.sky)
    if s.m == nil then
        return
    end
    local e = s.m.edge
    local hx, hz = e.right[1] - e.left[1], e.right[3] - e.left[3]
    local hl = math.sqrt(hx * hx + hz * hz)
    if hl < 0.05 then
        return -- de snijkant staat rechtop
    end
    hx, hz = hx / hl, hz / hl
    local c = e.center
    local k = math.min(v.w * 0.5, v.h * 0.9) / (math.max(hl, 0.5) * Screen.settings.zooms.section) -- pixels per meter: de bak vult de halve breedte
    local cx, cy = v.x + v.w * 0.5, v.y + v.h * 0.6
    local n, span = 16, v.w / k
    -- punt i van de n + 1 over de breedte van het vak: opzij van het midden (m) en de plek in de wereld
    local function across(i)
        local a = (i / n - 0.5) * span
        return a, c[1] + hx * a, c[3] + hz * a
    end
    local function S(a, y)
        return cx + a * k, cy - (y - c[2]) * k
    end
    if M ~= nil then
        M.soil(g, v, n, function(i)
            local a, wx, wz = across(i)
            return S(a, s.designY(wx, wz) or s.terrain(wx, wz))
        end)
    end
    for i = 0, M == nil and n - 1 or -1 do -- de grond onder het terrein, in kolommen
        local a, wx, wz = across(i + 0.5)
        local _, top = S(a, s.terrain(wx, wz))
        top = math.clamp(top, v.y, v.y + v.h)
        g.rect(v.x + i * v.w / n, top, v.w / n, v.y + v.h - top, C.ground)
    end
    g.curve(v, n, function(i)
        local a, wx, wz = across(i)
        return S(a, s.terrain(wx, wz))
    end, 1, C.line)
    g.curve(v, n, function(i)
        local a, wx, wz = across(i)
        local y = s.designY(wx, wz)
        if y ~= nil then
            return S(a, y)
        end
        return nil
    end, 2, C.green)
    if M ~= nil then
        M.originalLine(g, s, v, n, function(i)
            local a, wx, wz = across(i)
            local y = s.designY(wx, wz)
            if y ~= nil then
                return S(a, y - s.offset)
            end
            return nil
        end)
        M.sectionBucket(g, s, v, S, hl, hx, hz)
        return
    end
    -- de bak: een vlak boven de snijkant, dat meekantelt
    local lx, ly = S(-hl * 0.5, e.left[2])
    local rx, ry = S(hl * 0.5, e.right[2])
    local len = math.sqrt((rx - lx) ^ 2 + (ry - ly) ^ 2)
    local ux, uy = (ry - ly) / len, -(rx - lx) / len -- loodrecht op de snijkant, omhoog
    local bh = math.min(0.9 * k, v.h * 0.45)
    g.box((lx + rx) * 0.5 + ux * bh * 0.5, (ly + ry) * 0.5 + uy * bh * 0.5, len, bh, C.machine, math.atan2(ly - ry, rx - lx))
    g.vline(v, lx, ly, rx, ry, 2, C.edge)
end

-- Zijaanzicht: de machine van opzij langs de giek, met het terrein en het doel
function Screen.drawProfile(g, s, v)
    local M = Screen.modern()
    g.rect(v.x, v.y, v.w, v.h, C.side)
    -- zoveel meter in beeld (70% voor de machine), en minstens 9 m hoog; in n stukjes
    local k0 = math.min(v.w / math.max(15, (s.reach + 0.5) / 0.7), v.h / 9)
    local k = k0 / (Screen.settings.zooms.profile * (M ~= nil and M.PROFILE_ZOOM or 1)) -- de nieuwe stijl staat dichter op de bak
    local span, n = v.w / k, 24
    -- hier staat het midden van de machine op het terrein; zoomen gaat rond de bak, die blijft op zijn plek
    local bucketUp = s.hand ~= nil and s.hand[2] - s.ground or 0
    local ox, oy = v.x + v.w * 0.3 - s.tip * (k - k0), v.y + v.h * 0.62 + bucketUp * (k - k0)
    local function Q(dist, y)
        return ox + dist * k, oy - (y - s.ground) * k
    end
    -- punt i van de n + 1 over de breedte van het vak: de afstand langs de giek en de plek in de wereld
    local function along(i)
        local dist = i / n * span - (ox - v.x) / k
        return dist, s.mx + s.dx * dist, s.mz + s.dz * dist
    end
    if M ~= nil then
        M.soil(g, v, n, function(i)
            local dist, wx, wz = along(i)
            return Q(dist, s.designY(wx, wz) or s.terrain(wx, wz))
        end)
    end
    g.curve(v, n, function(i)
        local dist, wx, wz = along(i)
        return Q(dist, s.terrain(wx, wz))
    end, 1, C.line)
    g.curve(v, n, function(i)
        local dist, wx, wz = along(i)
        local y = s.designY(wx, wz)
        if y ~= nil then
            return Q(dist, y)
        end
        return nil
    end, 2, C.green)

    local px, py = Q(0.9, s.ground + 1.9) -- het draaipunt van de giek
    if M == nil then
        g.circle(v, px, py, s.reach * k, 36, 1, C.label)
    else
        M.originalLine(g, s, v, n, function(i)
            local dist, wx, wz = along(i)
            local y = s.designY(wx, wz)
            if y ~= nil then
                return Q(dist, y - s.offset)
            end
            return nil
        end)
    end
    -- de kraan van rechts gezien (de giek wijst naar rechts): dichterbij = verder naar rechts op de machine
    Screen.drawMachine(g, v, s, function(p)
        local ax, az = p[1] - s.mx, p[3] - s.mz
        local x, y = Q(ax * s.dx + az * s.dz, p[2])
        return x, y, -(ax * s.rx + az * s.rz)
    end, function() return s.rx, 0, s.rz end, lightFrom(s, 0.3, -1, 0.6))
    if s.m ~= nil then
        local tx, ty = Q(s.tip, s.m.edge.center[2])
        if tx > v.x and tx < v.x + v.w and ty > v.y and ty < v.y + v.h then
            g.box(tx, ty, 4, 4, C.edge, 0, DISC)
        end
        if M ~= nil then
            local target = s.designY(s.m.edge.center[1], s.m.edge.center[3])
            local _, y = Q(s.tip, target or 0)
            M.focus(g, v, tx, ty, target ~= nil and y or nil)
        end
    end
end

-- Het ontwerp om zijn hoogte vragen is duur, dus de kaart onthoudt die per vakje: targets[id][ix][iz] = hoogte, of false
-- buiten het ontwerp. Per beeld hooguit MAP_ASK vragen; wat dan nog ontbreekt komt in de beelden erna. Elke rij wordt om
-- de MAP_TURNS beelden (2 s) opnieuw gevraagd, want een ontwerp kan veranderen.
Screen.targets, Screen.MAP_ASK, Screen.MAP_TURNS = {}, 500, 30

-- De kleur van vakje (ix, iz) met hoogte y als function(ix, iz, y), of nil als hij nog niet bekend is; grijs buiten het ontwerp
function Screen.mapColors(design, offset)
    if design == nil then
        return function() return C.mapGrey end
    end
    local targets = Screen.targets[design.id] or {}
    Screen.targets[design.id] = targets
    local cell, left, turn = Earthworks.MAP_CELL, Screen.MAP_ASK, math.floor(getTimeSec() * Screen.REDRAW) % Screen.MAP_TURNS
    return function(ix, iz, y)
        local row = targets[ix]
        if row == nil then
            row = {}
            targets[ix] = row
        end
        local target = row[iz]
        if left > 0 and (target == nil or ix % Screen.MAP_TURNS == turn) then
            left = left - 1
            target = Earthworks.heightAt(design, (ix + 0.5) * cell, (iz + 0.5) * cell) or false
            row[iz] = target
        end
        if not target then
            return target == false and C.mapGrey or nil
        end
        local d = y - target - offset
        return Screen.offGrade(d) == 0 and C.mapGreen or d > 0 and C.mapRed or C.mapBlue
    end
end

-- Bovenaanzicht: de machine met de giek omhoog, de ontwerpen als lijnen (het actieve groen) en de cirkel
function Screen.drawPlan(g, s, v)
    g.rect(v.x, v.y, v.w, v.h, C.sand)
    local k0 = math.min(v.w, v.h) * 0.375 / s.reach -- pixels per meter zonder zoom
    local k = k0 / Screen.settings.zooms.plan
    local cx, cy = v.x + v.w * 0.5, v.y + v.h * 0.53 + s.tip * (k - k0) -- zoomen rond de bak: die blijft op zijn plek
    local function P(wx, wz)
        local ax, az = wx - s.mx, wz - s.mz
        return cx + (ax * s.rx + az * s.rz) * k, cy - (ax * s.dx + az * s.dz) * k
    end
    local m = Screen.menu
    if m ~= nil then -- van het scherm terug naar de wereld, om een plek op de kaart aan te klikken
        m.planAt = function(x, y)
            local ax, az = (x - cx) / k, (cy - y) / k
            return { s.mx + ax * s.rx + az * s.dx, s.mz + ax * s.rz + az * s.dz }
        end
    end
    local function outline(poly, t, color)
        local n = #poly
        for i = 1, n do
            local a, b = poly[i], poly[i % n + 1]
            local xa, ya = P(a.x, a.z)
            local xb, yb = P(b.x, b.z)
            g.vline(v, xa, ya, xb, yb, t, color)
        end
    end
    local M = Screen.modern()
    if M ~= nil then
        M.planSurface(g, s, v, P)
    end
    if Screen.settings.map then -- de kaart: alleen de vakjes in dit vak, gekleurd tegen het doel (grijs buiten het ontwerp)
        local cell, map = Earthworks.MAP_CELL, Earthworks.getMap()
        local reach = math.sqrt((v.w * 0.5) ^ 2 + math.max(cy - v.y, v.y + v.h - cy) ^ 2) / k -- tot de verste hoek
        local size, rot = cell * k + 0.6, math.atan2(s.dx, s.rx) -- de x-as van de wereld op het scherm
        local colorOf = Screen.mapColors(s.m ~= nil and s.m.design or nil, s.offset)
        for ix = math.floor((s.mx - reach) / cell), math.floor((s.mx + reach) / cell) do
            local row = map[ix]
            if row ~= nil then
                local first, color = nil, nil -- vakjes naast elkaar met dezelfde kleur worden samen één balk
                local last = math.floor((s.mz + reach) / cell) + 1
                for iz = math.floor((s.mz - reach) / cell), last do
                    local y, new = row[iz], nil
                    if y ~= nil and iz < last then
                        local x, py = P((ix + 0.5) * cell, (iz + 0.5) * cell)
                        if x > v.x + size and x < v.x + v.w - size and py > v.y + size and py < v.y + v.h - size then
                            new = colorOf(ix, iz, y)
                        end
                    end
                    if new ~= color then
                        if color ~= nil then
                            local x, py = P((ix + 0.5) * cell, (first + iz) * 0.5 * cell)
                            g.box(x, py, size, (iz - first) * cell * k + 0.6, color, rot)
                        end
                        first, color = iz, new
                    end
                end
            end
        end
    end
    local active = s.m ~= nil and s.m.design or nil
    for _, d in ipairs(s.m ~= nil and s.m.designs or {}) do
        if d ~= active then
            outline(d.outline, 1, C.design)
            if type(d.bottom) == "table" then
                outline(d.bottom, 1, C.design)
            end
        end
    end
    if active ~= nil then -- als laatste, zodat hij boven de andere ligt
        outline(active.outline, 2, C.green)
        if type(active.bottom) == "table" then
            outline(active.bottom, 2, C.green)
        end
    end
    if M == nil or not Screen.isOff("boundary") then
        g.circle(v, cx, cy, s.reach * k, 48, 1, C.ring)
    end
    -- de punten A en B, en de lijn ertussen (doorgetrokken als er langs gestuurd wordt)
    local a, b = Earthworks.linePoints()
    local dist = Earthworks.pointInfo()
    if dist ~= nil and dist > 0.01 then
        local ext = Screen.settings.line and 200 / dist or 0
        local xa, ya = P(a[1] + (a[1] - b[1]) * ext, a[3] + (a[3] - b[3]) * ext)
        local xb, yb = P(b[1] + (b[1] - a[1]) * ext, b[3] + (b[3] - a[3]) * ext)
        g.vline(v, xa, ya, xb, yb, 1.5, C.cyan)
    end
    for name, p in pairs(M == nil and Earthworks.points or {}) do
        name = string.upper(name)
        local x, y = P(p[1], p[3])
        if x > v.x + 6 and x < v.x + v.w - 6 and y > v.y + 6 and y < v.y + v.h - 6 then
            g.box(x, y, 9, 9, C.cyan, 0, DISC)
            g.text(name, x, y + 2.5, 5, C.dark, true, 0.5)
        end
    end

    -- de kraan van boven: het onderstel staat zoals het in de wereld staat; de bovenwagen en de giek wijzen omhoog
    Screen.drawMachine(g, v, s, function(p)
        local x, y = P(p[1], p[3])
        return x, y, -p[2]
    end, function() return 0, 1, 0 end, lightFrom(s, 0.4, 0.5, 1))
    if s.m ~= nil then
        local e = s.m.edge
        local lx, ly = P(e.left[1], e.left[3])
        local rx, ry = P(e.right[1], e.right[3])
        g.vline(v, lx, ly, rx, ry, 1.5, C.edge)
    end

    if M ~= nil then
        M.planOver(g, s, v, P)
    end
    if m ~= nil and m.inspect ~= nil then -- in het menu aangeklikt: zoveel af te graven of op te hogen op die plek
        local wx, wz = m.inspect[1], m.inspect[2]
        local x, y = P(wx, wz)
        if x > v.x and x < v.x + v.w and y > v.y and y < v.y + v.h then
            local cell = Earthworks.MAP_CELL
            local row, target = Earthworks.getMap()[math.floor(wx / cell)], s.designY(wx, wz)
            local d = target ~= nil and (row ~= nil and row[math.floor(wz / cell)] or s.terrain(wx, wz)) - target or nil
            local factor, unit = s.feet and 3.28084 or 1, s.feet and "FT" or "M"
            g.box(x, y, 5, 5, C.edge, 0, DISC)
            x, y = math.clamp(x, v.x + 32, v.x + v.w - 32), math.max(y - 12, v.y + 8)
            g.rect(x - 32, y - 7, 64, 13, C.dark)
            g.text(d ~= nil and string.format("%s %.2f %s", Screen.tr(d > 0 and "AFGRAVEN" or "OPHOGEN"), math.abs(d) * factor, unit) or "- - -", x, y + 2.5, 5.5, C.label, true, 0.5, 60)
        end
    end
    if M ~= nil then
        return
    end

    -- het merkteken linksboven
    g.box(v.x + 16, v.y + 15, 14, 14, C.red, 0, DISC)
    g.box(v.x + 16, v.y + 24, 9, 9, C.red, 0, TRIANGLE)
    g.box(v.x + 16, v.y + 15, 6, 6, C.white, 0, DISC)
end

-- 3D-aanzicht: van achter en boven de machine langs de giek: het terrein als raster, de ontwerpen (het actieve groen),
-- de cirkel en de kraan (solide, met de arm geschat zoals in het zijaanzicht) met de snijkant
function Screen.drawView3d(g, s, v)
    g.rect(v.x, v.y, v.w, v.h, C.sand)
    local R = s.reach
    -- de camera kijkt naar het terrein bijna halverwege de cirkel, van zoveel graden rond de kraan (0 = achter, mee met de
    -- giek) en zoveel graden erboven; standaard hoog genoeg om over het huis de arm te zien
    local S = Screen.settings
    local yaw, tilt, dist = math.rad(S.yaw), math.rad(S.tilt), 1.8 * R * S.zooms.view3d
    local hx, hz = s.dx * math.cos(yaw) + s.rx * math.sin(yaw), s.dz * math.cos(yaw) + s.rz * math.sin(yaw) -- kijkrichting over de grond
    local rx, rz = -hz, hx
    local cp, sp = math.cos(tilt), math.sin(tilt)
    local ex, ey, ez = s.mx + s.dx * 0.45 * R - hx * dist * cp, s.ground + dist * sp, s.mz + s.dz * 0.45 * R - hz * dist * cp
    local fx, fy, fz = hx * cp, -sp, hz * cp -- vooruit
    local ux, uy, uz = hx * sp, cp, hz * sp  -- omhoog (rechts = rx, rz)
    local focal, NEAR = math.min(v.w, v.h * 1.6) * 0.75, 0.3
    local cx, cy = v.x + v.w * 0.5, v.y + v.h * 0.45

    -- Lijn tussen twee punten in de wereld; het stuk achter de camera valt weg
    local function line(a, b, t, color)
        local ax, ay, az = a[1] - ex, a[2] - ey, a[3] - ez
        local bx, by, bz = b[1] - ex, b[2] - ey, b[3] - ez
        local x1, y1, z1 = ax * rx + az * rz, ax * ux + ay * uy + az * uz, ax * fx + ay * fy + az * fz
        local x2, y2, z2 = bx * rx + bz * rz, bx * ux + by * uy + bz * uz, bx * fx + by * fy + bz * fz
        if z1 < NEAR and z2 < NEAR then
            return
        elseif z1 < NEAR then
            local f = (NEAR - z1) / (z2 - z1)
            x1, y1, z1 = x1 + (x2 - x1) * f, y1 + (y2 - y1) * f, NEAR
        elseif z2 < NEAR then
            local f = (NEAR - z2) / (z1 - z2)
            x2, y2, z2 = x2 + (x1 - x2) * f, y2 + (y1 - y2) * f, NEAR
        end
        g.vline(v, cx + x1 / z1 * focal, cy - y1 / z1 * focal, cx + x2 / z2 * focal, cy - y2 / z2 * focal, t, color)
    end
    -- Een punt op het terrein: zoveel m langs de giek en opzij (+ = rechts) van het midden van de machine
    local function ground(along, side)
        local x, z = s.mx + s.dx * along + s.rx * side, s.mz + s.dz * along + s.rz * side
        return { x, s.terrain(x, z), z }
    end

    local M = Screen.modern()
    local function camera(p) -- een punt in de wereld gezien vanaf de camera: rechts, omhoog, vooruit
        local ax, ay, az = p[1] - ex, p[2] - ey, p[3] - ez
        return ax * rx + az * rz, ax * ux + ay * uy + az * uz, ax * fx + ay * fy + az * fz
    end
    local function onScreen(x, y, z)
        return cx + x / z * focal, cy - y / z * focal
    end
    -- het terrein als raster, ook achter de machine: de camera kan rond
    local N, a0, a1, w = 6, -1.1 * R, 1.4 * R, 1.1 * R
    for i = 0, (M == nil or not Screen.isOff("terrain")) and N or -1 do
        local side, along = -w + i / N * 2 * w, a0 + i / N * (a1 - a0)
        local pa, pb = ground(a0, side), ground(along, -w)
        for j = 1, 2 * N do
            local qa, qb = ground(a0 + j / (2 * N) * (a1 - a0), side), ground(along, -w + j / (2 * N) * 2 * w)
            line(pa, qa, 1, C.grid)
            line(pb, qb, 1, C.grid)
            pa, pb = qa, qb
        end
    end
    if M ~= nil then
        M.surface3d(g, s, v, camera, onScreen, NEAR, { ex, ey, ez })
    end
    -- de ontwerpen: op hun eigen hoogte, buiten het ontwerp op het terrein
    local function outline(d, poly, t, color)
        local function at(p)
            local y = Earthworks.heightAt(d, p.x, p.z)
            return { p.x, y ~= nil and y + s.offset or s.terrain(p.x, p.z), p.z }
        end
        for i = 1, #poly do
            line(at(poly[i]), at(poly[i % #poly + 1]), t, color)
        end
    end
    local active = s.m ~= nil and s.m.design or nil
    for _, d in ipairs(s.m ~= nil and s.m.designs or {}) do
        if d ~= active then
            outline(d, d.outline, 1, C.design)
            if type(d.bottom) == "table" then
                outline(d, d.bottom, 1, C.design)
            end
        end
    end
    if active ~= nil then
        outline(active, active.outline, 2, C.green)
        if type(active.bottom) == "table" then
            outline(active, active.bottom, 2, C.green)
        end
    end
    for i = 0, (M == nil or not Screen.isOff("boundary")) and 47 or -1, 2 do -- de stippelcirkel
        local a0, a1 = i / 48 * 2 * math.pi, (i + 1) / 48 * 2 * math.pi
        line(ground(math.cos(a0) * R, math.sin(a0) * R), ground(math.cos(a1) * R, math.sin(a1) * R), 1, C.ring)
    end
    local pa, pb = Earthworks.linePoints() -- de lijn A-B op zijn eigen hoogte
    if Earthworks.pointInfo() ~= nil then
        local ext = Screen.settings.line and 2 * R / math.max(Earthworks.pointInfo(), 0.5) or 0
        local function from(p, q)
            return { p[1] + (p[1] - q[1]) * ext, p[2] + (p[2] - q[2]) * ext, p[3] + (p[3] - q[3]) * ext }
        end
        line(from(pa, pb), from(pb, pa), 2, C.cyan)
    end

    local function project(p)
        local x, y, z = camera(p)
        if z > NEAR then
            return onScreen(x, y, z)
        end
        return nil
    end
    if M ~= nil then
        M.shadow3d(g, s, v, project)
        M.lines3d(s, line)
    end
    -- de kraan, solide; daarna de snijkant erover
    Screen.drawMachine(g, v, s, function(p)
        local ax, ay, az = p[1] - ex, p[2] - ey, p[3] - ez
        local z = ax * fx + ay * fy + az * fz
        if z < NEAR then
            return nil
        end
        return cx + (ax * rx + az * rz) / z * focal, cy - (ax * ux + ay * uy + az * uz) / z * focal, z
    end, function(p) return ex - p[1], ey - p[2], ez - p[3] end, lightFrom({ dx = hx, dz = hz, rx = rx, rz = rz }, 0.5, 0.6, 1)) -- licht van achter de camera
    if s.m ~= nil then
        line(s.m.edge.left, s.m.edge.right, 3, C.edge)
    end
    if M ~= nil then
        M.over3d(g, s, v, project, line)
    end
end

-- Alleen de waarde, groot: hoeveel het meetpunt boven (rood) of onder (blauw) het doel zit, en de twee kanten eronder
function Screen.drawCutFill(g, s, v)
    g.rect(v.x, v.y, v.w, v.h, C.sky)
    local factor, unit = s.feet and 3.28084 or 1, s.feet and "FT" or "M"
    local function value(d)
        return d ~= nil and string.format("%.2f", math.abs(d) * factor) or "-.--"
    end
    local d, level = s.guide, Screen.offGrade(s.guide) == 0
    local cx, cy, size = v.x + v.w * 0.5, v.y + v.h * 0.5, math.min(v.w / 5.5, v.h / 3.2)
    local cut = d ~= nil and d > 0
    g.box(cx, cy - size * 1.15, size * 1.3, size * 0.5, (cut and not level) and C.red or C.grid, 0, TRIANGLE)
    g.text(value(d), cx, cy + size * 0.5, size, level and C.green or C.ink, true, 0.5)
    g.box(cx, cy + size * 1.0, size * 1.3, size * 0.5, (d ~= nil and not cut and not level) and C.blue or C.grid, math.pi, TRIANGLE)
    local side = s.m ~= nil and s.m.cut or {}
    g.text(value(side.left), v.x + 5, v.y + v.h - 26, 6, C.ink, true)
    g.text(value(side.right), v.x + v.w - 5, v.y + v.h - 26, 6, C.ink, true, 1)
    g.text(string.format("%s [%s]", Screen.tr(cut and "AFGRAVEN" or "OPHOGEN"), unit), v.x + 5, v.y + 11, 5, C.ink, false)
end

-- De balk onderaan: CUT of FILL links, midden en rechts, en de naam van de bak
function Screen.drawValues(g, s)
    local factor, unit = s.feet and 3.28084 or 1, s.feet and "FT" or "M"
    local cells = { { key = "left", title = "LINKS", x = 95 }, { key = "center", title = "MIDDEN", x = 219 }, { key = "right", title = "RECHTS", x = 343 } }
    for _, cell in ipairs(cells) do
        local d = s.m ~= nil and s.m.cut[cell.key] or nil
        local cut = d ~= nil and d > 0
        g.text(d ~= nil and string.format("%.2f", math.abs(d) * factor) or "-.--", cell.x + 6, 337, 14, C.white, true, 1)
        -- het teken naast de waarde: de streep is het doel; boven de driehoek omlaag (CUT, afgraven: rood), eronder de
        -- driehoek omhoog (FILL, aanvullen: blauw). Op hoogte (zoals de lichtbalk) is de streep groen. De rest is donkergrijs.
        local level = Screen.offGrade(d) == 0
        g.box(cell.x + 23, 323.5, 18, 8, (cut and not level) and C.red or C.dark, 0, TRIANGLE)
        g.rect(cell.x + 12, 328, 22, 2.5, level and C.green or C.dark)
        g.box(cell.x + 23, 335, 18, 8, (d ~= nil and not cut and not level) and C.blue or C.dark, math.pi, TRIANGLE)
        local point = Screen.settings.point -- het meetpunt (of de twee) met een geel opschrift
        local chosen = point == cell.key or (point == "two" and cell.key ~= "center")
        g.text(string.format("%s %s [%s]", Screen.tr(cut and "AFGRAVEN" or "OPHOGEN"), Screen.tr(cell.title), unit), cell.x, 353, 4.5, chosen and C.yellow or C.label, chosen, 0.5)
    end
    -- de naam van de bak: een lange winkelnaam kleiner (tot cap 5, net boven het opschrift eronder), pas daarna afgekapt
    local name = string.upper(s.m ~= nil and tostring(s.m.name) or "- - -")
    local cap = 12
    while cap > 5 and g.text(name, 0, 0, cap, { 0, 0, 0, 0 }, true) > 100 do -- alleen meten: doorzichtig wordt niet getekend
        cap = cap - 0.5
    end
    local width = g.text(name, 392, 337, cap, C.white, true, 0, 100)
    g.box(406 + width, 330, 16, 16, C.white, 0, BUCKET)
    g.text("NAAM VAN DE BAK", 448, 353, 4.5, C.label, false, 0.5)
    for i = 0, 5 do
        g.box(226 + i * 6, 358, 2.5, 2.5, i == 0 and C.orange or C.label, 0, DISC)
    end
end

-- =====================================================================================================================
-- MENU: het werkscherm groot over het beeld, te bedienen met de muis op het scherm zelf (zie drawMenuControls); slepen
-- over een 3D-vak draait de camera, het muiswiel zoomt. Alles geldt meteen, ook op het glas; bij het sluiten worden de
-- keuzes bewaard. Openen en sluiten zoals het menu van EarthAssist: een eigen invoer-context met de muis aan.
-- =====================================================================================================================
Screen.MENU_CONTEXT = "EARTHWORKS_TERRA_MENU"
Screen.MENU_DELAY   = 250 -- ms na openen waarin sluiten wordt genegeerd (dezelfde toetsdruk)
Screen.menu, Screen.revertPending = nil, false

function Screen.menuAge()
    return (getTimeSec() - Screen.menu.opened) * 1000
end

-- De menutoets: openen, of (na de eerste 250 ms) sluiten. Escape sluit ook.
function Screen.toggleMenu(vehicle)
    if Screen.menu ~= nil then
        if Screen.menuAge() >= Screen.MENU_DELAY then
            Screen.closeMenu()
        end
        return
    end
    if g_inputBinding == nil or InputAction == nil or getTimeSec == nil or (g_gui ~= nil and g_gui:getIsGuiVisible()) then
        return
    end
    local m = { vehicle = vehicle, opened = getTimeSec(), hits = {} }
    Screen.menu = m
    m.cursorWasShown = g_inputBinding:getShowMouseCursor()
    g_inputBinding:setContext(Screen.MENU_CONTEXT, true, false)
    for _, action in ipairs({ "MENU_BACK", "EARTHWORKS_TERRA_MENU" }) do
        if InputAction[action] ~= nil then
            g_inputBinding:registerActionEvent(InputAction[action], Screen, function() Screen.toggleMenu() end, false, true, false, true)
        end
    end
    g_inputBinding:setShowMouseCursor(true)
end

function Screen.closeMenu()
    local m = Screen.menu
    if m == nil then
        return
    end
    Screen.menu = nil
    g_inputBinding:removeActionEventsByTarget(Screen)
    if g_inputBinding:getContextName() == Screen.MENU_CONTEXT then
        g_inputBinding:revertContext(true)
    else
        Screen.revertPending = true -- er staat iets anders bovenop; terugzetten zodra onze context weer bovenaan is
    end
    g_inputBinding:setShowMouseCursor(m.cursorWasShown == true)
    Screen.saveSettings()
end

-- Een knop of pijl in het menu: wat hij doet (kind, a) en de stap (dir). key = dezelfde knop in het volgende beeld.
local function menuId(kind, a, dir)
    return { key = kind .. tostring(a) .. tostring(dir), kind = kind, a = a, dir = dir }
end

-- De volgende (dir = 1) of vorige keuze uit de lijst, rond
local function cycle(list, current, dir)
    local at = 1
    for i, key in ipairs(list) do
        if key == current then
            at = i
        end
    end
    return list[(at - 1 + dir) % #list + 1]
end

-- Een punt van de bak vastleggen (het midden van de snijkant)
local function setPoint(s, key)
    if s.m == nil then
        return "GEEN BAK HERKEND"
    end
    local c = s.m.edge.center
    Earthworks.points[key] = { c[1], c[2], c[3] }
    return string.upper(key) .. " GEZET"
end

-- De knoppen in de vensters die iets doen; s = de toestand van het laatste beeld. Geven een melding terug (of nil).
Screen.ACTIONS = {
    pointA = function(s) return setPoint(s, "a") end,
    pointB = function(s) return setPoint(s, "b") end,
    clearPoints = function()
        Earthworks.points = {}
        return "PUNTEN GEWIST"
    end,
    clearMap = function(_, m)
        if m.confirm ~= "clearMap" then -- de kaart is werk: eerst vragen
            m.confirm = "clearMap"
            return "NOG EEN KEER KLIKKEN OM TE WISSEN"
        end
        Earthworks.clearMap()
        m.confirm = nil
        return "KAART GEWIST"
    end,
    levelHere = function(s, m) -- 10 m lang langs de giek, met de bak in het midden, op de hoogte van de snijkant
        if s.m == nil then
            return "GEEN BAK HERKEND"
        end
        local c = s.m.edge.center
        return Earthworks.makeDesign(c[1] - s.dx * 5, c[2], c[3] - s.dz * 5, s.dx, s.dz, 10, 0, Screen.tr("Vlak hier"), m.vehicle) or "VLAK HIER GEMAAKT"
    end,
    newPin = function(_, m) -- het cijferblok voor de nieuwe code; leeg wissen gaat terug
        m.newPin, m.digits, m.popup = true, "", nil
    end,
    logout = function(_, m) -- meteen weer het cijferblok
        m.vehicle.spec_earthworks.loggedIn, m.digits, m.popup = false, "", nil
    end,
    slopeAB = function(_, m)
        local dist, dh = Earthworks.pointInfo()
        if dist == nil or dist < 1 then
            return "ZET EERST A EN B, MINSTENS 1 M UIT ELKAAR"
        end
        local a, b = Earthworks.points.a, Earthworks.points.b
        return Earthworks.makeDesign(a[1], a[2], a[3], (b[1] - a[1]) / dist, (b[3] - a[3]) / dist, dist, dh / dist * 100, Screen.tr("Helling A-B"), m.vehicle) or "HELLING A-B GEMAAKT"
    end,
}

function Screen.menuApply(id, dir)
    local S, m = Screen.settings, Screen.menu
    if id.a ~= "clearMap" then -- elke andere klik vergeet de eerste klik op wissen
        m.confirm = nil
    end
    if id.kind == "open" and dir == nil then -- een venster openen, of sluiten als hij al open is
        m.popup = m.popup ~= id.a and id.a or nil
        m.message = nil
    elseif id.kind == "offset" then
        Earthworks.actionEventOffset(m.vehicle, nil, nil, dir)
    elseif id.kind == "layout" then
        S.layout, Screen.full = id.a, nil
    elseif id.kind == "slot" and dir ~= nil then
        S.slots[id.a] = cycle(Screen.VIEW_ORDER, S.slots[id.a], dir)
    elseif id.kind == "set" and type(S[id.a]) == "boolean" then -- aan / uit: een klik op de regel of een pijl
        S[id.a] = not S[id.a]
    elseif id.kind == "set" and dir ~= nil and id.a == "point" then
        S.point = cycle(Screen.POINTS, S.point, dir)
    elseif id.kind == "set" and dir ~= nil and id.a == "lang" then
        S.lang = cycle(Screen.LANGUAGES, S.lang, dir)
    elseif id.kind == "set" and dir ~= nil and id.a == "corner" then
        S.corner = cycle(Screen.CORNERS, S.corner, dir)
    elseif id.kind == "set" and dir ~= nil and id.a == "size" then
        S.size = cycle(Screen.SIZES, S.size, dir)
    elseif id.kind == "set" and dir ~= nil and id.a == "rotator" then
        S.rotator = cycle(Screen.COUPLERS, S.rotator, dir)
    elseif id.kind == "set" and dir ~= nil and id.a == "style" then
        local cam, was = EarthworksModern.CAMERA, S.style
        S.style = cycle(Screen.STYLES, S.style, dir)
        if was == "classic" and S.yaw == 0 and S.tilt == 42 then -- een zelf gekozen camera blijft staan
            S.yaw, S.tilt = cam.yaw, cam.tilt
        elseif S.style == "classic" then
            if S.yaw == cam.yaw and S.tilt == cam.tilt then
                S.yaw, S.tilt = 0, 42
            end
            Earthworks.bench.on, Screen.full = false, nil -- diepte en helling is alleen in de nieuwe stijl weer uit te zetten
        end
    elseif id.kind == "off" then -- een overlay of een soort piepje aan of uit
        S.off[id.a] = not S.off[id.a] or nil
    elseif id.kind == "set" and dir ~= nil and id.a == "volume" then
        S.volume = math.clamp(math.floor(S.volume * 10 + 0.5) / 10 + dir * 0.1, 0.1, 1)
        Screen.playBeep("on") -- meteen horen hoe hard
    elseif id.kind == "set" and dir ~= nil and id.a == "brightness" then
        S.brightness = math.clamp(math.floor(S.brightness * 10 + 0.5) / 10 + dir * 0.1, 0.3, 1.5)
    elseif id.kind == "key" and dir == nil then
        Screen.pressKey(m, id.a)
    elseif id.kind == "do" and dir == nil then
        m.message = Screen.ACTIONS[id.a](m.state, m)
    elseif id.kind == "tol" and dir ~= nil then
        S[id.a] = tolerance(S[id.a] + dir * 0.01, S[id.a])
    elseif id.kind == "orbit" and dir ~= nil then -- muiswiel omhoog = dichterbij, voor het aanzicht in dit vak
        local view = S.slots[id.a]
        S.zooms[view] = math.clamp(S.zooms[view] * (dir > 0 and 0.9 or 1 / 0.9), Screen.ZOOM_MIN, Screen.ZOOM_MAX)
    elseif id.kind == "pick" and dir == nil then
        Earthworks.bench.on = false
        Earthworks.pickDesign(id.a, m.vehicle)
        m.popup = nil
    elseif Screen.modern() ~= nil then
        Screen.modern().menuApply(id, dir, m)
    end
end

function Screen.drawMenu()
    local m = Screen.menu
    local veh = m.vehicle
    if veh == nil or veh.isDeleted or veh.spec_earthworks == nil or (veh.getIsEntered ~= nil and not veh:getIsEntered()) then
        Screen.closeMenu()
        return
    end
    if Screen.getPixel() == nil then
        return
    end
    local W, H = g_screenWidth, g_screenHeight
    Screen.createCanvas(nil, 1, { x = 0, y = 0, w = W, h = H }).draw({ 0, 0, 0, 0.6 }, 0, 0, W, H, 0) -- het spel gedimd
    local k = math.min(W * 0.92 / Screen.REF_W, H * 0.86 / Screen.REF_H) -- beeldpixels per pixel van het voorbeeldscherm
    m.x, m.y, m.k = (W - Screen.REF_W * k) * 0.5, (H - Screen.REF_H * k) * 0.5, k
    local cv = Screen.createCanvas(nil, Screen.settings.brightness, { x = m.x, y = m.y, w = Screen.REF_W * k, h = Screen.REF_H * k })
    local g = Screen.createPen(cv)
    g.rect(0, 0, Screen.REF_W, Screen.REF_H, C.black)
    m.tape = m.tape or {}
    Screen.refresh(m.tape, veh, Screen.tape.time == getTimeSec() and 2 or 1) -- liever niet in hetzelfde beeld als het glas
    Screen.replay(cv, m.tape)
    local s = m.tape.shown -- wat er in beeld staat is ook wat er te klikken valt
    m.state, m.hits = s, {}
    for _, r in ipairs(s.keypad == nil and Screen.panels() or {}) do -- elk vak: het muiswiel zoomt, in 3D draait slepen
        m.hits[#m.hits + 1] = { x = r.x, y = r.y, w = r.w, h = r.h, id = menuId("orbit", r.slot) }
    end
    if Screen.modern() ~= nil then
        Screen.setPalette(Screen.modern().menuColors())
    end
    Screen.drawMenuControls(g, m, s)
    cv.finish()
end

-- Waar elk venster van het menu opent
Screen.POPUPS = { tol = { Screen.LIGHTBAR.x + Screen.LIGHTBAR.w + 6, Screen.LIGHTBAR.mid - 46 }, layout = { 328, 54 }, sound = { 316, 40 }, screen = { 290, 40 },
    lang = { 336, 40 }, map = { 344, 40 }, point = { 326, 154 }, points = { 300, 136 } }

-- Wat je op het scherm zelf kunt aanklikken: de naam van het ontwerp (het gebied kiezen), de pijlen naast de offset
-- (5 cm omhoog of omlaag), de pijlen in de lichtbalk (groen op hoogte) en het schermpje rechtsboven (indeling en
-- aanzichten). De laatste drie openen een klein venster; een klik ernaast sluit dat weer.
function Screen.drawMenuControls(g, m, s)
    local S, L, spots = Screen.settings, Screen.LIGHTBAR, s.spots
    local function hit(x, y, w, h, id)
        m.hits[#m.hits + 1] = { x = x, y = y, w = w, h = h, id = id }
    end
    local function button(x, y, w, h, id, color)
        hit(x, y, w, h, id)
        g.rect(x, y, w, h, m.hover == id.key and C.barOff or color or C.button)
    end
    -- ◀ tekst ▶ over de breedte w; het muiswiel werkt op de hele regel
    local function stepper(x, y, w, kind, a, text)
        hit(x, y, w, 22, menuId(kind, a, nil))
        g.rect(x + 24, y, w - 48, 22, C.dark)
        g.text(text, x + w * 0.5, y + 14.5, 7, C.white, true, 0.5, w - 52)
        for _, dir in ipairs({ -1, 1 }) do
            local bx = dir < 0 and x or x + w - 22
            button(bx, y, 22, 22, menuId(kind, a, dir))
            g.box(bx + 11, y + 11, 10, 9, C.white, dir * math.pi * 0.5, TRIANGLE) -- de driehoek wijst omlaag; gedraaid naar links of rechts
        end
    end
    -- een plek op het scherm: licht op als de muis erop staat of zijn venster open is
    local function spot(r, id)
        hit(r[1], r[2], r[3], r[4], id)
        if m.hover == id.key or (id.kind == "open" and m.popup == id.a) then
            g.rect(r[1], r[2], r[3], r[4], C.hover)
        end
    end
    if s.keypad then -- alleen het cijferblok
        for _, k in ipairs(Screen.keypadKeys()) do
            spot({ k.x, k.y, k.w, k.h }, menuId("key", k.key))
        end
        m.popupFrom = #m.hits + 1
        return
    end
    spot(spots.name, menuId("open", "name"))
    spot(spots.up, menuId("offset", nil, 1))
    spot(spots.down, menuId("offset", nil, -1))
    local M = Screen.modern()
    local at = M ~= nil and M.POPUPS or Screen.POPUPS
    if M ~= nil then
        M.menuSpots(g, m, s, spot, menuId)
    else
        spot({ L.x - 3, L.mid - 9, L.w + 6, 18 }, menuId("open", "tol"))
        spot({ 522, 54, 38, 34 }, menuId("open", "layout"))
        spot({ 460, 22, 26, 18 }, menuId("open", "screen"))  -- het schermpje: helderheid
        spot({ 490, 22, 20, 18 }, menuId("open", "sound"))   -- de bel: piepjes
        spot({ 514, 22, 22, 18 }, menuId("open", "lang"))    -- het poppetje: taal, pincode en uitloggen
        spot({ 538, 22, 22, 18 }, menuId("open", "map"))     -- het raster: de kaart
        spot({ 522, 178, 38, 44 }, menuId("open", "point"))  -- de bak: meetpunt en te diep
        spot({ 522, 316, 38, 34 }, menuId("open", "points")) -- het rondje: punten A-B, lijn en ontwerp hier
    end
    m.popupFrom = #m.hits + 1 -- alles hierna hoort bij het open venster
    local function window(x, y, w, h)
        hit(x, y, w, h, menuId("window"))
        g.rect(x - 1, y - 1, w + 2, h + 2, C.black)
        g.rect(x, y, w, h, C.panel)
    end
    -- een regel met een naam en ◀ waarde ▶ (kind "set": een instelling)
    -- lw = waar de pijlen beginnen (standaard 72): kleiner voor een korte naam met een lange waarde
    local function setting(x, y, label, key, text, lw)
        lw = lw or 72
        g.text(label, x + 8, y + 14.5, 6.5, C.white, true, 0, lw - 12)
        stepper(x + lw, y, 184 - lw, "set", key, text)
    end
    local function onOff(key)
        return S[key] and "AAN" or "UIT"
    end
    local function action(x, y, w, key, label)
        button(x, y, w, 22, menuId("do", key))
        g.text(label, x + w * 0.5, y + 14.5, 6, C.white, true, 0.5, w - 6)
    end
    local function message(x, y)
        if m.message ~= nil then
            g.text(m.message, x, y, 5.5, C.yellow, true, 0, 200)
        end
    end
    local factor, unit = s.feet and 3.28084 or 1, s.feet and "FT" or "M"

    if m.popup == "name" then
        -- automatisch het gebied onder de bak, of vast een gebied van TerraFarm (dat wordt daar ook het werkgebied)
        local ea = Earthworks.terraFarm()
        local choices = { { name = "AUTOMATISCH (ONDER DE BAK)" } }
        for _, d in ipairs(ea ~= nil and Earthworks.getDesigns(ea) or {}) do
            choices[#choices + 1] = { id = d.id, name = tostring(d.name) }
        end
        local current = choices[1]
        for _, c in ipairs(choices) do
            if c.id ~= nil and c.id == Earthworks.pinned then
                current = c
            end
        end
        local cols = #choices > 66 and 4 or math.ceil(#choices / 22) -- meer dan 22: naast elkaar (TerraFarm heeft er hooguit 64)
        local rows, w = math.ceil(#choices / cols), ({ 216, 216, 178, 134 })[cols]
        local left = math.min(38, Screen.REF_W - cols * w - 4)
        local top = math.min(80, Screen.REF_H - rows * 16 - 2) -- onder de naam, of zo ver omhoog als nodig
        window(left - 2, top - 2, cols * w + 4, rows * 16 + 4)
        for i, c in ipairs(choices) do
            local x, y = left + math.floor((i - 1) / rows) * w, top + (i - 1) % rows * 16
            button(x, y, w, 16, menuId("pick", c.id), c == current and C.strip or C.button)
            g.text(c.name, x + 6, y + 11, 6, c == current and C.yellow or C.white, c == current, 0, w - 12)
        end
    elseif m.popup == "tol" then
        local x, y = at.tol[1], at.tol[2]
        window(x, y, 152, 92)
        g.text("GROEN OP HOOGTE", x + 8, y + 13, 6, C.label, true)
        for i, row in ipairs({ { "above", "BOVEN" }, { "below", "ONDER" } }) do
            local ry = y + 19 + (i - 1) * 26
            g.text(row[2], x + 8, ry + 14.5, 7, C.white, true)
            stepper(x + 54, ry, 90, "tol", row[1], string.format("%d CM", math.floor(S[row[1]] * 100 + 0.5)))
        end
        g.text("ERBOVEN ROOD, ERONDER BLAUW", x + 8, y + 85, 4.5, C.label)
    elseif m.popup == "layout" then
        local x, y = at.layout[1], at.layout[2]
        window(x, y, 188, 76 + #Screen.LAYOUTS[S.layout] * 31)
        g.text("INDELING", x + 12, y + 14, 6, C.label, true)
        for n, list in ipairs(Screen.LAYOUTS) do
            local bx, by = x + 12 + (n - 1) * 56, y + 20
            if n == S.layout then
                g.rect(bx - 2, by - 2, 56, 38, C.yellow)
            end
            button(bx, by, 52, 34, menuId("layout", n))
            for _, r in ipairs(list) do -- een plaatje van de indeling
                g.rect(bx + 6 + (r.x - 38) / 477 * 40, by + 5 + (r.y - 80) / 227 * 24, r.w / 477 * 40 - 0.8, r.h / 227 * 24 - 0.8, C.sand)
            end
        end
        g.text("AANZICHTEN", x + 12, y + 68, 6, C.label, true)
        for i, r in ipairs(Screen.LAYOUTS[S.layout]) do
            local ry = y + 73 + (i - 1) * 31
            g.text(r.name, x + 12, ry + 6, 4.5, C.label)
            stepper(x + 12, ry + 9, 164, "slot", i, Screen.VIEW_INFO[S.slots[i]][2])
        end
    elseif m.popup == "sound" then
        local x, y = at.sound[1], at.sound[2]
        window(x, y, 192, 118)
        g.text("GELUID", x + 8, y + 13, 6, C.label, true)
        setting(x, y + 19, "PIEPJES", "beep", onOff("beep"))
        setting(x, y + 45, "VOLUME", "volume", string.format("%d %%", math.floor(S.volume * 100 + 0.5)))
        for i, row in ipairs({ { "above", "HOOG" }, { "on", "GOED" }, { "below", "LAAG" } }) do -- welke piepjes
            local on = not Screen.isOff(row[1])
            button(x + 8 + (i - 1) * 59, y + 73, 57, 20, menuId("off", row[1]), on and C.strip or C.dark)
            g.text(row[2], x + 36.5 + (i - 1) * 59, y + 86, 6, on and C.yellow or C.label, on, 0.5, 53)
        end
        g.text("SNEL = HOOG   TOON = GOED   TRAAG = LAAG", x + 8, y + 109, 4.5, C.label, false, 0, 176)
    elseif m.popup == "screen" then
        local x, y = at.screen[1], at.screen[2]
        window(x, y, 192, 201)
        g.text("SCHERM", x + 8, y + 13, 6, C.label, true)
        setting(x, y + 19, "HELDERHEID", "brightness", string.format("%d %%", math.floor(S.brightness * 100 + 0.5)))
        g.text("VAN BUITEN (THIRD PERSON)", x + 8, y + 59, 6, C.label, true, 0, 176)
        setting(x, y + 65, "HOEK", "corner", Screen.CORNER_NAMES[S.corner], 56)
        setting(x, y + 91, "GROOTTE", "size", Screen.SIZE_NAMES[S.size], 56)
        g.text("BAK IN 3D", x + 8, y + 131, 6, C.label, true, 0, 176)
        setting(x, y + 137, "STEEL", "rotator", Screen.COUPLER_NAMES[S.rotator], 56)
        g.text(Screen.COUPLER_HINTS[S.rotator], x + 8, y + 169, 4.5, C.label, false, 0, 176)
        setting(x, y + 175, "STIJL", "style", Screen.STYLE_NAMES[S.style], 56)
    elseif m.popup == "lang" then
        local x, y = at.lang[1], at.lang[2]
        window(x, y, 192, 86)
        g.text("TAAL", x + 8, y + 13, 6, C.label, true)
        stepper(x + 8, y + 19, 176, "set", "lang", Screen.LANGUAGE_NAMES[S.lang])
        action(x + 8, y + 47, 86, "newPin", "PINCODE WIJZIGEN")
        action(x + 98, y + 47, 86, "logout", "UITLOGGEN")
        message(x + 8, y + 80)
    elseif m.popup == "map" then
        local x, y = at.map[1], at.map[2]
        window(x, y, 192, 104)
        g.text("KAART VAN DE BAK (BOVENAANZICHT)", x + 8, y + 13, 6, C.label, true, 0, 176)
        setting(x, y + 19, "TONEN", "map", onOff("map"))
        action(x + 8, y + 47, 80, "clearMap", m.confirm == "clearMap" and "ZEKER?" or "WISSEN")
        g.text(string.format("%.0f M2", Earthworks.mapCount * Earthworks.MAP_CELL ^ 2), x + 184, y + 62, 6.5, C.white, true, 1)
        g.text("ROOD = HOOG   GROEN = GOED   BLAUW = LAAG", x + 8, y + 84, 4.5, C.label, false, 0, 176)
        message(x + 8, y + 97)
    elseif m.popup == "point" then
        local x, y = at.point[1], at.point[2]
        window(x, y, 192, 92)
        g.text("MEETPUNT OP DE BAK", x + 8, y + 13, 6, C.label, true)
        setting(x, y + 19, "PUNT", "point", Screen.POINT_NAMES[S.point])
        setting(x, y + 45, "TE DIEP", "overcut", onOff("overcut"))
        g.text(M ~= nil and "FOCUSPUNT EN PIEPJES VOLGEN DIT PUNT" or "LICHTBALK EN PIEPJES VOLGEN DIT PUNT", x + 8, y + 83, 4.5, C.label, false, 0, 176)
    elseif m.popup == "points" then
        local x, y = at.points[1], at.points[2]
        window(x, y, 216, 192)
        g.text("PUNTEN MET DE BAK", x + 8, y + 13, 6, C.label, true)
        action(x + 8, y + 19, 64, "pointA", "A HIER")
        action(x + 76, y + 19, 64, "pointB", "B HIER")
        action(x + 144, y + 19, 64, "clearPoints", "WISSEN")
        local dist, dh, slope = Earthworks.pointInfo()
        local rows = { { "AFSTAND", dist and string.format("%.2f %s", dist * factor, unit) },
                       { "HOOGTEVERSCHIL", dh and string.format("%+.2f %s", dh * factor, unit) },
                       { "HELLING", slope and string.format("%+.1f %%", slope) } }
        for i, r in ipairs(rows) do
            g.text(r[1], x + 8, y + 52 + i * 11, 5.5, C.label, false)
            g.text(r[2] or "- - -", x + 208, y + 52 + i * 11, 6, C.white, true, 1)
        end
        setting(x + 24, y + 96, "LIJN A-B", "line", onOff("line"))
        g.text("ONTWERP IN TERRAFARM", x + 8, y + 136, 6, C.label, true)
        action(x + 8, y + 142, 98, "levelHere", "VLAK HIER")
        action(x + 110, y + 142, 98, "slopeAB", "HELLING A-B")
        message(x + 8, y + 182)
    elseif M ~= nil and m.popup ~= nil then
        M.drawPopup(g, m, s, { window = window, button = button, stepper = stepper, setting = setting, action = action, message = message, onOff = onOff, id = menuId })
    end
end

function Screen.mouseEvent(posX, posY, isDown, isUp, button)
    local m = Screen.menu
    if m == nil or m.k == nil or (g_gui ~= nil and g_gui:getIsGuiVisible()) then
        return
    end
    local x = (posX * g_screenWidth - m.x) / m.k
    local y = Screen.REF_H - (posY * g_screenHeight - m.y) / m.k -- de muis telt van onder, het voorbeeldscherm van boven
    local id, index = nil, nil
    for i = #m.hits, 1, -1 do -- de bovenste eerst
        local h = m.hits[i]
        if x >= h.x and x <= h.x + h.w and y >= h.y and y <= h.y + h.h then
            id, index = h.id, i
            break
        end
    end
    m.hover = id ~= nil and id.key or nil
    if m.drag ~= nil then -- slepen over een 3D-vak: links-rechts rond de kraan, op-neer hoger of lager
        if isUp and button == Input.MOUSE_BUTTON_LEFT then
            m.drag = nil
        else
            local S = Screen.settings
            S.yaw = (S.yaw - (x - m.drag.x) * 0.6 + 180) % 360 - 180
            S.tilt = math.clamp(S.tilt + (y - m.drag.y) * 0.4, Screen.TILT_MIN, Screen.TILT_MAX)
            m.drag.x, m.drag.y = x, y
        end
        return
    end
    if not isDown or Screen.menuAge() < Screen.MENU_DELAY then
        return
    end
    if button == Input.MOUSE_BUTTON_LEFT and (x < 0 or x > Screen.REF_W or y < 0 or y > Screen.REF_H) then
        Screen.closeMenu() -- naast het scherm geklikt
        return
    end
    if m.popup ~= nil and (index == nil or (index < m.popupFrom and id.kind ~= "open")) then
        m.popup = nil -- een klik naast het open venster sluit het alleen
        return
    end
    if id == nil then
        return
    end
    if button == Input.MOUSE_BUTTON_LEFT and id.kind == "orbit" and Screen.settings.slots[id.a] == "view3d" then
        m.drag = { x = x, y = y }
    elseif button == Input.MOUSE_BUTTON_LEFT and id.kind == "orbit" and Screen.settings.slots[id.a] == "plan" and m.planAt ~= nil then
        m.inspect = m.planAt(x, y)
    elseif button == Input.MOUSE_BUTTON_LEFT then
        Screen.menuApply(id, id.dir)
    elseif button == Input.MOUSE_BUTTON_WHEEL_UP or button == Input.MOUSE_BUTTON_WHEEL_DOWN then
        Screen.menuApply(id, button == Input.MOUSE_BUTTON_WHEEL_UP and 1 or -1)
    end
end

-- Een eigen tabel: het spel roept elke frame draw() en update() van een listener aan, zonder voertuig
addModEventListener({
    draw = function()
        if Screen.menu ~= nil and (g_gui == nil or not g_gui:getIsGuiVisible()) then
            local ok, err = pcall(Screen.drawMenu)
            if not ok then -- een fout mag het menu niet open laten met de muis aan
                Logging.warning("Earthworks: fout in het menu, het gaat dicht: %s", tostring(err))
                Screen.closeMenu()
            end
        end
    end,
    update = function()
        if Screen.revertPending and g_inputBinding ~= nil and g_inputBinding:getContextName() == Screen.MENU_CONTEXT then
            g_inputBinding:revertContext(true)
            Screen.revertPending = false
        end
    end,
    mouseEvent = function(_, posX, posY, isDown, isUp, button)
        Screen.mouseEvent(posX, posY, isDown, isUp, button)
    end,
    deleteMap = function()
        Screen.closeMenu()
        if Earthworks ~= nil then
            Earthworks.pinned, Earthworks.points = nil, {} -- de gebieden en de punten horen bij de savegame
            Earthworks.map, Earthworks.mapCount = nil, 0 -- de kaart wordt bij de volgende savegame daaruit geladen
        end
        Screen.revertPending = false
        Screen:deleteMap()
    end,
})
