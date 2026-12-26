-- =====================================================================================================================
-- Earthworks (FS25): machinebesturing voor graafmachines, naar het werkscherm van Trimble Earthworks.
--
-- Op het scherm in de cabine staan het bovenaanzicht, het zijaanzicht en het dwarsprofiel met het ontwerp, de lichtbalk
-- en hoeveel de snijkant links, in het midden en rechts boven (CUT) of onder (FILL) het ontwerp zit.
-- Vanuit de cabine wordt het scherm als lichtgevende laag getekend (scripts/EarthworksScreen.lua), net als bij
-- LoadAssist.
--
-- De mod meet zelf niets in: de snijkant en de ontwerpen komen uit TerraFarm (FS25_0_TerraFarm). De snijkant is de
-- werkrand van de TerraFarm-machine (de graafmachine zelf of de aangekoppelde bak), de ontwerpen zijn de gebieden van
-- TerraFarm (polygonen en paden). Het ontwerp is het gebied onder het midden van de snijkant (liggen er meer, dan het
-- diepste). De letters (Archivo) zitten in de mod zelf.
--
-- Met de menutoets gaat het scherm groot open, met de keuze van de vakken, de aanzichten en de grenzen voor groen.
--
-- Alles gebeurt bij de speler zelf: er gaat niets over het netwerk (behalve wat TerraFarm zelf verstuurt als je een
-- gebied kiest of maakt). De keuzes uit het menu staan in modSettings/FS25_0_EarthWorks_Terra.xml (voor alle
-- savegames); de offset wordt niet bewaard.
-- De XML-attributen staan in README.md.
-- =====================================================================================================================

Earthworks = {}
Earthworks.MOD_NAME = g_currentModName or "FS25_0_EarthWorks_Terra"
Earthworks.SPEC_KEY = string.format("spec_%s.earthworks", Earthworks.MOD_NAME)
Earthworks.TERRAFARM = "FS25_0_TerraFarm"

Earthworks.OFFSET_STEP   = 0.05 -- m per toetsdruk
Earthworks.OFFSET_MAX    = 5    -- m
Earthworks.DESIGN_TIME   = 500  -- ms: zo lang blijft de lijst met gebieden van TerraFarm geldig
Earthworks.PATH_WIDTH    = 10   -- m: zo breed wordt een pad dat het menu in TerraFarm maakt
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
    for _, name in ipairs({ "onLoad", "onDraw", "onStartMotor", "onStopMotor", "onRegisterActionEvents", "onUpdate", "onReadUpdateStream", "onWriteUpdateStream" }) do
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
        EarthworksAutos.reset(spec)
    end
    setVis(spec.offScreenNode, not on)
    setVis(spec.mainScreenNode, on)
end

-- AUTO (EarthworksAutos): na de hydrauliek van het spel, en in multiplayer het vlak van de speler naar de server
function Earthworks:onUpdate(dt)
    EarthworksAutos.update(self, dt)
end

function Earthworks:onReadUpdateStream(streamId, timestamp, connection)
    EarthworksAutos.read(self, streamId, connection)
end

function Earthworks:onWriteUpdateStream(streamId, connection)
    EarthworksAutos.write(self, streamId, connection)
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
    local actions = { EARTHWORKS_TERRA_OFFSET_UP = { Earthworks.actionEventOffset, 1 }, EARTHWORKS_TERRA_OFFSET_DOWN = { Earthworks.actionEventOffset, -1 },
                      EARTHWORKS_TERRA_MENU = { Earthworks.actionEventMenu } }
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
-- METEN: de snijkant en de ontwerpen uit TerraFarm. Een fout in TerraFarm houdt Earthworks niet tegen.
-- =====================================================================================================================
-- De gebiedenlijst van TerraFarm (g_landscapingManager in de mod-omgeving van TerraFarm), of nil als die er niet (meer
-- zo) is
function Earthworks.terraFarm()
    local env = _G[Earthworks.TERRAFARM]
    local mgr = type(env) == "table" and env.g_landscapingManager or nil
    if type(mgr) == "table" and type(mgr.getAreas) == "function" and type(mgr.getAreaByUniqueId) == "function" then
        return mgr
    end
    return nil
