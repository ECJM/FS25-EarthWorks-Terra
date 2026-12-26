-- EarthworksModern: de nieuwe stijl van het werkscherm, zoals Earthworks op een TD540 (versie 2.2x): blauwe of donkere
-- titelbalk, lichtbalken links, boven en rechts, tegels die je zelf kiest, knoppen rechts, en aanzichten met het ontwerp
-- als gevuld vlak. Alleen het uiterlijk en de extra vensters; meten, tekengereedschap, menu en instellingen staan in
-- EarthworksScreen.lua. Alle plekken zijn pixels van het voorbeeldscherm (571 x 365); het echte scherm is 1280 x 800.
EarthworksModern = {}
local M = EarthworksModern
local Screen = EarthworksScreen
local hex, C, SHAPE = Screen.hex, Screen.C, Screen.SHAPE

M.VIEWS = { x = 22, y = 92, w = 492, h = 222 } -- het vlak met de aanzichten
M.CAMERA = { yaw = 40, tilt = 30 }              -- 3D begint schuin van achteren, zoals op het echte scherm
M.PROFILE_ZOOM = 0.5                           -- het zijaanzicht staat zoveel dichter op de bak dan in het gele scherm

-- De pictogrammen in icons.png, op volgorde (tools/maak-afbeeldingen.ps1)
local ICONS = {}
for i, name in ipairs({ "system", "focus", "points", "line", "map", "work", "bell", "man", "shovel", "layers", "sideways", "height", "shrink",
    "rotate", "north", "elevation", "offline", "roll", "slope", "design", "slew", "curl", "area", "reach", "check", "pin" }) do
    ICONS[name] = i
end

-- De kleuren van de aanzichten (over C heen); de aanzichten zijn ook met donkere balken licht, net als op het echte scherm
M.COLORS = {
    sky = hex("e6e6e7"), side = hex("e6e6e7"), sand = hex("e6e6e7"), soil = hex("b9baaf"), grid = hex("cbccd0"), line = hex("8a8b80"),
    design = hex("3434b0"), ring = hex("a5a6ad"), ink = hex("20242a"), green = hex("33e23e"), red = hex("f92500"), blue = hex("007df9"),
    cyan = hex("00a9d6"), edge = hex("00c8dc"), machine = hex("f3b542"), machineDark = hex("cc9630"), glass = hex("2b3238"),
    mapRed = hex("f92500", 0.4), mapGreen = hex("33e23e", 0.45), mapBlue = hex("3c5cff", 0.4), mapGrey = hex("7c7e80", 0.4),
}
local SURFACE, GOLD, GREY, MARINE, OLIVE, PINK = hex("d3d2bf"), hex("c2983e"), hex("7c7e80"), hex("3434b0"), hex("8d8420"), hex("ff00be")

-- De kleuren van de balken en knoppen (N), en die van de vensters van het menu (over C heen)
local THEMES = {
    light = {
        head = hex("0f406d"), bar = hex("f2f1f6"), tile = hex("e0e1ea"), staff = hex("9193a0"), seam = hex("545662"), ink = hex("20242a"),
        soft = hex("5a5d68"), pale = hex("ccced4"), mark = hex("20242a"), tab = hex("999999"), accent = hex("0f5fa6"),
        menu = { panel = hex("f2f1f6"), dark = hex("ffffff"), button = hex("d5d6e0"), white = hex("20242a"), label = hex("5a5d68"), yellow = hex("0f5fa6"),
            strip = hex("bcd3ee"), barOff = hex("a9bcd6"), sand = hex("9193a0"), black = hex("545662"), hover = { 0, 0, 0, 0.14 } },
    },
    dark = {
        head = hex("0c0f12"), bar = hex("1b1f23"), tile = hex("30353b"), staff = hex("4b505b"), seam = hex("0c0f12"), ink = hex("ffffff"),
        soft = hex("b4b8c0"), pale = hex("4a4f57"), mark = hex("0c0f12"), tab = hex("8b8e94"), accent = hex("6db3ff"),
        menu = { panel = hex("1b1f23"), dark = hex("0c0f12"), button = hex("3a4047"), white = hex("ffffff"), label = hex("b4b8c0"), yellow = hex("6db3ff"),
            strip = hex("2a4a6b"), barOff = hex("55606c"), sand = hex("9193a0"), black = hex("545662"), hover = { 1, 1, 1, 0.18 } },
    },
}
local function theme()
    return THEMES[Screen.settings.style] or THEMES.light
end
function M.menuColors()
    return theme().menu
end

