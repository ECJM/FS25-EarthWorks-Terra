--
-- EarthworksAutos: de AUTO-functie van de nieuwe schermstijl, naar Autos van Trimble Earthworks. De machinist beweegt alleen
-- de arm; AUTO houdt met giek en bak de snijkant op het ontwerp (diepte) en zet hem met het kantelstuk in de dwarshelling
-- (kantelen). Zelf de giek, de bak of het kantelstuk bewegen gaat altijd voor.
-- In multiplayer beweegt alleen de server de giek: de speler stuurt het vlak onder de bak, de server rekent en stuurt bij.
--
EarthworksAutos = {}
local Autos = EarthworksAutos

Autos.MODES = { [0] = "UIT", "DIEPTE", "KANTELEN", "DIEPTE EN KANTELEN" }
Autos.DEPTH_RANGE = 0.4               -- m: zo dicht bij het ontwerp neemt de diepte het over (Trimble)
Autos.TILT_RANGE  = 1                 -- m: en zo dicht bij het kantelen (Trimble)
Autos.DEPTH_SPEED = 0.3               -- m/s: zo snel glijdt de snijkant naar het ontwerp
Autos.ANGLE_SPEED = math.rad(20)      -- rad/s: zo snel draait de bak naar de gekozen hoek of dwarshelling
Autos.ATTACK_MIN, Autos.ATTACK_MAX, Autos.ATTACK_STEP = -10, 45, 5 -- graden
Autos.TIMEOUT     = 500               -- ms: een vlak van de speler dat ouder is telt niet meer
local KEYS = { "left", "center", "right" }

function Autos.reset(spec)
    spec.autos = { mode = 0, attack = spec.autos ~= nil and spec.autos.attack or nil, depth = "off", tilt = "off" }
    spec.autosTarget = nil
end

-- =====================================================================================================================
-- DE MACHINE: welke draaipunten zitten er tussen het onderstel en de snijkant
-- =====================================================================================================================
-- De as waar een draaipunt om draait, in de wereld: gemeten door het even te draaien, dus goed voor elke stand van de node
local function axisOf(tool)
    local r, before, h = { getRotation(tool.node) }, {}, 0.01
    for i = 1, 3 do
        before[i] = { localDirectionToWorld(tool.node, i == 1 and 1 or 0, i == 2 and 1 or 0, i == 3 and 1 or 0) }
    end
    r[tool.rotationAxis] = r[tool.rotationAxis] + h
    setRotation(tool.node, r[1], r[2], r[3])
    local ax, ay, az = 0, 0, 0
    for i = 1, 3 do
        local a, bx, by, bz = before[i], localDirectionToWorld(tool.node, i == 1 and 1 or 0, i == 2 and 1 or 0, i == 3 and 1 or 0)
        ax, ay, az = ax + a[2] * bz - a[3] * by, ay + a[3] * bx - a[1] * bz, az + a[1] * by - a[2] * bx
    end
    r[tool.rotationAxis] = r[tool.rotationAxis] - h
    setRotation(tool.node, r[1], r[2], r[3])
    local len = math.sqrt(ax * ax + ay * ay + az * az)
    return ax / len, ay / len, az / len
end

