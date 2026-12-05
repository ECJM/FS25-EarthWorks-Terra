-- =====================================================================================================================
-- Earthworks (FS25): machinebesturing voor graafmachines, naar het werkscherm van Trimble Earthworks.
--
-- Op het scherm in de cabine staan het bovenaanzicht, het zijaanzicht en het dwarsprofiel met het ontwerp, de lichtbalk
-- en hoeveel de snijkant links, in het midden en rechts boven (CUT) of onder (FILL) het ontwerp zit.
-- Vanuit de cabine wordt het scherm als lichtgevende laag getekend (scripts/EarthworksScreen.lua), net als bij
-- LoadAssist.
--
-- De mod meet zelf niets in: de snijkant, de ontwerpen en de letters komen uit EarthAssist (FS25_0_EarthAssist). Een bak
-- die EarthAssist herkent, werkt dus meteen. Het ontwerp is het ontwerp onder het midden van de snijkant (liggen er
-- meer, dan het diepste, net als bij het graven).
--
-- Met de menutoets gaat het scherm groot open, met de keuze van de vakken, de aanzichten en de grenzen voor groen.
--
-- Alles gebeurt bij de speler zelf: er gaat niets over het netwerk. De keuzes uit het menu staan in
-- modSettings/FS25_0_Earthworks.xml (voor alle savegames); de offset wordt niet bewaard.
-- De XML-attributen staan in README.md.
-- =====================================================================================================================

Earthworks = {}
Earthworks.MOD_NAME = g_currentModName or "FS25_0_Earthworks"
Earthworks.SPEC_KEY = string.format("spec_%s.earthworks", Earthworks.MOD_NAME)
Earthworks.EARTHASSIST = "FS25_0_EarthAssist"

Earthworks.OFFSET_STEP   = 0.05 -- m per toetsdruk
Earthworks.OFFSET_MAX    = 5    -- m
Earthworks.DESIGN_TIME   = 500  -- ms: zo lang blijft de lijst met ontwerpen van EarthAssist geldig
Earthworks.SCREEN_ASPECT = 571 / 365 -- breedte / hoogte van het werkscherm

Earthworks.designs, Earthworks.designTime = {}, -math.huge

-- XML onder vehicle.earthworks: pad, type, beschrijving, standaardwaarde (dezelfde namen als bij LoadAssist)
Earthworks.XML_PATHS = {
    { "#offScreenNode",         "NODE_INDEX", "Scherm uit" },
    { "#mainScreenNode",        "NODE_INDEX", "Het schermvlak: hier wordt het werkscherm op getekend" },
    { "#machine",               "STRING",     "Soort machine op het scherm: excavator, wheeledExcavator of wheelLoader", "excavator" },
    { ".screen#overlay",        "BOOL",       "Scherm vanuit de cabine als lichtgevende laag tekenen", true },
    { ".screen#aspect",         "FLOAT",      "Breedte / hoogte van het scherm", Earthworks.SCREEN_ASPECT },
    { ".screen#size",           "STRING",     "Precieze maat van het scherm in meter: breedte hoogte" },
    { ".screen#offset",         "STRING",     "Scherm verschuiven in meter: rechts omhoog (en naar de bestuurder)" },
    { ".screen#roll",           "FLOAT",      "Scherm draaien in graden (+ = tegen de klok in)", 0 },
    { ".screen#alignNode",      "NODE_INDEX", "Node op het scherm met Y omhoog langs het scherm en Z loodrecht erop" },
    { ".screen#topLeftNode",    "NODE_INDEX", "Lege node op de hoek linksboven van het beeld" },
    { ".screen#topRightNode",   "NODE_INDEX", "Lege node op de hoek rechtsboven van het beeld" },
    { ".screen#bottomLeftNode", "NODE_INDEX", "Lege node op de hoek linksonder van het beeld" },
    { ".screen#debug",          "BOOL",       "Rand van het schermvlak tonen", false },
}

local function exists(node)
    return node ~= nil and node ~= 0 and entityExists(node)
end

local function setVis(node, visible)
    if exists(node) then
        setVisibility(node, visible == true)
    end
end