for _, row in ipairs({ -- Nederlands, Engels, Duits
    { "Afgraven links", "Cut Left", "Abtrag links" }, { "Afgraven midden", "Cut Center", "Abtrag Mitte" }, { "Afgraven rechts", "Cut Right", "Abtrag rechts" },
    { "Ophogen links", "Fill Left", "Auftrag links" }, { "Ophogen midden", "Fill Center", "Auftrag Mitte" }, { "Ophogen rechts", "Fill Right", "Auftrag rechts" },
    { "Links", "Left", "Links" }, { "Midden", "Center", "Mitte" }, { "Rechts", "Right", "Rechts" },
    { "Hoogte bak", "Elevation", "Höhe Löffel" }, { "Hoogte ontwerp", "Design Elevation", "Höhe Entwurf" }, { "Noord", "Northing", "Nord" },
    { "Oost", "Easting", "Ost" }, { "Naast de lijn", "Offline", "Neben der Linie" }, { "Kanteling bak", "Roll", "Neigung Löffel" },
    { "Helling ontwerp", "Design Slope", "Gefälle Entwurf" }, { "Bereik", "Reach", "Reichweite" }, { "Boven de grond", "Above Ground", "Über Grund" },
    { "Kaart", "Mapped Area", "Kartierte Fläche" }, { "Bak", "Attachment", "Anbaugerät" }, { "Ontwerp", "Design", "Entwurf" },
    { "HANDMATIG", "MANUAL", "MANUELL" }, { "AUTO", "AUTO", "AUTO" }, { "AUTO KLAAR", "AUTO READY", "AUTO BEREIT" }, { "NIET KLAAR", "NOT READY", "NICHT BEREIT" },
    { "DIEPTE", "DEPTH", "TIEFE" }, { "KANTELEN", "TILT", "NEIGUNG" }, { "DIEPTE EN KANTELEN", "DEPTH AND TILT", "TIEFE UND NEIGUNG" },
    { "BAKHOEK", "ATTACK ANGLE", "ANSTELLWINKEL" }, { "VASTHOUDEN", "HOLD", "HALTEN" }, { "ZET EERST EEN WERKWIJZE AAN", "CHOOSE A MODE FIRST", "ERST EINEN MODUS WÄHLEN" },
    { "BEWEEG ALLEEN DE ARM", "MOVE THE STICK ONLY", "NUR DEN STIEL BEWEGEN" }, { "GEEN ONTWERP OF GEEN GESCHIKTE MACHINE", "NO DESIGN OR NO SUITABLE MACHINE", "KEIN ENTWURF ODER KEINE GEEIGNETE MASCHINE" },
    { "GEEN KANTELSTUK GEVONDEN", "NO TILT ATTACHMENT FOUND", "KEIN SCHWENKLÖFFEL GEFUNDEN" }, { "ZELF STUREN GAAT ALTIJD VOOR", "MANUAL CONTROL ALWAYS OVERRIDES", "HANDSTEUERUNG HAT IMMER VORRANG" }, { "Diepte en helling", "Depth and Slope", "Tiefe und Gefälle" },
    { "RICHTING NOG VASTLEGGEN", "BENCH HEADING REQUIRED", "RICHTUNG FESTLEGEN" }, { "HOOGTE NOG VASTLEGGEN", "BENCH ELEVATION REQUIRED", "HÖHE FESTLEGEN" },
    { "DASHBOARD", "DASHBOARD", "DASHBOARD" }, { "MACHINE", "MACHINE", "MASCHINE" }, { "MACHINE INSTELLEN", "MACHINE SETUP", "MASCHINENDATEN" }, { "STATUS", "SYSTEM STATUS", "SYSTEMSTATUS" },
    { "OPDRACHT", "JOB SETUP", "AUFTRAG" }, { "KAART", "MAP", "KARTE" }, { "STARTEN", "START", "START" }, { "ONTWERP", "DESIGN", "ENTWURF" }, { "BAK", "BUCKET", "LÖFFEL" },
    { "RUPSKRAAN", "CRAWLER EXCAVATOR", "RAUPENBAGGER" }, { "MOBIELE KRAAN", "WHEELED EXCAVATOR", "MOBILBAGGER" }, { "WIELLADER", "WHEEL LOADER", "RADLADER" },
    { "OVERLAYS", "OVERLAYS", "EINBLENDUNGEN" }, { "FOCUSPUNT", "FOCUS POINT", "FOKUSPUNKT" }, { "PUNTEN", "POINTS", "PUNKTE" },
    { "KRUISDRADEN", "CROSSHAIRS", "FADENKREUZ" }, { "MACHINEGRENS", "MACHINE BOUNDARY", "MASCHINENGRENZE" }, { "PIJLEN OP DE LIJN", "GUIDANCE LINE ARROWS", "PFEILE AUF DER LINIE" },
    { "VLAK VAN HET ONTWERP", "SURFACE", "OBERFLÄCHE" }, { "VOORBEELD ONTWERPLIJN", "DESIGN LINE PREVIEW", "VORSCHAU ENTWURFSLINIE" }, { "TERREIN", "TERRAIN", "GELÄNDE" },
    { "TEGEL KIEZEN", "CHOOSE TEXT ITEM", "KACHEL WÄHLEN" }, { "VERTICALE OFFSET", "VERTICAL OFFSET", "VERTIKALER OFFSET" }, { "BEWAREN", "SAVE", "SPEICHERN" },
    { "BEWAARD", "MEMORY", "GESPEICHERT" }, { "NOG NIETS BEWAARD", "NOTHING SAVED YET", "NOCH NICHTS GESPEICHERT" }, { "OFFSET BEWAARD", "OFFSET SAVED", "OFFSET GESPEICHERT" },
    { "HORIZONTALE OFFSET", "HORIZONTAL OFFSET", "HORIZONTALER OFFSET" }, { "ZET EERST A EN B", "SET A AND B FIRST", "ERST A UND B SETZEN" },
    { "DIEPTE EN HELLING", "DEPTH AND SLOPE", "TIEFE UND GEFÄLLE" }, { "WERKEN", "USE", "NUTZEN" }, { "RICHTING HIER", "BENCH HEADING", "RICHTUNG HIER" },
    { "HOOGTE HIER", "BENCH ELEVATION", "HÖHE HIER" }, { "VOORUIT", "MAINFALL", "LÄNGS" }, { "OPZIJ", "CROSS SLOPE", "QUER" },
    { "RICHTING VASTGELEGD", "HEADING BENCHED", "RICHTUNG FESTGELEGT" }, { "HOOGTE VASTGELEGD", "ELEVATION BENCHED", "HÖHE FESTGELEGT" },
    { "+ = OMHOOG NAAR VOREN OF RECHTS", "+ = UP TO THE FRONT OR RIGHT", "+ = NACH VORN ODER RECHTS HOCH" },
    { "FOCUSPUNT EN PIEPJES VOLGEN DIT PUNT", "FOCUS POINT AND BEEPS FOLLOW THIS POINT", "FOKUSPUNKT UND PIEPTÖNE FOLGEN DIESEM PUNKT" },
}) do
    Screen.TEXT.en[row[1]], Screen.TEXT.de[row[1]] = row[2], row[3]
end

local function units(s)
    return s.feet and 3.28084 or 1, s.feet and "ft" or "m"
end

-- De punten van de bak waar het om gaat (het meetpunt uit het menu): een of twee keer { x, y, z }, met links = -1, rechts = 1
local function focusPoints(s)
    if s.m == nil then
        return {}
    end
    local e, point = s.m.edge, Screen.settings.point
    if point == "two" then
        return { { e.left, -1 }, { e.right, 1 } }
    end
    return { { e[point], point == "left" and -1 or point == "right" and 1 or 0 } }
end

-- =====================================================================================================================
-- TEGELS: wat een tegel onderin kan tonen: key, pictogram, opschrift, eenheid en value(s) -> getal, tekst of nil.
-- len = een lengte in meters (wordt voet als het spel op mijlen staat).
-- =====================================================================================================================
local function cutItem(key, side)
    return { "cut" .. side, "cut", side == "Left" and "Links" or side == "Right" and "Rechts" or "Midden", "len", function(s) return s.m ~= nil and s.m.cut[key] or nil end }
end
M.ITEMS = {
    cutItem("left", "Left"), cutItem("center", "Center"), cutItem("right", "Right"),
    { "elevation", "elevation", "Hoogte bak", "len", function(s) return s.m ~= nil and s.m.edge.center[2] or nil end },
    { "target", "height", "Hoogte ontwerp", "len", function(s) return s.m ~= nil and s.designY(s.m.edge.center[1], s.m.edge.center[3]) or nil end },
    { "ground", "reach", "Boven de grond", "len", function(s)
        return s.m ~= nil and s.m.edge.center[2] - s.terrain(s.m.edge.center[1], s.m.edge.center[3]) or nil
    end },
    { "north", "north", "Noord", "len", function(s) return s.m ~= nil and -s.m.edge.center[3] or nil end }, -- het noorden is -z
    { "east", "north", "Oost", "len", function(s) return s.m ~= nil and s.m.edge.center[1] or nil end },
    { "offline", "offline", "Naast de lijn", "len", function(s)
        return s.line or (s.m ~= nil and Earthworks.lineOffset(s.m.edge.center[1], s.m.edge.center[3], nil, s.dx, s.dz)) or nil
    end },
    { "roll", "roll", "Kanteling bak", "\194\176", function(s) -- + = rechts hoger
        if s.m == nil then
            return nil
        end
        local l, r = s.m.edge.left, s.m.edge.right
        return math.deg(math.atan2(r[2] - l[2], math.sqrt((r[1] - l[1]) ^ 2 + (r[3] - l[3]) ^ 2)))
    end },
    { "slope", "slope", "Helling ontwerp", "%", function(s) -- langs de giek, + = omhoog van de machine af
        if s.m == nil then
            return nil
        end
        local c = s.m.edge.center
        local a, b = s.designY(c[1] - s.dx * 0.25, c[3] - s.dz * 0.25), s.designY(c[1] + s.dx * 0.25, c[3] + s.dz * 0.25)
        return a ~= nil and b ~= nil and (b - a) / 0.5 * 100 or nil
    end },
    { "reach", "reach", "Bereik", "len", function(s) return s.hand ~= nil and s.tip or nil end },
    { "area", "area", "Kaart", "m\194\178", function() return Earthworks.mapCount * Earthworks.MAP_CELL ^ 2 end },
    { "bucket", "focus", "Bak", nil, function(s) return s.m ~= nil and s.m.name ~= "" and s.m.name or nil end },
}
local ITEM = {}
for _, item in ipairs(M.ITEMS) do
    ITEM[item[1]] = item
end
M.page = 0 -- 0 = de eerste vier tegels, 1 = de tweede vier

-- De rode driehoek, de streep en de blauwe driehoek naast een waarde: op hoogte alles groen
local function cutMark(g, x, y, d)
    local N, level = theme(), Screen.offGrade(d) == 0
    local up = level and C.green or (d ~= nil and d > 0) and C.red or N.pale
    local down = level and C.green or (d ~= nil and d <= 0) and C.blue or N.pale
    g.box(x, y - 6.2, 20, 8, up, 0, SHAPE.triangle)
    g.rect(x - 12.5, y - 1.1, 25, 2.2, level and C.green or N.pale)
    g.box(x, y + 6.2, 20, 8, down, math.pi, SHAPE.triangle)
end