end

-- De TerraFarm-machine met een werkrand: de machine zelf of een aangekoppelde bak. Een die aan staat gaat voor.
-- Geeft het voertuig en zijn werkrand (MachineWorkArea), of nil.
function Earthworks.machineOf(self)
    local list = { self }
    if type(self.getChildVehicles) == "function" then
        local ok, children = pcall(self.getChildVehicles, self)
        for _, v in ipairs(ok and type(children) == "table" and children or {}) do
            list[#list + 1] = v
        end
    end
    local first, firstArea = nil, nil
    for _, v in ipairs(list) do
        local spec = type(v) == "table" and v.spec_machine or nil
        local w = type(spec) == "table" and spec.workArea or nil
        if type(w) == "table" and w.rootNode ~= nil and type(w.areaNodes) == "table" and #w.areaNodes > 0 then
            if spec.enabled then
                return v, w
            end
            first, firstArea = first or v, firstArea or w
        end
    end
    return first, firstArea
end

-- De snijkant uit de werkrand: left, center, right = { x, y, z } in de wereld; forward = waar de tanden heen wijzen.
-- Links en rechts zoals de bestuurder ze ziet (van de machine naar de bak kijkend), zoals EarthAssist dat ook doet.
function Earthworks.edgeOf(self, w)
    local nodes = w.areaNodes
    local c = { getWorldTranslation(w.rootNode) }
    local l, r = { getWorldTranslation(nodes[1]) }, { getWorldTranslation(nodes[#nodes]) }
    if #nodes == 1 then -- smaller dan 0,5 m: TerraFarm heeft dan alleen het midden
        local half = (w.width or 0.4) * 0.5
        local dx, dy, dz = localDirectionToWorld(w.rootNode, 1, 0, 0)
        l = { c[1] - dx * half, c[2] - dy * half, c[3] - dz * half }
        r = { c[1] + dx * half, c[2] + dy * half, c[3] + dz * half }
    end
    local root = self.rootVehicle or self
    if root.rootNode ~= nil then
        local mx, _, mz = getWorldTranslation(root.rootNode)
        local ax, az = c[1] - mx, c[3] - mz
        if (r[1] - l[1]) * -az + (r[3] - l[3]) * ax < 0 then -- rechts van de richting (ax, az) is (-az, ax)
            l, r = r, l
        end
    end
    return { left = l, center = c, right = r, forward = { localDirectionToWorld(w.rootNode, 0, 0, 1) } }
end

-- Een gebied van TerraFarm als ontwerp: id, uniqueId, name, outline ({ x, z }), axis en heightAt(x, z) (de hoogte waar
-- TerraFarm naartoe graaft, of nil buiten het gebied). nil als het gebied (nog) niet klaar is.
function Earthworks.design(area)
    if type(area) ~= "table" or type(area.getDeformationParams) ~= "function" or type(area.points) ~= "table" then
        return nil
    end
    local outline, strip = {}, false
    if area.className == "LandscapingAreaPath" then -- een pad: de twee zijlijnen die TerraFarm zelf tekent
        local ok, one, two = pcall(area.buildParallelLines, area)
        if ok and type(one) == "table" and type(two) == "table" then
            strip = #one == #two -- in 3D per stuk een vlak
            for _, p in ipairs(one) do
                outline[#outline + 1] = { x = p[1], z = p[3] }
            end
            for i = #two, 1, -1 do
                outline[#outline + 1] = { x = two[i][1], z = two[i][3] }
            end
        end
    else
        for _, p in ipairs(area.points) do
            outline[#outline + 1] = { x = p[1], z = p[3] }
        end
    end
    if #outline < 3 then
        return nil
    end
    return { id = "TF:" .. tostring(area.uniqueId), uniqueId = area.uniqueId, name = area.name or area.uniqueId, outline = outline, strip = strip,
        axis = area.className == "LandscapingAreaPath" and area.points or nil, -- het hart van een pad, voor de lichtbalk
        heightAt = function(x, z)
            -- shortcut: TerraFarm kiest bij kruisende paden het stuk dichtst bij de bak; hier dat bij het terrein
            local y = (g_terrainNode ~= nil and g_terrainNode ~= 0) and getTerrainHeightAtWorldPos(g_terrainNode, x, 0, z) or 0
            local valid, targetY = area:getDeformationParams(x, y, z)
            return valid and targetY or nil
        end }
end

-- De ontwerpen, op naam gesorteerd (TerraFarm bewaart ze zonder vaste volgorde). Hooguit twee keer per seconde gevraagd.
function Earthworks.getDesigns(mgr)
    local now = g_time or 0
    if now - Earthworks.designTime > Earthworks.DESIGN_TIME or now < Earthworks.designTime then
        local list = {}
        local ok, all = pcall(mgr.getAreas, mgr)
        if ok and type(all) == "table" then
            for _, area in ipairs(all) do
                local ok2, d = pcall(Earthworks.design, area)
                if ok2 and d ~= nil then
                    list[#list + 1] = d
                end
            end
        end
        table.sort(list, function(a, b)
            local na, nb = string.lower(tostring(a.name)), string.lower(tostring(b.name))
            return na ~= nb and na < nb or (na == nb and a.id < b.id)
        end)
        Earthworks.designs, Earthworks.designTime = list, now
    end
    return Earthworks.designs
end

-- Het gebied uit het menu: de id van een gebied van TerraFarm ("TF:" .. uniqueId), of nil = automatisch (het gebied
-- onder de bak). Alleen voor deze speler en deze savegame.
Earthworks.pinned = nil

-- Kies een gebied (nil = automatisch). Een vast gebied wordt ook het werkgebied van de TerraFarm-machine (en aangezet),
-- net als kiezen in het menu van TerraFarm.
function Earthworks.pickDesign(id, vehicle)
    Earthworks.pinned = id
    Earthworks.designTime = -math.huge
    local mgr = id ~= nil and Earthworks.terraFarm() or nil
    local machine = (mgr ~= nil and vehicle ~= nil) and Earthworks.machineOf(vehicle) or nil
    local uniqueId = string.sub(id or "", 4)
    if machine == nil or type(machine.setMachineInputAreaId) ~= "function" or mgr:getAreaByUniqueId(uniqueId) == nil then
        return
    end
    pcall(machine.setMachineInputAreaId, machine, uniqueId)
    if type(machine.setIsMachineInputAreaEnabled) == "function" then
        pcall(machine.setIsMachineInputAreaEnabled, machine, true)
    end
end

-- De hoogte van een ontwerp op (x, z) in de wereld, of nil buiten het ontwerp
function Earthworks.heightAt(design, x, z)
    local ok, y = pcall(design.heightAt, x, z)
    if ok and type(y) == "number" and y == y and math.abs(y) ~= math.huge then
        return y
    end
    return nil
end

-- De naam van de bak zoals in de winkel, of nil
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

-- Wat het scherm nodig heeft, of nil zonder TerraFarm of zonder TerraFarm-machine:
--   edge     de snijkant (left, center, right = { x, y, z } in de wereld; forward = waar de tanden heen wijzen)
--   name     de naam van de bak
--   designs  alle ontwerpen
--   design   het ontwerp onder het midden van de snijkant (of het gebied uit het menu), of nil
--   shown    het ontwerp waarvan de naam op het scherm staat (design, anders het werkgebied van de machine)
--   cut      per punt (left, center, right) de hoogte boven het doel in meter (+ = CUT, - = FILL), of nil buiten het ontwerp
function Earthworks.measure(self)
    local mgr = Earthworks.terraFarm()
    if mgr == nil then
        return nil
    end
    local ok, machine, work = pcall(Earthworks.machineOf, self)
    if not ok or machine == nil then
        return nil
    end
    local ok2, edge = pcall(Earthworks.edgeOf, self, work)
    if not ok2 or type(edge) ~= "table" then
        return nil
    end
    local m = { edge = edge, machine = machine, node = work.rootNode, name = Earthworks.plainName(machine ~= (self.rootVehicle or self) and Earthworks.storeName(machine) or ""), designs = Earthworks.getDesigns(mgr), cut = {} }
    local selected = type(machine.spec_machine) == "table" and machine.spec_machine.inputAreaId or nil
    local lowest, pinned = nil, nil
    for _, d in ipairs(m.designs) do
        if Earthworks.pinned ~= nil and d.id == Earthworks.pinned then
            pinned = d
        end
        local y = Earthworks.heightAt(d, edge.center[1], edge.center[3])
        if y ~= nil and (lowest == nil or y < lowest) then
            lowest, m.design = y, d
        end
        if selected ~= nil and d.uniqueId == selected then
            m.shown = d
        end
    end
    m.design = pinned or m.design -- een verwijderd gebied: weer automatisch
    if Earthworks.bench.on then -- diepte en helling: alleen het eigen vlak telt
        m.design, m.shown = Earthworks.benchDesign(), nil
        m.designs = { m.design }
    end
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
-- ontwerp (rood te hoog, groen op hoogte, blauw te laag). Bewaard in earthworks_terra.xml in de map van de savegame.
-- =====================================================================================================================
Earthworks.MAP_CELL  = 0.5    -- m: een vakje van de kaart
Earthworks.MAP_MAX   = 200000 -- zoveel vakjes hoogstens (5 ha)
Earthworks.MAP_TOUCH = 0.15   -- m: de snijkant raakt de grond als hij hoogstens zoveel boven het terrein zit
Earthworks.MAP_FILE  = "earthworks_terra.xml"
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

-- Achter het opslaan van het spel, één keer; het zoekt de functie pas bij het opslaan op
if SavegameController ~= nil and SavegameController.onSaveComplete ~= nil and Utils ~= nil and Utils.appendedFunction ~= nil then
    SavegameController.earthworksTerraOnSave = function(errorCode)
        if Savegame == nil or errorCode == Savegame.ERROR_OK then
            Earthworks.saveMap()
        end
    end
    if SavegameController.earthworksTerraHooked ~= true then
        SavegameController.onSaveComplete = Utils.appendedFunction(SavegameController.onSaveComplete, function(_, errorCode)
            if SavegameController.earthworksTerraOnSave ~= nil then
                pcall(SavegameController.earthworksTerraOnSave, errorCode)
            end
        end)
        SavegameController.earthworksTerraHooked = true
    end
end

-- =====================================================================================================================
-- PUNTEN A EN B: met de bak aangetikt (alleen in het geheugen). Om te meten, om langs de lijn A-B te sturen en om een
-- hellend pad van A naar B in TerraFarm te maken.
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

-- De lijn A-B waarlangs gestuurd wordt: evenwijdig aan A-B, shift m naar rechts (+) of links (-) (de horizontale
-- offset). Geeft twee punten, of nil als A of B ontbreekt.
Earthworks.shift = 0
function Earthworks.linePoints()
    local a, b = Earthworks.points.a, Earthworks.points.b
    local dist = Earthworks.pointInfo()
    if dist == nil or dist < 0.01 or Earthworks.shift == 0 then
        return a, b
    end
    local ox, oz = -(b[3] - a[3]) / dist * Earthworks.shift, (b[1] - a[1]) / dist * Earthworks.shift
    return { a[1] + ox, a[2], a[3] + oz }, { b[1] + ox, b[2], b[3] + oz }
end

-- Hoe ver (x, z) rechts (+) of links (-) van een lijn ligt, of nil. axis: de punten { x, y, z } van de lijn (het hart van
-- een pad of sloot); zonder axis de lijn A-B. De horizontale offset schuift ook deze lijn op. hx, hz: waar de giek heen
-- wijst; dan is rechts altijd rechts voor de machinist, ook als de lijn naar hem toe loopt.
function Earthworks.lineOffset(x, z, axis, hx, hz)
    if axis == nil then
        axis = (Earthworks.pointInfo() or 0) >= 0.5 and { Earthworks.points.a, Earthworks.points.b } or {}
    end
    local best, off = math.huge, nil
    for i = 1, #axis - 1 do -- het stuk dat het dichtst bij ligt
        local a, b = axis[i], axis[i + 1]
        local dx, dz = b[1] - a[1], b[3] - a[3]
        local len = math.sqrt(dx * dx + dz * dz)
        if len > 0.01 then
            dx, dz = dx / len, dz / len
            local ax, az = x - a[1], z - a[3]
            local along, side = ax * dx + az * dz, az * dx - ax * dz -- rechts van (dx, dz) is (-dz, dx), zoals op het scherm
            local past = math.max(-along, along - len, 0)
            if past * past + side * side < best then
                best = past * past + side * side
                off = (side - Earthworks.shift) * ((hx ~= nil and dx * hx + dz * hz < 0) and -1 or 1)
            end
        end
    end
    return off
end

-- =====================================================================================================================
-- DIEPTE EN HELLING: werken zonder ontwerp. De speler legt met de bak de richting (dx, dz) en de hoogte (x, y, z) vast;
-- main en cross zijn de helling vooruit en opzij in procent (+ = omhoog naar voren of naar rechts). Alleen voor het
-- scherm en alleen in het geheugen.
-- =====================================================================================================================
Earthworks.bench = { on = false, main = 0, cross = 0 }
Earthworks.BENCH_SIZE = 20 -- m: zo ver om het vastgelegde punt tekent het scherm het vlak; rekenen gaat overal

-- Het vlak als ontwerp (zoals getDesigns ze geeft), of nil zolang de richting of de hoogte ontbreekt
function Earthworks.benchDesign()
    local b = Earthworks.bench
    if b.y == nil or b.dx == nil then
        return nil
    end
    local d = { id = "bench", name = "Diepte en helling", outline = {} }
    for i, c in ipairs({ { -1, -1 }, { 1, -1 }, { 1, 1 }, { -1, 1 } }) do
        local along, side = c[1] * Earthworks.BENCH_SIZE, c[2] * Earthworks.BENCH_SIZE
        d.outline[i] = { x = b.x + b.dx * along - b.dz * side, z = b.z + b.dz * along + b.dx * side }
    end
    function d.heightAt(x, z)
        local ax, az = x - b.x, z - b.z
        return b.y + ((ax * b.dx + az * b.dz) * b.main + (az * b.dx - ax * b.dz) * b.cross) / 100
    end
    return d
end

-- Een pad in TerraFarm (PATH_WIDTH breed): begint op (x, y, z), loopt length m in de richting (dx, dz) met slope %
-- afschot. TerraFarm stuurt het zelf naar de anderen. Het wordt meteen het gebied van het scherm en het werkgebied van
-- de machine. Geeft een fout terug, of nil.
function Earthworks.makeDesign(x, y, z, dx, dz, length, slope, name, vehicle)
    local mgr = Earthworks.terraFarm()
    if mgr == nil or type(mgr.createArea) ~= "function" or type(mgr.registerArea) ~= "function" then
        return "KAN NIET IN DEZE TERRAFARM"
    end
    local ok, area = pcall(function()
        local area = mgr:createArea("LandscapingAreaPath")
        if area ~= nil then
            area.points = { { x, y, z }, { x + dx * length, y + slope / 100 * length, z + dz * length } }
            area.width = Earthworks.PATH_WIDTH
            area.name = name
            mgr:registerArea(area)
        end
        return area
    end)
    if not ok or type(area) ~= "table" then
        return ok and "DE LIJST IS VOL" or "MISLUKT"
    end
    Earthworks.pickDesign("TF:" .. tostring(area.uniqueId), vehicle)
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