-- "1 2 3" -> { 1, 2, 3 } met precies count getallen, anders nil
local function parseNumbers(str, count)
    local list = {}
    for s in string.gmatch(str or "", "%S+") do
        local n = tonumber(s)
        if n == nil then
            return nil
        end
        list[#list + 1] = n
    end
    return #list == count and list or nil
end

function Earthworks.prerequisitesPresent(specializations)
    return SpecializationUtil.hasSpecialization(Motorized, specializations)
       and SpecializationUtil.hasSpecialization(Enterable, specializations)
end

function Earthworks.initSpecialization()
    local schema = Vehicle.xmlSchema
    schema:setXMLSpecializationType("Earthworks")
    for _, p in ipairs(Earthworks.XML_PATHS) do
        schema:register(XMLValueType[p[2]], "vehicle.earthworks" .. p[1], p[3], p[4])
    end
    schema:setXMLSpecializationType()
end

function Earthworks.registerEventListeners(vehicleType)
    for _, name in ipairs({ "onLoad", "onDraw", "onStartMotor", "onStopMotor", "onRegisterActionEvents" }) do
        SpecializationUtil.registerEventListener(vehicleType, name, Earthworks)
    end
end

function Earthworks:onLoad(savegame)
    if self[Earthworks.SPEC_KEY] == nil then
        self[Earthworks.SPEC_KEY] = {}
    end
    self.spec_earthworks = self[Earthworks.SPEC_KEY]
    local spec = self.spec_earthworks
    local xmlFile, base = self.xmlFile, "vehicle.earthworks"
    local function node(path)
        return xmlFile:getValue(base .. path, nil, self.components, self.i3dMappings)
    end
    local function value(path, default)
        return xmlFile:getValue(base .. path, default)
    end
    local function numbers(path, counts, what)
        local str = value(path)
        for _, count in ipairs(counts) do
            local list = parseNumbers(str, count)
            if list ~= nil then
                return list
            end
        end
        if str ~= nil and str ~= "" then
            Logging.xmlWarning(xmlFile, "Earthworks: <screen %s=\"%s\"> wordt niet gebruikt: verwacht %s.", string.sub(path, 9), str, what)
        end
        return nil
    end

    spec.actionEvents = {}
    spec.offset = 0 -- m: zoveel ligt het doel boven (+) of onder (-) het ontwerp
    spec.offScreenNode  = node("#offScreenNode")
    spec.mainScreenNode = node("#mainScreenNode")
    spec.machine = value("#machine", "excavator")
    if EarthworksScreen.MODELS[spec.machine] == nil then
        Logging.xmlWarning(xmlFile, "Earthworks: machine=\"%s\" bestaat niet; het scherm toont een rupskraan. Kies excavator, wheeledExcavator of wheelLoader.", tostring(spec.machine))
        spec.machine = "excavator"
    end
    spec.screen = {
        enabled = value(".screen#overlay", true), debug = value(".screen#debug", false),
        aspect = value(".screen#aspect", Earthworks.SCREEN_ASPECT),
        size = numbers(".screen#size", { 2 }, "twee getallen in meter (breedte hoogte)"),
        offset = numbers(".screen#offset", { 2, 3 }, "twee of drie getallen in meter (rechts omhoog, en naar de bestuurder)"),
        roll = value(".screen#roll", 0), alignNode = node(".screen#alignNode"),
        corners = { node(".screen#topLeftNode"), node(".screen#topRightNode"), node(".screen#bottomLeftNode") },
    }
    Earthworks.setScreenOn(self, false)
end

-- Het scherm staat aan zolang de motor draait. Van buitenaf zie je de 3D-schermen van het voertuig zelf. Uit = weer
-- uitgelogd: na het starten vraagt het scherm eerst de pincode.
function Earthworks.setScreenOn(self, on)
    local spec = self.spec_earthworks
    spec.on = on
    if not on then
        spec.loggedIn = false
    end
    setVis(spec.offScreenNode, not on)
    setVis(spec.mainScreenNode, on)
end

function Earthworks:onStartMotor()
    Earthworks.setScreenOn(self, true)
end

function Earthworks:onStopMotor()
    Earthworks.setScreenOn(self, false)
end

-- =====================================================================================================================
-- TOETSEN: de offset omhoog en omlaag, en het menu
-- =====================================================================================================================
function Earthworks:onRegisterActionEvents(isActiveForInput, isActiveForInputIgnoreSelection)
    if not self.isClient then
        return
    end
    local spec = self.spec_earthworks
    self:clearActionEventsTable(spec.actionEvents)
    if not isActiveForInputIgnoreSelection then
        return
    end
    local actions = { EARTHWORKS_OFFSET_UP = { Earthworks.actionEventOffset, 1 }, EARTHWORKS_OFFSET_DOWN = { Earthworks.actionEventOffset, -1 },
                      EARTHWORKS_MENU = { Earthworks.actionEventMenu } }
    for action, call in pairs(actions) do
        if InputAction[action] ~= nil then
            local _, id = self:addActionEvent(spec.actionEvents, InputAction[action], self, call[1], false, true, false, true, call[2])
            if id ~= nil then
                g_inputBinding:setActionEventTextPriority(id, GS_PRIO_HIGH)
                g_inputBinding:setActionEventTextVisibility(id, true)
            end
        end
    end
end

function Earthworks.actionEventMenu(self)
    EarthworksScreen.toggleMenu(self)
end

function Earthworks.actionEventOffset(self, actionName, inputValue, direction)
    local spec = self.spec_earthworks
    if not spec.loggedIn then
        return -- eerst inloggen
    end
    local steps = math.floor(spec.offset / Earthworks.OFFSET_STEP + 0.5) + (direction or 0) -- hele stappen: geen afrondingsrest
    spec.offset = math.clamp(steps * Earthworks.OFFSET_STEP, -Earthworks.OFFSET_MAX, Earthworks.OFFSET_MAX)
end

-- =====================================================================================================================
-- METEN: de snijkant en de ontwerpen uit EarthAssist. Een fout in EarthAssist houdt Earthworks niet tegen.
-- =====================================================================================================================
-- De mod-omgeving van EarthAssist, of nil als die er niet (meer zo) is
function Earthworks.earthAssist()
    local env = _G[Earthworks.EARTHASSIST]
    if type(env) == "table" and type(env.EarthAssistBucket) == "table" and type(env.EarthAssistDesign) == "table"
        and type(env.EarthAssistBucket.scanVehicle) == "function" and type(env.EarthAssistDesign.forOtherMods) == "function" then
        return env
    end
    return nil
end

-- De ontwerpen (EarthAssistDesign.forOtherMods: name, outline, bottom, heightAt, selected). EarthAssist bouwt die lijst
-- elke keer opnieuw op, dus Earthworks vraagt hem hooguit twee keer per seconde.
function Earthworks.getDesigns(ea)
    local now = g_time or 0
    if now - Earthworks.designTime > Earthworks.DESIGN_TIME or now < Earthworks.designTime then
        local list = {}
        local ok, all = pcall(ea.EarthAssistDesign.forOtherMods)
        if ok and type(all) == "table" then
            for _, d in ipairs(all) do
                if type(d) == "table" and type(d.outline) == "table" and type(d.heightAt) == "function" then
                    list[#list + 1] = d
                end
            end
        end
        Earthworks.designs, Earthworks.designTime = list, now
    end
    return Earthworks.designs
end

-- Het gebied uit het menu: de id van een ontwerp van EarthAssist, of nil = automatisch (het ontwerp onder de bak).
-- Alleen voor deze speler en deze savegame.
Earthworks.pinned = nil

-- Kies een gebied (nil = automatisch). Een vast gebied wordt ook in EarthAssist gekozen, net als bladeren in zijn menu.
function Earthworks.pickDesign(id)
    Earthworks.pinned = id
    local ea = id ~= nil and Earthworks.earthAssist() or nil
    local D = ea ~= nil and ea.EarthAssistDesign or nil
    if D == nil or type(D.list) ~= "table" or type(D.select) ~= "function" or type(D.selected) ~= "number" then
        return
    end
    for i, d in ipairs(D.list) do
        if type(d) == "table" and "EA:" .. tostring(d.id) == id then
            pcall(D.select, i - D.selected)
        end
    end
    Earthworks.designTime = -math.huge -- de lijst opnieuw vragen, met het nieuwe gekozen ontwerp
end

-- De hoogte van een ontwerp op (x, z) in de wereld, of nil buiten het ontwerp
function Earthworks.heightAt(design, x, z)
    local ok, y = pcall(design.heightAt, x, z)
    if ok and type(y) == "number" and y == y then
        return y
    end
    return nil
end

-- Wat het scherm nodig heeft, of nil zonder EarthAssist of zonder herkende bak:
--   edge     de snijkant van EarthAssist (left, center, right = { x, y, z } in de wereld; forward = waar de tanden heen wijzen)
--   name     de naam van de bak
--   designs  alle ontwerpen
--   design   het ontwerp onder het midden van de snijkant (of het gebied uit het menu), of nil
--   shown    het ontwerp waarvan de naam op het scherm staat (design, anders het in EarthAssist gekozen ontwerp)
--   cut      per punt (left, center, right) de hoogte boven het doel in meter (+ = CUT, - = FILL), of nil buiten het ontwerp
-- De naam van de bak zoals in de winkel, zonder merk (EarthAssist geeft merk + naam), of nil
function Earthworks.storeName(veh)
    if type(veh) ~= "table" or veh.configFileName == nil or g_storeManager == nil then
        return nil
    end
    local item = g_storeManager:getItemByXMLFilename(veh.configFileName)
    return item ~= nil and type(item.name) == "string" and item.name ~= "" and item.name or nil
end

-- De naam zonder maat: "Afwerkbak 2000 mm" -> "Afwerkbak", "Slotenbak (1,8m)" -> "Slotenbak"
function Earthworks.plainName(name)
    local plain = name:gsub("%d+[%.,]?%d*%s*[cmCM]?[mM]%f[^%a]", ""):gsub("%(%s*%)", ""):gsub("%s+", " ")
    plain = plain:match("^%s*(.-)%s*$")
    return plain ~= "" and plain or name
end

function Earthworks.measure(self)
    local ea = Earthworks.earthAssist()
    if ea == nil then
        return nil
    end
    local ok, scan = pcall(ea.EarthAssistBucket.scanVehicle, self)
    local edge = (ok and type(scan) == "table") and scan.edge or nil
    if type(edge) ~= "table" or edge.left == nil or edge.right == nil or edge.center == nil or edge.forward == nil then
        return nil
    end
    local bucket = scan.bucket or {}
    local m = { edge = edge, name = Earthworks.plainName(Earthworks.storeName(bucket.veh) or bucket.name or ""), designs = Earthworks.getDesigns(ea), cut = {} }
    local lowest, pinned = nil, nil
    for _, d in ipairs(m.designs) do
        if Earthworks.pinned ~= nil and d.id == Earthworks.pinned then
            pinned = d
        end
        local y = Earthworks.heightAt(d, edge.center[1], edge.center[3])
        if y ~= nil and (lowest == nil or y < lowest) then
            lowest, m.design = y, d
        end
        if d.selected then
            m.shown = d
        end
    end
    m.design = pinned or m.design -- een verwijderd gebied: weer automatisch
    if m.design ~= nil then
        m.shown = m.design
        for _, key in ipairs({ "left", "center", "right" }) do
            local p = edge[key]
            local y = Earthworks.heightAt(m.design, p[1], p[3])
            if y ~= nil then
                m.cut[key] = p[2] - (y + self.spec_earthworks.offset)
            end
        end
    end
    return m
end

-- =====================================================================================================================
-- KAART: waar de snijkant de grond raakte, per vakje de hoogte van de laatste keer. Het scherm kleurt dat tegen het
-- ontwerp (rood te hoog, groen op hoogte, blauw te laag). Bewaard in earthworks.xml in de map van de savegame.
-- =====================================================================================================================
Earthworks.MAP_CELL  = 0.5    -- m: een vakje van de kaart
Earthworks.MAP_MAX   = 200000 -- zoveel vakjes hoogstens (5 ha)
Earthworks.MAP_TOUCH = 0.15   -- m: de snijkant raakt de grond als hij hoogstens zoveel boven het terrein zit
Earthworks.MAP_FILE  = "earthworks.xml"
Earthworks.MAP_ROW   = 1000   -- zoveel vakjes per regel in het bestand
Earthworks.map, Earthworks.mapCount = nil, 0 -- map[ix][iz] = hoogte; nil = nog niet uit de savegame geladen

local function savegameDirectory()
    local info = g_currentMission ~= nil and g_currentMission.missionInfo or nil
    local dir = info ~= nil and info.savegameDirectory or nil
    return (dir ~= nil and dir ~= "") and dir or nil
end

-- De kaart, de eerste keer uit de savegame (een fout bestand: een lege kaart)
function Earthworks.getMap()
    if Earthworks.map == nil then
        Earthworks.map, Earthworks.mapCount = {}, 0
        local dir = savegameDirectory()
        local path = dir ~= nil and (dir .. "/" .. Earthworks.MAP_FILE) or nil
        if path ~= nil and fileExists ~= nil and fileExists(path) and loadXMLFile ~= nil then
            local xmlId = loadXMLFile("earthworksXML", path)
            if xmlId ~= nil and xmlId ~= 0 then
                local ok, err = pcall(function()
                    if getXMLFloat(xmlId, "earthworks.map#cell") ~= Earthworks.MAP_CELL then
                        return
                    end
                    local i = 0
                    while true do
                        local row = getXMLString(xmlId, string.format("earthworks.map.row(%d)", i))
                        if row == nil then
                            break
                        end
                        for ix, iz, y in string.gmatch(row, "(%-?%d+),(%-?%d+),(%-?[%d%.]+);") do
                            Earthworks.setCell(tonumber(ix), tonumber(iz), tonumber(y))
                        end
                        i = i + 1
                    end
                end)
                delete(xmlId)
                if not ok then
                    Logging.warning("Earthworks: %s kon niet gelezen worden: %s", Earthworks.MAP_FILE, tostring(err))
                end
            end
        end
    end
    return Earthworks.map
end

function Earthworks.setCell(ix, iz, y)
    local map = Earthworks.map
    local row = map[ix]
    if row == nil then
        row = {}
        map[ix] = row
    end
    if row[iz] == nil then
        if Earthworks.mapCount >= Earthworks.MAP_MAX then
            return
        end
        Earthworks.mapCount = Earthworks.mapCount + 1
    end
    row[iz] = math.floor(y * 1000 + 0.5) / 1000
end

function Earthworks.clearMap()
    Earthworks.map, Earthworks.mapCount = {}, 0
end

-- Elk beeld: waar de snijkant (van links naar rechts) de grond raakt, komt zijn hoogte in de kaart
function Earthworks.recordPass(edge, terrain)
    Earthworks.getMap()
    local l, r, cell = edge.left, edge.right, Earthworks.MAP_CELL
    local n = math.max(1, math.ceil(math.sqrt((r[1] - l[1]) ^ 2 + (r[3] - l[3]) ^ 2) / (cell * 0.5)))
    for i = 0, n do
        local t = i / n
        local x, y, z = l[1] + (r[1] - l[1]) * t, l[2] + (r[2] - l[2]) * t, l[3] + (r[3] - l[3]) * t
        if y <= terrain(x, z) + Earthworks.MAP_TOUCH then
            Earthworks.setCell(math.floor(x / cell), math.floor(z / cell), y)
        end
    end
end

-- Na het opslaan van het spel. Een kaart die deze keer niet geladen is, blijft zoals hij was.
function Earthworks.saveMap()
    local dir = savegameDirectory()
    if Earthworks.map == nil or dir == nil or createXMLFile == nil then
        return
    end
    local xmlId = createXMLFile("earthworksXML", dir .. "/" .. Earthworks.MAP_FILE, "earthworks")
    if xmlId == nil or xmlId == 0 then
        return
    end
    local ok, err = pcall(function()
        setXMLFloat(xmlId, "earthworks.map#cell", Earthworks.MAP_CELL)
        local parts, rows = {}, 0
        local function flush()
            setXMLString(xmlId, string.format("earthworks.map.row(%d)", rows), table.concat(parts))
            parts, rows = {}, rows + 1
        end
        for ix, row in pairs(Earthworks.map) do
            for iz, y in pairs(row) do
                parts[#parts + 1] = string.format("%d,%d,%.3f;", ix, iz, y)
                if #parts >= Earthworks.MAP_ROW then
                    flush()
                end
            end
        end
        if #parts > 0 then
            flush()
        end
        saveXMLFile(xmlId)
    end)
    delete(xmlId)
    if not ok then
        Logging.warning("Earthworks: %s kon niet bewaard worden: %s", Earthworks.MAP_FILE, tostring(err))
    end
end

-- Achter het opslaan van het spel, één keer; het zoekt de functie pas bij het opslaan op (zoals EarthAssist)
if SavegameController ~= nil and SavegameController.onSaveComplete ~= nil and Utils ~= nil and Utils.appendedFunction ~= nil then
    SavegameController.earthworksOnSave = function(errorCode)
        if Savegame == nil or errorCode == Savegame.ERROR_OK then
            Earthworks.saveMap()
        end
    end
    if SavegameController.earthworksHooked ~= true then
        SavegameController.onSaveComplete = Utils.appendedFunction(SavegameController.onSaveComplete, function(_, errorCode)
            if SavegameController.earthworksOnSave ~= nil then
                pcall(SavegameController.earthworksOnSave, errorCode)
            end
        end)
        SavegameController.earthworksHooked = true
    end
end

-- =====================================================================================================================
-- PUNTEN A EN B: met de bak aangetikt (alleen in het geheugen). Om te meten, om langs de lijn A-B te sturen en om een
-- hellend vlak van A naar B in EarthAssist te maken.
-- =====================================================================================================================
Earthworks.points = {}

-- Afstand over de grond, hoogteverschil (B - A) en helling in procent tussen A en B, of nil
function Earthworks.pointInfo()
    local a, b = Earthworks.points.a, Earthworks.points.b
    if a == nil or b == nil then
        return nil
    end
    local dist = math.sqrt((b[1] - a[1]) ^ 2 + (b[3] - a[3]) ^ 2)
    return dist, b[2] - a[2], dist > 0.01 and (b[2] - a[2]) / dist * 100 or nil
end

-- Hoe ver (x, z) rechts (+) of links (-) van de lijn door A naar B ligt, of nil
function Earthworks.lineOffset(x, z)
    local a, b = Earthworks.points.a, Earthworks.points.b
    local dist = Earthworks.pointInfo()
    if dist == nil or dist < 0.5 then
        return nil
    end
    local dx, dz = (b[1] - a[1]) / dist, (b[3] - a[3]) / dist
    return (x - a[1]) * -dz + (z - a[3]) * dx -- rechts van (dx, dz) is (-dz, dx), zoals op het scherm
end

-- Een vlak in EarthAssist: begint op (x, z), loopt length m in de richting (dx, dz), op hoogte y (wereld) met slope %
-- afschot. Alleen de host, net als in EarthAssist. Het wordt meteen het gebied van het scherm. Geeft een fout terug, of nil.
function Earthworks.makeDesign(x, y, z, dx, dz, length, slope, name)
    local ea = Earthworks.earthAssist()
    local D = ea ~= nil and ea.EarthAssistDesign or nil
    if D == nil or type(D.create) ~= "function" or type(D.setValue) ~= "function" or type(D.toLevel) ~= "function" then
        return "KAN NIET IN DEZE EARTHASSIST"
    end
    if g_currentMission ~= nil and g_currentMission.getIsServer ~= nil and not g_currentMission:getIsServer() then
        return "ALLEEN DE HOST"
    end
    local ok, d = pcall(function()
        local d = D.create("vlak", x, z, math.atan2(dx, dz))
        if d ~= nil then
            D.setValue(d, "length", length)
            D.setValue(d, "slopeL", slope)
            D.setValue(d, "level", D.toLevel(y))
            if type(D.setName) == "function" then
                D.setName(d, name)
            end
        end
        return d
    end)
    if not ok or type(d) ~= "table" then
        return ok and "DE LIJST IS VOL" or "MISLUKT"
    end
    Earthworks.pickDesign("EA:" .. tostring(d.id))
end

-- =====================================================================================================================
-- TEKENEN: vanuit de cabine het lichtgevende scherm (EarthworksScreen)
-- =====================================================================================================================
function Earthworks:onDraw()
    local spec = self.spec_earthworks
    local on = self:getIsMotorStarted()
    if on ~= spec.on then
        Earthworks.setScreenOn(self, on) -- bijvoorbeeld een machine die met draaiende motor geladen is
    end
    if on and self:getIsEntered() and EarthworksScreen ~= nil then
        EarthworksScreen.draw(self)
    end
end
