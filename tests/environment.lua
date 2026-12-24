-- Fake game environment: just enough of DST to really run modmain.lua.
-- Strings, tree validation, planar damage, the shockwave and inventory searches come from vanilla itself.
GLOBAL = _G

local function Load(source, name)
    return assert(loadstring(source, "@" .. name))
end

-- require: the mod first, then vanilla, just like in the game.
table.insert(package.loaders, 2, function(name)
    local path = "scripts/" .. name .. ".lua"
    local source = read_mod(path) or read_vanilla(path)
    return source and Load(source, path) or ("\n\tnot found: " .. path)
end)

-- Everything the mod or vanilla prints, so tests can look for "FIXME:".
output = {}
function print(...)
    local t = {}
    for i = 1, select("#", ...) do t[i] = tostring((select(i, ...))) end
    output[#output + 1] = table.concat(t, "\t")
end

-- Finds a top-level function in a vanilla file.
local function VanillaFunction(path, header)
    local source = read_vanilla(path):gsub("\r\n", "\n")
    local start = assert(source:find("\n" .. header, 1, true), header .. " not found in " .. path)
    local _, stop = source:find("\nend\n", start, true)
    return source:sub(start, stop)
end

-- Game helper functions -------------------------------------------------------------
function math.clamp(v, min, max) return math.max(min, math.min(max, v)) end
function table.contains(t, v)
    for _, x in pairs(t) do if x == v then return true end end
    return false
end
function table.invert(t)
    local r = {}
    for k, v in pairs(t) do r[v] = k end
    return r
end
function GetTableSize(t)
    local n = 0
    for _ in pairs(t) do n = n + 1 end
    return n
end
function sorted_keys(t)
    local s = {}
    for k in pairs(t) do s[#s + 1] = k end
    table.sort(s, function(a, b) return tostring(a) < tostring(b) end)
    return s
end
function orderedPairs(t)
    local s, i = sorted_keys(t), 0
    return function()
        i = i + 1
        if s[i] ~= nil then return s[i], t[s[i]] end
    end
end
function Vector3(x, y, z)
    return {
        x = x, y = y, z = z,
        Get = function(v) return v.x, v.y, v.z end,
        GetPosition = function(v) return v end,
    }
end

-- Game globals ----------------------------------------------------------------------
TWOPI             = 2 * math.pi
EQUIPSLOTS        = { HANDS = "hands" }
ACTIONS_MAP_REMAP = {}
ACTIONS           = {}
for _, id in ipairs({ "CHOP", "MINE", "DIG", "HAMMER", "NET", "REPAIR", "USE_WEREFORM_SKILL" }) do
    ACTIONS[id] = { id = id, code = id }
end
WALKABLEPLATFORM_TAGS = { "walkableplatform" }
TUNING = {
    AXE_DAMAGE = 27.2, WATERPROOFNESS_ABSOLUTE = 1, WATERPROOFNESS_LARGE = .7, MAX_WALKABLE_PLATFORM_RADIUS = 4,
    SKILLS = { WOODIE = { QUICKPICK_TIMEOUT = {}, WEREMETER = {}, BEAVER_WORK_MULTIPLIER = { MINE = 2.5, CHOP = 1.8 } } },
}
TheNet       = { IsDedicated = function() return false end }
kv           = {}
TheGenericKV = { GetKV = function(_, k) return kv[k] end }

function Action(t) return t or {} end
function ActionHandler(action, state) return { action = action, state = state } end
function BufferedAction(doer, target, action, invobject, pos)
    local act = { doer = doer, target = target, action = action, invobject = invobject, pos = pos }
    function act:GetActionString()
        if self.doer.ActionStringOverride then return self.doer:ActionStringOverride(self) end
        return self.action.str
    end
    return act
end
function net_tinybyte(inst, _, dirty)
    local value = 0
    return {
        value = function() return value end,
        set = function(_, new)
            assert(new >= 0 and new <= 7, "out of range")
            if new ~= value then
                value = new
                inst:PushEvent(dirty)
            end
        end,
    }
end

-- A world on one line: x decides what kind of place it is.
PLACES = { START = 0, LAND = 100, NO_TELEPORT = 500, NO_CAVE_IN = 700, OCEAN = 900 }
no_teleport_from_start = false
TheWorld = {
    ismastersim = true,
    Map = {
        IsLandTileAtPoint = function(_, x) return x ~= PLACES.OCEAN end,
        IsDockAtPoint = function() return false end,
        NodeAtPointHasTag = function(_, x, _, _, tag)
            assert(TheWorld.ismastersim, "only the server may use this")
            return x == PLACES.NO_CAVE_IN and tag == "nocavein"
        end,
    },
}
function IsTeleportLinkingPermittedFromPoint(x)
    return x ~= PLACES.NO_TELEPORT and not (no_teleport_from_start and x == PLACES.START)
end

-- Real vanilla code.
Load(read_vanilla("scripts/class.lua"), "class.lua")()
Load(read_vanilla("scripts/strings.lua"), "strings.lua")()
Inventory = {}
Load(VanillaFunction("scripts/components/inventory.lua", "function Inventory:FindItem("), "inventory.lua")()
Load(VanillaFunction("scripts/components/inventory.lua", "function Inventory:FindItems("), "inventory.lua")()
SetUpGroundPounder = Load(
    VanillaFunction("scripts/prefabs/woodie.lua", "local function SetUpGroundPounder(") .. "return SetUpGroundPounder",
    "woodie.lua")()
Combat = {}
for _, name in ipairs({ "SetShouldAvoidAggro", "RemoveShouldAvoidAggro", "ShouldAggro" }) do
    Load(VanillaFunction("scripts/components/combat.lua", "function Combat:" .. name .. "("), "combat.lua")()
end
do
    local source = read_vanilla("scripts/constants.lua"):gsub("\r\n", "\n")
    Load(source:match("\nMATERIALS =\n(%b{})"):gsub("^", "MATERIALS = "), "constants.lua")()
    source = read_vanilla("scripts/componentactions.lua"):gsub("\r\n", "\n")
    local start = assert(source:find("\n        repairer = function(inst, doer, target, actions, right)\n", 1, true))
    local _, stop = source:find("\n        end,\n", start, true)
    RepairerActions = Load("return {" .. source:sub(start, stop) .. "}", "componentactions.lua")().repairer
end
function ProfileStatsSet() end

-- The mod keeps references to these, so tests replace what is behind them.
fake = {}
function FindPickupableItem(...) return fake.FindPickupableItem(...) end
function SpawnPrefab(...) return fake.SpawnPrefab(...) end

-- Other characters' trees are not part of this mod.
for name in read_vanilla("scripts/prefabs/skilltree_defs.lua"):gmatch('\n    "([%w_]+)",') do
    package.preload["prefabs/skilltree_" .. name] = function() return function() end end
end

-- Mod environment -------------------------------------------------------------------
hooks, component_hooks, class_hooks, component_actions, action_handlers = {}, {}, {}, {}, {}
modenv = {
    GLOBAL = _G, TUNING = TUNING, pairs = pairs, ipairs = ipairs, print = print, math = math, table = table,
    type = type, string = string, tostring = tostring, require = require,
    Asset = function(kind, path) return { type = kind, file = path } end,
    AddPrefabPostInit = function(prefab, fn)
        hooks[prefab] = hooks[prefab] or {}
        table.insert(hooks[prefab], fn)
    end,
    AddComponentPostInit = function(component, fn) component_hooks[component] = fn end,
    AddClassPostConstruct = function(class, fn) class_hooks[class] = fn end,
    AddAction = function(id, str, fn)
        local action = type(id) == "table" and id or { id = id, str = str, fn = fn }
        ACTIONS[action.id] = action
        return action
    end,
    AddComponentAction = function(kind, component, fn) component_actions[kind .. "/" .. component] = fn end,
    AddStategraphActionHandler = function(stategraph, handler)
        action_handlers[stategraph] = action_handlers[stategraph] or {}
        action_handlers[stategraph][handler.action] = handler
    end,
}
modenv.modimport = function(name)
    local path = name:find("%.lua$") and name or (name .. ".lua")
    local source = assert(read_mod(path), "modimport not found: " .. path)
    setfenv(Load(source, path), modenv)()
end

-- Flat copy of a table holding only plain values, used to find differences.
local function Flatten(t, path, out)
    for k, v in pairs(t) do
        local p = path .. "." .. tostring(k)
        if type(v) == "table" then Flatten(v, p, out) else out[p] = tostring(v) end
    end
    return out
end
local strings_before, tuning_before = Flatten(STRINGS, "STRINGS", {}), Flatten(TUNING, "TUNING", {})

modenv.modimport("modmain.lua")

defs = require("prefabs/skilltree_defs")
tree = defs.SKILLTREE_DEFS.woodie

function snapshot()
    local r = {}
    local function Add(...) r[#r + 1] = table.concat({ ... }, " ") end
    local function AddFlat(t, path)
        local flat = Flatten(t, path, {})
        for _, k in ipairs(sorted_keys(flat)) do
            if not flat[k]:find("^function") and not k:find("%.title$") and not k:find("%.desc$") then
                Add(k, "=", flat[k])
            end
        end
    end
    local function AddChanges(before, after)
        for _, k in ipairs(sorted_keys(after)) do
            if before[k] ~= after[k] then Add(k, "=", (after[k]:gsub("\n", "\\n"))) end
        end
    end
    Add("# Assets")
    for _, a in ipairs(modenv.Assets) do Add(a.type, a.file) end
    Add("# Hooks")
    for _, prefab in ipairs(sorted_keys(hooks)) do Add("prefab", prefab) end
    for _, component in ipairs(sorted_keys(component_hooks)) do Add("component", component) end
    for _, class in ipairs(sorted_keys(class_hooks)) do Add("class", class) end
    Add("# Events")
    for _, inst in ipairs({ new_woodie(), new_lucy() }) do
        for _, event in ipairs(sorted_keys(inst.listeners)) do
            Add(inst.prefab, event, #inst.listeners[event] .. "x")
        end
    end
    Add("# Actions")
    for _, id in ipairs(sorted_keys(ACTIONS)) do AddFlat(ACTIONS[id], id) end
    for _, k in ipairs(sorted_keys(component_actions)) do Add("component action", k) end
    for _, stategraph in ipairs(sorted_keys(action_handlers)) do
        local ids = {}
        for action in pairs(action_handlers[stategraph]) do ids[action.id] = true end
        Add("handlers", stategraph, table.concat(sorted_keys(ids), " "))
    end
    Add("# Tuning")
    AddChanges(tuning_before, Flatten(TUNING, "TUNING", {}))
    Add("# Strings")
    AddChanges(strings_before, Flatten(STRINGS, "STRINGS", {}))
    Add("# Tree")
    for _, id in ipairs(sorted_keys(tree)) do AddFlat(tree[id], id) end
    return table.concat(r, "\n") .. "\n"
end

-- Fake entities ---------------------------------------------------------------------
local function new_animstate()
    local a = { symbols = {} }
    function a:SetMultColour(...) self.mult = table.concat({ ... }, " ") end
    function a:SetAddColour(...) self.add = table.concat({ ... }, " ") end
    function a:SetSymbolMultColour(symbol, ...) self.symbols[symbol .. " mult"] = table.concat({ ... }, " ") end
    function a:SetSymbolAddColour(symbol, ...) self.symbols[symbol .. " add"] = table.concat({ ... }, " ") end
    return a
end

function new_entity(prefab)
    local inst = { prefab = prefab, components = {}, replica = {}, tags = {}, listeners = {}, tasks = {}, x = PLACES.START }
    inst.GUID = inst
    inst.AnimState = new_animstate()
    inst.Transform = { GetWorldPosition = function() return inst.x, 0, 0 end }
    function inst:ListenForEvent(event, fn, source)
        local l = (source or self).listeners
        l[event] = l[event] or {}
        table.insert(l[event], fn)
    end
    function inst:PushEvent(event, data)
        for _, fn in ipairs(self.listeners[event] or {}) do fn(self, data) end
    end
    function inst:DoTaskInTime(_, fn, ...)
        local args = { ... }
        table.insert(self.tasks, function() fn(self, unpack(args)) end)
    end
    function inst:RunTasks()
        while #self.tasks > 0 do table.remove(self.tasks, 1)() end
    end
    function inst:AddTag(t) self.tags[t] = true end
    function inst:RemoveTag(t) self.tags[t] = nil end
    function inst:HasTag(t) return self.tags[t] == true end
    function inst:HasAnyTag(...)
        for _, t in ipairs({ ... }) do if self.tags[t] then return true end end
        return false
    end
    function inst:AddComponent_Combat(target)
        self.components.combat = setmetatable({
            inst = self, target = target,
            TargetIs = function(c, other) return c.target == other end,
            DropTarget = function(c) c.target = nil end,
        }, { __index = Combat })
    end
    function inst:IsValid() return true end
    function inst:Remove() end
    function inst:AddComponent(name) self.components[name] = require("components/" .. name)(self) end
    return inst
end

function apply_hooks(inst)
    for _, fn in ipairs(hooks[inst.prefab] or {}) do fn(inst) end
    return inst
end

-- A Woodie with the given skills active.
function new_woodie(...)
    local w = new_entity("woodie")
    w.skills, w.form = {}, nil
    for _, id in ipairs({ ... }) do w.skills[id] = true end
    for _, form in ipairs({ "Werebeaver", "Weremoose", "Weregoose" }) do
        w["Is" .. form] = function() return w.form == form end
    end
    w.SetUpGroundPounder = SetUpGroundPounder
    w.components.skilltreeupdater = { IsActivated = function(_, id) return w.skills[id] == true end }
    w.components.inventory = setmetatable({
        itemslots = {}, equipslots = {},
        GetOverflowContainer = function() end,
        GetEquippedItem = function(self, slot) return self.equipslots[slot] end,
        RemoveItem = function(_, item)
            item.stack = item.stack - 1
            return new_entity(item.prefab)
        end,
    }, { __index = Inventory })
    return apply_hooks(w)
end

function set_skill(w, id, fromload)
    w.skills[id] = true
    if tree[id].onactivate then tree[id].onactivate(w, fromload) end
end

function new_lucy(owner)
    local lucy = new_entity("lucy")
    local c = lucy.components
    c.weapon = { SetDamage = function(_, damage) lucy.damage = damage end }
    c.tool = {
        actions = {},
        GetEffectiveness = function(s, action) return s.actions[action] or 0 end,
        SetAction = function(s, action, value) s.actions[action] = value end,
    }
    c.equippable = {
        IsEquipped = function() return lucy.equipped == true end,
        SetOnEquip = function(s, fn) s.onequipfn = fn end,
        SetOnUnequip = function(s, fn) s.onunequipfn = fn end,
        onequipfn = function() lucy.vanilla_equip = true end,
        onunequipfn = function() lucy.vanilla_unequip = true end,
    }
    c.inventoryitem = { owner = owner, GetGrandOwner = function() return owner end }
    lucy.replica.inventoryitem = { IsGrandOwner = function(_, doer) return doer == owner end }
    function lucy:Equip()
        self.equipped = true
        owner.components.inventory.equipslots.hands = self
        c.equippable.onequipfn(self, owner)
    end
    function lucy:Unequip()
        self.equipped = false
        owner.components.inventory.equipslots.hands = nil
        c.equippable.onunequipfn(self, owner)
    end
    return apply_hooks(lucy)
end

function new_food(prefab)
    local food = new_entity(prefab)
    food.stack = 3
    return food
end

function assert_equal(actual, expected, what)
    local same = actual == expected
        or type(actual) == "number" and type(expected) == "number" and math.abs(actual - expected) < 1e-6
    if not same then
        error(("%s: expected %s, got %s"):format(what or "value", tostring(expected), tostring(actual)), 2)
    end
end