-- Van de snijkant terug naar de machine: links = de draaipunten (machine eerst), hops = de koppelingen onderweg, en welk
-- draaipunt de giek, arm, bak en het kantelstuk is. nil als de machine geen giek, arm en bak heeft (een wiellader).
function Autos.rig(self, m)
    if m.machine == nil or m.node == nil then
        return nil
    end
    local rig = { links = {}, hops = {}, node = m.node, points = {} }
    local vehicle, node = m.machine, m.node
    while true do
        while node ~= nil and node ~= 0 do
            local tool = vehicle.getMovingToolByNode ~= nil and vehicle:getMovingToolByNode(node) or nil
            if tool ~= nil and tool.rotSpeed ~= nil and vehicle:getIsMovingToolActive(tool) then
                table.insert(rig.links, 1, { vehicle = vehicle, tool = tool })
            end
            node = getParent(node)
        end
        if vehicle == self then
            break
        end
        local parent = vehicle.getAttacherVehicle ~= nil and vehicle:getAttacherVehicle() or nil
        local implement = parent ~= nil and parent:getImplementByObject(vehicle) or nil
        if implement == nil or implement.attachingIsInProgress then
            return nil
        end
        local joint = parent.spec_attacherJoints.attacherJoints[implement.jointDescIndex]
        rig.hops[#rig.hops + 1] = { vehicle.spec_attachable.inputAttacherJoints[implement.inputJointDescIndex].node, joint.jointTransform }
        vehicle, node = parent, joint.jointTransform
    end
    -- giek, arm en bak draaien om assen die opzij wijzen; de bovenwagen draait om een as omhoog
    local ux, uy, uz = localDirectionToWorld(self.rootNode, 0, 1, 0)
    local sx, sy, sz, pitch = nil, nil, nil, {}
    for i, link in ipairs(rig.links) do
        if link.vehicle == self then
            local x, y, z = axisOf(link.tool)
            if sx == nil and math.abs(x * ux + y * uy + z * uz) < 0.5 then
                sx, sy, sz = x, y, z
            end
            if sx ~= nil and math.abs(x * sx + y * sy + z * sz) > 0.9 then
                pitch[#pitch + 1] = i
            end
        end
    end
    if #pitch < 3 then
        return nil
    end
    rig.boom, rig.stick, rig.curl = rig.links[pitch[1]], rig.links[pitch[#pitch - 1]], rig.links[pitch[#pitch]]
    for i = pitch[#pitch] + 1, #rig.links do -- het kantelen zit boven het draaien en heeft een eindstand
        local tool = rig.links[i].tool
        if tool.rotMin ~= nil and tool.rotMax ~= nil then
            rig.tilt = rig.links[i]
            break
        end
    end
    local e = m.edge
    for _, key in ipairs(KEYS) do
        rig.points[key] = { worldToLocal(m.node, e[key][1], e[key][2], e[key][3]) }
    end
    rig.points.ahead = { worldToLocal(m.node, e.center[1] + e.forward[1], e.center[2] + e.forward[2], e.center[3] + e.forward[3]) }
    return rig
end

-- Een punt van de bak in de wereld, via de koppelingen. De bak hangt met natuurkunde aan de arm en loopt een beeld achter;
-- via de koppelingen staat hij meteen waar hij hoort.
local function pointOf(rig, key)
    local p = rig.points[key]
    local x, y, z = localToWorld(rig.node, p[1], p[2], p[3])
    for _, hop in ipairs(rig.hops) do
        x, y, z = worldToLocal(hop[1], x, y, z)
        x, y, z = localToWorld(hop[2], x, y, z)
    end
    return x, y, z
end

-- =====================================================================================================================
-- HET VLAK: de hoogte van het doel onder de snijkant en de helling daar
-- =====================================================================================================================
function Autos.target(self, m)
    local spec = self.spec_earthworks
    if m == nil or m.design == nil or m.cut.center == nil then
        return nil
    end
    local a, c, h = spec.autos, m.edge.center, 0.1
    local y = Earthworks.heightAt(m.design, c[1], c[3])
    local function slope(dx, dz)
        local y1, y0 = Earthworks.heightAt(m.design, c[1] + dx, c[3] + dz), Earthworks.heightAt(m.design, c[1] - dx, c[3] - dz)
        if y1 == nil and y0 == nil then
            return 0
        end
        return ((y1 or y) - (y0 or y)) / ((y1 ~= nil and y0 ~= nil) and 2 * h or h)
    end
    local t = { x = c[1], z = c[3], gx = slope(h, 0), gz = slope(0, h), depth = a.mode ~= 2, tilt = a.mode ~= 1, attack = a.attack, time = g_time }
    for _, key in ipairs(KEYS) do
        local p = m.edge[key]
        t[key] = m.cut[key] ~= nil and p[2] - m.cut[key] or c[2] - m.cut.center + t.gx * (p[1] - c[1]) + t.gz * (p[3] - c[3])
    end
    return t
end

-- Zo ver ligt de snijkant boven het doel: { left, center, right }, het laagste punt, en het verschil rechts - links als helling
local function clearance(rig, t)
    local cx, cy, cz = pointOf(rig, "center")
    local up = t.gx * (cx - t.x) + t.gz * (cz - t.z)
    local lx, ly, lz = pointOf(rig, "left")
    local rx, ry, rz = pointOf(rig, "right")
    local l, r = ly - t.left - up, ry - t.right - up
    local width = math.sqrt((rx - lx) ^ 2 + (ry - ly) ^ 2 + (rz - lz) ^ 2)
    return math.min(l, cy - t.center - up, r), (r - l) / math.max(width, 0.1)
end

-- De hoek van de bak met het vlak, gezien vanaf de machine (een hele cirkel), en of de tanden naar de machine wijzen
local function bucketAngle(self, rig, t)
    local mx, _, mz = getWorldTranslation(self.rootNode)
    local cx, cy, cz = pointOf(rig, "center")
    local ax, ay, az = pointOf(rig, "ahead")
    local ux, uz = cx - mx, cz - mz
    local len = math.max(math.sqrt(ux * ux + uz * uz), 0.01)
    local dx, dz = ax - cx, az - cz
    local out = (dx * ux + dz * uz) / len
    return math.atan2(ay - cy - t.gx * dx - t.gz * dz, out), out < 0
end

local function wrap(a)
    return (a + math.pi) % (2 * math.pi) - math.pi
end

-- =====================================================================================================================
-- STUREN
-- =====================================================================================================================
-- Draait een draaipunt zo dat error() nul wordt, binnen zijn eindstanden. least: zoveel moet een radiaal minstens uitmaken,
-- anders helpt dit draaipunt hier niet (een bak die een kwartslag gedraaid is).
local function solve(link, error, least)
    local tool, r = link.tool, { getRotation(link.tool.node) }
    local axis = tool.rotationAxis
    local function set(v)
        r[axis] = v
        setRotation(tool.node, r[1], r[2], r[3])
    end
    local a, e = r[axis], error()
    set(a + 0.01)
    local slope = (error() - e) / 0.01
    if math.abs(slope) < least then
        set(a)
        return
    end
    for _ = 1, 3 do
        a = math.clamp(a - e / slope, tool.rotMin or -math.huge, tool.rotMax or math.huge)
        set(a)
        e = error()
    end
end

local function rotationOf(link)
    return (select(link.tool.rotationAxis, getRotation(link.tool.node)))
end

local function towards(value, goal, step)
    return value + math.clamp(goal - value, -step, step)
end

-- Eén beeld AUTO: bepaalt de toestand van diepte en kantelen, en stuurt op de server de giek, bak en het kantelstuk bij.
-- shortcut: geen grens aan de snelheid van de giek; een heel snelle arm laat hem sneller bewegen dan de machine echt kan.
function Autos.drive(self, rig, t, dt)
    local spec = self.spec_earthworks
    local a, last, easy = spec.autos, spec.autosLast or {}, self.spec_cylindered.easyArmControl
    easy = easy ~= nil and easy.state and easy or nil
    local now = {}
    for _, link in ipairs(rig.links) do
        now[link.tool] = rotationOf(link)
    end
    local function moved(link) -- ook het uitlopen nadat de speler loslaat; bij een medespeler beweegt de server de giek
        return self.isServer and last[link.tool] ~= nil and math.abs(now[link.tool] - last[link.tool]) > 1e-5
    end
    -- stuurt de speler dit draaipunt zelf? Met de makkelijke giekbesturing van het spel bewegen giek en arm samen; dan telt de hendel
    local function byHand(link, easyNode)
        local tool = easyNode ~= nil and self:getMovingToolByNode(easyNode) or link.tool
        return math.abs(tool.move or 0) > 0.01 or (easyNode == nil and moved(link))
    end
    local boom = byHand(rig.boom, easy ~= nil and easy.targetNodeY or nil)
    local stick = byHand(rig.stick, easy ~= nil and easy.targetNodeZ or nil)
    local high, roll = clearance(rig, t)
    a.depth, a.tilt = "off", "off"
    if t.depth then
        a.depth = (math.abs(high) <= Autos.DEPTH_RANGE and stick and not boom and not byHand(rig.curl)) and "on" or "ready"
    end
    if t.tilt then
        a.tilt = rig.tilt == nil and "block"
            or (math.abs(high) <= Autos.TILT_RANGE and (stick or boom) and not byHand(rig.tilt)) and "on" or "ready"
    end
    local angle, inward = bucketAngle(self, rig, t)
    local hold = spec.autosHold
    if a.depth ~= "on" then
        spec.autosHold = nil
    elseif hold == nil then -- de bak houdt de hoek die hij bij het begin had, tenzij er een hoek gekozen is
        hold = { high = high, angle = angle, goal = angle }
        spec.autosHold = hold
    end
    if self.isServer and (a.depth == "on" or a.tilt == "on") then
        local seconds, driven = dt * 0.001, {}
        local wantRoll = towards(roll, 0, Autos.ANGLE_SPEED * seconds)
        if a.depth == "on" then
            local goal = hold.goal
            if t.attack ~= nil then -- + = de achterkant van de bak omhoog
                goal = inward and math.rad(t.attack) - math.pi or -math.rad(t.attack)
            end
            hold.angle = hold.angle + math.clamp(wrap(goal - hold.angle), -Autos.ANGLE_SPEED * seconds, Autos.ANGLE_SPEED * seconds)
            hold.high = towards(hold.high, 0, Autos.DEPTH_SPEED * seconds)
            driven[1], driven[2] = rig.boom, rig.curl
        end
        if a.tilt == "on" then
            driven[#driven + 1] = rig.tilt
        end
        for _ = 1, 2 do -- ze werken op elkaar door: twee rondes
            if a.depth == "on" then
                solve(rig.curl, function() return wrap((bucketAngle(self, rig, t)) - hold.angle) end, 0.5)
            end
            if a.tilt == "on" then
                solve(rig.tilt, function() local _, value = clearance(rig, t) return value - wantRoll end, 0.3)
            end
            if a.depth == "on" then
                solve(rig.boom, function() return (clearance(rig, t)) - hold.high end, 0.5)
            end
        end
        if a.depth == "on" then -- een eindstand bereikt: verder vanaf waar de bak echt is
            hold.high, hold.angle = clearance(rig, t), (bucketAngle(self, rig, t))
        end
        for _, link in ipairs(driven) do
            local tool, want = link.tool, rotationOf(link)
            local r = { getRotation(tool.node) }
            r[tool.rotationAxis] = now[tool]
            setRotation(tool.node, r[1], r[2], r[3])
            Cylindered.setAbsoluteToolRotation(link.vehicle, tool, want)
            tool.networkDirtyNextFrame = true -- zoals het spel zelf: ook de eindstand komt bij de andere spelers aan
        end
    end
    spec.autosLast = last
    for _, link in ipairs(rig.links) do
        last[link.tool] = rotationOf(link)
    end
end

-- Elk beeld, na de hydrauliek van het spel
function Autos.update(self, dt)
    local spec = self.spec_earthworks
    local a, m = spec.autos, nil
    if self.isClient and self:getIsEntered() then
        local armed = a.mode ~= 0 and self.spec_cylindered ~= nil and spec.on and spec.loggedIn and EarthworksScreen.modern() ~= nil
        if armed then
            m = Earthworks.measure(self)
        end
        local t = armed and Autos.target(self, m) or nil
        if not self.isServer and (t ~= nil or spec.autosTarget ~= nil) then
            spec.autosSend = true -- lift mee met de hendels van het spel: een voertuig heeft een beperkt aantal eigen vlaggen
            self:raiseDirtyFlags(self.spec_cylindered.cylinderedInputDirtyFlag)
        end
        spec.autosTarget = t
        a.depth, a.tilt = armed and a.mode ~= 2 and "block" or "off", armed and a.mode ~= 1 and "block" or "off"
    end
    local t = spec.autosTarget
    if t == nil or g_time - t.time > Autos.TIMEOUT then
        spec.autosRig, spec.autosHold, spec.autosLast = nil, nil, nil
        return
    end
    -- de draaipunten vier keer per seconde opzoeken: er kan een andere bak aan hangen
    if spec.autosRig == nil or g_time - spec.autosRigTime > 250 or not entityExists(spec.autosRig.node) then
        m = m or Earthworks.measure(self)
        spec.autosRig, spec.autosRigTime = m ~= nil and Autos.rig(self, m) or nil, g_time
    end
    if spec.autosRig ~= nil then
        Autos.drive(self, spec.autosRig, t, dt)
    end
end

-- =====================================================================================================================
-- MULTIPLAYER: het vlak van de speler naar de server
-- =====================================================================================================================
local NUMBERS = { "x", "z", "gx", "gz", "left", "center", "right" }

function Autos.write(self, streamId, connection)
    local spec = self.spec_earthworks
    if connection:getIsServer() and streamWriteBool(streamId, spec.autosSend == true) then
        spec.autosSend = false
        local t = spec.autosTarget
        if streamWriteBool(streamId, t ~= nil) then
            for _, key in ipairs(NUMBERS) do
                streamWriteFloat32(streamId, t[key])
            end
            streamWriteBool(streamId, t.depth)
            streamWriteBool(streamId, t.tilt)
            if streamWriteBool(streamId, t.attack ~= nil) then
                streamWriteFloat32(streamId, t.attack)
            end
        end
    end
end

function Autos.read(self, streamId, connection)
    if connection:getIsServer() or not streamReadBool(streamId) then
        return
    end
    local t = nil
    if streamReadBool(streamId) then
        t = { time = g_time }
        for _, key in ipairs(NUMBERS) do
            t[key] = streamReadFloat32(streamId)
        end
        t.depth, t.tilt = streamReadBool(streamId), streamReadBool(streamId)
        if streamReadBool(streamId) then
            t.attack = streamReadFloat32(streamId)
        end
    end
    self.spec_earthworks.autosTarget = t
end