local function drawTiles(g, s)
    local N, S = theme(), Screen.settings
    for i = 1, 4 do
        local x, item = 11 + (i - 1) * 129, ITEM[S.ribbon[M.page * 4 + i]]
        g.rect(x, 318.5, 125, 40, N.tile)
        if item ~= nil then
            local factor, unit = units(s)
            local value, label = item[5](s), item[3]
            if item[2] == "cut" then
                label = (Screen.offGrade(value) ~= nil and value <= 0 and "Ophogen " or "Afgraven ") .. string.lower(label)
            end
            unit = item[4] == "len" and unit or item[4]
            g.text(unit ~= nil and Screen.tr(label) .. "  [" .. unit .. "]" or label, x + 121, 327.5, 4.6, N.soft, false, 1, 116)
            local str = value
            if type(value) == "number" then
                value = item[2] == "cut" and math.abs(value) or value
                str = string.format(item[4] == "len" and "%.2f" or "%.1f", item[4] == "len" and value * factor or value)
            end
            local cap = 13
            while cap > 5 and g.text(str or "- - -", 0, 0, cap, { 0, 0, 0, 0 }, true) > 84 do -- alleen meten: doorzichtig wordt niet getekend
                cap = cap - 0.5
            end
            g.text(str or "- - -", x + 92, 352, cap, N.ink, true, 1, 86)
            if item[2] == "cut" then
                cutMark(g, x + 109, 343, item[5](s))
            else
                g.icon(ICONS[item[2]], x + 109, 343, 21, N.ink)
            end
        end
    end
    g.text("\226\128\185", 5.5, 345, 9, M.page == 1 and N.ink or N.pale, true, 0.5)
    g.text("\226\128\186", 530, 345, 9, M.page == 0 and N.ink or N.pale, true, 0.5)
    for i = 0, 7 do
        g.rect(230 + i * 9.4, 361, 6.4, 1.8, math.floor(i / 4) == M.page and N.soft or N.pale)
    end
end

-- =====================================================================================================================
-- BALKEN EN KNOPPEN
-- =====================================================================================================================
function M.drawTitle(g)
    local N, white = theme(), hex("ffffff")
    g.rect(0, 0, 571, 365, N.bar)
    g.rect(0, 0, 571, 39.5, N.head)
    local env = g_currentMission ~= nil and g_currentMission.environment or nil
    if env ~= nil and env.currentHour ~= nil then
        g.text(string.format("%d:%02d", env.currentHour, env.currentMinute or 0), 6, 9, 4.8, white, true)
    end
    g.icon(ICONS.shovel, 11, 26, 20, white)
    local width = g.text("Trimble", 22, 29.5, 7.8, white, true)
    width = width + g.text("\194\174", 23 + width, 26, 3.4, white, true)
    g.text("Earthworks", 27 + width, 29.5, 7.8, white, false)
    g.icon(ICONS.bell, 512, 25.5, 14, white)
    g.icon(ICONS.man, 537, 25.5, 17, white)
    for i = -1, 1 do
        g.box(560, 25.5 + i * 5, 2.8, 2.8, white, 0, SHAPE.disc)
    end
end

-- De knoppen rechts: midden (y), pictogram en het venster dat hij in het menu opent
M.BUTTONS = { { 62, "system", "layout" }, { 150, "focus", "point" }, { 186, "points", "points" }, { 222, "line", "line" }, { 258, "map", "map" }, { 343, "work", "work" } }

-- De titelbalk, de regel met het ontwerp en de twee offsets, en de knoppen rechts. s.spots: wat in het menu klikbaar is
function M.drawFrame(g, s)
    local N = theme()
    M.drawTitle(g)
    local shown, factor = s.m ~= nil and s.m.shown or nil, units(s)
    g.icon(ICONS.design, 31, 54.5, 21, N.ink)
    g.text("Ontwerp", 47, 50, 4.2, N.soft, false)
    g.box(51.5, 59, 9, 9, (s.m ~= nil and s.m.design ~= nil) and C.green or N.pale, 0, SHAPE.disc)
    g.text(shown ~= nil and tostring(shown.name) or "- - -", 60, 62.3, 7.2, N.ink, true, 0, 145)
    s.spots = { name = { 18, 41, 190, 27 }, up = { 441, 41, 18, 13.5 }, down = { 441, 54.5, 18, 13.5 } }
    -- hoe ver de lijn A-B verschoven is, en hoe ver het doel boven of onder het ontwerp ligt
    g.text(string.format("%.2f", Earthworks.shift * factor), 254, 58.5, 8.7, N.ink, true, 1)
    g.icon(ICONS.sideways, 267, 54.5, 19, N.ink)
    g.box(286, 54.5, 8, 7, N.soft, -math.pi * 0.5, SHAPE.triangle)
    g.box(299, 54.5, 8, 7, N.soft, math.pi * 0.5, SHAPE.triangle)
    g.text(string.format("%.2f", s.offset * factor), 414, 58.5, 8.7, N.ink, true, 1)
    g.icon(ICONS.height, 427, 54.5, 19, N.ink)
    g.box(450, 48.5, 8, 7, N.soft, math.pi, SHAPE.triangle)
    g.box(450, 60.5, 8, 7, N.soft, 0, SHAPE.triangle)
    g.icon(ICONS.layers, 522, 54.5, 19, N.ink)
    for _, b in ipairs(M.BUTTONS) do
        g.box(552.5, b[1], 32, 31, N.tile, 0, SHAPE.rounded)
        g.icon(ICONS[b[2]], 552.5, b[1], 21, N.ink)
    end
end

-- Een lichtbalk met het midden op (cx, cy): d (m) buiten het groen kleurt de blokjes vanaf het midden, met een witte
-- wijzer aan het eind; binnen het groen zijn beide kanten van het midden groen. Zonder waarde (d = nil) blijft hij grijs.
-- half, width: halve lengte en breedte; cell: een blokje; up: staand (+ = omhoog) of liggend (+ = naar rechts).
local function lightbar(g, cx, cy, half, width, cell, up, d, off, plus, minus)
    local N = theme()
    local function put(a0, a1, color, w)
        w = w or width
        if up then
            g.rect(cx - w * 0.5, cy - a1, w, a1 - a0, color)
        else
            g.rect(cx + a0, cy - w * 0.5, a1 - a0, w, color)
        end
    end
    put(-half, half, N.staff)
    local sign, pointer = 1, 0
    if off == 0 then
        put(-cell * 1.6, cell * 1.6, C.green)
    elseif off ~= nil then
        sign = d > 0 and 1 or -1
        pointer = cell * (1 + math.min(Screen.LIGHTBAR.n, math.ceil(off / Screen.BAR_STEP)))
        local a, b = sign * cell, sign * pointer
        put(math.min(0, sign * cell * 1.3), math.max(0, sign * cell * 1.3), C.green)
        put(math.min(a, b), math.max(a, b), d > 0 and plus or minus)
    end
    for a = cell * 2, half - 2, cell do
        put(a - 0.35, a + 0.35, N.seam)
        put(-a - 0.35, -a + 0.35, N.seam)
    end
    local turn = up and math.pi * 0.5 or 0 -- de driehoek wijst omlaag: gedraaid naar rechts, en andersom naar links
    local function arrow(side, a, w, color)
        local x, y = up and cx + side * width * 0.25 or cx + a, up and cy - a or cy + side * width * 0.25
        g.box(x, y, w, width * 0.5 + 0.6, color, side < 0 and turn or turn + math.pi, SHAPE.triangle)
    end
    arrow(1, 0, cell * 2, N.mark)
    arrow(-1, 0, cell * 2, N.mark)
    if off ~= nil then
        arrow(-1, sign * pointer, cell * 2, { 1, 1, 1, 1 })
    end
end

