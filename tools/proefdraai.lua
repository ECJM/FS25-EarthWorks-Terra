-- Proefdraai van Earthworks buiten het spel: de functies van het spel zijn nagebootst, TerraFarm is een namaak.
-- Schrijft elke getekende overlay naar draws*.txt en een verslag naar report.txt.
-- Niet los te draaien: tools/proefdraai.ps1 voert dit uit en geeft de mappen door (met / aan het eind).
local MOD = assert(EW_MOD, "draai dit met tools/proefdraai.ps1")
local OUT = assert(EW_OUT)

local report = {}
local function log(fmt, ...)
    report[#report + 1] = string.format(fmt, ...)
end

math.clamp = function(v, lo, hi) return math.max(lo, math.min(hi, v)) end -- Luau heeft deze, Lua 5.1 niet

-- het spel -----------------------------------------------------------------------------------------------------------
g_currentModName, g_currentModDirectory = "FS25_0_EarthWorks_Terra", MOD
g_screenWidth, g_screenHeight = 1142, 730
g_time = 1000
Logging = {
    warning = function(fmt, ...) log("WARNING " .. string.format(fmt, ...)) end,
    error = function(fmt, ...) error(string.format(fmt, ...), 0) end, -- een fout bij het tekenen stopt de proefdraai
    info = function(fmt, ...) log("INFO " .. string.format(fmt, ...)) end,
    xmlWarning = function(_, fmt, ...) log("XMLWARNING " .. string.format(fmt, ...)) end,
}
function fileExists(path)
    local f = io.open(path, "rb")
    if f ~= nil then f:close() return true end
    return false
end
local overlays, draws = {}, {}
function createImageOverlay(path) overlays[#overlays + 1] = { file = path, color = { 1, 1, 1, 1 }, rot = 0 } return #overlays end
function delete(id) if overlays[id] ~= nil then overlays[id].deleted = true end end -- ook xml-bestanden en geluiden
-- geluid: telt hoe vaak er gepiept is en onthoudt het laatste bestand; laadt alleen een ogg die er echt is
local beeps, beepVolume, beepFile = 0, nil, nil
AudioGroup = { GUI = 1 }
function createSample() return { sample = true } end
function loadSample(sample, file)
    sample.file = file
    local f = io.open(file, "rb")
    local ok = f ~= nil and f:read(4) == "OggS"
    if f ~= nil then f:close() end
    return ok
end
function setSampleGroup() end
function playSample(sample, loops, volume) beeps, beepVolume, beepFile = beeps + 1, volume, sample.file end
-- xml-bestanden in de map van de savegame, in het geheugen
local xmlFiles = {}
function createXMLFile(_, path) return { path = path, data = {} } end
function loadXMLFile(_, path) return xmlFiles[path] and { path = path, data = xmlFiles[path] } or 0 end
function saveXMLFile(x) xmlFiles[x.path] = x.data end
function setXMLString(x, k, v) x.data[k] = v end
function setXMLFloat(x, k, v) x.data[k] = v end
function getXMLString(x, k) return x.data[k] end
function getXMLFloat(x, k) return x.data[k] end
-- het opslaan van het spel
Savegame = { ERROR_OK = 0 }
Utils = { appendedFunction = function(a, b) return function(...) a(...) b(...) end end }
SavegameController = { onSaveComplete = function() end }
function setOverlayColor(id, r, g, b, a) overlays[id].color = { r, g, b, a } end
function setOverlayUVs(id, ...) overlays[id].uv = { ... } end
function setOverlayRotation(id, rot) overlays[id].rot = rot end
function renderOverlay(id, x, y, w, h)
    local o = overlays[id]
    assert(not o.deleted, "getekend met een verwijderde overlay")
    for _, n in ipairs({ x, y, w, h, o.rot, o.color[1], o.color[2], o.color[3], o.color[4] }) do
        assert(type(n) == "number" and n == n and math.abs(n) < 1e6, "geen geldig getal in renderOverlay")
    end
    draws[#draws + 1] = { file = o.file, color = { unpack(o.color) }, uv = o.uv and { unpack(o.uv) } or nil, rot = o.rot, x = x, y = y, w = w, h = h }
end
-- nodes zijn tabellen met een plek; alles staat recht (geen draaiing)
function entityExists(n) return type(n) == "table" end
function setVisibility(n, v) n.visible = v end
function getParent(n) return n.parent or 0 end
local scanned -- de werkrand van de TerraFarm-bak (hieronder)
function getWorldTranslation(n) local p = n.edge and scanned(n.edge) or n.pos return p[1], p[2], p[3] end
function localToWorld(n, x, y, z) return n.pos[1] + x, n.pos[2] + y, n.pos[3] + z end
function worldToLocal(n, x, y, z) return x - n.pos[1], y - n.pos[2], z - n.pos[3] end
function localDirectionToLocal(a, b, x, y, z) return x, y, z end
function localDirectionToWorld(n, x, y, z)
    if n.edge and z == 1 then return unpack(scanned("forward")) end -- de tanden wijzen langs z van de werkrand
    return x, y, z
end
local screenNode = { pos = { 0.4, 101.6, 1.2 } }
local camera = { pos = { 0.4, 101.6, 2.0 } }
function getCamera() return camera end
local SW, SH = 0.571, 0.365
function getShapeGeometryBoundingSphere(n) return 0, 0, 0, math.sqrt(SW * SW + SH * SH) / 2 end
local perspective = 0
function project(wx, wy, wz)
    local x, y = (wx - screenNode.pos[1]) / SW, (wy - screenNode.pos[2]) / SH
    local q = 1 + perspective * x + perspective * 0.5 * y -- 0 = recht van voren
    return 0.5 + x / q * (perspective > 0 and 0.6 or 1), 0.5 + y / q * (perspective > 0 and 0.6 or 1), q > 0.05 and 0.5 or -1 -- -1 = achter de camera
end
g_gui = { getIsGuiVisible = function() return false end }
g_i18n = { useMiles = false }
g_terrainNode = 1
function getTerrainHeightAtWorldPos(_, x, _, z)
    return 100 - (z > 3 and math.min((z - 3) * 0.45, 1.5) or 0) + 0.06 * math.sin(x * 0.9)
end
local server = true
g_currentMission = { environment = { currentHour = 9, currentMinute = 56 }, missionInfo = { savegameDirectory = "savegame1" },
    getIsServer = function() return server end }
local listeners = {}
function addModEventListener(l) listeners[#listeners + 1] = l end
InputAction = { EARTHWORKS_TERRA_OFFSET_UP = "up", EARTHWORKS_TERRA_OFFSET_DOWN = "down", EARTHWORKS_TERRA_MENU = "menu", MENU_BACK = "back" }
Input = { MOUSE_BUTTON_LEFT = 1, MOUSE_BUTTON_WHEEL_UP = 4, MOUSE_BUTTON_WHEEL_DOWN = 5 }
GS_PRIO_HIGH = 2
local contexts, cursor, menuEvents = { "VEHICLE" }, false, {}
g_inputBinding = {
    setActionEventTextPriority = function() end, setActionEventTextVisibility = function() end,
    setContext = function(_, name) contexts[#contexts + 1] = name end,
    revertContext = function() contexts[#contexts] = nil end,
    getContextName = function() return contexts[#contexts] end,
    registerActionEvent = function(_, action, target, callback) menuEvents[action] = callback return true, action end,
    removeActionEventsByTarget = function() menuEvents = {} end,
    getShowMouseCursor = function() return cursor end, setShowMouseCursor = function(_, v) cursor = v end,
}
local clock = 100
function getTimeSec() return clock end
-- modSettings in het geheugen; vooraf een bestand met deels foute waarden
local store = { ["profiel/modSettings/FS25_0_EarthWorks_Terra.xml"] = {
    ["earthworks.layout"] = "2", ["earthworks.slot1"] = "view3d", ["earthworks.slot2"] = "onzin", ["earthworks.greenAbove"] = "0.034", ["earthworks.greenBelow"] = "-5",
    ["earthworks.view3dYaw"] = "400", ["earthworks.view3dTilt"] = "5", ["earthworks.view3dZoom"] = "x", ["earthworks.planZoom"] = "9",
    ["earthworks.beepVolume"] = "5", ["earthworks.guidePoint"] = "onzin", ["earthworks.beep"] = "true", ["earthworks.overcut"] = "ja",
    ["earthworks.language"] = "fr", ["earthworks.pin"] = "12a4", ["earthworks.brightness"] = "9",
    ["earthworks.outsideCorner"] = "midden", ["earthworks.outsideSize"] = "large" } }
function getUserProfileAppPath() return "profiel/" end
function createFolder() end
local realExists = fileExists
function fileExists(path) return store[path] ~= nil or xmlFiles[path] ~= nil or realExists(path) end
XMLFile = {
    create = function(_, path) local data = {} return { setString = function(_, k, v) data[k] = v end, save = function() store[path] = data end, delete = function() end } end,
    load = function(_, path) local data = store[path] return data and { getString = function(_, k) return data[k] end, delete = function() end } end,
}
Motorized, Enterable = {}, {}
XMLValueType = { NODE_INDEX = "node", BOOL = "bool", FLOAT = "float", STRING = "string" }
local registered = {}
Vehicle = { xmlSchema = {
    setXMLSpecializationType = function() end,
    register = function(_, valueType, path) assert(valueType ~= nil, "onbekend type voor " .. path) registered[path] = true end,
} }
SpecializationUtil = {
    hasSpecialization = function() return true end,
    registerEventListener = function(_, name, class) assert(type(class[name]) == "function", "geen functie " .. name) end,
}

-- TerraFarm (namaak) en de letters van de mod zelf -------------------------------------------------------------------
dofile(MOD .. "scripts/EarthworksFontData.lua")
local function inside(x, z, x0, z0, x1, z1) return x >= x0 and x <= x1 and z >= z0 and z <= z1 end
-- een polygoon zoals TerraFarm hem heeft: points = { x, y, z }, getDeformationParams geeft de hoogte binnen het gebied
local function polygon(uniqueId, name, x0, z0, x1, z1, heightAt)
    return { uniqueId = uniqueId, name = name, className = "LandscapingAreaPolygon",
        points = { { x0, 0, z0 }, { x1, 0, z0 }, { x1, 0, z1 }, { x0, 0, z1 } },
        getDeformationParams = function(_, x, _, z) if inside(x, z, x0, z0, x1, z1) then return true, heightAt(x, z) end return false end }
end
-- een pad van twee punten zoals TerraFarm hem maakt: in de lengte lineair, binnen de halve breedte
local function path(area)
    area.buildParallelLines = function(a)
        local p, q = a.points[1], a.points[2]
        local l = math.sqrt((q[1] - p[1]) ^ 2 + (q[3] - p[3]) ^ 2)
        local nx, nz = -(q[3] - p[3]) / l * a.width / 2, (q[1] - p[1]) / l * a.width / 2
        return { { p[1] + nx, p[2], p[3] + nz }, { q[1] + nx, q[2], q[3] + nz } }, { { p[1] - nx, p[2], p[3] - nz }, { q[1] - nx, q[2], q[3] - nz } }
    end
    area.getDeformationParams = function(a, x, _, z)
        local p, q = a.points[1], a.points[2]
        local dx, dz = q[1] - p[1], q[3] - p[3]
        local t = math.clamp(((x - p[1]) * dx + (z - p[3]) * dz) / (dx * dx + dz * dz), 0, 1)
        local ex, ez = x - (p[1] + dx * t), z - (p[3] + dz * t)
        if ex * ex + ez * ez > (a.width / 2) ^ 2 then return false end
        return true, p[2] + (q[2] - p[2]) * t
    end
    return area
end
local areas = {
    polygon("1", "WBB Alignment", -11, 2.5, 11, 21, function(x) return 99.2 + 0.02 * x end),
    polygon("2", "Bouwput", 14, -6, 30, 9, function() return 98 end),
    { uniqueId = "3", name = "Half", className = "LandscapingAreaPolygon", points = {}, getDeformationParams = function() return false end }, -- nog niet klaar
}
local manager = { full = false,
    getAreas = function(self) local list = {} for _, a in ipairs(areas) do list[#list + 1] = a end return list end,
    getAreaByUniqueId = function(self, id) for _, a in ipairs(areas) do if a.uniqueId == id then return a end end return nil end,
    createArea = function(self, className)
        if self.full then return nil end
        assert(className == "LandscapingAreaPath", "onbekend soort gebied: " .. tostring(className))
        return path({ uniqueId = "new" .. #areas, className = className, points = {}, width = 4 })
    end,
    registerArea = function(self, area) areas[#areas + 1] = area end,
}
_G["FS25_0_TerraFarm"] = { g_landscapingManager = manager }
-- de bak (een aangekoppeld werktuig) met de werkrand van TerraFarm. Waar de snijkant is, zegt tf.scan(): de nodes van de
-- werkrand lezen hun plek daaruit; zonder snijkant (of met een fout) geeft getWorldTranslation een fout, net als een
-- werkrand die er niet (meer) is.
local edge = { center = { 0, 98.65, 6 }, left = { 0.75, 98.67, 6 }, right = { -0.75, 98.63, 6 }, forward = { 0, -0.5, -0.866 }, width = 1.5 }
local scans = 0
local tf = { scan = function() return { bucket = { name = "Bucket02" }, edge = edge } end }
local bucket = { configFileName = "bucket.xml", spec_machine = { enabled = true, inputAreaId = "1", inputAreaEnabled = false,
    workArea = { rootNode = { edge = "center" }, areaNodes = { { edge = "left" }, { edge = "right" } }, width = 1.5 } },
    setMachineInputAreaId = function(self, id) self.spec_machine.inputAreaId = id end,
    setIsMachineInputAreaEnabled = function(self, on) self.spec_machine.inputAreaEnabled = on end }
function scanned(key)
    if key == "center" then scans = scans + 1 end
    local s = tf.scan()
    return assert(s.edge, "geen bak")[key]
end
-- de winkel kent de bak onder de naam die tf.scan() geeft
g_storeManager = { getItemByXMLFilename = function(_, file) return file == "bucket.xml" and { name = tf.scan().bucket.name } or nil end }

-- In het spel is delen door nul een fout, hier niet. Daarom staat er in de scripts van de mod voor elke deler een controle:
-- a / b wordt a / NZ ^ b (^ gaat voor /, en NZ ^ b geeft b).
NZ = setmetatable({}, { __pow = function(_, b) if b == 0 then error("delen door nul", 2) end return b end })
local function loadScript(name)
    local f = assert(io.open(MOD .. "scripts/" .. name, "rb"))
    local code = string.gsub(f:read("*a"), " / ", " / NZ ^ ")
    f:close()
    assert(loadstring(code, "@" .. name))()
end

-- het voertuig -------------------------------------------------------------------------------------------------------
local XML = { ["vehicle.earthworks#mainScreenNode"] = screenNode, ["vehicle.earthworks#offScreenNode"] = { pos = { 0, 0, 0 } } }
local motor = false
local vehicle = {
    rootNode = { pos = { 0, 100, 0 } }, isClient = true, isServer = true, components = {}, i3dMappings = {},
    xmlFile = { getValue = function(_, path, default) local v = XML[path] if v == nil then return default end return v end },
    getIsMotorStarted = function() return motor end, getIsEntered = function() return true end,
    spec_enterable = { activeCamera = { isInside = true } },
    clearActionEventsTable = function() end, getChildVehicles = function(self) return { self, bucket } end,
    addActionEvent = function(_, _, action, _, callback, _, _, _, _, state) assert(type(callback) == "function") return true, action .. tostring(state) end,
}

local function save(name)
    local f = assert(io.open(OUT .. name, "w"))
    for _, d in ipairs(draws) do
        local uv = d.uv and table.concat(d.uv, ",") or ""
        f:write(string.format("%s|%.5f,%.5f,%.5f,%.5f|%.6f,%.6f,%.6f,%.6f|%.6f|%s\n", string.match(d.file, "([^/]+)$"),
            d.color[1], d.color[2], d.color[3], d.color[4], d.x, d.y, d.w, d.h, d.rot, uv))
    end
    f:close()
end

local ok, err = xpcall(function()
    loadScript("Earthworks.lua")
    loadScript("EarthworksScreen.lua")
    loadScript("EarthworksModern.lua")
    loadScript("EarthworksAutos.lua")
    log("scripts geladen (de zelfcontrole van clip en elbow is doorlopen)")
    -- het scherm rekent 15 keer per seconde; de controles willen steeds een vers beeld (behalve 8j, met gameDraw)
    local gameDraw = Earthworks.onDraw
    Earthworks.onDraw = function(v) EarthworksScreen.tape = {} gameDraw(v) end
    local drawMenu = EarthworksScreen.drawMenu
    EarthworksScreen.drawMenu = function() EarthworksScreen.menu.tape = nil drawMenu() end
    -- de bewaarde keuzes: foute waarden vallen terug op de standaard, een grens wordt hele cm tussen 0 en 50
    local S = EarthworksScreen.settings
    assert(S.yaw == 180 and S.tilt == 10 and S.zooms.view3d == 1 and S.zooms.plan == 2, string.format("3D-camera / zoom verkeerd geladen: %s %s %s %s", S.yaw, S.tilt, S.zooms.view3d, S.zooms.plan))
    assert(S.layout == 2 and S.slots[1] == "view3d" and S.slots[2] == "section" and S.above == 0.03 and S.below == 0,
        string.format("instellingen verkeerd geladen: %s %s %s %s %s", S.layout, S.slots[1], S.slots[2], S.above, S.below))
    assert(S.volume == 1 and S.point == "center" and S.beep == true and S.overcut == true and S.map == true and S.line == false,
        string.format("piepjes / meetpunt verkeerd geladen: %s %s %s %s", S.volume, S.point, tostring(S.beep), tostring(S.overcut)))
    assert(S.lang == "en", "een onbekende taal valt niet terug op Engels: " .. tostring(S.lang))
    assert(S.pin == "0000" and S.brightness == 1.5, string.format("pincode / helderheid verkeerd geladen: %s %s", S.pin, S.brightness))
    assert(S.corner == "br" and S.size == "large", string.format("hoek / grootte van buitenaf verkeerd geladen: %s %s", S.corner, S.size))
    local function defaults()
        EarthworksScreen.settings = { layout = 3, slots = { "plan", "section", "profile" }, above = 0.02, below = 0.02, yaw = 0, tilt = 42,
            zooms = { plan = 1, profile = 1, section = 1, view3d = 1, cutfill = 1 }, beep = false, volume = 0.7, point = "center", overcut = true, map = true, line = false, lang = "en",
            pin = "0000", brightness = 1, corner = "br", size = "medium", rotator = "fixed",
            style = "classic", off = {}, offsets = {}, ribbon = { "cutLeft", "cutCenter", "cutRight", "elevation", "offline", "slope", "roll", "bucket" } }
    end
    defaults()
    -- elke tekst met woorden die buiten het Nederlands onvertaald op het scherm komt (aan het eind nagekeken)
    local untranslated, realTr = {}, EarthworksScreen.tr
    EarthworksScreen.tr = function(str)
        local lang = EarthworksScreen.settings.lang
        -- met een getal of eenheid erin is hij al uit vertaalde stukken samengesteld (CUT LEFT [M], LINE 0.50 R)
        if lang ~= "nl" and EarthworksScreen.TEXT[lang][str] == nil and string.find(str, "%a%a%a") and not string.find(str, "[%d%[]") then
            untranslated[str] = true
        end
        return realTr(str)
    end
    log("instellingen geladen en gecontroleerd")
    -- het spel roept elke frame update() en draw() van elke mod-listener aan, zonder voertuig
    for _, l in ipairs(listeners) do
        for _, name in ipairs({ "update", "draw" }) do
            if l[name] ~= nil then l[name](l, 16) end
        end
    end

    assert(Earthworks.prerequisitesPresent({}))
    Earthworks.initSpecialization()
    Earthworks.registerEventListeners({})
    assert(registered["vehicle.earthworks#mainScreenNode"] and registered["vehicle.earthworks.screen#topLeftNode"])
    Earthworks.onLoad(vehicle, nil)
    local spec = vehicle.spec_earthworks
    assert(spec ~= nil and spec.on == false and screenNode.visible == false, "scherm staat niet uit na het laden")
    Earthworks.onRegisterActionEvents(vehicle, true, true)

    -- motor uit: niets tekenen
    Earthworks.onDraw(vehicle)
    assert(#draws == 0, "getekend terwijl de motor uit is")
    motor = true
    Earthworks.onStartMotor(vehicle)
    assert(spec.on and screenNode.visible == true)

    -- na het starten: het inlogscherm; de offset-toetsen doen niets tot je ingelogd bent
    Earthworks.actionEventOffset(vehicle, "x", 1, 1)
    assert(spec.loggedIn ~= true and spec.offset == 0, "de offset werkt zonder in te loggen")
    draws = {}
    Earthworks.onDraw(vehicle)
    assert(#draws > 20 and #draws < 150, "het inlogscherm tekent niet (of het werkscherm erachter): " .. #draws)
    save("draws_inlog.txt")
    spec.loggedIn = true -- het inloggen zelf gaat via het menu (8h)

    -- offset: hele stappen, begrensd
    Earthworks.actionEventOffset(vehicle, "x", 1, 1)
    assert(math.abs(spec.offset - 0.05) < 1e-9, "offset +5 cm klopt niet")
    local m = Earthworks.measure(vehicle)
    assert(math.abs(m.cut.center - (98.65 - 99.2 - 0.05)) < 1e-9, "de offset telt niet mee in de meting")
    for _ = 1, 300 do Earthworks.actionEventOffset(vehicle, "x", 1, 1) end
    assert(spec.offset == Earthworks.OFFSET_MAX, "offset niet begrensd")
    spec.offset = 0.05
    Earthworks.actionEventOffset(vehicle, "x", 1, -1)
    assert(spec.offset == 0, "offset komt niet precies op 0 terug")

    -- meten
    m = Earthworks.measure(vehicle)
    assert(m.design.id == "TF:1" and m.shown.id == "TF:1" and m.name == "Bucket02", "meten: " .. tostring(m.design and m.design.id) .. " " .. tostring(m.name))
    assert(#m.designs == 2, "een half gebied staat in de lijst: " .. #m.designs)
    -- de naam van de bak: de winkelnaam zonder maat; zonder winkel-item, of als de machine zelf de werkrand heeft, geen naam
    local shop = g_storeManager
    g_storeManager = { getItemByXMLFilename = function() return { name = "Afwerkbak 2000 mm" } end }
    assert(Earthworks.measure(vehicle).name == "Afwerkbak", "niet de winkelnaam van de bak")
    g_storeManager = { getItemByXMLFilename = function() return nil end }
    assert(Earthworks.measure(vehicle).name == "", "zonder winkel-item toch een naam")
    g_storeManager = shop
    vehicle.getChildVehicles = function(self) return { self } end
    vehicle.spec_machine = bucket.spec_machine
    assert(Earthworks.measure(vehicle).name == "", "de naam van de machine als bak")
    vehicle.spec_machine, vehicle.getChildVehicles = nil, function(self) return { self, bucket } end
    for raw, want in pairs({ ["Afwerkbak 2000 mm"] = "Afwerkbak", ["Slotenbak (1,8m)"] = "Slotenbak", ["Dieplepel 60cm"] = "Dieplepel",
                             ["AfwerkbakCW30"] = "AfwerkbakCW30", ["Bak 2.5 m breed"] = "Bak breed", ["2000mm"] = "2000mm" }) do
        assert(Earthworks.plainName(raw) == want, "plainName(" .. raw .. ") = " .. Earthworks.plainName(raw))
    end
    assert(math.abs(m.cut.center + 0.55) < 1e-9 and math.abs(m.cut.left - (98.67 - 99.215)) < 1e-9 and math.abs(m.cut.right - (98.63 - 99.185)) < 1e-9, "CUT / FILL klopt niet")
    log("meting: links %.3f  midden %.3f  rechts %.3f m (min = FILL)", m.cut.left, m.cut.center, m.cut.right)

    -- 1. recht van voren: het beeld voor de voorbeeld-afbeelding
    Earthworks.onDraw(vehicle)
    assert(#draws > 300, "te weinig getekend: " .. #draws)
    local kinds = {}
    for _, d in ipairs(draws) do
        local name = string.match(d.file, "([^/]+)$")
        kinds[name] = (kinds[name] or 0) + 1
    end
    for name, count in pairs(kinds) do log("recht van voren: %4d x %s", count, name) end
    assert(kinds["font_bold.png"] and kinds["font_regular.png"] and kinds["shapes.png"] and kinds["pixel.png"], "een soort overlay ontbreekt")
    local icon = false -- het bak-icoon naast de naam: het vierde vakje van shapes.png, geen blokje
    for _, d in ipairs(draws) do
        if d.uv and string.match(d.file, "shapes.png$") and math.abs(math.min(d.uv[1], d.uv[3], d.uv[5], d.uv[7]) - 195 / 256) < 1e-6 then icon = true end
    end
    assert(icon, "het bak-icoon naast de naam ontbreekt")
    for _, o in ipairs(overlays) do assert(o.rot == 0, "draaiing niet teruggezet na het tekenen") end
    save("draws.txt")
    local frontal = #draws

    -- 2. voet in plaats van meter
    draws = {}
    g_i18n.useMiles = true
    Earthworks.onDraw(vehicle)
    g_i18n.useMiles = false
    save("draws_ft.txt")

    -- 3. schuin bekeken (perspectief): tegels en stroken; alleen op fouten
    draws, perspective = {}, 0.7
    Earthworks.onDraw(vehicle)
    log("schuin bekeken: %d overlays (recht van voren %d)", #draws, frontal)
    assert(#draws >= frontal)
    save("draws_persp.txt")

    -- 3b. met de neus op het scherm: een of meer hoeken achter de camera; het beeld blijft staan en dekt het hele glas
    for _, p in ipairs({ 1.4, 2.4, 4 }) do
        draws, perspective = {}, p
        Earthworks.onDraw(vehicle)
        local seen, open = 0, 0
        for i = 0, 39 do
            for j = 0, 24 do
                local px, py = (i + 0.5) / 40, (j + 0.5) / 25
                local X, Y = (px - 0.5) / 0.6, (py - 0.5) / 0.6
                local q = 1 / (1 - p * X - p * 0.5 * Y)
                if q > 0.15 and math.abs(X * q) < 0.49 and math.abs(Y * q) < 0.49 then
                    local hit = false
                    for _, d in ipairs(draws) do
                        if not d.uv and d.color[4] >= 1 then
                            local dx, dy = (px - d.x - d.w / 2) * g_screenWidth, (py - d.y - d.h / 2) * g_screenHeight
                            local c, s = math.cos(d.rot), math.sin(d.rot)
                            if math.abs(dx * c + dy * s) <= d.w * g_screenWidth / 2 and math.abs(dy * c - dx * s) <= d.h * g_screenHeight / 2 then hit = true break end
                        end
                    end
                    seen, open = seen + 1, open + (hit and 0 or 1)
                end
            end
        end
        log("dichtbij (%.1f): %d overlays, %d punten op het glas, %d open", p, #draws, seen, open)
        assert(seen > 100 and open == 0, "het scherm valt van dichtbij (deels) weg")
        save(string.format("draws_dichtbij_%d.txt", p * 10))
    end
    perspective = 0

    -- 4. CUT: de snijkant boven het doel, en precies op hoogte
    draws = {}
    edge.center[2], edge.left[2], edge.right[2] = 99.5, 99.52, 99.48
    Earthworks.onDraw(vehicle)
    assert(Earthworks.measure(vehicle).cut.center > 0)
    edge.center[2] = 99.21
    Earthworks.onDraw(vehicle)

    -- 5. buiten elk ontwerp: de naam van het gekozen ontwerp, geen waarden
    edge.center, edge.left, edge.right = { 0, 100.5, -8 }, { -0.75, 100.5, -8 }, { 0.75, 100.5, -8 }
    m = Earthworks.measure(vehicle)
    assert(m.design == nil and m.shown.id == "TF:1" and m.cut.center == nil)
    Earthworks.onDraw(vehicle)

    -- 6. de bak recht boven de machine, snijkant rechtop, debug-rand
    edge.center, edge.left, edge.right = { 0, 103, 0.1 }, { 0, 103.7, 0.1 }, { 0, 102.3, 0.1 }
    spec.screen.debug = true
    Earthworks.onDraw(vehicle)

    -- 7. geen TerraFarm-machine, een werkrand zonder plek, en een fout
    vehicle.getChildVehicles = function(self) return { self } end
    assert(Earthworks.measure(vehicle) == nil, "meten zonder TerraFarm-machine")
    Earthworks.onDraw(vehicle)
    vehicle.getChildVehicles = function(self) return { self, bucket } end
    tf.scan = function() return { reason = "Geen herkende bak aan deze machine." } end
    assert(Earthworks.measure(vehicle) == nil)
    Earthworks.onDraw(vehicle)
    tf.scan = function() error("stuk") end
    assert(Earthworks.measure(vehicle) == nil)
    Earthworks.onDraw(vehicle)

    -- 8. hoek-nodes in plaats van de vorm
    spec.screen.corners = { { pos = { 0.4 - SW / 2, 101.6 + SH / 2, 1.2 } }, { pos = { 0.4 + SW / 2, 101.6 + SH / 2, 1.2 } }, { pos = { 0.4 - SW / 2, 101.6 - SH / 2, 1.2 } } }
    spec.screen.frameDone = false
    draws = {}
    Earthworks.onDraw(vehicle)
    assert(#draws > 100 and math.abs(spec.screen.frame.meshW - SW) < 1e-9 and math.abs(spec.screen.frame.meshH - SH) < 1e-9, "hoek-nodes geven een ander vlak")

    -- 8b/8c. glas met een andere verhouding. Het nagebootste beeld toont dan precies het glas (SH = de hoogte van het glas).
    local yellow = (0xf5 / 255) ^ 2.2
    local function glassCase(ratio)
        SH = SW / ratio
        g_screenHeight = math.floor(1142 / ratio + 0.5) -- zoals proefdraai.ps1 dit beeld tekent
        spec.screen.corners = { { pos = { 0.4 - SW / 2, 101.6 + SH / 2, 1.2 } }, { pos = { 0.4 + SW / 2, 101.6 + SH / 2, 1.2 } }, { pos = { 0.4 - SW / 2, 101.6 - SH / 2, 1.2 } } }
        spec.screen.frameDone = false
        draws = {}
        Earthworks.onDraw(vehicle)
        local r = { glass = false }
        for _, d in ipairs(draws) do
            r.glass = r.glass or (d.color[1] == 0 and d.color[2] == 0 and d.color[3] == 0 and math.abs(d.w - 1) < 0.002 and math.abs(d.h - 1) < 0.002)
            if math.abs(d.color[1] - yellow) < 1e-6 and (r.bar == nil or d.w > r.bar.w) then
                r.bar = d -- de titelbalk: het breedste gele vlak
            end
            if math.abs(d.w - 1) < 0.002 and d.color[1] > 0 and (r.panel == nil or d.h > r.panel.h) then
                r.panel = d -- het grijze vlak achter alles: zo breed als het glas, maar het hoogst
            end
        end
        assert(r.glass and r.bar ~= nil, "geen zwart glas of geen titelbalk")
        assert(math.abs(r.bar.w - 1) < 0.002 and math.abs(r.bar.h - 31 / 365) < 0.002, "de titelbalk loopt niet van rand tot rand")
        return r
    end
    -- 8b. de Volvo (1,2): het oude beeld over de volle breedte, in het midden met zwart erboven en eronder.
    -- Met een bak boven het doel (CUT), zodat de rode pijlen in het plaatje staan.
    tf.scan = function()
        return { bucket = { name = "Afwerkbak 2000 mm" }, edge = { center = { 0, 99.5, 6 }, left = { 0.75, 99.52, 6 }, right = { -0.75, 99.48, 6 }, forward = { 0, -0.5, -0.866 }, width = 1.5 } }
    end
    local r = glassCase(1.2)
    assert(math.abs(r.bar.y + r.bar.h - (1 - 16 / 365)) < 0.002 and math.abs(r.panel.y) < 0.002, "het beeld vult het glas niet")
    log("glas 1,2: het beeld vult het hele glas")
    -- de lichtbalk bij 0,30 m te hoog: 6 rode blokjes, naar buiten (hoger op het beeld) steeds donkerder
    local reds = {}
    for _, d in ipairs(draws) do
        if math.abs(d.w - 21 / 571) < 0.001 and d.color[1] > 4 * (d.color[2] + d.color[3]) then reds[#reds + 1] = d end
    end
    table.sort(reds, function(a, b) return a.y < b.y end)
    assert(#reds == 6, "rode blokjes: " .. #reds)
    for i = 2, #reds do assert(reds[i].color[1] < reds[i - 1].color[1], "de rode blokjes worden naar buiten niet donkerder") end
    save("draws_glas.txt")
    -- 8c. heel breed glas (3:1): ook over het hele glas
    glassCase(3)
    log("glas 3:1: het beeld vult het hele glas")
    SH, g_screenHeight = 0.365, 730
    spec.screen.corners = { { pos = { 0.4 - SW / 2, 101.6 + SH / 2, 1.2 } }, { pos = { 0.4 + SW / 2, 101.6 + SH / 2, 1.2 } }, { pos = { 0.4 - SW / 2, 101.6 - SH / 2, 1.2 } } }

    -- 8d. de snijkant op hoogte (0,30 lager dan bij 8b): de streepjes onderaan groen, geen rode of blauwe driehoek
    tf.scan = function()
        return { bucket = { name = "Afwerkbak" }, edge = { center = { 0, 99.2, 6 }, left = { 0.75, 99.22, 6 }, right = { -0.75, 99.18, 6 }, forward = { 0, -0.5, -0.866 }, width = 1.5 } }
    end
    spec.screen.frameDone = false
    draws = {}
    Earthworks.onDraw(vehicle)
    local green, red, blue = (0x3c / 255) ^ 2.2, (0xe2 / 255) ^ 2.2, (0x2f / 255) ^ 2.2
    local lines, arrows = 0, 0
    for _, d in ipairs(draws) do
        lines = lines + ((math.abs(d.color[1] - green) < 1e-6 and math.abs(d.w - 22 / 571) < 0.001) and 1 or 0)
        arrows = arrows + (((math.abs(d.color[1] - red) < 1e-6 or math.abs(d.color[1] - blue) < 1e-6) and math.abs(d.w - 18 / 571) < 0.001) and 1 or 0)
    end
    assert(lines == 3 and arrows == 0, string.format("op hoogte: %d groene streepjes, %d gekleurde driehoeken", lines, arrows))
    local pointers = 0
    for _, d in ipairs(draws) do
        pointers = pointers + ((math.abs(d.color[1] - green) < 1e-6 and math.abs(d.w - 21 / 571) < 0.001) and 1 or 0)
    end
    assert(pointers == 2, "op hoogte: " .. pointers .. " groene pijlen in de lichtbalk")
    log("op hoogte: drie groene streepjes")
    save("draws_hoogte.txt")

    -- 8e. long reach: de bak op 14 m. De aanzichten reiken dan verder, zodat de bak in het zijaanzicht staat.
    tf.scan = function()
        return { bucket = { name = "Afwerkbak" }, edge = { center = { 0, 97, 14 }, left = { 0.75, 97, 14 }, right = { -0.75, 97, 14 }, forward = { 0, -0.5, -0.866 }, width = 1.5 } }
    end
    draws = {}
    Earthworks.onDraw(vehicle)
    local edge, dot = (0xb0 / 255) ^ 2.2, 0
    for _, d in ipairs(draws) do
        dot = dot + ((math.abs(d.color[1] - edge) < 1e-6 and math.abs(d.w - 4 / 571) < 0.001) and 1 or 0)
    end
    assert(dot == 1 and spec.reach > 14 and spec.reach < 17, "de bak op 14 m valt buiten het zijaanzicht")
    log("long reach: aanzichten tot %.1f m, de bak in beeld", spec.reach)
    save("draws_lang.txt")
    -- de arm ingetrokken (bak op 5 m): hij houdt zijn lengte en knikt, in plaats van te krimpen
    local long = spec.arm.length
    assert(long > 13, "de arm groeit niet mee met de long reach: " .. long)
    tf.scan = function()
        return { bucket = { name = "Afwerkbak" }, edge = { center = { 0, 99, 5 }, left = { 0.75, 99, 5 }, right = { -0.75, 99, 5 }, forward = { 0, -0.5, -0.866 }, width = 1.5 } }
    end
    draws = {}
    Earthworks.onDraw(vehicle)
    assert(spec.arm.length == long, "de arm krimpt bij intrekken: " .. spec.arm.length .. " na " .. long)
    save("draws_lang_in.txt")
    log("long reach ingetrokken: de arm blijft %.1f m", long)
    spec.reach, spec.arm = nil, nil

    -- 8f. de grenzen voor groen: boven 5 cm, onder 10 cm
    local Scr = EarthworksScreen
    Scr.settings.above, Scr.settings.below = 0.05, 0.10
    assert(Scr.offGrade(0.04) == 0 and math.abs(Scr.offGrade(0.07) - 0.02) < 1e-9 and Scr.offGrade(-0.08) == 0
        and math.abs(Scr.offGrade(-0.15) - 0.05) < 1e-9 and Scr.offGrade(nil) == nil, "offGrade klopt niet")
    defaults()

    -- 8g. elke indeling met elk aanzicht in elk vak, ook 3D; een bak boven het doel op 6 m
    tf.scan = function()
        return { bucket = { name = "Afwerkbak" }, edge = { center = { 0, 99.5, 6 }, left = { 0.75, 99.52, 6 }, right = { -0.75, 99.48, 6 }, forward = { 0, -0.5, -0.866 }, width = 1.5 } }
    end
    -- elke soort machine: een model met nette normalen, en getekend in het zij- en 3D-aanzicht
    assert(vehicle.spec_earthworks.machine == "excavator", "zonder machine= geen rupskraan: " .. tostring(vehicle.spec_earthworks.machine))
    for _, machine in ipairs({ "excavator", "wheeledExcavator", "wheelLoader" }) do
        vehicle.spec_earthworks.machine = machine
        local st = Scr.getState(vehicle)
        local faces = Scr.machineFaces(st)
        assert(#faces > 300 and Scr.machineFaces(st) == faces, machine .. ": " .. #faces .. " vlakken")
        for i, f in ipairs(faces) do
            local len = math.sqrt(f.n[1] ^ 2 + f.n[2] ^ 2 + f.n[3] ^ 2)
            assert(math.abs(len - 1) < 1e-6, machine .. ": normaal " .. i .. " heeft lengte " .. len)
        end
        -- het hoogste vlakke vlak is altijd de bovenkant van een deel, dus wijst omhoog
        local top = nil
        for _, f in ipairs(faces) do if math.abs(f.n[2]) > 0.99 and (top == nil or f.c[2] > top.c[2]) then top = f end end
        assert(top.n[2] > 0.99, machine .. ": het hoogste vlakke vlak wijst niet omhoog")
        -- rondom de machine: een ruit komt altijd na de wand van de cabine waar hij op zit (anders flikkert hij)
        local parts, cab, seen = Scr.MODELS[machine].parts, nil, 0
        for i = #parts, 1, -1 do if parts[i][5] == "glass" then cab = i - 1 end end
        for yaw = 0, 350, 10 do
            local hx, hz = math.cos(math.rad(yaw)), math.sin(math.rad(yaw))
            local ex, ey, ez = st.mx - hx * 13, st.ground + 8, st.mz - hz * 13
            local walls = {}
            for _, item in ipairs(Scr.paintOrder(st, function(p)
                local x, y, z = p[1] - ex, p[2] - ey, p[3] - ez
                local d = x * hx * 0.9 - y * 0.436 + z * hz * 0.9
                return (z * hx - x * hz) / d, -(x * hx * 0.436 + y * 0.9 + z * hz * 0.436) / d, d
            end, function(p) return ex - p[1], ey - p[2], ez - p[3] end)) do
                local f = item.f
                if f.solid.i == cab then
                    walls[#walls + 1] = f
                elseif f.solid.i <= #parts and parts[f.solid.i][5] == "glass" then
                    for _, w in ipairs(st.faces) do
                        local off = w.n[1] * (f.c[1] - w.c[1]) + w.n[2] * (f.c[2] - w.c[2]) + w.n[3] * (f.c[3] - w.c[3]) -- de buitenkant van een ruit ligt 3 cm voor de wand
                        if w.solid.i == cab and w.front and off > 0 and w.n[1] * f.n[1] + w.n[2] * f.n[2] + w.n[3] * f.n[3] > 0.999 then
                            local drawn = false
                            for _, q in ipairs(walls) do drawn = drawn or q == w end
                            assert(drawn, string.format("%s, %d graden: een ruit wordt achter de cabinewand getekend", machine, yaw))
                            seen = seen + 1
                        end
                    end
                end
            end
        end
        assert(seen > 50, machine .. ": te weinig ruiten gezien: " .. seen)
        log("%s: %d vlakken", machine, #faces)
    end
    -- het draaikantelstuk: zonder draai of kanteling dezelfde bak als in het vlak van de giek; gekanteld en gedraaid
    -- liggen de hoeken van de bak precies op links en rechts van de snijkant (uit: niet)
    vehicle.spec_earthworks.machine = "excavator"
    local function facesWith(e, rotator)
        tf.scan = function() return { bucket = { name = "Afwerkbak" }, edge = e } end
        Scr.settings.rotator = rotator
        return Scr.machineFaces(Scr.getState(vehicle))
    end
    local level = { center = { 0, 99.5, 6 }, left = { 0.75, 99.5, 6 }, right = { -0.75, 99.5, 6 }, forward = { 0, -0.5, -0.866 }, width = 1.5 }
    local off, on = facesWith(level, "fixed"), facesWith(level, "rotator")
    -- aan: het draaikantelstuk (veel delen) voor de bak, de bak zelf (2 kanten, 7 zijden) als laatste en gelijk
    assert(#on > #off + 500,string.format("het draaikantelstuk: %d vlakken, zonder %d", #on, #off))
    log("draaikantelstuk: %d vlakken extra", #on - #off)
    local tiltOn = facesWith(level, "tilt")
    assert(#tiltOn > #off + 350 and #tiltOn < #on, string.format("het kantelstuk: %d vlakken, zonder %d", #tiltOn, #off))
    log("kantelstuk: %d vlakken extra", #tiltOn - #off)
    for _, with in ipairs({ on, tiltOn }) do
        for i = 0, 8 do
            local a, b = off[#off - i], with[#with - i]
            for k = 1, #a.pts do
                for c = 1, 3 do
                    assert(math.abs(a.pts[k][c] - b.pts[k][c]) < 1e-9, "een rechte bak met (draai)kantelstuk wijkt af bij vlak " .. i)
                end
            end
            assert(math.abs(a.n[1] - b.n[1]) + math.abs(a.n[2] - b.n[2]) + math.abs(a.n[3] - b.n[3]) < 1e-9, "normaal " .. i)
        end
        assert(with[#with - 9].color ~= with[#with].color, "het (draai)kantelstuk heeft dezelfde kleur als de bak")
    end
    vehicle.spec_earthworks.machine = "wheelLoader" -- een lader heeft geen (draai)kantelstuk
    local loader = #facesWith(level, "fixed")
    assert(#facesWith(level, "rotator") == loader and #facesWith(level, "tilt") == loader, "een (draai)kantelstuk aan de wiellader")
    vehicle.spec_earthworks.machine = "excavator"
    -- 30 graden gekanteld (links hoger) en 25 graden gedraaid
    local ca, sa = math.cos(math.rad(25)), math.sin(math.rad(25))
    local hx, hy = 0.75 * math.cos(math.rad(30)), 0.75 * math.sin(math.rad(30))
    local tl, tr = { hx * ca, 99.5 + hy, 6 - hx * sa }, { -hx * ca, 99.5 - hy, 6 + hx * sa }
    local f = { -0.866 * sa, -0.5, -0.866 * ca } -- de tanden, mee gedraaid; hieronder haaks op de gekantelde snijkant
    local r = { (tr[1] - tl[1]) / 1.5, (tr[2] - tl[2]) / 1.5, (tr[3] - tl[3]) / 1.5 }
    local d = f[1] * r[1] + f[2] * r[2] + f[3] * r[3]
    f = { f[1] - r[1] * d, f[2] - r[2] * d, f[3] - r[3] * d }
    local tilted = { center = { 0, 99.5, 6 }, left = tl, right = tr, forward = f, width = 1.5 }
    -- de bak (de laatste 9 vlakken): volgt hij de snijkant van l naar r, en hangt hij aan de steel (zijn kantelas ligt
    -- in het vlak van de giek, waar de arm hem pakt)?
    local function follows(faces, kind, l, r)
        local c0, c1 = faces[#faces - 8].pts, faces[#faces - 7].pts -- de linker- en rechterkant van de bak
        local M = Scr.MODELS.excavator
        local B = M.bucket
        local du2, dv2, du4, dv4 = B[3] - B[1], B[4] - B[2], B[7] - B[1], B[8] - B[2]
        local det = du2 * dv4 - dv2 * du4
        local k, q = M.pin[1] + Scr.COUPLER_HEIGHT[kind] - 0.25, M.pin[2]
        local K, edge, want, dot, el, wl = {}, {}, {}, 0, 0, 0
        for i = 1, 3 do
            local m1, m2, m4 = (c0[1][i] + c1[1][i]) / 2, (c0[2][i] + c1[2][i]) / 2, (c0[4][i] + c1[4][i]) / 2
            local a, u = ((m2 - m1) * dv4 - (m4 - m1) * dv2) / det, (du2 * (m4 - m1) - du4 * (m2 - m1)) / det
            K[i] = m1 + a * (k - B[1]) + u * (q - B[2])
            edge[i], want[i] = c1[1][i] - c0[1][i], r[i] - l[i]
            dot, el, wl = dot + edge[i] * want[i], el + edge[i] ^ 2, wl + want[i] ^ 2
        end
        local st = Scr.getState(vehicle)
        local side = -(K[1] - st.mx) * st.dz + (K[3] - st.mz) * st.dx
        return dot / math.sqrt(el * wl) > 1 - 1e-9, math.abs(side) < 1e-9
    end
    local along, hangs = follows(facesWith(tilted, "rotator"), "rotator", tl, tr)
    assert(along and hangs, "de bak aan het draaikantelstuk volgt de snijkant niet of hangt los")
    assert(not follows(facesWith(tilted, "fixed"), "fixed", tl, tr), "de bak kantelt mee terwijl er een vaste bak aan zit")
    assert(not follows(facesWith(tilted, "tilt"), "tilt", tl, tr), "de bak draait mee aan een kantelstuk")
    -- een kantelstuk: 30 graden om de kantelas (haaks op de steel in het vlak van de giek): de bak volgt
    Scr.settings.rotator = "rotator"
    local P = Scr.rotatorFrame(level) -- recht: gelijk aan het vlak van de giek
    local T, R = P.u, P.r
    local TxR = { T[2] * R[3] - T[3] * R[2], T[3] * R[1] - T[1] * R[3], T[1] * R[2] - T[2] * R[1] }
    local R2 = {}
    for i = 1, 3 do R2[i] = R[i] * math.cos(math.rad(30)) + TxR[i] * math.sin(math.rad(30)) end
    local tl2, tr2 = {}, {}
    for i = 1, 3 do tl2[i], tr2[i] = level.center[i] - R2[i] * 0.75, level.center[i] + R2[i] * 0.75 end
    local tiltedOnly = { center = level.center, left = tl2, right = tr2, forward = level.forward, width = 1.5 }
    along, hangs = follows(facesWith(tiltedOnly, "tilt"), "tilt", tl2, tr2)
    assert(along and hangs, "de bak aan het kantelstuk volgt de snijkant niet of hangt los")
    for _, kind in ipairs({ "rotator", "tilt" }) do
        for _, f in ipairs(facesWith(kind == "tilt" and tiltedOnly or tilted, kind)) do
            assert(math.abs(math.sqrt(f.n[1] ^ 2 + f.n[2] ^ 2 + f.n[3] ^ 2) - 1) < 1e-6, "gekantelde bak: een normaal zonder lengte 1")
        end
    end
    facesWith(tiltedOnly, "tilt") -- het kantelstuk schuin van voren
    Scr.settings.layout, Scr.settings.slots, Scr.settings.yaw, Scr.settings.tilt, Scr.settings.zooms.view3d = 1, { "view3d" }, 230, 15, 0.45
    draws = {}
    Earthworks.onDraw(vehicle)
    save("draws_kantel.txt")
    facesWith(tilted, "rotator")
    Scr.settings.layout, Scr.settings.slots, Scr.settings.yaw, Scr.settings.tilt, Scr.settings.zooms.view3d = 1, { "view3d" }, 100, 20, 0.45
    draws = {}
    Earthworks.onDraw(vehicle)
    save("draws_draaikantel.txt")
    log("(draai)kantelstuk: rechte bak gelijk, gekantelde bak volgt de snijkant")
    defaults()
    -- de wiellader met een laadbak voor zich, de tanden vooruit, en een knik naar rechts
    local scan = tf.scan
    tf.scan = function()
        return { bucket = { name = "Laadbak" }, edge = { center = { 1.6, 99.1, 6.2 }, left = { 0.3, 99.1, 6.5 }, right = { 2.9, 99.1, 5.9 }, forward = { 0.25, 0, 0.97 }, width = 2.7 } }
    end
    Scr.settings.layout, Scr.settings.slots = 2, { "view3d", "profile", "section" }
    draws = {}
    Earthworks.onDraw(vehicle)
    save("draws_lader.txt")
    -- zonder bak: de arm blijft, tot het koppelpunt voor een bak (niet dat van een aanhanger), en er hangt niets aan
    -- (de hefarmen van de lader liggen 0,55 m naast het midden)
    tf.scan = function() return {} end
    AttacherJoints = { JOINTTYPE_WHEELLOADER = 7 }
    local hitch = { jointType = 1, jointTransform = { pos = { 0, 100.5, -3 } } }
    for _, machine in ipairs({ "wheelLoader", "wheeledExcavator", "excavator" }) do
        vehicle.spec_earthworks.machine = machine
        vehicle.spec_attacherJoints = { attacherJoints = { hitch } }
        local bare = #Scr.machineFaces(Scr.getState(vehicle)) -- zonder koppelpunt voor een bak: geen arm, geen fout
        local point = { 3, 100.4, 4 }
        vehicle.spec_attacherJoints.attacherJoints[2] = { jointType = 7, jointTransform = { pos = point } }
        for _, kind in ipairs(Scr.COUPLERS) do
            Scr.settings.rotator = kind
            local st = Scr.getState(vehicle)
            local faces, near = Scr.machineFaces(st), math.huge
            assert(st.m == nil and math.abs(st.dx - 0.6) < 1e-9 and math.abs(st.tip - 5) < 1e-9, machine .. ": de giek wijst zonder bak niet naar het koppelpunt")
            for i = bare + 1, #faces do
                local f = faces[i]
                assert(math.abs(math.sqrt(f.n[1] ^ 2 + f.n[2] ^ 2 + f.n[3] ^ 2) - 1) < 1e-6, machine .. ": zonder bak een normaal zonder lengte 1")
                near = math.min(near, math.sqrt((f.c[1] - point[1]) ^ 2 + (f.c[2] - point[2]) ^ 2 + (f.c[3] - point[3]) ^ 2))
            end
            assert(#faces > bare + 50 and near < 0.6, string.format("%s zonder bak: %d vlakken arm, %.2f m van het koppelpunt", machine, #faces - bare, near))
        end
        Scr.settings.rotator = "fixed"
        draws = {}
        Earthworks.onDraw(vehicle)
        save("draws_zonder_bak_" .. machine .. ".txt")
    end
    vehicle.spec_attacherJoints = nil
    log("zonder bak: giek en steel (of hefarmen) tot het koppelpunt")
    tf.scan = scan
    vehicle.spec_earthworks.machine = "wheeledExcavator"
    draws = {}
    Earthworks.onDraw(vehicle)
    save("draws_banden.txt")
    vehicle.spec_earthworks.machine = "excavator"
    for layout = 1, 3 do
        for _, key in ipairs(Scr.VIEW_ORDER) do
            Scr.settings.layout, Scr.settings.slots = layout, { key, key, key }
            draws = {}
            Earthworks.onDraw(vehicle)
            assert(#draws > (key == "cutfill" and 100 or 150), string.format("indeling %d met %s: %d overlays", layout, key, #draws))
        end
    end
    Scr.settings.layout, Scr.settings.slots = 1, { "view3d", "section", "profile" }
    draws = {}
    Earthworks.onDraw(vehicle)
    save("draws_3d.txt")
    Scr.settings.layout, Scr.settings.slots = 2, { "view3d", "profile", "section" }
    draws = {}
    Earthworks.onDraw(vehicle)
    save("draws_2vakken.txt")
    Scr.settings.layout, Scr.settings.slots, Scr.settings.yaw, Scr.settings.tilt = 1, { "view3d" }, 130, 30
    draws = {}
    Earthworks.onDraw(vehicle)
    assert(#draws > 150, "3D van voren-rechts: " .. #draws)
    save("draws_3d_rond.txt")
    log("indelingen 1, 2 en 3 met alle aanzichten getekend")
    defaults()

    -- 8i. meetpunt, te diep, piepjes en de kaart
    local cut = { left = 0.10, center = 0.01, right = -0.04 }
    assert(Scr.guide(cut, "left") == 0.10 and Scr.guide(cut, "center") == 0.01 and Scr.guide(cut, "two") == -0.04
        and Scr.guide({ left = 0.2 }, "two") == 0.2, "het meetpunt klopt niet")
    assert(Scr.isOvercut(cut) and not Scr.isOvercut({ left = 0.1, center = -0.02, right = 0 }), "te diep klopt niet (grens onder 2 cm)")
    local function interval(guide, overcut) return Scr.beepInterval({ m = {}, guide = guide, overcut = overcut }) end
    assert(interval(0.1) == nil, "piepjes terwijl ze uit staan")
    Scr.settings.beep = true
    assert(interval(0.1) == Scr.BEEP.above and interval(0.01) == Scr.BEEP.on and interval(-0.1) == Scr.BEEP.below
        and interval(-0.1, true) == Scr.BEEP.overcut and interval(0.6) == nil and interval(nil) == nil, "het ritme van de piepjes klopt niet")
    -- piepen op het glas: de bak 10 cm te hoog, dan na 0,25 s weer
    tf.scan = function()
        return { bucket = { name = "Afwerkbak" }, edge = { center = { 0, 99.3, 6 }, left = { 0.75, 99.32, 6 }, right = { -0.75, 99.28, 6 }, forward = { 0, -0.5, -0.866 }, width = 1.5 } }
    end
    Earthworks.onDraw(vehicle)
    local first = beeps
    Earthworks.onDraw(vehicle)
    clock = clock + 0.3
    Earthworks.onDraw(vehicle)
    assert(first >= 1 and beeps == first + 1 and beepVolume == 0.7, string.format("piepjes: %d dan %d", first, beeps))
    assert(beepFile == MOD .. "sounds/hoog.ogg", "te hoog speelt niet het hoge piepje: " .. tostring(beepFile))
    for kind, guide in pairs({ on = 0.01, below = -0.1, overcut = -0.1 }) do -- elk geluid laadt en klinkt
        local _, k = Scr.beepInterval({ m = {}, guide = guide, overcut = kind == "overcut" })
        assert(k == kind, "verkeerde soort piepje: " .. tostring(k))
        Scr.playBeep(k)
        assert(beepFile == MOD .. Scr.BEEP.files[kind], "het geluid voor " .. kind .. " laadt niet")
    end
    defaults()
    -- te diep: de rechterkant van de bak 10 cm onder het doel; een rode rand met TE DIEP
    tf.scan = function()
        return { bucket = { name = "Afwerkbak" }, edge = { center = { 0, 99.2, 6 }, left = { 0.75, 99.25, 6 }, right = { -0.75, 99.08, 6 }, forward = { 0, -0.5, -0.866 }, width = 1.5 } }
    end
    clock = 100
    draws = {}
    Earthworks.onDraw(vehicle)
    local frame = 0
    for _, d in ipairs(draws) do
        frame = frame + ((math.abs(d.color[1] - red) < 1e-6 and math.abs(d.w - 82 / 571) < 0.001) and 1 or 0)
    end
    assert(frame == 1, "geen TE DIEP bij een te diepe rechterkant")
    save("draws_tediep.txt")
    -- de kaart: de snijkant op de grond (terrein 100 bij z < 3) vult vakjes, in de lucht niet
    Earthworks.clearMap()
    Earthworks.recordPass({ left = { -1, 100.05, 1 }, right = { 1, 100.05, 1 } }, function(x, z) return getTerrainHeightAtWorldPos(1, x, 0, z) end)
    local count = Earthworks.mapCount
    Earthworks.recordPass({ left = { -1, 101, -3 }, right = { 1, 101, -3 } }, function(x, z) return getTerrainHeightAtWorldPos(1, x, 0, z) end)
    assert(count == 5 and Earthworks.mapCount == 5 and Earthworks.map[-2][2] == 100.05, "de kaart vult verkeerd: " .. Earthworks.mapCount)
    -- bewaren bij het opslaan van het spel, en weer laden
    SavegameController.onSaveComplete(nil, Savegame.ERROR_OK)
    assert(xmlFiles["savegame1/earthworks_terra.xml"] ~= nil, "de kaart wordt niet bewaard bij het opslaan")
    Earthworks.map = nil
    assert(Earthworks.getMap()[1][2] == 100.05 and Earthworks.mapCount == 5, "de bewaarde kaart komt niet terug")
    -- een stuk bak over het doel heen: in het bovenaanzicht groene (op hoogte) en rode vakjes
    for x = -4, 4 do
        Earthworks.recordPass({ left = { x * 0.5, 99.2, 4 + x * 0.2 }, right = { x * 0.5, 99.2, 7 } }, function() return 99.2 end)
    end
    Earthworks.recordPass({ left = { -3, 99.5, 8 }, right = { -1, 99.5, 8 } }, function() return 99.5 end)
    draws = {}
    Earthworks.onDraw(vehicle)
    local tiles = {}
    for _, d in ipairs(draws) do
        if math.abs(d.color[4] - 0.55) < 1e-6 then tiles[d.color[1] > d.color[2] and "rood" or d.color[2] > d.color[3] and "groen" or "blauw"] = true end
    end
    assert(tiles.groen and tiles.rood, "de kaart staat niet in het bovenaanzicht")
    save("draws_kaart.txt")
    log("meetpunt, te diep, piepjes en de kaart (%d vakjes, bewaard en geladen) werken", Earthworks.mapCount)

    -- een vlak waarvan alle punten op elkaar vallen (de grond in het dwarsprofiel, net op de rand van het vak)
    Scr.createPen(Scr.createCanvas(nil, 1, { x = 0, y = 0, w = 571, h = 365 })).fill({ 5, 5, 5, 5, 5, 5 }, { 1, 1, 1, 1 })

    -- 8j. rekenen gebeurt 15 keer per seconde, tekenen elk beeld; de piepjes lopen door
    local getState, states, oldClock = Scr.getState, 0, clock
    Scr.getState = function(v) states = states + 1 return getState(v) end
    local function frame()
        draws = {}
        gameDraw(vehicle)
        return draws
    end
    Scr.tape = {}
    local one, two = frame(), frame()
    assert(states == 1 and #one == #two, string.format("%d metingen, %d en %d overlays in twee beelden", states, #one, #two))
    for i, d in ipairs(one) do
        local e = two[i]
        assert(d.file == e.file and d.x == e.x and d.y == e.y and d.w == e.w and d.h == e.h and d.rot == e.rot and d.color[1] == e.color[1]
            and (d.uv == nil) == (e.uv == nil), "het herhaalde beeld is anders bij overlay " .. i)
    end
    -- het tweede beeld onthoudt de pixels, het derde tekent die: precies hetzelfde, tot en met de kleur en de afbeelding
    local realToPlay, three = Scr.tape.pixelCount, frame()
    assert(realToPlay ~= nil and #three == #one, string.format("het onthouden beeld heeft %d overlays, geen %d", #three, #one))
    for i, d in ipairs(one) do
        local e = three[i]
        assert(d.file == e.file and d.x == e.x and d.y == e.y and d.w == e.w and d.h == e.h and d.rot == e.rot, "het onthouden beeld ligt anders bij overlay " .. i)
        for k = 1, 4 do assert(d.color[k] == e.color[k], "het onthouden beeld heeft een andere kleur bij overlay " .. i) end
        for k, c in ipairs(d.file:find("pixel") and {} or d.uv or {}) do assert(e.uv[k] == c, "het onthouden beeld heeft een andere letter bij overlay " .. i) end
    end
    perspective = 0.3 -- de camera beweegt: het beeld schuift meteen mee, zonder nieuwe meting
    assert(states == 1 and frame()[1].x ~= one[1].x and states == 1, "het scherm blijft niet op het glas liggen")
    perspective = 0
    vehicle.spec_enterable.activeCamera.isInside = false -- naar buiten: andere maat, dus opnieuw opgebouwd en binnen de hoek
    for _, d in ipairs(frame()) do assert(math.abs(d.x + d.w / 2 - 0.84) < 0.15, "het venster van buiten herhaalt het beeld van het glas") end
    vehicle.spec_enterable.activeCamera.isInside = true
    states = 0
    for _ = 1, 60 do clock = clock + 1 / 60 frame() end
    assert(states >= 12 and states <= 15, "metingen in een seconde: " .. states)
    -- het menu ook, en een fout bij het tekenen kost niet elk beeld een nieuwe opbouw
    Scr.menu, states = { vehicle = vehicle, hits = {} }, 0
    for _ = 1, 60 do clock = clock + 1 / 60 draws = {} drawMenu() end
    assert(states >= 12 and states <= 16 and #draws > 300, string.format("menu: %d metingen in een seconde, %d overlays", states, #draws))
    Scr.menu = nil
    local paintStep, logError, errors, most, late = Scr.paintStep, Logging.error, 0, 0, 0
    -- de opbouw gaat in stappen: hooguit één per beeld, en wat er staat is nooit lang geleden gemeten
    local steps, seen = 0, {}
    Scr.paintStep = function(...) steps = steps + 1 paintStep(...) end
    Scr.tape = {}
    frame()
    for _ = 1, 60 do
        clock, steps = clock + 1 / 60, 0
        assert(#frame() > 300, "een half beeld op het glas")
        seen[Scr.tape.state] = seen[Scr.tape.state] or clock
        most, late = math.max(most, steps), math.max(late, clock - (seen[Scr.tape.shown] or clock))
    end
    assert(most == 1 and late < 0.2, string.format("%d stappen in een beeld, %.2f s achter", most, late))
    Scr.paintStep = function(...) paintStep(...) error("proef") end
    Logging.error = function() errors = errors + 1 end
    for _ = 1, 60 do clock = clock + 1 / 60 frame() end
    assert(errors == 1 and #frame() > 300, string.format("na een fout: %d regels in de log", errors))
    Scr.paintStep, Logging.error, Scr.paintError, Scr.tape = paintStep, logError, nil, {}
    Scr.getState, clock = getState, oldClock

    -- 8k. de kaart: vakjes naast elkaar worden samen getekend, met overal de goede kleur; hoogtes worden onthouden
    Earthworks.clearMap()
    for ix = -8, 7 do for iz = 6, 21 do Earthworks.setCell(ix, iz, 99.2 + 0.02 * (ix + 0.5) * 0.5 + (iz < 12 and 0 or 0.6)) end end
    Scr.settings.layout, Scr.settings.slots, Scr.targets = 1, { "plan", "plan", "plan" }, {}
    local heightAt, asked = Earthworks.heightAt, 0
    Earthworks.heightAt = function(...) asked = asked + 1 return heightAt(...) end
    local function tilesNow()
        draws, asked = {}, 0
        Earthworks.onDraw(vehicle)
        local list, m2 = {}, { rood = 0, groen = 0, blauw = 0 }
        for _, d in ipairs(draws) do
            if math.abs(d.color[4] - 0.55) < 1e-6 then
                list[#list + 1] = d
                local kind = d.color[1] > d.color[2] and "rood" or d.color[2] > d.color[3] and "groen" or "blauw"
                m2[kind] = m2[kind] + d.w * g_screenWidth * d.h * g_screenHeight
            end
        end
        return #list, m2, asked
    end
    Scr.MAP_ASK = 100 -- 256 vakjes: in drie beelden compleet
    tilesNow() tilesNow()
    Scr.MAP_ASK = 500
    local count2, m2, asked1 = tilesNow()
    local _, _, asked2 = tilesNow()
    assert(count2 >= 32 and count2 < 256 and math.abs(m2.groen / m2.rood - 0.6) < 0.05, string.format("kaart: %d balken, groen / rood %.2f", count2, m2.groen / m2.rood))
    assert(asked1 >= asked2 and asked2 < 60, "de kaart onthoudt de hoogtes niet: " .. asked2)
    vehicle.spec_earthworks.offset = 0.6 -- de offset telt meteen: wat rood was is nu groen, en wat groen was te laag
    local _, m3 = tilesNow()
    assert(m3.rood == 0 and m3.blauw > 0 and m3.groen > m3.blauw, "de kaart volgt de offset niet meteen")
    vehicle.spec_earthworks.offset = 0
    Earthworks.heightAt = function(d, x, z) local y = heightAt(d, x, z) return y and y + 5 end -- het ontwerp wordt 5 m hoger
    for _ = 1, Scr.MAP_TURNS + 1 do clock = clock + 1 / Scr.REDRAW tilesNow() end
    local _, m4 = tilesNow()
    assert(m4.rood == 0 and m4.groen == 0 and m4.blauw > 0, "een gewijzigd ontwerp komt niet binnen 2 s in de kaart")
    Earthworks.heightAt, clock, Scr.targets = heightAt, oldClock, {}
    Earthworks.clearMap()
    defaults()
    log("15 metingen per seconde; de kaart: 256 vakjes in %d balken, %d hoogtes gevraagd per beeld", count2, asked2)

    -- 8h. het menu: openen, klikken, het muiswiel, sluiten en bewaren
    local function listen(name, ...)
        for _, l in ipairs(listeners) do if l[name] ~= nil then l[name](l, ...) end end
    end
    Earthworks.actionEventMenu(vehicle)
    assert(Scr.menu ~= nil and g_inputBinding:getContextName() == "EARTHWORKS_TERRA_MENU" and cursor == true, "het menu gaat niet open")
    draws = {}
    listen("draw")
    assert(#draws > 300 and #Scr.menu.hits >= 5, "het menu tekent niet")
    save("draws_menu.txt")
    menuEvents.back()
    assert(Scr.menu ~= nil, "escape sluit het menu meteen na het openen")
    local function at(kind, a, dir) -- het midden van een knop, als muisplek (0..1, y van onder)
        local m = Scr.menu
        for _, h in ipairs(m.hits) do
            if h.id.kind == kind and h.id.a == a and h.id.dir == dir then
                return (m.x + (h.x + h.w / 2) * m.k) / g_screenWidth, (m.y + (365 - h.y - h.h / 2) * m.k) / g_screenHeight
            end
        end
        error("geen knop " .. kind .. " " .. tostring(a) .. " " .. tostring(dir))
    end
    local x, y
    local function click(kind, a, dir, button)
        local cx, cy = at(kind, a, dir)
        listen("mouseEvent", cx, cy, true, false, button or Input.MOUSE_BUTTON_LEFT)
    end
    -- uitgelogd: het menu toont alleen het cijferblok; fout, te kort en goed intoetsen
    vehicle.spec_earthworks.loggedIn = false
    listen("draw")
    assert(#Scr.menu.hits == 12, "uitgelogd staat er meer dan het cijferblok: " .. #Scr.menu.hits)
    click("key", "1")
    assert((Scr.menu.digits or "") == "", "klik telt meteen na het openen")
    clock = clock + 1
    local function typePin(pin)
        for i = 1, #pin do click("key", string.sub(pin, i, i)) end
        click("key", "ok")
    end
    typePin("1234")
    assert(Scr.menu.message == "VERKEERDE PINCODE" and Scr.menu.digits == "" and vehicle.spec_earthworks.loggedIn == false, "een foute pincode")
    click("key", "5")
    click("key", "back")
    typePin("00")
    assert(Scr.menu.message == "VOER 4 CIJFERS IN", "een te korte pincode")
    click("key", "0") -- een vijfde cijfer valt weg
    click("key", "0")
    click("key", "0")
    assert(Scr.menu.digits == "0000", "meer dan 4 cijfers: " .. Scr.menu.digits)
    click("key", "back")
    draws = {}
    listen("draw")
    save("draws_menu_inlog.txt")
    click("key", "0")
    click("key", "ok")
    assert(vehicle.spec_earthworks.loggedIn == true and Scr.menu.message == nil, "inloggen met 0000 werkt niet")
    listen("draw")
    assert(#Scr.menu.hits > 12, "na het inloggen geen werkscherm in het menu")
    -- het schermpje in de titelbalk: helderheid (30-150 %)
    click("open", "screen")
    assert(Scr.menu.popup == "screen", "het schermpje opent het venster niet")
    listen("draw")
    for _ = 1, 9 do click("set", "brightness", -1) end
    assert(math.abs(Scr.settings.brightness - 0.3) < 1e-9, "helderheid niet begrensd: " .. Scr.settings.brightness)
    for _ = 1, 4 do click("set", "brightness", 1) end
    click("set", "corner", -1)
    assert(Scr.settings.corner == "off", "de hoek bladert niet rond: " .. Scr.settings.corner)
    click("set", "corner", -1)
    click("set", "size", 1)
    assert(Scr.settings.corner == "bl" and Scr.settings.size == "large", "hoek / grootte instellen")
    click("set", "rotator", 1)
    assert(Scr.settings.rotator == "tilt", "het kantelstuk gaat niet aan")
    click("set", "rotator", 1)
    assert(Scr.settings.rotator == "rotator", "het draaikantelstuk gaat niet aan")
    draws = {}
    listen("draw")
    save("draws_menu_scherm.txt")
    -- het poppetje: een nieuwe pincode en uitloggen
    click("open", "lang")
    listen("draw")
    click("do", "newPin")
    assert(Scr.menu.newPin and Scr.menu.popup == nil, "pincode wijzigen opent het cijferblok niet")
    listen("draw")
    assert(Scr.menu.state.keypad == "new", "geen cijferblok voor de nieuwe pincode")
    click("key", "back") -- leeg wissen: terug zonder te wijzigen
    assert(not Scr.menu.newPin and Scr.menu.popup == "lang" and Scr.settings.pin == "0000", "terug uit pincode wijzigen")
    listen("draw")
    click("do", "newPin")
    listen("draw")
    typePin("2468")
    assert(Scr.settings.pin == "2468" and Scr.menu.popup == "lang" and Scr.menu.message == "PINCODE GEWIJZIGD", "de nieuwe pincode")
    draws = {}
    listen("draw")
    save("draws_menu_profiel.txt")
    click("do", "logout")
    listen("draw")
    assert(vehicle.spec_earthworks.loggedIn == false and Scr.menu.popup == nil and #Scr.menu.hits == 12, "uitloggen toont het cijferblok niet")
    typePin("0000")
    assert(vehicle.spec_earthworks.loggedIn == false, "de oude pincode werkt nog")
    typePin("2468")
    assert(vehicle.spec_earthworks.loggedIn == true, "inloggen met de nieuwe pincode")
    -- het schermpje rechtsboven: indeling en aanzichten
    listen("draw")
    click("open", "layout")
    assert(Scr.menu.popup == "layout", "het schermpje rechtsboven opent de indeling niet")
    draws = {}
    listen("draw")
    save("draws_menu_indeling.txt")
    click("layout", 1)
    assert(Scr.settings.layout == 1, "klik op indeling 1 werkt niet")
    listen("draw")
    click("slot", 1, 1)
    assert(Scr.settings.slots[1] == "profile", "het volgende aanzicht: " .. Scr.settings.slots[1])
    click("slot", 1, -1)
    click("slot", 1, -1)
    assert(Scr.settings.slots[1] == "view3d", "terug bladeren loopt niet rond: " .. Scr.settings.slots[1])
    -- de pijlen in de lichtbalk: groen op hoogte (een ander venster gaat meteen open)
    click("open", "tol")
    assert(Scr.menu.popup == "tol", "de pijlen in de lichtbalk openen groen op hoogte niet")
    draws = {}
    listen("draw")
    save("draws_menu_groen.txt")
    click("tol", "above", nil, Input.MOUSE_BUTTON_WHEEL_UP)
    assert(Scr.settings.above == 0.03, "muiswiel op de grens boven werkt niet")
    for _ = 1, 5 do click("tol", "below", -1) end
    assert(Scr.settings.below == 0, "de grens onder gaat onder 0")
    -- de pijlen naast de offset: de eerste klik sluit alleen het open venster
    local offset = vehicle.spec_earthworks.offset
    click("offset", nil, 1)
    assert(Scr.menu.popup == nil and vehicle.spec_earthworks.offset == offset, "klik naast het venster doet meer dan sluiten")
    listen("draw")
    click("offset", nil, 1)
    click("offset", nil, 1)
    click("offset", nil, -1)
    assert(math.abs(vehicle.spec_earthworks.offset - offset - 0.05) < 1e-9, "de offset-pijlen: " .. vehicle.spec_earthworks.offset)
    vehicle.spec_earthworks.offset = offset
    -- slepen over het 3D-vak draait de camera, het muiswiel zoomt, loslaten stopt
    listen("draw")
    x, y = at("orbit", 1)
    listen("mouseEvent", x, y, true, false, Input.MOUSE_BUTTON_LEFT)
    listen("mouseEvent", x + 0.05, y + 0.05, false, false, 0)
    listen("mouseEvent", x + 0.05, y + 0.05, false, true, Input.MOUSE_BUTTON_LEFT)
    local yaw, tilt = Scr.settings.yaw, Scr.settings.tilt
    assert(Scr.menu.drag == nil and yaw < -5 and tilt < 42, string.format("slepen: yaw %s tilt %s", yaw, tilt))
    listen("mouseEvent", x + 0.1, y + 0.1, false, false, 0)
    assert(Scr.settings.yaw == yaw, "draait door na loslaten")
    listen("mouseEvent", x, y, true, false, Input.MOUSE_BUTTON_WHEEL_UP)
    assert(math.abs(Scr.settings.zooms.view3d - 0.9) < 1e-9, "zoomen: " .. Scr.settings.zooms.view3d)
    -- elk ander aanzicht zoomt ook, apart; slepen draait daar niets
    Scr.settings.layout, Scr.settings.slots = 3, { "plan", "section", "profile" }
    listen("draw")
    for i, view in ipairs(Scr.settings.slots) do
        x, y = at("orbit", i)
        for _ = 1, 7 do listen("mouseEvent", x, y, true, false, Input.MOUSE_BUTTON_WHEEL_UP) end
        assert(math.abs(Scr.settings.zooms[view] - 0.5) < 1e-9, view .. " zoomt niet tot de grens: " .. Scr.settings.zooms[view])
        listen("mouseEvent", x, y, true, false, Input.MOUSE_BUTTON_LEFT)
        assert(Scr.menu.drag == nil and Scr.settings.yaw == yaw, "slepen over " .. view)
    end
    assert(math.abs(Scr.settings.zooms.view3d - 0.9) < 1e-9, "de 3D-zoom schoof mee")
    draws = {}
    listen("draw")
    save("draws_menu_zoom.txt")
    listen("mouseEvent", x, y, true, false, Input.MOUSE_BUTTON_WHEEL_DOWN)
    assert(math.abs(Scr.settings.zooms.profile - 0.5 / 0.9) < 1e-9, "uitzoomen: " .. Scr.settings.zooms.profile)
    Scr.settings.layout, Scr.settings.slots = 1, { "view3d", "section", "profile" }
    listen("draw")
    -- de naam: het gebied kiezen (ook als werkgebied van de TerraFarm-bak), daarna weer automatisch
    click("open", "name")
    assert(Scr.menu.popup == "name", "klik op de naam opent de lijst niet")
    draws = {}
    listen("draw")
    save("draws_menu_lijst.txt")
    local sm = bucket.spec_machine
    click("pick", "TF:2")
    assert(Earthworks.pinned == "TF:2" and sm.inputAreaId == "2" and sm.inputAreaEnabled == true and Scr.menu.popup == nil,
        string.format("Bouwput kiezen werkt niet: %s %s %s %s", tostring(Earthworks.pinned), tostring(sm.inputAreaId), tostring(sm.inputAreaEnabled), tostring(Scr.menu.popup)))
    assert(Earthworks.measure(vehicle).design.id == "TF:2", "het scherm rekent niet met het gekozen gebied")
    listen("draw")
    click("open", "name")
    listen("draw")
    click("orbit", 1) -- naast de lijst klikken sluit hem alleen, zonder te gaan slepen
    assert(Scr.menu.popup == nil and Scr.menu.drag == nil, "klik naast de lijst")
    listen("draw")
    click("open", "name")
    listen("draw")
    click("pick", nil)
    assert(Earthworks.pinned == nil and sm.inputAreaId == "2", "automatisch kiezen werkt niet")
    assert(Earthworks.measure(vehicle).design.id == "TF:1", "automatisch rekent niet met het ontwerp onder de bak")
    -- het poppetje: de taal (Engels terug rond naar Duits); de vensters hierna zijn Duits
    listen("draw")
    click("open", "lang")
    assert(Scr.menu.popup == "lang", "het poppetje opent de taal niet")
    listen("draw")
    click("set", "lang", 1)
    assert(Scr.settings.lang == "nl", "de taal na Engels: " .. Scr.settings.lang)
    click("set", "lang", -1)
    click("set", "lang", -1)
    assert(Scr.settings.lang == "de", "de taal bladert niet rond: " .. Scr.settings.lang)
    draws = {}
    listen("draw")
    save("draws_menu_taal.txt")
    -- de bel: piepjes aan en het volume (met een piepje om te horen hoe hard)
    click("open", "sound")
    assert(Scr.menu.popup == "sound", "de bel opent het geluid niet")
    draws = {}
    listen("draw")
    save("draws_menu_geluid.txt")
    click("set", "beep", 1)
    local before = beeps
    click("set", "volume", 1)
    assert(Scr.settings.beep == true and math.abs(Scr.settings.volume - 0.8) < 1e-9 and beeps == before + 1, "het geluid instellen werkt niet")
    -- de bak: het meetpunt rond, te diep uit met een klik op de regel
    click("open", "point")
    assert(Scr.menu.popup == "point", "de bak opent het meetpunt niet")
    listen("draw")
    click("set", "point", -1)
    click("set", "point", -1)
    assert(Scr.settings.point == "two", "het meetpunt bladert niet rond: " .. Scr.settings.point)
    click("set", "overcut", nil)
    assert(Scr.settings.overcut == false, "te diep gaat niet uit")
    draws = {}
    listen("draw")
    save("draws_menu_meetpunt.txt")
    -- het raster: de kaart wissen vraagt eerst
    click("open", "map")
    listen("draw")
    Earthworks.setCell(0, 0, 99)
    click("do", "clearMap")
    assert(Earthworks.mapCount > 0 and Scr.menu.confirm == "clearMap", "de kaart is gewist zonder te vragen")
    draws = {}
    listen("draw")
    save("draws_menu_kaart.txt")
    click("do", "clearMap")
    assert(Earthworks.mapCount == 0 and Scr.menu.message == "KAART GEWIST", "de kaart wordt niet gewist")
    -- het rondje: A en B met de bak, de lijn ertussen, en paden in TerraFarm
    local function bucketAt(x, y, z)
        tf.scan = function()
            return { bucket = { name = "Afwerkbak" }, edge = { center = { x, y, z }, left = { x + 0.75, y, z }, right = { x - 0.75, y, z }, forward = { 0, -0.5, -0.866 }, width = 1.5 } }
        end
        listen("draw")
    end
    click("open", "points")
    bucketAt(0, 99.2, 4)
    click("do", "pointA")
    bucketAt(0, 99.7, 14)
    click("do", "pointB")
    local dist, dh, slope = Earthworks.pointInfo()
    assert(math.abs(dist - 10) < 1e-9 and math.abs(dh - 0.5) < 1e-9 and math.abs(slope - 5) < 1e-9, "meten tussen A en B klopt niet")
    click("set", "line", 1)
    bucketAt(-0.5, 99.4, 9) -- 0,5 m naar rechts (de wereld-x loopt naar links)
    assert(math.abs(Scr.menu.state.line - 0.5) < 1e-9, "langs de lijn: " .. tostring(Scr.menu.state.line))
    draws = {}
    listen("draw")
    save("draws_menu_punten.txt")
    local function near(p, x, y, z) return math.abs(p[1] - x) < 1e-9 and math.abs(p[2] - y) < 1e-9 and math.abs(p[3] - z) < 1e-9 end
    click("do", "slopeAB")
    local made = areas[#areas]
    assert(made.className == "LandscapingAreaPath" and #made.points == 2 and near(made.points[1], 0, 99.2, 4) and near(made.points[2], 0, 99.7, 14)
        and made.width == 10 and made.name == "Gefälle A-B" and Earthworks.pinned == "TF:" .. made.uniqueId and sm.inputAreaId == made.uniqueId
        and Scr.menu.message == "HELLING A-B GEMAAKT", "helling A-B in TerraFarm klopt niet: " .. tostring(Scr.menu.message))
    assert(math.abs(Earthworks.measure(vehicle).design.heightAt(0, 9) - 99.45) < 1e-9, "het scherm rekent niet met de nieuwe helling")
    listen("draw")
    manager.full = true
    local count = #areas
    click("do", "levelHere")
    assert(Scr.menu.message == "DE LIJST IS VOL" and #areas == count, "een volle lijst: " .. tostring(Scr.menu.message))
    listen("draw")
    manager.full = false
    click("do", "levelHere")
    made = areas[#areas]
    assert(made.name == "Ebene hier" and made.points[1][2] == 99.4 and made.points[2][2] == 99.4 and made.points[1][3] < 9, "vlak hier klopt niet")
    listen("draw")
    for _, f in ipairs({ "clearPoints", "slopeAB", "pointA" }) do -- de andere meldingen, ook in beeld
        click("do", f)
        listen("draw")
    end
    Earthworks.pinned = nil
    -- naast het scherm klikken sluit het menu
    listen("mouseEvent", 0.01, 0.5, true, false, Input.MOUSE_BUTTON_LEFT)
    assert(Scr.menu == nil and g_inputBinding:getContextName() == "VEHICLE" and cursor == false, "het menu sluit niet netjes")
    local saved = store["profiel/modSettings/FS25_0_EarthWorks_Terra.xml"]
    assert(saved["earthworks.layout"] == "1" and saved["earthworks.slot1"] == "view3d" and saved["earthworks.greenAbove"] == "0.03"
        and saved["earthworks.greenBelow"] == "0.00" and saved["earthworks.view3dYaw"] == string.format("%.1f", yaw)
        and saved["earthworks.view3dZoom"] == "0.90" and saved["earthworks.sectionZoom"] == "0.50" and saved["earthworks.beep"] == "true" and saved["earthworks.beepVolume"] == "0.8"
        and saved["earthworks.guidePoint"] == "two" and saved["earthworks.overcut"] == "false" and saved["earthworks.lineGuidance"] == "true"
        and saved["earthworks.language"] == "de" and saved["earthworks.pin"] == "2468" and saved["earthworks.brightness"] == "0.7"
        and saved["earthworks.outsideCorner"] == "bl" and saved["earthworks.outsideSize"] == "large" and saved["earthworks.tiltRotator"] == "rotator", "niet goed bewaard")
    defaults()
    Scr.loadSettings()
    assert(Scr.settings.layout == 1 and Scr.settings.slots[1] == "view3d" and Scr.settings.above == 0.03 and Scr.settings.below == 0
        and Scr.settings.lang == "de" and Scr.settings.pin == "2468" and math.abs(Scr.settings.brightness - 0.7) < 1e-9 and Scr.settings.rotator == "rotator", "bewaarde keuzes komen niet terug")
    saved["earthworks.tiltRotator"] = "true" -- zo bewaarde een oudere versie het draaikantelstuk
    defaults()
    Scr.loadSettings()
    assert(Scr.settings.rotator == "rotator", "een oud bewaard draaikantelstuk komt niet terug")
    -- de menutoets sluit ook, en een voertuig dat weg is sluit het menu
    Earthworks.actionEventMenu(vehicle)
    clock = clock + 1
    menuEvents.menu()
    assert(Scr.menu == nil, "de menutoets sluit het menu niet")
    Earthworks.actionEventMenu(vehicle)
    vehicle.isDeleted = true
    listen("draw")
    vehicle.isDeleted = nil
    assert(Scr.menu == nil and g_inputBinding:getContextName() == "VEHICLE", "menu blijft open zonder voertuig")
    defaults()
    log("menu: openen, klikken, muiswiel, sluiten en bewaren werken")

    -- 8l. de nieuwe stijl: kiezen in het menu, alle aanzichten in alle indelingen, licht en donker, en de extra functies
    Earthworks.points, Earthworks.shift = {}, 0
    tf.scan = scan
    local Mod = EarthworksModern
    Earthworks.actionEventMenu(vehicle)
    listen("draw")
    clock = clock + 1
    click("open", "screen")
    listen("draw")
    click("set", "style", 1)
    assert(Scr.settings.style == "light" and Scr.modern() == Mod, "de nieuwe stijl gaat niet aan: " .. Scr.settings.style)
    draws = {}
    listen("draw")
    save("draws_nieuw_menu_scherm.txt")
    for _, style in ipairs({ "light", "dark" }) do
        Scr.settings.style = style
        for layout = 1, 3 do
            for _, key in ipairs(Scr.VIEW_ORDER) do
                Scr.settings.layout, Scr.settings.slots = layout, { key, key, key }
                draws = {}
                Earthworks.onDraw(vehicle)
                assert(#draws > 150, string.format("nieuwe stijl, indeling %d met %s: %d overlays", layout, key, #draws))
            end
        end
    end
    Scr.settings.style, Scr.settings.layout, Scr.settings.slots = "light", 3, { "section", "profile", "view3d" }
    -- een veelhoek met een knik naar binnen in driehoeken: samen precies het oppervlak, en geen driehoek over de knik
    local bent = { { x = 10, z = 10 }, { x = 90, z = 10 }, { x = 90, z = 90 }, { x = 50, z = 50 }, { x = 10, z = 90 } }
    for _, poly in ipairs({ bent, { bent[5], bent[4], bent[3], bent[2], bent[1] } }) do -- links- en rechtsom
        local sum = 0
        for _, t in ipairs(Mod.triangulate(poly)) do
            local a, b, c = poly[t[1]], poly[t[2]], poly[t[3]]
            sum = sum + math.abs((b.x - a.x) * (c.z - a.z) - (b.z - a.z) * (c.x - a.x)) / 2
        end
        assert(#Mod.triangulate(poly) == 3 and math.abs(sum - 4800) < 1e-6, "veelhoek in driehoeken: " .. sum)
    end
    -- vlakken van de ontwerpen: een put heeft taluds (als er een bodem is), een vlak ontwerp is een vlak
    local faces = Mod.faces({ outline = { { x = 0, z = 0 }, { x = 10, z = 0 }, { x = 10, z = 10 }, { x = 0, z = 10 } }, heightAt = function(x) return x * 0.1 end,
        bottom = { { x = 2, z = 2 }, { x = 8, z = 2 }, { x = 8, z = 8 }, { x = 2, z = 8 } } })
    assert(#faces == 5 and faces[1].n[2] > 0, "de put heeft geen vier taluds en een bodem: " .. #faces)
    faces = Mod.faces({ outline = { { x = 0, z = 0 }, { x = 10, z = 0 }, { x = 20, z = 5 }, { x = 20, z = 9 }, { x = 10, z = 4 }, { x = 0, z = 4 } }, strip = true, heightAt = function(x) return x * 0.1 end })
    assert(#faces == 2 and math.abs(faces[2].n[1] / faces[2].n[2] + 0.1) < 1e-6, "een pad: per stuk een vlak met zijn helling")
    -- de lichtbalk boven: links of rechts van het hart van het pad, gezien vanuit de machinist, ook in een bocht
    local bend = { { 0, 0, 0 }, { 0, 0, 10 }, { 10, 0, 10 } }
    local function near(a, b) return a ~= nil and math.abs(a - b) < 1e-6 end
    assert(near(Earthworks.lineOffset(-0.3, 4, bend), 0.3) and near(Earthworks.lineOffset(-0.3, 4, bend, 0, 1), 0.3)
        and near(Earthworks.lineOffset(-0.3, 4, bend, 0, -1), -0.3) and near(Earthworks.lineOffset(6, 10.2, bend), 0.2) and Earthworks.lineOffset(0, 0) == nil, "afstand tot het hart van een pad")
    local pad = Earthworks.design(path({ uniqueId = "9", className = "LandscapingAreaPath", points = { { 0.4, 99, 20 }, { 0.4, 99, 0 } }, width = 2 }))
    local measure = Earthworks.measure
    Earthworks.measure = function(self) local m = measure(self) m.shown = pad return m end
    local st = Scr.getState(vehicle)
    local want = -(st.m.edge.center[1] - 0.4) * (st.dz > 0 and 1 or -1)
    assert(near(st.line, want) and near(Mod.ITEMS[9][5](st), want), string.format("lichtbalk boven: %s in plaats van %.2f", tostring(st.line), want))
    draws = {}
    listen("draw")
    save("draws_nieuw_balk.txt")
    Scr.settings.style = "classic"
    assert(Scr.getState(vehicle).line == nil, "het gele scherm toont de lijn ongevraagd")
    Scr.settings.style, Earthworks.measure = "light", measure
    -- een vak op het hele beeld en terug
    Scr.menu.popup = nil
    listen("draw")
    click("full", 3)
    assert(#Scr.panels() == 1 and Scr.panels()[1].slot == 3 and Scr.panels()[1].w == Mod.VIEWS.w, "vergroten werkt niet")
    draws = {}
    listen("draw")
    save("draws_nieuw_3d.txt")
    Scr.settings.yaw = 50
    click("reset3d", nil)
    assert(Scr.settings.yaw == Mod.CAMERA.yaw, "de camera gaat niet terug")
    click("full", 3)
    assert(#Scr.panels() == 3, "verkleinen werkt niet")
    -- overlays
    listen("draw")
    click("open", "overlays")
    draws = {}
    listen("draw")
    save("draws_nieuw_menu_overlays.txt")
    click("off", "machine")
    assert(Scr.isOff("machine"), "een overlay gaat niet uit")
    local all = #draws
    draws = {}
    listen("draw")
    assert(#draws < all, "de machine blijft staan")
    click("off", "machine")
    assert(not Scr.isOff("machine"), "een overlay gaat niet terug aan")
    click("off", "terrain")
    -- de tegels: bladeren en een andere waarde kiezen
    Scr.menu.popup = nil
    listen("draw")
    click("page", 1)
    listen("draw")
    click("tile", 6)
    draws = {}
    listen("draw")
    save("draws_nieuw_menu_tegel.txt")
    click("item", "north")
    assert(Scr.settings.ribbon[6] == "north" and Scr.menu.popup == nil, "een tegel kiezen werkt niet")
    listen("draw")
    click("page", 0)
    for _, item in ipairs(Mod.ITEMS) do
        local value = item[5](Scr.getState(vehicle))
        assert(value ~= nil or item[1] == "offline", "geen waarde voor tegel " .. item[1])
    end
    -- bewaarde offsets
    listen("draw")
    click("open", "offset")
    vehicle.spec_earthworks.offset = 0.3
    listen("draw")
    click("do", "saveOffset")
    vehicle.spec_earthworks.offset = -0.2
    listen("draw")
    click("do", "saveOffset")
    click("do", "saveOffset")
    assert(#Scr.settings.offsets == 2, "dezelfde offset wordt twee keer bewaard")
    draws = {}
    listen("draw")
    save("draws_nieuw_menu_offset.txt")
    click("memo", 0.3)
    assert(vehicle.spec_earthworks.offset == 0.3, "een bewaarde offset kiezen werkt niet")
    vehicle.spec_earthworks.offset = 0
    -- de lijn A-B met een horizontale offset
    Earthworks.points = { a = { 0, 99.2, 4 }, b = { 0, 99.7, 14 } }
    local before = Earthworks.lineOffset(-0.5, 9)
    Scr.menu.popup = nil
    listen("draw")
    for _ = 1, 3 do click("shift", nil, 1) end -- de pijlen in de balk
    assert(math.abs(Earthworks.shift - 0.3) < 1e-9 and math.abs(before - Earthworks.lineOffset(-0.5, 9) - 0.3) < 1e-9, "horizontale offset: " .. Earthworks.shift)
    click("open", "line")
    listen("draw")
    click("set", "line", 1)
    assert(Scr.settings.line, "langs de lijn gaat niet aan")
    draws = {}
    listen("draw")
    save("draws_nieuw_menu_lijn.txt")
    -- diepte en helling: richting en hoogte met de bak, 2 % omhoog vooruit
    click("open", "work")
    listen("draw")
    click("bench", "on", 1)
    assert(Earthworks.bench.on and Earthworks.measure(vehicle).design == nil, "zonder richting en hoogte is er al een vlak")
    listen("draw")
    click("do", "benchHeading")
    click("do", "benchHeight")
    listen("draw")
    for _ = 1, 4 do click("bench", "main", 1) end
    click("bench", "cross", -1)
    local s = Scr.getState(vehicle)
    local c = s.m.edge.center
    local plane = s.m.design
    assert(math.abs(s.m.cut.center) < 1e-9 and math.abs(plane.heightAt(c[1] + s.dx * 10, c[3] + s.dz * 10) - c[2] - 0.2) < 1e-9
        and math.abs(plane.heightAt(c[1] + s.rx * 10, c[3] + s.rz * 10) - c[2] + 0.05) < 1e-9, "het vlak van diepte en helling klopt niet")
    draws = {}
    listen("draw")
    save("draws_nieuw_menu_werk.txt")
    Scr.menu.popup = nil
    draws = {}
    listen("draw")
    save("draws_nieuw_diepte.txt")
    click("open", "work")
    listen("draw")
    click("bench", "on", 1)
    assert(not Earthworks.bench.on and Earthworks.measure(vehicle).design.id == "TF:1", "diepte en helling gaat niet uit")
    -- AUTO: het venster achter de tabjes onderin
    Scr.menu.popup = nil
    listen("draw")
    click("open", "autos")
    draws = {}
    listen("draw")
    save("draws_nieuw_menu_auto.txt")
    local autos = vehicle.spec_earthworks.autos
    for _ = 1, 3 do click("autos", "mode", 1) end
    click("autos", "attack", 1)
    assert(autos.mode == 3 and autos.attack == -10, "AUTO kiezen werkt niet")
    click("autos", "attack", -1)
    assert(autos.attack == nil, "de bakhoek gaat niet terug naar vasthouden")
    vehicle.spec_cylindered = {}
    Earthworks.onUpdate(vehicle, 16)
    vehicle.spec_cylindered = nil
    assert(autos.depth == "block" and autos.tilt == "block", "een machine zonder draaipunten kan geen AUTO")
    listen("draw")
    -- het dashboard, en de vensters die beide stijlen hebben
    for _, name in ipairs({ "dash", "sound", "lang", "map", "point", "points", "layout", "tol", "name" }) do
        listen("draw")
        Scr.menu.popup = nil
        listen("draw")
        click("open", name)
        draws = {}
        listen("draw")
        for i = Scr.menu.popupFrom, #Scr.menu.hits do
            local h = Scr.menu.hits[i]
            assert(h.x >= 0 and h.y >= 0 and h.x + h.w <= 571 and h.y + h.h <= 365, "venster " .. name .. " valt buiten het scherm")
        end
        save("draws_nieuw_menu_" .. name .. ".txt")
    end
    -- de kaart nakijken: een klik in het bovenaanzicht toont de waarde op die plek
    Scr.menu.popup = nil
    Scr.settings.layout, Scr.settings.slots = 1, { "plan", "section", "profile" }
    for ix = -8, 7 do for iz = 6, 21 do Earthworks.setCell(ix, iz, 99.2 + 0.02 * (ix + 0.5) * 0.5 + (iz < 12 and 0 or 0.6)) end end
    listen("draw")
    listen("draw")
    x, y = at("orbit", 1)
    y = y + 0.13 -- midden op het ontwerp
    listen("mouseEvent", x, y, true, false, Input.MOUSE_BUTTON_LEFT)
    assert(Scr.menu.inspect ~= nil, "de klik op de kaart komt niet aan")
    draws = {}
    listen("draw")
    save("draws_nieuw_plan.txt")
    Earthworks.clearMap()
    -- piepjes per toestand
    Scr.settings.off.above = true
    Scr.settings.beep = true
    assert(Scr.beepInterval({ m = {}, guide = 0.3 }) == nil and Scr.beepInterval({ m = {}, guide = -0.3 }) ~= nil, "een soort piepje uitzetten")
    -- bewaren en laden
    menuEvents.menu()
    assert(Scr.menu == nil, "het menu sluit niet")
    defaults()
    Scr.loadSettings()
    local L = Scr.settings
    assert(L.style == "light" and L.off.above and L.off.terrain and not L.off.machine and #L.offsets == 2 and L.offsets[2] == -0.2
        and L.ribbon[6] == "north" and #L.ribbon == 8, "de keuzes van de nieuwe stijl komen niet terug")
    -- de beelden zonder menu: drie vakken licht en donker, twee vakken, te diep, inloggen, van buiten
    defaults()
    Scr.settings.style, Scr.settings.slots, Scr.settings.line = "light", { "view3d", "section", "profile" }, true
    Scr.settings.yaw, Scr.settings.tilt = Mod.CAMERA.yaw, Mod.CAMERA.tilt
    spec.screen.debug = nil
    local function picture(name)
        draws = {}
        Earthworks.onDraw(vehicle)
        save(name)
        return #draws
    end
    log("nieuwe stijl: %d overlays met 3D, dwarsprofiel en zijaanzicht", picture("draws_nieuw.txt"))
    Scr.settings.style = "dark"
    picture("draws_nieuw_donker.txt")
    vehicle.spec_earthworks.autos = { mode = 3, depth = "on", tilt = "ready" }
    picture("draws_nieuw_auto.txt")
    vehicle.spec_earthworks.autos = { mode = 0, depth = "off", tilt = "off" }
    Scr.settings.layout, Scr.settings.slots = 2, { "plan", "cutfill", "view3d" }
    vehicle.spec_earthworks.offset = -0.4
    picture("draws_nieuw_2vakken.txt")
    vehicle.spec_earthworks.offset = 0
    Scr.settings.style, Scr.settings.layout = "light", 1
    Scr.settings.slots[1] = "view3d"
    picture("draws_nieuw_3d_schuin.txt")
    Scr.settings.yaw, Scr.settings.tilt = 140, 25
    Scr.settings.slots = { "view3d", "section", "profile" }
    Earthworks.pinned = "TF:2"
    picture("draws_nieuw_3d_put.txt")
    Earthworks.pinned = nil
    Scr.settings.slots = { "section", "section", "profile" }
    picture("draws_nieuw_dwars.txt")
    Scr.settings.slots = { "profile", "section", "profile" }
    picture("draws_nieuw_zij.txt")
    vehicle.spec_earthworks.loggedIn = false
    picture("draws_nieuw_inlog.txt")
    vehicle.spec_earthworks.loggedIn = true
    Earthworks.points, Earthworks.shift, Earthworks.bench = {}, 0, { on = false, main = 0, cross = 0 }
    defaults()
    Earthworks.onDraw(vehicle)
    assert(Scr.C.sky[1] == Scr.hex("8f7140")[1] and Scr.C.soil == nil, "het gele scherm houdt kleuren van de nieuwe stijl over")
    log("nieuwe stijl: menu, aanzichten, overlays, tegels, offsets, diepte en helling, dashboard en bewaren werken")

    -- 8m. AUTO: een kraan met echte draaipunten (bovenwagen, giek, arm, bak, kantelen, draaien). De bak hangt met natuurkunde
    -- aan de arm en loopt een beeld achter. Alleen de arm beweegt met de hand; de snijkant moet op het ontwerp blijven.
    do
        local Autos, clockBefore = EarthworksAutos, g_time
        local function kin(parent, t, r) return { kin = true, parent = parent, t = t, r = r or { 0, 0, 0 } } end
        local function turn(r, x, y, z) -- eerst om z, dan om y, dan om x
            local c, si = math.cos(r[3]), math.sin(r[3])
            x, y = x * c - y * si, x * si + y * c
            c, si = math.cos(r[2]), math.sin(r[2])
            x, z = x * c + z * si, z * c - x * si
            c, si = math.cos(r[1]), math.sin(r[1])
            return x, y * c - z * si, y * si + z * c
        end
        local function direction(n, x, y, z)
            if n.snap then local a = n.snap return a[1][1] * x + a[2][1] * y + a[3][1] * z, a[1][2] * x + a[2][2] * y + a[3][2] * z, a[1][3] * x + a[2][3] * y + a[3][3] * z end
            x, y, z = turn(n.r, x, y, z)
            if n.parent then return direction(n.parent, x, y, z) end
            return x, y, z
        end
        local function point(n, x, y, z)
            if n.snap then local dx, dy, dz = direction(n, x, y, z) return n.snap.o[1] + dx, n.snap.o[2] + dy, n.snap.o[3] + dz end
            x, y, z = turn(n.r, x, y, z)
            x, y, z = x + n.t[1], y + n.t[2], z + n.t[3]
            if n.parent then return point(n.parent, x, y, z) end
            return x, y, z
        end
        local old = { getWorldTranslation, localToWorld, worldToLocal, localDirectionToWorld }
        getWorldTranslation = function(n) if n.kin then return point(n, 0, 0, 0) end return old[1](n) end
        localToWorld = function(n, ...) if n.kin then return point(n, ...) end return old[2](n, ...) end
        worldToLocal = function(n, x, y, z)
            if not n.kin then return old[3](n, x, y, z) end
            local ox, oy, oz = point(n, 0, 0, 0)
            local out = {}
            for i = 1, 3 do
                local ax, ay, az = direction(n, i == 1 and 1 or 0, i == 2 and 1 or 0, i == 3 and 1 or 0)
                out[i] = (x - ox) * ax + (y - oy) * ay + (z - oz) * az
            end
            return out[1], out[2], out[3]
        end
        localDirectionToWorld = function(n, ...) if n.kin then return direction(n, ...) end return old[4](n, ...) end
        function getRotation(n) return n.r[1], n.r[2], n.r[3] end
        function setRotation(n, x, y, z) n.r = { x, y, z } end
        local commits = 0
        Cylindered = { setAbsoluteToolRotation = function(_, tool, want) -- zoals het spel: binnen de eindstanden, en minder dan 0,0001 telt niet
            want = math.max(tool.rotMin or -99, math.min(tool.rotMax or 99, want))
            if math.abs(want - tool.node.r[tool.rotationAxis]) > 0.0001 then tool.node.r[tool.rotationAxis], commits = want, commits + 1 end
        end }
        local function crane(tilting)
            local v = { isServer = true, isClient = true, rootNode = kin(nil, { 0, 100, 0 }, { 0, 0.4, 0 }) }
            local rad = math.rad
            local function tool(node, axis, lo, hi) return { node = node, rotationAxis = axis, rotMin = lo, rotMax = hi, rotSpeed = 1, move = 0 } end
            local swing = tool(kin(v.rootNode, { 0, 1.5, 0 }), 2)
            local boom = tool(kin(swing.node, { 0, 0.5, 0.5 }, { rad(-34.4), 0, 0 }), 1, rad(-70), rad(30))
            local stick = tool(kin(boom.node, { 0, 0, 5.7 }, { 0, math.pi / 2, rad(95) }), 3, rad(20), rad(160))
            local curl = tool(kin(stick.node, { -2.9, 0, 0 }, { 0, 0, rad(-61) }), 3, rad(-150), rad(60))
            local joint = kin(curl.node, { 0, 0, 0 })
            local function machineOf(tools, extra)
                extra.getMovingToolByNode = function(_, node) for _, t in ipairs(tools) do if t.node == node then return t end end end
                extra.getIsMovingToolActive = function() return true end
                extra.spec_cylindered = { cylinderedInputDirtyFlag = 4 }
                return extra
            end
            machineOf({ swing, boom, stick, curl }, v)
            local rotor = { isRotor = true, input = kin(nil, { 0, 0, 0 }) }
            local tilt, spin, under = nil, nil, joint
            if tilting then
                tilt = tool(kin(rotor.input, { 0, -0.3, 0 }, { rad(4), 0, 0 }), 1, rad(-45), rad(45))
                spin = tool(kin(tilt.node, { 0, -0.3, 0 }), 2)
                under = kin(spin.node, { 0, 0, 0 })
                machineOf({ tilt, spin }, rotor)
            end
            local digger = machineOf({}, { input = kin(nil, { 0, 0, 0 }) })
            local rim = kin(digger.input, { 0.9, tilting and -1 or -1.6, 0 }, { 0, math.pi / 2, 0 })
            digger.spec_machine = { enabled = true, workArea = { rootNode = rim, areaNodes = { kin(rim, { 0.75, 0, 0 }), kin(rim, { -0.75, 0, 0 }) }, width = 1.5 } }
            local function attach(parent, child, at)
                parent.spec_attacherJoints = { attacherJoints = { {}, { jointTransform = at } } }
                parent.getImplementByObject = function(_, object) return object == child and { jointDescIndex = 2, inputJointDescIndex = 1 } or nil end
                child.spec_attachable, child.getAttacherVehicle = { inputAttacherJoints = { { node = child.input } } }, function() return parent end
                child.settle = function()
                    child.input.snap = { o = { point(at, 0, 0, 0) }, { direction(at, 1, 0, 0) }, { direction(at, 0, 1, 0) }, { direction(at, 0, 0, 1) } }
                end
                child.settle()
            end
            if tilting then attach(v, rotor, joint) attach(rotor, digger, under) else attach(v, digger, joint) end
            v.getChildVehicles = function() return { v, digger } end
            v.getIsEntered = function() return true end
            v.raiseDirtyFlags = function(_, flag) v.dirty = flag end
            v.spec_earthworks = { on = true, loggedIn = true, offset = 0 }
            Autos.reset(v.spec_earthworks)
            v.tools = { swing = swing, boom = boom, stick = stick, curl = curl, tilt = tilt, spin = spin }
            -- één beeld: eerst de natuurkunde, dan de hendels en de hydrauliek van het spel, dan de mod. speeds in graden per seconde
            v.step = function(speeds, frames)
                for _ = 1, frames or 1 do
                    if tilting then rotor.settle() end
                    digger.settle()
                    for name, t in pairs(v.tools) do
                        t.move = speeds[name] and 1 or 0
                        t.node.r[t.rotationAxis] = t.node.r[t.rotationAxis] + rad(speeds[name] or 0) / 60
                    end
                    g_time = g_time + 1000 / 60
                    Earthworks.onUpdate(v, 1000 / 60)
                end
            end
            -- de snijkant als de natuurkunde bij is: links, midden, rechts boven het ontwerp, en de hoek van de tanden met het vlak
            v.look = function()
                if tilting then rotor.settle() end
                digger.settle()
                local m = Earthworks.measure(v)
                local e, f = m.edge, m.edge.forward
                local rise = m.design.heightAt(e.center[1] + f[1], e.center[3] + f[3]) - m.design.heightAt(e.center[1], e.center[3])
                return m.cut, math.deg(math.asin(-(f[2] - rise) / math.sqrt(1 + rise * rise))), e.center
            end
            return v
        end
        local getDesigns, level = Earthworks.getDesigns, 0
        local design = { id = "helling", name = "Helling", outline = {}, heightAt = function(x, z) return level + 0.05 * x + 0.08 * z end }
        Earthworks.getDesigns = function() return { design } end
        Scr.settings.style = "light"
        local function above(v, height) -- het ontwerp zo ver onder de snijkant leggen
            level = 0
            level = v.look().center - height
        end
        local function worst(cut) return math.max(math.abs(cut.left), math.abs(cut.center), math.abs(cut.right)) end

        -- diepte en kantelen: arm naar binnen, giek, bak en kantelstuk volgen
        local v = crane(true)
        local spec = v.spec_earthworks
        above(v, 0.25)
        v.step({ stick = 20 }, 3)
        assert(commits == 0 and spec.autos.depth == "off", "AUTO stuurt terwijl hij uit staat")
        spec.autos.mode = 3
        v.step({}, 3)
        assert(commits == 0 and spec.autos.depth == "ready" and spec.autos.tilt == "ready", "AUTO wacht niet op de arm: " .. spec.autos.depth .. spec.autos.tilt)
        local _, held, from = v.look()
        v.step({ stick = 20 }, 90)
        assert(spec.autos.depth == "on" and spec.autos.tilt == "on", "AUTO pakt niet aan: " .. spec.autos.depth .. " " .. spec.autos.tilt)
        local worstCut, worstAngle = 0, 0
        for _ = 1, 90 do
            v.step({ stick = 20 })
            local cut, angle = v.look()
            worstCut, worstAngle = math.max(worstCut, worst(cut)), math.max(worstAngle, math.abs(angle - held))
        end
        local _, _, to = v.look()
        local path = math.sqrt((to[1] - from[1]) ^ 2 + (to[3] - from[3]) ^ 2)
        log("AUTO: %.1f m langs een helling getrokken, hooguit %.1f mm van het ontwerp, bakhoek hooguit %.2f graden anders", path, worstCut * 1000, worstAngle)
        assert(path > 1.5 and worstCut < 0.003 and worstAngle < 0.5, "AUTO houdt het ontwerp niet")
        -- loslaten: niets beweegt; zelf de giek bewegen gaat voor
        v.step({}, 2)
        commits = 0
        v.step({}, 30)
        assert(commits == 0 and spec.autos.depth == "ready", "AUTO beweegt zonder arm")
        local before = v.tools.boom.node.r[1]
        v.step({ boom = -10, stick = 10 }, 30)
        assert(math.abs(v.tools.boom.node.r[1] - before + math.rad(5)) < 1e-6 and spec.autos.depth == "ready", "de giek zelf bewegen gaat niet voor")
        -- buiten bereik: boven 0,4 m geen diepte, tot 1 m wel kantelen
        above(v, 0.8)
        v.step({ stick = -10 }, 5)
        assert(spec.autos.depth == "ready" and spec.autos.tilt == "on", "bereik van diepte en kantelen")
        above(v, 2)
        v.step({ stick = -10 }, 5)
        assert(spec.autos.tilt == "ready", "kantelen te ver van het ontwerp")
        -- een gekozen bakhoek
        above(v, 0.05)
        spec.autos.attack = 15
        v.step({ stick = -8 }, 120)
        local cut, angle = v.look()
        assert(math.abs(angle - 15) < 0.5 and worst(cut) < 0.003, string.format("bakhoek %.2f, %.4f m van het ontwerp", angle, worst(cut)))
        -- zonder kantelstuk: diepte werkt (de laagste hoek op het ontwerp), kantelen kan niet
        local fixed = crane(false)
        above(fixed, 0.1)
        fixed.spec_earthworks.autos.mode = 3
        fixed.step({ stick = 15 }, 90)
        cut = fixed.look()
        assert(fixed.spec_earthworks.autos.tilt == "block" and math.abs(math.min(cut.left, cut.right)) < 0.003, "vaste bak: " .. fixed.spec_earthworks.autos.tilt)
        -- een machine zonder losse arm (wiellader), en zonder ontwerp: niet klaar
        local loader = crane(false)
        local find = loader.getMovingToolByNode
        loader.getMovingToolByNode = function(self, node) return node ~= loader.tools.stick.node and find(self, node) or nil end
        loader.spec_earthworks.autos.mode = 1
        loader.step({}, 2)
        assert(loader.spec_earthworks.autos.depth == "block", "AUTO op een machine zonder arm")
        -- multiplayer: het vlak gaat van de speler naar de server, en die stuurt bij zonder dat er iemand op die pc in zit
        local stream = {}
        local function put(_, value) stream[#stream + 1] = value return value end
        local function get() return table.remove(stream, 1) end
        streamWriteBool, streamWriteFloat32, streamReadBool, streamReadFloat32 = put, put, get, get
        local client, host = crane(true), crane(true)
        above(client, 0.1)
        client.isServer, host.isClient = false, false
        client.spec_earthworks.autos.mode, client.spec_earthworks.autos.attack = 3, 10
        commits = 0
        client.step({ stick = 20 }, 2)
        assert(commits == 0 and client.spec_earthworks.autos.depth == "on", "een medespeler beweegt de giek zelf")
        assert(client.dirty == 4, "er wordt niets verstuurd")
        Earthworks.onWriteUpdateStream(client, 1, { getIsServer = function() return true end })
        Earthworks.onReadUpdateStream(host, 1, 0, { getIsServer = function() return false end })
        local sent, got = client.spec_earthworks.autosTarget, host.spec_earthworks.autosTarget
        assert(#stream == 0 and got ~= nil and got.left == sent.left and got.gz == sent.gz and got.attack == 10 and got.tilt, "het vlak komt niet goed aan")
        host.step({ stick = 20 }, 20)
        assert(commits > 0, "de server stuurt niet bij")
        host.step({ stick = 20 }, 20)
        commits = 0
        host.step({ stick = 20 }, 5)
        assert(commits == 0, "de server stuurt door zonder nieuw vlak")
        -- terug
        Earthworks.getDesigns, g_time = getDesigns, clockBefore
        defaults()
        getWorldTranslation, localToWorld, worldToLocal, localDirectionToWorld = old[1], old[2], old[3], old[4]
        log("AUTO: overnemen, voorrang, bereik, bakhoek, zonder kantelstuk en multiplayer werken")
    end

    -- 9. zonder TerraFarm: geen tekst, geen fout
    _G["FS25_0_TerraFarm"] = nil
    for _, l in ipairs(listeners) do l:deleteMap() end
    draws = {}
    Earthworks.onDraw(vehicle)
    assert(#draws > 50, "zonder TerraFarm wordt er niets meer getekend")
    log("zonder TerraFarm: %d overlays, geen fout", #draws)

    -- 10. van buitenaf: het werkscherm in een hoek (standaard rechtsonder, 28 % breed); uit = niets
    draws = {}
    vehicle.spec_enterable.activeCamera.isInside = false
    Earthworks.onDraw(vehicle)
    assert(#draws > 50, "van buitenaf geen scherm in de hoek")
    for _, d in ipairs(draws) do
        assert(d.x > 0.69 and d.x + d.w < 0.99 and d.y > 0.24 and d.y + d.h < 0.54,
            string.format("van buitenaf buiten de hoek getekend: %.3f %.3f %.3f %.3f", d.x, d.y, d.w, d.h))
    end
    save("draws_buiten.txt")
    Scr.settings.corner = "off"
    draws = {}
    Earthworks.onDraw(vehicle)
    assert(#draws == 0, "van buitenaf getekend terwijl de hoek uit staat")
    defaults()
    Earthworks.onStopMotor(vehicle)
    assert(spec.on == false and screenNode.visible == false and spec.loggedIn == false, "motor uit: scherm uit en uitgelogd")
    log("TerraFarm %d keer om de snijkant gevraagd", scans)

    -- 11. talen: alles wat in het Engels of Duits op het scherm kwam is vertaald, behalve namen
    local names = {}
    for str in pairs(untranslated) do names[#names + 1] = str end
    table.sort(names)
    log("onvertaald (namen): %s", table.concat(names, " | "))
    local allowed = { ["Trimble Earthworks"] = true, ENGLISH = true, NEDERLANDS = true, DEUTSCH = true, OK = true, -- en de namen hier
        AFWERKBAK = true, Afwerkbak = true, BUCKET02 = true, Bucket02 = true, LAADBAK = true, Bouwput = true, ["WBB Alignment"] = true, ["Ebene hier"] = true, ["Gefälle A-B"] = true,
        TERRAFARM = true, EARTHASSIST = true, DASHBOARD = true, STATUS = true, Trimble = true, Earthworks = true }
    for _, str in ipairs(names) do
        assert(allowed[str], "niet vertaald: " .. str)
    end
end, debug.traceback)

log(ok and "KLAAR: alle controles goed" or ("FOUT: " .. tostring(err)))
local f = assert(io.open(OUT .. "report.txt", "w"))
f:write(table.concat(report, "\n"), "\n")
f:close()
