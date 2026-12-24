Assets = {
    Asset("IMAGE", "images/lucy_icon_one.tex"),
    Asset("ATLAS", "images/lucy_icon_one.xml"),
    Asset("IMAGE", "images/lucy_icon_two.tex"),
    Asset("ATLAS", "images/lucy_icon_two.xml"),
    Asset("IMAGE", "images/lucy_icon_three.tex"),
    Asset("ATLAS", "images/lucy_icon_three.xml"),
    Asset("IMAGE", "images/scared_mob.tex"),
    Asset("ATLAS", "images/scared_mob.xml"),
    Asset("IMAGE", "images/no_wetness.tex"),
    Asset("ATLAS", "images/no_wetness.xml"),
    Asset("IMAGE", "images/weregoose_mastery.tex"),
    Asset("ATLAS", "images/weregoose_mastery.xml"),
    Asset("IMAGE", "images/werebeaver_run.tex"),
    Asset("ATLAS", "images/werebeaver_run.xml"),
}

modimport("modmain/lumberjack")
modimport("modmain/lucy")
modimport("modmain/allegiance")
modimport("modmain/carving")
modimport("modmain/wereforms")
modimport("modmain/werebeaver")

local STRINGS             = GLOBAL.STRINGS
local EQUIPSLOTS          = GLOBAL.EQUIPSLOTS
local ACTIONS             = GLOBAL.ACTIONS
local TUNING              = GLOBAL.TUNING
local FindPickupableItem  = GLOBAL.FindPickupableItem
local SpawnPrefab         = GLOBAL.SpawnPrefab

STRINGS.SKILLTREE.WOODIE.WOODIE_CURSE_GOOSE_3_TITLE      = "The Weregoose II"
STRINGS.SKILLTREE.WOODIE.WOODIE_CURSE_EPIC_GOOSE_TITLE   = "The Weregoose III"
STRINGS.SKILLTREE.WOODIE.WOODIE_CURSE_GOOSE_MASTERY_TITLE = "Weregoose Mastery"
STRINGS.SKILLTREE.WOODIE.WOODIE_CURSE_GOOSE_MASTERY_DESC  =
    "The Weregoose can now choose to fly to an explored part of the map. This costs 50 Wereness."

TUNING.SKILLS.WOODIE.WEREGOOSE_MASTERY_WERENESS_COST = 50

STRINGS.ACTIONS.USE_WEREFORM_SKILL.GOOSE = "Takeoff (Random)"

local Action            = GLOBAL.Action
local ActionHandler      = GLOBAL.ActionHandler
local BufferedAction     = GLOBAL.BufferedAction
local ACTIONS_MAP_REMAP  = GLOBAL.ACTIONS_MAP_REMAP

local function ArriveAnywhere() return true end

-- Same rules as vanilla's random flight (CanTeleportLinkFromPoint in woodie.lua).
local function CanFlyTo(doer, pos)
    local map = GLOBAL.TheWorld.Map
    if not map:IsLandTileAtPoint(pos.x, 0, pos.z) then return false end
    -- The server decides on the rest; it runs the same check again for clients.
    if not GLOBAL.TheWorld.ismastersim then return true end

    local x, y, z = doer.Transform:GetWorldPosition()
    return GLOBAL.IsTeleportLinkingPermittedFromPoint(x, y, z)
        and GLOBAL.IsTeleportLinkingPermittedFromPoint(pos.x, 0, pos.z)
        and not map:NodeAtPointHasTag(pos.x, 0, pos.z, "nocavein")
end

local UseWereFormSkillMap = Action({
    priority          = 10,
    rmb               = true,
    distance          = math.huge,
    customarrivecheck = ArriveAnywhere,
    map_action        = true,
    closes_map        = true,
})
UseWereFormSkillMap.id  = "USE_WEREFORM_SKILL_MAP"
UseWereFormSkillMap.str = "Takeoff (Fixed)"
UseWereFormSkillMap.fn  = function(act)
    local doer = act.doer
    if doer == nil or act.pos == nil then return false end

    local x, y, z = act.pos:GetPosition():Get()
    if doer.components.wereness then
        doer.components.wereness:DoDelta(-TUNING.SKILLS.WOODIE.WEREGOOSE_MASTERY_WERENESS_COST)
    end
    doer.Physics:Teleport(x, 0, z)
    doer:ResetMinimapOffset()
    doer:SnapCamera()
    return true
end
AddAction(UseWereFormSkillMap)

-- Every non-instant action needs a stategraph ActionHandler or StartAction
-- silently Fail()s it (no error, .fn never runs). The player stategraph is
-- registered internally as "wilson" (see SGwilson.lua's closing
-- `StateGraph("wilson", ...)`), which already has this exact deststate
-- ("weregoose_takeoff_pre") wired up for vanilla's own USE_WEREFORM_SKILL.
-- "wilson_client" is its counterpart on clients and has the same state.
for _, stategraph in ipairs({ "wilson", "wilson_client" }) do
    AddStategraphActionHandler(stategraph, ActionHandler(ACTIONS.USE_WEREFORM_SKILL_MAP, function(inst)
        return inst:HasTag("weregoose") and "weregoose_takeoff_pre" or nil
    end))
end

ACTIONS_MAP_REMAP[ACTIONS.USE_WEREFORM_SKILL.code] = function(act, targetpos)
    local doer = act.doer
    if doer == nil or not doer:HasTag("weregoose") then return nil end

    local stu = doer.components.skilltreeupdater
    if not (stu and stu:IsActivated("woodie_curse_goose_mastery")) then return nil end
    if not CanFlyTo(doer, targetpos) then return nil end

    return BufferedAction(doer, nil, ACTIONS.USE_WEREFORM_SKILL_MAP, act.invobject, targetpos)
end

----------------------------------------------------------------------------------
-- Skill tree registration
----------------------------------------------------------------------------------
local SkillTreeDefs   = require("prefabs/skilltree_defs")
local BuildSkillsData = require("prefabs/skilltree_woodie_rework")
local data            = BuildSkillsData(SkillTreeDefs.FN)
SkillTreeDefs.CreateSkillTreeFor("woodie", data.SKILLS)
SkillTreeDefs.SKILLTREE_ORDERS["woodie"] = data.ORDERS