-- Links en rechts de twee kanten van de snijkant (rood omhoog: te hoog, blauw omlaag: te laag), boven hoe ver de bak links
-- of rechts zit van de lijn A-B (als daarlangs gestuurd wordt) of van het hart van het pad of de sloot
function M.drawLightbar(g, s)
    local V, N, cut = M.VIEWS, theme(), s.m ~= nil and s.m.cut or {}
    local cy = V.y + V.h * 0.5 - 11
    lightbar(g, 267.5, 80.5, 267.5, 22, 20.4, false, s.line, s.line ~= nil and math.max(math.abs(s.line) - Screen.BAR_STEP, 0) or nil, hex("f59b00"), hex("f59b00"))
    if s.line ~= nil then -- de afstand zelf, aan de kant die grijs blijft
        g.text(string.format("%.2f", math.abs(s.line) * units(s)), s.line > 0 and 215 or 320, 83.8, 8.7, N.ink, true, s.line > 0 and 1 or 0)
    end
    lightbar(g, 11, cy, cy - V.y, 21.4, 10.2, true, cut.left, Screen.offGrade(cut.left), C.red, C.blue)
    lightbar(g, 524.5, cy, cy - V.y, 21.4, 10.2, true, cut.right, Screen.offGrade(cut.right), C.red, C.blue)
    for _, x in ipairs({ 0.3, 513.8 }) do
        g.rect(x, cy * 2 - V.y, 21.4, V.y + V.h - (cy * 2 - V.y), N.staff) -- de balken lopen onder iets verder door
    end
    g.rect(0, 68.8, 535.2, 0.8, N.seam)
    g.rect(0, V.y + V.h - 0.4, 535.2, 0.8, N.seam)
end

-- Over de aanzichten heen: de randen, de ronde knopjes, HANDMATIG en een melding; en daaronder de tegels
-- De tabjes van AUTO: links kantelen, rechts diepte. Groen = hij stuurt nu, blauw = hij wacht op de arm, oranje = kan niet
local AUTO = { off = { "HANDMATIG" }, ready = { "AUTO KLAAR", hex("6fb7ea") }, on = { "AUTO", hex("33e23e") }, block = { "NIET KLAAR", hex("f59b00") } }

function M.drawValues(g, s)
    local N, V, list = theme(), M.VIEWS, Screen.panels()
    for _, v in ipairs(list) do
        g.rect(v.x - 1, v.y, 1, v.h, N.seam)
        g.rect(v.x + v.w, v.y, 1, v.h, N.seam)
        g.rect(v.x - 1, v.y - 1, v.w + 2, 1, N.seam)
        g.rect(v.x - 1, v.y + v.h, v.w + 2, 1, N.seam)
        if #Screen.LAYOUTS[Screen.settings.layout] > 1 then
            g.box(v.x + v.w - 11, v.y + 11, 15, 15, hex("f2f1f6"), 0, SHAPE.disc)
            g.icon(ICONS.shrink, v.x + v.w - 11, v.y + 11, 11, C.ink)
        end
        if Screen.settings.slots[v.slot] == "view3d" then
            g.box(v.x + 11, v.y + 11, 15, 15, hex("f2f1f6"), 0, SHAPE.disc)
            g.icon(ICONS.rotate, v.x + 11, v.y + 11, 11, C.ink)
        end
    end
    local y = V.y + V.h - 20
    local tab = { x = V.x, y = V.y, w = V.w, h = V.h }
    local tilt, depth = AUTO[s.autos.tilt], AUTO[s.autos.depth]
    g.poly({ V.x, y, V.x + 86, y, V.x + 91, y + 20, V.x, y + 20 }, tilt[2] or N.tab, tab)
    g.icon(ICONS.slew, V.x + 15, y + 10, 15, C.ink)
    g.text(tilt[1], V.x + 53, y + 13.2, 6.2, C.ink, true, 0.5, 60)
    local x = V.x + V.w
    g.poly({ x - 86, y, x, y, x, y + 20, x - 91, y + 20 }, depth[2] or N.tab, tab)
    g.icon(ICONS.curl, x - 14, y + 10, 15, C.ink)
    g.text(depth[1], x - 53, y + 13.2, 6.2, C.ink, true, 0.5, 60)
    local b = Earthworks.bench
    if b.on and (b.dx == nil or b.y == nil) then
        g.rect(V.x, V.y, V.w, 14, hex("f59b00"))
        g.text(b.dx == nil and "RICHTING NOG VASTLEGGEN" or "HOOGTE NOG VASTLEGGEN", V.x + V.w * 0.5, V.y + 9.5, 5.5, { 1, 1, 1, 1 }, true, 0.5)
    end
    drawTiles(g, s)
end

-- =====================================================================================================================
-- AANZICHTEN: wat de nieuwe stijl toevoegt aan die van EarthworksScreen
-- =====================================================================================================================
-- De gevulde grond onder een doorsnede: at(i) geeft punt i van de n + 1 (x, y) op het scherm
function M.soil(g, v, n, at)
    local bottom = v.y + v.h
    local x0, y0 = at(0)
    for i = 1, n do
        local x, y = at(i)
        local nx, ny = nil, nil
        if i < n then
            nx, ny = at(i + 1)
        end
        if nx == nil or math.abs((y - y0) / (x - x0) - (ny - y) / (nx - x)) > 0.002 then -- een recht stuk is één vlak
            local low = math.max(y0, y, v.y)
            if low < bottom then
                g.rect(x0, low, x - x0, bottom - low, C.soil)
            end
            g.fill({ x0, y0, x, y, y0 > y and x or x0, low }, C.soil, v)
            x0, y0 = x, y
        end
    end
end

-- Met een offset: het ontwerp zelf als stippellijn (de groene lijn is het doel)
function M.originalLine(g, s, v, n, at)
    if math.abs(s.offset) < 0.001 then
        return
    end
    for i = 0, n - 1 do
        local xa, ya = at(i)
        local xb, yb = at(i + 1)
        if xa ~= nil and xb ~= nil then
            g.vline(v, xa, ya, xa + (xb - xa) * 0.55, ya + (yb - ya) * 0.55, 1, C.ink)
        end
    end
end

-- Het focuspunt: een rode driehoek met de punt op (x, y), en een blauwe stippellijn naar het doel op hoogte target
function M.focus(g, v, x, y, target)
    if Screen.isOff("focus") or x < v.x + 5 or x > v.x + v.w - 5 then
        return
    end
    if target ~= nil and target > y then
        for a = y, math.min(target, v.y + v.h), 6 do
            g.vline(v, x, a, x, math.min(a + 3.5, target), 1.2, MARINE)
        end
    end
    if y > v.y + 8 and y < v.y + v.h then
        g.box(x, y - 3, 8, 6.5, C.red, 0, SHAPE.triangle)
    end
end

-- De bak in het dwarsprofiel: boven goud, onder grijs, met het focuspunt en (blauw gestippeld) de lijn van het ontwerp
-- zoals die onder het midden van de bak doorloopt. point(a, y): a m opzij van het midden op hoogte y -> scherm
function M.sectionBucket(g, s, v, point, width, hx, hz)
    local e = s.m.edge
    local lx, ly = point(-width * 0.5, e.left[2])
    local rx, ry = point(width * 0.5, e.right[2])
    local len = math.sqrt((rx - lx) ^ 2 + (ry - ly) ^ 2)
    local ux, uy = (ry - ly) / len, -(rx - lx) / len -- loodrecht op de snijkant, omhoog
    local rot, h = math.atan2(ly - ry, rx - lx), math.min(len * 0.62, v.h * 0.4)
    local mx, my = (lx + rx) * 0.5, (ly + ry) * 0.5
    g.box(mx + ux * h * 0.25, my + uy * h * 0.25, len, h * 0.5, GREY, rot)
    g.box(mx + ux * h * 0.75, my + uy * h * 0.75, len, h * 0.5, GOLD, rot)
    g.box(mx + ux * h * 0.3, my + uy * h * 0.3, 2.2, h * 0.28, C.green, rot) -- hier wordt de hoogte gemeten
    g.box(mx + ux * h * 0.45, my + uy * h * 0.45, 7, 2.2, C.green, rot)
    local c = e.center
    if not Screen.isOff("preview") then
        local a, b, mid = s.designY(c[1] - hx * 0.1, c[3] - hz * 0.1), s.designY(c[1] + hx * 0.1, c[3] + hz * 0.1), s.designY(c[1], c[3])
        if a ~= nil and b ~= nil and mid ~= nil then
            local slope, half = (b - a) / 0.2, width * 0.75
            for i = -5, 4 do
                local a0, a1 = i / 5 * half, (i + 0.55) / 5 * half
                local xa, ya = point(a0, mid + slope * a0)
                local xb, yb = point(a1, mid + slope * a1)
                g.vline(v, xa, ya, xb, yb, 1.6, C.blue)
            end
        end
    end
    for _, f in ipairs(focusPoints(s)) do
        local x, y = point(f[2] * width * 0.5, f[1][2])
        local target = s.designY(f[1][1], f[1][3])
        local _, ty = point(0, target or 0)
        M.focus(g, v, x, y, target ~= nil and ty or nil)
    end
end

-- De vier hoeken van de machinegrens op de grond ({ x, z })
local function boundary(s)
    local loader = s.machine == "wheelLoader"
    local dx, dz = loader and s.fx or s.dx, loader and s.fz or s.dz
    local back, front, half = loader and -4.1 or -3.3, loader and 3.9 or 2.8, 1.9
    local out = {}
    for i, c in ipairs({ { back, -half }, { front, -half }, { front, half }, { back, half } }) do
        out[i] = { s.mx + dx * c[1] - dz * c[2], s.mz + dz * c[1] + dx * c[2] }
    end
    return out
end

-- Elke streep van de machinegrens: draw(x0, z0, x1, z1)
local function dashes(s, draw)
    local c = boundary(s)
    for i = 1, 4 do
        local a, b = c[i], c[i % 4 + 1]
        local n = i % 2 == 1 and 8 or 5
        for k = 0, n - 1 do
            local t0, t1 = k / n, (k + 0.6) / n
            draw(a[1] + (b[1] - a[1]) * t0, a[2] + (b[2] - a[2]) * t0, a[1] + (b[1] - a[1]) * t1, a[2] + (b[2] - a[2]) * t1)
        end
    end
end

-- De pijlen op de lijn A-B, in de richting van B: draw(x0, z0, x1, z1, t) met t = de plek tussen A (0) en B (1)
local function arrows(s, draw)
    local a, b = Earthworks.linePoints()
    local dist = Earthworks.pointInfo()
    if dist == nil or dist < 1 or Screen.isOff("arrows") then
        return
    end
    local dx, dz = (b[1] - a[1]) / dist, (b[3] - a[3]) / dist
    local step = math.max(dist / 6, 2)
    for at = step * 0.5, dist, step do
        local x, z = a[1] + dx * at, a[3] + dz * at
        for _, side in ipairs({ -1, 1 }) do
            draw(x, z, x - dx * 0.7 - dz * 0.35 * side, z - dz * 0.7 + dx * 0.35 * side, at / dist)
        end
    end
end

-- Een speld met zijn punt op (x, y)
local function pin(g, v, name, x, y)
    if x ~= nil and x > v.x + 8 and x < v.x + v.w - 8 and y > v.y + 18 and y < v.y + v.h then
        g.icon(ICONS.pin, x, y - 8, 18, C.blue)
        g.box(x, y - 9.9, 9, 9, { 1, 1, 1, 1 }, 0, SHAPE.disc)
        g.text(string.upper(name), x, y - 7.6, 4.8, C.ink, true, 0.5)
    end
end

-- De ontwerpen, het actieve als laatste: dat ligt bovenop
function M.activeLast(s)
    local list = {}
    for _, d in ipairs(s.m.designs) do
        list[#list + 1] = d ~= s.m.design and d or nil
    end
    list[#list + 1] = s.m.design
    return list
end

-- Een willekeurige veelhoek (ook met een knik naar binnen) in driehoeken: { { i, j, k }, ... }, nummers van de punten
-- { x = , z = } (oren afknippen). Onthouden per vorm: de lijst met ontwerpen wordt twee keer per seconde ververst.
local triangles, trianglesKept = {}, 0
function M.triangulate(poly)
    local key = {}
    for i, p in ipairs(poly) do
        key[i] = string.format("%.2f,%.2f", p.x, p.z)
    end
    key = table.concat(key, " ")
    if triangles[key] ~= nil then
        return triangles[key]
    end
    local left, out, area = {}, {}, 0
    for i, p in ipairs(poly) do
        local q = poly[i % #poly + 1]
        left[i], area = i, area + p.x * q.z - q.x * p.z
    end
    local sign = area < 0 and -1 or 1
    local function turn(a, b, c)
        return ((b.x - a.x) * (c.z - a.z) - (b.z - a.z) * (c.x - a.x)) * sign
    end
    while #left > 3 do
        local ear = 1 -- geen oor te vinden (een veelhoek die zichzelf kruist): knip er toch een af
        for i = 1, #left do
            local ia, ib, ic = left[(i - 2) % #left + 1], left[i], left[i % #left + 1]
            local a, b, c = poly[ia], poly[ib], poly[ic]
            local ok = turn(a, b, c) > 0
            for _, ip in ipairs(ok and left or {}) do
                local p = poly[ip]
                if ip ~= ia and ip ~= ib and ip ~= ic and turn(a, b, p) >= 0 and turn(b, c, p) >= 0 and turn(c, a, p) >= 0 then
                    ok = false
                    break
                end
            end
            if ok then
                ear = i
                break
            end
        end
        out[#out + 1] = { left[(ear - 2) % #left + 1], left[ear], left[ear % #left + 1] }
        table.remove(left, ear)
    end
    out[#out + 1] = left
    if trianglesKept >= 100 then
        triangles, trianglesKept = {}, 0
    end
    triangles[key], trianglesKept = out, trianglesKept + 1
    return out
end

-- De vlakken van een ontwerp in de wereld: { pts = { { x, y, z }, ... }, n = normaal omhoog, parts = bolle stukken }. Een
-- pad (d.strip: eerst de ene zijkant heen, dan de andere terug) wordt per stuk een vlak; een ontwerp met een bodem krijgt
-- taluds; anders is het één vlak. Eén keer per ontwerp berekend.
local WHOLE = { { 1, 2, 3, 4 } }
local faceCache = setmetatable({}, { __mode = "k" })
function M.faces(d)
    if faceCache[d] ~= nil then
        return faceCache[d]
    end
    local function lift(poly) -- de hoogte op elk punt; precies op de rand telt soms niet mee, dan iets naar binnen
        local cx, cz, known, missing, out = 0, 0, nil, {}, {}
        for _, p in ipairs(poly) do
            cx, cz = cx + p.x / #poly, cz + p.z / #poly
        end
        for i, p in ipairs(poly) do
            local q, y = d.strip and poly[#poly + 1 - i] or { x = cx, z = cz }, nil
            for _, f in ipairs({ 0, 0.01, 0.05 }) do
                y = y or Earthworks.heightAt(d, p.x + (q.x - p.x) * f, p.z + (q.z - p.z) * f)
            end
            known = known or y
            out[i] = { p.x, y, p.z }
            missing[#missing + 1] = y == nil and out[i] or nil
        end
        for _, p in ipairs(missing) do
            p[2] = known
        end
        return known ~= nil and out or nil
    end
    local faces = {}
    local function add(pts, parts)
        local n = { 0, 0, 0 }
        for i = 1, #pts do -- de normaal van een veelhoek (Newell)
            local a, b = pts[i], pts[i % #pts + 1]
            n[1], n[2], n[3] = n[1] + (a[2] - b[2]) * (a[3] + b[3]), n[2] + (a[3] - b[3]) * (a[1] + b[1]), n[3] + (a[1] - b[1]) * (a[2] + b[2])
        end
        local l = math.sqrt(n[1] ^ 2 + n[2] ^ 2 + n[3] ^ 2) * (n[2] < 0 and -1 or 1)
        if math.abs(l) > 1e-9 then
            faces[#faces + 1] = { pts = pts, n = { n[1] / l, n[2] / l, n[3] / l }, parts = parts }
        end
    end
    local top = lift(d.outline)
    local bottom = type(d.bottom) == "table" and #d.bottom >= 3 and lift(d.bottom) or nil
    if top ~= nil and d.strip then
        for i = 1, #top / 2 - 1 do
            add({ top[i], top[i + 1], top[#top - i], top[#top + 1 - i] }, WHOLE)
        end
    elseif top ~= nil and bottom ~= nil and #bottom == #top then
        for i = 1, #top do
            local j = i % #top + 1
            add({ top[i], top[j], bottom[j], bottom[i] }, WHOLE)
        end
        add(bottom, M.triangulate(d.bottom))
    elseif top ~= nil then
        add(top, M.triangulate(d.outline))
        if bottom ~= nil then
            add(bottom, M.triangulate(d.bottom))
        end
    end
    faceCache[d] = faces
    return faces
end

-- Hoe licht een vlak is: hoe verder het van het licht af helt, hoe donkerder; het actieve ontwerp is het lichtst
local LIGHT = { -0.45, 0.8, 0.4 }
local function shade(color, f, active)
    local k = math.clamp(0.45 + 0.55 * (f.n[1] * LIGHT[1] + f.n[2] * LIGHT[2] + f.n[3] * LIGHT[3]) / LIGHT[2], 0.45, 1.12) * (active and 1 or 0.88)
    return { color[1] * k, color[2] * k, color[3] * k, 1 }
end

-- De ontwerpen in 3D als vlakken met schaduw. camera(p) geeft een punt gezien vanaf de camera (rechts, omhoog, vooruit),
-- onScreen(x, y, z) de plek op het scherm; dichterbij dan near tekent niet
function M.surface3d(g, s, v, camera, onScreen, near, eye)
    if s.m == nil or Screen.isOff("surface") then
        return
    end
    for _, d in ipairs(M.activeLast(s)) do
        local list = {}
        for _, f in ipairs(M.faces(d)) do
            local depth = 0
            for _, q in ipairs(f.pts) do
                depth = depth + ((q[1] - eye[1]) ^ 2 + (q[2] - eye[2]) ^ 2 + (q[3] - eye[3]) ^ 2) / #f.pts
            end
            list[#list + 1] = { f = f, depth = depth }
        end
        table.sort(list, function(a, b) return a.depth > b.depth end)
        for _, item in ipairs(list) do
            local f = item.f
            local color, cam = shade(SURFACE, f, d == s.m.design), {}
            for i, p in ipairs(f.pts) do
                cam[i] = { camera({ p[1], p[2] + s.offset, p[3] }) }
            end
            for _, part in ipairs(f.parts) do
                local out = {}
                for i = 1, #part do -- het deel voor de camera
                    local a, b = cam[part[i]], cam[part[i % #part + 1]]
                    if a[3] >= near then
                        out[#out + 1], out[#out + 2] = onScreen(a[1], a[2], a[3])
                    end
                    if (a[3] >= near) ~= (b[3] >= near) then
                        local t = (near - a[3]) / (b[3] - a[3])
                        out[#out + 1], out[#out + 2] = onScreen(a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t, near)
                    end
                end
                g.fill(out, color, v)
            end
        end
    end
end

-- Het bovenaanzicht onder de machine: de ontwerpen als vlak
local PLAN = hex("efedd8")
function M.planSurface(g, s, v, project)
    if s.m == nil or Screen.isOff("surface") then
        return
    end
    for _, d in ipairs(M.activeLast(s)) do
        for _, f in ipairs(M.faces(d)) do
            local color = shade(PLAN, f, d == s.m.design)
            for _, part in ipairs(f.parts) do
                local out = {}
                for _, i in ipairs(part) do
                    out[#out + 1], out[#out + 2] = project(f.pts[i][1], f.pts[i][3])
                end
                g.fill(out, color, v)
            end
        end
    end
end

-- Over het bovenaanzicht heen: de kruisdraden door het focuspunt, de machinegrens, de pijlen, de spelden en het noorden
function M.planOver(g, s, v, project)
    for _, f in ipairs(focusPoints(s)) do
        local x, y = project(f[1][1], f[1][3])
        if not Screen.isOff("cross") then
            g.vline(v, x, v.y, x, v.y + v.h, 0.8, C.green)
            g.vline(v, v.x, y, v.x + v.w, y, 0.8, C.green)
        end
        if not Screen.isOff("focus") and x > v.x + 4 and x < v.x + v.w - 4 and y > v.y + 4 and y < v.y + v.h - 4 then
            g.box(x, y, 6, 6, C.red, 0, SHAPE.disc)
        end
    end
    local function flat(x0, z0, x1, z1, color)
        local xa, ya = project(x0, z0)
        local xb, yb = project(x1, z1)
        g.vline(v, xa, ya, xb, yb, 1.4, color)
    end
    if not Screen.isOff("boundary") then
        dashes(s, function(x0, z0, x1, z1) flat(x0, z0, x1, z1, PINK) end)
    end
    arrows(s, function(x0, z0, x1, z1) flat(x0, z0, x1, z1, C.cyan) end)
    for name, p in pairs(Screen.isOff("points") and {} or Earthworks.points) do
        pin(g, v, name, project(p[1], p[3]))
    end
    -- het noorden (-z) op het scherm: de giek wijst omhoog
    g.box(v.x + 12, v.y + 12, 18, 18, hex("f2f1f6"), 0, SHAPE.disc)
    g.icon(ICONS.north, v.x + 12, v.y + 11.5, 15, C.ink, math.atan2(s.rz, -s.dz))
end

-- De schaduw op de grond onder de machine
function M.shadow3d(g, s, v, project)
    local pts = {}
    for _, c in ipairs(boundary(s)) do
        local x, y = project({ c[1], s.terrain(c[1], c[2]), c[2] })
        if x == nil or Screen.isOff("machine") then
            return
        end
        pts[#pts + 1], pts[#pts + 2] = x, y
    end
    g.fill(pts, C.line, v)
end

-- De lijnen op de grond, onder de machine: de kruisdraden over het doel, de machinegrens en de pijlen op de lijn A-B
function M.lines3d(s, line)
    local function onGoal(x, z)
        return { x, s.designY(x, z) or s.terrain(x, z), z }
    end
    if not Screen.isOff("cross") then
        for _, f in ipairs(focusPoints(s)) do
            for _, dir in ipairs({ { s.dx, s.dz }, { s.rx, s.rz } }) do
                local last = nil
                for i = -8, 8 do
                    local a = i / 8 * s.reach
                    local p = onGoal(f[1][1] + dir[1] * a, f[1][3] + dir[2] * a)
                    if last ~= nil then
                        line(last, p, 1, C.green)
                    end
                    last = p
                end
            end
        end
    end
    if not Screen.isOff("boundary") then
        dashes(s, function(x0, z0, x1, z1)
            line({ x0, s.terrain(x0, z0), z0 }, { x1, s.terrain(x1, z1), z1 }, 1.6, PINK)
        end)
    end
    local a, b = Earthworks.linePoints()
    arrows(s, function(x0, z0, x1, z1, t)
        local y = a[2] + (b[2] - a[2]) * t
        line({ x0, y, z0 }, { x1, y, z1 }, 2, C.cyan)
    end)
end

-- Over de machine heen: het focuspunt met de lijn naar het doel, de spelden en de naam van het ontwerp
function M.over3d(g, s, v, project, line)
    for _, f in ipairs(Screen.isOff("focus") and {} or focusPoints(s)) do
        local p = f[1]
        local goal = s.designY(p[1], p[3])
        if goal ~= nil and goal < p[2] - 0.05 then
            local n = math.clamp(math.ceil((p[2] - goal) / 0.3), 1, 12)
            for i = 0, n - 1 do
                line({ p[1], p[2] + (goal - p[2]) * i / n, p[3] }, { p[1], p[2] + (goal - p[2]) * (i + 0.6) / n, p[3] }, 1.6, MARINE)
            end
        end
        local x, y = project(p)
        if x ~= nil then
            M.focus(g, v, x, y, nil)
        end
    end
    for name, p in pairs(Screen.isOff("points") and {} or Earthworks.points) do
        pin(g, v, name, project(p))
    end
    local d = s.m ~= nil and s.m.design or nil
    local mx, my = project({ s.mx, s.ground, s.mz })
    if d ~= nil and mx ~= nil and not Screen.isOff("surface") then -- de naam op het vlak, in de hoek het verst van de machine
        local width, best, bx, by = g.text(tostring(d.name), 0, 0, 6, { 0, 0, 0, 0 }, false), 40, nil, nil
        local cx, cz = 0, 0
        for _, p in ipairs(d.outline) do
            cx, cz = cx + p.x / #d.outline, cz + p.z / #d.outline
        end
        for _, p in ipairs(d.outline) do
            local wx, wz = cx + (p.x - cx) * 0.6, cz + (p.z - cz) * 0.6
            local x, y = project({ wx, s.designY(wx, wz) or s.terrain(wx, wz), wz })
            local far = x ~= nil and math.sqrt((x - mx) ^ 2 + (y - my) ^ 2) or 0
            if far > best and x - width * 0.5 > v.x + 4 and x + width * 0.5 < v.x + v.w - 4 and y > v.y + 24 and y < v.y + v.h - 24 then
                best, bx, by = far, x, y
            end
        end
        if bx ~= nil then
            g.text(tostring(d.name), bx, by, 6, OLIVE, false, 0.5)
        end
    end
end

-- =====================================================================================================================
-- MENU: wat klikbaar is op het scherm zelf, en de vensters die alleen de nieuwe stijl heeft
-- =====================================================================================================================
M.POPUPS = { tol = { 27, 140 }, layout = { 344, 46 }, sound = { 316, 42 }, screen = { 340, 42 }, lang = { 340, 42 }, map = { 342, 200 },
    point = { 342, 104 }, points = { 318, 118 }, line = { 342, 190 }, work = { 342, 188 }, overlays = { 344, 72 }, offset = { 336, 72 }, dash = { 30, 62 }, autos = { 172, 184 } }

function M.menuSpots(g, m, s, spot, id)
    spot({ 2, 14, 112, 24 }, id("open", "dash"))
    spot({ 501, 14, 22, 24 }, id("open", "sound"))
    spot({ 526, 14, 22, 24 }, id("open", "lang"))
    spot({ 551, 14, 18, 24 }, id("open", "screen"))
    spot({ 212, 42, 66, 25 }, id("open", "line"))
    spot({ 279, 42, 13, 25 }, id("shift", nil, -1))
    spot({ 293, 42, 13, 25 }, id("shift", nil, 1))
    spot({ 372, 42, 66, 25 }, id("open", "offset"))
    spot({ 510, 42, 24, 25 }, id("open", "overlays"))
    spot({ 0, M.VIEWS.y + 88, 22, 24 }, id("open", "tol"))
    for _, b in ipairs(M.BUTTONS) do
        spot({ 536.5, b[1] - 15.5, 32, 31 }, id("open", b[3]))
    end
    local V = M.VIEWS
    spot({ V.x, V.y + V.h - 20, 90, 20 }, id("open", "autos"))
    spot({ V.x + V.w - 90, V.y + V.h - 20, 90, 20 }, id("open", "autos"))
    for i = 1, 4 do
        spot({ 11 + (i - 1) * 129, 318.5, 125, 40 }, id("tile", M.page * 4 + i))
    end
    spot({ 0, 322, 10, 34 }, id("page", 0))
    spot({ 525, 322, 10, 34 }, id("page", 1))
    for _, v in ipairs(Screen.panels()) do
        if #Screen.LAYOUTS[Screen.settings.layout] > 1 then
            spot({ v.x + v.w - 19, v.y + 3, 16, 16 }, id("full", v.slot))
        end
        if Screen.settings.slots[v.slot] == "view3d" then
            spot({ v.x + 3, v.y + 3, 16, 16 }, id("reset3d"))
        end
    end
end

function M.menuApply(id, dir, m)
    local S, b = Screen.settings, Earthworks.bench
    if id.kind == "tile" and dir == nil then
        m.tile, m.popup = id.a, "ribbon"
    elseif id.kind == "item" and dir == nil then
        S.ribbon[m.tile], m.popup = id.a, nil
    elseif id.kind == "page" and dir == nil then
        M.page = id.a
    elseif id.kind == "full" and dir == nil then
        Screen.full = Screen.full == nil and id.a or nil
    elseif id.kind == "reset3d" and dir == nil then
        S.yaw, S.tilt, S.zooms.view3d = M.CAMERA.yaw, M.CAMERA.tilt, 1
    elseif id.kind == "shift" and dir ~= nil then -- in stappen van 10 cm
        Earthworks.shift = math.clamp(math.floor(Earthworks.shift * 10 + 0.5) + dir, -500, 500) / 10
    elseif id.kind == "memo" and dir == nil then
        m.vehicle.spec_earthworks.offset = math.clamp(id.a, -Earthworks.OFFSET_MAX, Earthworks.OFFSET_MAX)
    elseif id.kind == "autos" and dir ~= nil then
        local a, A = m.vehicle.spec_earthworks.autos, EarthworksAutos
        if id.a == "mode" then
            a.mode = (a.mode + dir) % 4
        else -- onder de kleinste hoek: de hoek vasthouden die de bak heeft
            local v = (a.attack or A.ATTACK_MIN - A.ATTACK_STEP) + dir * A.ATTACK_STEP
            a.attack = v >= A.ATTACK_MIN and math.min(v, A.ATTACK_MAX) or nil
        end
    elseif id.kind == "bench" then
        if id.a == "on" then
            b.on = not b.on
        elseif dir ~= nil then -- in stappen van een half procent
            b[id.a] = math.clamp(math.floor(b[id.a] * 2 + 0.5) + dir, -200, 200) / 2
        end
        Screen.targets = {} -- de kaart kleurt tegen het nieuwe vlak
    end
end

function Screen.ACTIONS.benchHeading(s)
    Earthworks.bench.dx, Earthworks.bench.dz = s.dx, s.dz
    Screen.targets = {}
    return "RICHTING VASTGELEGD"
end

function Screen.ACTIONS.benchHeight(s) -- op het focuspunt; bij twee punten het midden
    if s.m == nil then
        return "GEEN BAK HERKEND"
    end
    local p = s.m.edge[Screen.settings.point] or s.m.edge.center
    Earthworks.bench.x, Earthworks.bench.y, Earthworks.bench.z = p[1], p[2], p[3]
    Screen.targets = {}
    return "HOOGTE VASTGELEGD"
end

function Screen.ACTIONS.saveOffset(s)
    local list, value = Screen.settings.offsets, math.floor(s.offset * 100 + 0.5) / 100
    for _, old in ipairs(list) do
        if old == value then
            return "OFFSET BEWAARD"
        end
    end
    if #list >= Screen.OFFSETS_MAX then
        return "DE LIJST IS VOL"
    end
    list[#list + 1] = value
    return "OFFSET BEWAARD"
end

function Screen.ACTIONS.clearOffsets()
    Screen.settings.offsets = {}
end

local MACHINES = { excavator = "RUPSKRAAN", wheeledExcavator = "MOBIELE KRAAN", wheelLoader = "WIELLADER" }
local OVERLAYS = { { "machine", "MACHINE" }, { "focus", "FOCUSPUNT" }, { "points", "PUNTEN" }, { "cross", "KRUISDRADEN" }, { "boundary", "MACHINEGRENS" },
    { "arrows", "PIJLEN OP DE LIJN" }, { "surface", "VLAK VAN HET ONTWERP" }, { "preview", "VOORBEELD ONTWERPLIJN" }, { "terrain", "TERREIN" } }

-- ui: de onderdelen van drawMenuControls (window, button, stepper, setting, action, message, onOff, id)
function M.drawPopup(g, m, s, ui)
    local S, factor, unit = Screen.settings, units(s)
    unit = string.upper(unit)
    local at = M.POPUPS[m.popup] or { 0, 0 }
    local x, y = at[1], at[2]
    local function title(str)
        g.text(str, x + 8, y + 13, 6, C.label, true, 0, 180)
    end
    local function tick(on, cx, cy)
        g.box(cx, cy, 11, 11, on and C.blue or C.dark, 0, SHAPE.rounded)
        if on then
            g.icon(ICONS.check, cx, cy, 8, { 1, 1, 1, 1 })
        end
    end
    if m.popup == "overlays" then
        ui.window(x, y, 190, 20 + #OVERLAYS * 19)
        title("OVERLAYS")
        for i, row in ipairs(OVERLAYS) do
            local ry, on = y + 18 + (i - 1) * 19, not Screen.isOff(row[1])
            ui.button(x + 6, ry, 178, 17, ui.id("off", row[1]), C.panel)
            g.text(row[2], x + 12, ry + 11.5, 6, C.white, on, 0, 145)
            tick(on, x + 173, ry + 8.5)
        end
    elseif m.popup == "ribbon" then
        x, y = math.min(11 + ((m.tile - 1) % 4) * 129, 390), 100
        ui.window(x, y, 140, 20 + #M.ITEMS * 14)
        title("TEGEL KIEZEN")
        for i, item in ipairs(M.ITEMS) do
            local ry, on = y + 18 + (i - 1) * 14, S.ribbon[m.tile] == item[1]
            ui.button(x + 4, ry, 132, 13, ui.id("item", item[1]), on and C.strip or C.panel)
            g.text(item[2] == "cut" and "Afgraven " .. string.lower(item[3]) or item[3], x + 10, ry + 9.3, 5.5, on and C.yellow or C.white, on, 0, 122)
        end
    elseif m.popup == "offset" then
        ui.window(x, y, 192, 92 + math.max(#S.offsets, 1) * 16)
        title("VERTICALE OFFSET")
        ui.stepper(x + 8, y + 19, 176, "offset", nil, string.format("%+.2f %s", s.offset * factor, unit))
        ui.action(x + 8, y + 45, 86, "saveOffset", "BEWAREN")
        ui.action(x + 98, y + 45, 86, "clearOffsets", "WISSEN")
        ui.message(x + 84, y + 77)
        g.text("BEWAARD", x + 8, y + 77, 5, C.label, true)
        for i, value in ipairs(S.offsets) do
            local ry = y + 82 + (i - 1) * 16
            ui.button(x + 8, ry, 176, 14, ui.id("memo", value), math.abs(value - s.offset) < 0.001 and C.strip or C.button)
            g.text(string.format("%+.2f %s", value * factor, unit), x + 96, ry + 9.8, 5.5, C.white, true, 0.5)
        end
        if #S.offsets == 0 then
            g.text("NOG NIETS BEWAARD", x + 8, y + 91, 5, C.label, false)
        end
    elseif m.popup == "line" then
        ui.window(x, y, 192, 96)
        title("LIJN A-B")
        ui.setting(x, y + 19, "LIJN A-B", "line", ui.onOff("line"))
        g.text("HORIZONTALE OFFSET", x + 8, y + 55, 5.5, C.label, true, 0, 176)
        ui.stepper(x + 8, y + 60, 176, "shift", nil, string.format("%+.2f %s", Earthworks.shift * factor, unit))
        if Earthworks.pointInfo() == nil then
            g.text("ZET EERST A EN B", x + 8, y + 91, 4.8, C.yellow, true, 0, 176)
        end
    elseif m.popup == "work" then
        local b = Earthworks.bench
        ui.window(x, y, 192, 146)
        title("DIEPTE EN HELLING")
        g.text("WERKEN", x + 8, y + 33.5, 6.5, C.white, true, 0, 60)
        ui.stepper(x + 72, y + 19, 112, "bench", "on", b.on and "AAN" or "UIT")
        ui.action(x + 8, y + 45, 86, "benchHeading", "RICHTING HIER")
        ui.action(x + 98, y + 45, 86, "benchHeight", "HOOGTE HIER")
        for i, row in ipairs({ { "main", "VOORUIT" }, { "cross", "OPZIJ" } }) do
            local ry = y + 71 + (i - 1) * 25
            g.text(row[2], x + 8, ry + 14.5, 6, C.white, true, 0, 70)
            ui.stepper(x + 80, ry, 104, "bench", row[1], string.format("%+.1f %%", b[row[1]]))
        end
        g.text("+ = OMHOOG NAAR VOREN OF RECHTS", x + 8, y + 129, 4.5, C.label, false, 0, 176)
        ui.message(x + 8, y + 139)
    elseif m.popup == "autos" then
        local a = s.autos
        ui.window(x, y, 192, 104)
        title("AUTO")
        ui.stepper(x + 8, y + 19, 176, "autos", "mode", EarthworksAutos.MODES[a.mode])
        g.text("BAKHOEK", x + 8, y + 59.5, 6, C.white, true, 0, 68)
        ui.stepper(x + 80, y + 45, 104, "autos", "attack", a.attack ~= nil and string.format("%+d\194\176", a.attack) or "VASTHOUDEN")
        local hint = a.mode == 0 and "ZET EERST EEN WERKWIJZE AAN" or a.depth == "block" and "GEEN ONTWERP OF GEEN GESCHIKTE MACHINE"
            or a.tilt == "block" and "GEEN KANTELSTUK GEVONDEN" or "BEWEEG ALLEEN DE ARM"
        g.text(hint, x + 8, y + 82, 5, C.yellow, true, 0, 176)
        g.text("ZELF STUREN GAAT ALTIJD VOOR", x + 8, y + 94, 4.8, C.label, false, 0, 176)
    elseif m.popup == "dash" then
        ui.window(x, y, 480, 200)
        title("DASHBOARD")
        local bucket, design = s.m ~= nil, s.m ~= nil and s.m.shown or nil
        local source, name = Earthworks.terraFarm, "TERRAFARM"
        if source == nil then
            source, name = Earthworks.earthAssist, "EARTHASSIST"
        end
        local tiles = {
            { "MACHINE INSTELLEN", "point", "focus", { { MACHINES[s.machine] or "RUPSKRAAN" }, { bucket and s.m.name or "- - -" }, { Screen.COUPLER_NAMES[S.rotator] } } },
            { "STATUS", "screen", "system", { { name, source() ~= nil }, { "BAK", bucket }, { "ONTWERP", bucket and s.m.design ~= nil }, { "LIJN A-B", Earthworks.pointInfo() ~= nil } } },
            { "OPDRACHT", "name", "design", { { design ~= nil and tostring(design.name) or "- - -" }, { string.format("OFFSET %+.2f %s", s.offset * factor, unit) },
                { Earthworks.bench.on and "DIEPTE EN HELLING" or "ONTWERP" } } },
            { "KAART", "map", "map", { { string.format("%.0f M\194\178", Earthworks.mapCount * Earthworks.MAP_CELL ^ 2) }, { S.map and "AAN" or "UIT" } } },
        }
        for i, tile in ipairs(tiles) do
            local tx = x + 8 + (i - 1) * 117
            ui.button(tx, y + 20, 113, 140, ui.id("open", tile[2]), C.button)
            g.text(tile[1], tx + 6, y + 32, 6, C.white, true, 0, 100)
            g.icon(ICONS[tile[3]], tx + 56.5, y + 62, 40, C.sand)
            for k, row in ipairs(tile[4]) do
                local ry = y + 98 + (k - 1) * 14
                if row[2] ~= nil then
                    g.box(tx + 11, ry - 2.5, 9, 9, row[2] and C.green or C.orange, 0, SHAPE.disc)
                end
                g.text(row[1], tx + (row[2] ~= nil and 20 or 6), ry, 5.5, C.white, k == 1 and row[2] == nil, 0, row[2] ~= nil and 90 or 104)
            end
        end
        ui.button(x + 360, y + 168, 112, 24, ui.id("open", "dash"), hex("0a7ac4")) -- nog een keer openen sluit hem
        g.text("STARTEN", x + 416, y + 183.5, 7, { 1, 1, 1, 1 }, true, 0.5)
    end
end
