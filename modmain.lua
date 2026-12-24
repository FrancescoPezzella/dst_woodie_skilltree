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

local STRINGS             = GLOBAL.STRINGS
local EQUIPSLOTS          = GLOBAL.EQUIPSLOTS
local ACTIONS             = GLOBAL.ACTIONS
local TUNING              = GLOBAL.TUNING
local FindPickupableItem  = GLOBAL.FindPickupableItem
local SpawnPrefab         = GLOBAL.SpawnPrefab

----------------------------------------------------------------------------------
-- Lumberjack (human) branch rework
----------------------------------------------------------------------------------

TUNING.SKILLS.WOODIE.QUICKPICK_TIMEOUT[1] = 0.55

STRINGS.SKILLTREE.WOODIE.WOODIE_HUMAN_QUICKPICKER_TITLE = "Quick Picker"
STRINGS.SKILLTREE.WOODIE.WOODIE_HUMAN_QUICKPICKER_DESC  = "Collect stuff much faster."

STRINGS.SKILLTREE.WOODIE.WOODIE_HUMAN_TREEGUARD_TITLE = "Treeguard Feller"
STRINGS.SKILLTREE.WOODIE.WOODIE_HUMAN_TREEGUARD_DESC  = "Deal twice as much damage to Treeguards."

STRINGS.SKILLTREE.WOODIE.WOODIE_HUMAN_TREEGUARD_MAX_TITLE = "Treeguard Feller II"

STRINGS.SKILLTREE.WOODIE.WOODIE_HUMAN_LUCY_REVENGE_TITLE = "Improved Shovel"
STRINGS.SKILLTREE.WOODIE.WOODIE_HUMAN_LUCY_REVENGE_DESC  =
    "Lucy gains the ability to dig. Chopping down a tree with Lucy instantly digs up the stump as well."

STRINGS.SKILLTREE.WOODIE.WOODIE_HUMAN_LUCY_EFFECTIVENESS_TITLE = "Improved Pickaxe"
STRINGS.SKILLTREE.WOODIE.WOODIE_HUMAN_LUCY_EFFECTIVENESS_DESC  =
    "Lucy gains the ability to mine. She does so at 150% effectiveness."

STRINGS.SKILLTREE.WOODIE.WOODIE_HUMAN_LUCY_UTILITY_TITLE = "Improved Spear"
STRINGS.SKILLTREE.WOODIE.WOODIE_HUMAN_LUCY_UTILITY_DESC  =
    "Lucy deals triple the damage, making it slightly more effective than a Spear."

----------------------------------------------------------------------------------

-- FindItems and not FindItem: only the former also looks at equipped items.
local function GetOwnerLucy(inst)
    return inst.components.inventory and inst.components.inventory:FindItems(function(item)
        return item.prefab == "lucy"
    end)[1]
end

local function RefreshLucyCombat(lucy)
    if lucy == nil or lucy.components.weapon == nil or lucy.components.tool == nil then
        return
    end

    local owner = lucy.components.inventoryitem and lucy.components.inventoryitem:GetGrandOwner()
    local stu   = owner and owner.components.skilltreeupdater

    lucy.components.weapon:SetDamage(
        (stu and stu:IsActivated("woodie_human_lucy_utility")) and (TUNING.AXE_DAMAGE * 1.5) or (TUNING.AXE_DAMAGE * .5)
    )

    if stu and stu:IsActivated("woodie_human_lucy_revenge") then
        lucy.components.tool:SetAction(ACTIONS.DIG, 1)
    elseif lucy.components.tool:GetEffectiveness(ACTIONS.DIG) > 0 then
        lucy.components.tool.actions[ACTIONS.DIG] = nil
        lucy:RemoveTag("DIG_tool")
    end

    if stu and stu:IsActivated("woodie_human_lucy_effectiveness") then
        lucy.components.tool:SetAction(ACTIONS.MINE, 1.5)
    elseif lucy.components.tool:GetEffectiveness(ACTIONS.MINE) > 0 then
        lucy.components.tool.actions[ACTIONS.MINE] = nil
        lucy:RemoveTag("MINE_tool")
    end
end

AddPrefabPostInit("lucy", function(inst)
    if not GLOBAL.TheWorld.ismastersim then return end

    inst:ListenForEvent("onputininventory", function(inst) RefreshLucyCombat(inst) end)
    inst:DoTaskInTime(0, RefreshLucyCombat)
end)

----------------------------------------------------------------------------------

local function OnWoodieFinishedWork(inst, data)
    if data == nil or data.action ~= ACTIONS.CHOP or data.target == nil then return end

    local stu = inst.components.skilltreeupdater
    if not (stu and stu:IsActivated("woodie_human_lucy_revenge")) then return end

    local equip = inst.components.inventory and inst.components.inventory:GetEquippedItem(EQUIPSLOTS.HANDS)
    if not (equip and equip.prefab == "lucy") then return end

    local stump = data.target
    local workable = stump.components.workable
    if stump:HasTag("stump") and workable and workable:GetWorkAction() == ACTIONS.DIG then
        workable:WorkedBy(inst, workable:GetWorkLeft())
    end
end

AddPrefabPostInit("woodie", function(inst)
    if not GLOBAL.TheWorld.ismastersim then return end

    local function RefreshOwnedLucy(inst)
        RefreshLucyCombat(GetOwnerLucy(inst))
    end
    inst:ListenForEvent("woodie_lucy_skill_changed", RefreshOwnedLucy)
    -- The inventory loads before the skills do.
    inst:ListenForEvent("ms_skilltreeinitialized", RefreshOwnedLucy)

    inst:ListenForEvent("finishedwork", OnWoodieFinishedWork)
end)

----------------------------------------------------------------------------------
-- Nightmare Lucy / Enlightened Lucy
----------------------------------------------------------------------------------

TUNING.SKILLS.WOODIE.LUCY_FORM_PLANAR_DAMAGE = 15

STRINGS.NAMES.NIGHTMARE_LUCY   = "Nightmare Lucy"
STRINGS.NAMES.ENLIGHTENED_LUCY = "Enlightened Lucy"

STRINGS.SKILLTREE.WOODIE.WOODIE_ALLEGIANCE_SHADOW_DESC =
    "The Queen will reward your loyalty by calling off her shadow creatures.\n(But only when you're in a were-form.)\n" ..
    "Feed Lucy a Pure Horror to transform her into Nightmare Lucy."
STRINGS.SKILLTREE.WOODIE.WOODIE_ALLEGIANCE_LUNAR_DESC =
    "The Cryptic Founder will reward your curiosity by blocking the moon's ability to trigger your curse.\n" ..
    "Feed Lucy a Pure Brilliance to transform her into Enlightened Lucy."

-- id: value of Lucy's netvar, so that clients know her form. 0 is the normal Lucy.
-- mult / add: placeholder colours until the forms get their own art.
local LUCY_FORMS = {
    nightmare_lucy = {
        id = 1, food = "horrorfuel", skill = "woodie_allegiance_shadow",
        mult = { .5, .35, .65 }, add = { 0, 0, 0 },
    },
    enlightened_lucy = {
        id = 2, food = "purebrilliance", skill = "woodie_allegiance_lunar",
        mult = { .65, .9, 1 }, add = { .05, .15, .2 },
    },
}

local function GetLucyForm(lucy)
    if lucy._woodie_rework_form == nil then return nil end
    for form, data in pairs(LUCY_FORMS) do
        if data.id == lucy._woodie_rework_form:value() then return form, data end
    end
end

-- Lucy in the owner's hand is drawn by the owner, not by Lucy herself.
local function TintHeldLucy(owner, data)
    local mult, add = data.mult, data.add
    owner.AnimState:SetSymbolMultColour("swap_object", mult[1], mult[2], mult[3], 1)
    owner.AnimState:SetSymbolAddColour("swap_object", add[1], add[2], add[3], 0)
end

local function ClearHeldTint(owner)
    owner.AnimState:SetSymbolMultColour("swap_object", 1, 1, 1, 1)
    owner.AnimState:SetSymbolAddColour("swap_object", 0, 0, 0, 0)
end

-- Permanent, whatever happens to the skill. Turning into a regular Axe ends it by itself:
-- vanilla then replaces Lucy with a new item.
local function SetLucyForm(lucy, form)
    local data = LUCY_FORMS[form]
    lucy._woodie_rework_form:set(data.id)

    lucy.AnimState:SetMultColour(data.mult[1], data.mult[2], data.mult[3], 1)
    lucy.AnimState:SetAddColour(data.add[1], data.add[2], data.add[3], 0)
    if lucy.components.equippable:IsEquipped() then
        TintHeldLucy(lucy.components.inventoryitem.owner, data)
    end

    if lucy.components.planardamage == nil then
        lucy:AddComponent("planardamage")
    end
    lucy.components.planardamage:SetBaseDamage(TUNING.SKILLS.WOODIE.LUCY_FORM_PLANAR_DAMAGE)
end

-- Runs on clients too. Returns the form Lucy would get, or nil if she can't be fed this.
local function GetLucyFormFromFood(food, lucy, doer)
    if lucy == nil or lucy.prefab ~= "lucy" then return nil end

    local stu = doer.components.skilltreeupdater
    for form, data in pairs(LUCY_FORMS) do
        if food.prefab == data.food and form ~= GetLucyForm(lucy) and stu and stu:IsActivated(data.skill) then
            return form
        end
    end
end

AddAction("FEED_LUCY", "Feed", function(act)
    local inventory = act.doer and act.doer.components.inventory
    if inventory == nil or act.invobject == nil then return false end

    local form = GetLucyFormFromFood(act.invobject, act.target, act.doer)
    local food = form and inventory:RemoveItem(act.invobject)
    if food == nil then return false end

    food:Remove()
    SetLucyForm(act.target, form)
    return true
end)
ACTIONS.FEED_LUCY.priority    = 1
ACTIONS.FEED_LUCY.mount_valid = true

-- Both foods happen to have a spellcaster component, which is all this needs.
AddComponentAction("USEITEM", "spellcaster", function(inst, doer, target, actions)
    if GetLucyFormFromFood(inst, target, doer) == nil then return end

    -- While riding, only a carried Lucy is within reach.
    local rider = doer.replica.rider
    if rider and rider:IsRiding() and not target.replica.inventoryitem:IsGrandOwner(doer) then return end

    table.insert(actions, ACTIONS.FEED_LUCY)
end)

for _, stategraph in ipairs({ "wilson", "wilson_client" }) do
    AddStategraphActionHandler(stategraph, GLOBAL.ActionHandler(ACTIONS.FEED_LUCY, "doshortaction"))
end

AddPrefabPostInit("lucy", function(inst)
    inst._woodie_rework_form = GLOBAL.net_tinybyte(inst.GUID, "lucy._woodie_rework_form", "lucyformdirty")

    inst.displaynamefn = function(inst)
        local form = GetLucyForm(inst)
        return form and STRINGS.NAMES[string.upper(form)]
    end

    if not GLOBAL.TheWorld.ismastersim then return end

    -- Wrapped instead of using the "unequipped" event: when Lucy turns into a regular Axe she no
    -- longer hears events by the time she is unequipped, and the Axe would keep her colour.
    local equippable = inst.components.equippable
    local orig_onequip, orig_onunequip = equippable.onequipfn, equippable.onunequipfn
    equippable:SetOnEquip(function(inst, owner, ...)
        orig_onequip(inst, owner, ...)
        local form, data = GetLucyForm(inst)
        if form then TintHeldLucy(owner, data) end
    end)
    equippable:SetOnUnequip(function(inst, owner, ...)
        orig_onunequip(inst, owner, ...)
        if GetLucyForm(inst) then ClearHeldTint(owner) end
    end)

    local orig_OnSave, orig_OnLoad = inst.OnSave, inst.OnLoad
    inst.OnSave = function(inst, data, ...)
        data.woodie_rework_form = GetLucyForm(inst)
        if orig_OnSave then return orig_OnSave(inst, data, ...) end
    end
    inst.OnLoad = function(inst, data, ...)
        if data and LUCY_FORMS[data.woodie_rework_form] then
            SetLucyForm(inst, data.woodie_rework_form)
        end
        if orig_OnLoad then return orig_OnLoad(inst, data, ...) end
    end
end)

-- Inventory icon
AddClassPostConstruct("widgets/itemtile", function(self)
    local item = self.item
    if item == nil or item.prefab ~= "lucy" or self.image == nil then return end

    local function RefreshTint()
        local form, data = GetLucyForm(item)
        if form then self.image:SetTint(data.mult[1], data.mult[2], data.mult[3], 1) end
    end
    self.inst:ListenForEvent("lucyformdirty", RefreshTint, item)
    RefreshTint()
end)

----------------------------------------------------------------------------------
-- Lucy carving items (Hardwood Hat / Wooden Walking Stick)
----------------------------------------------------------------------------------

TUNING.ARMOR_WOODCARVED_HAT            = 300
TUNING.ARMOR_WOODCARVED_HAT_ABSORPTION = .75
TUNING.WALKING_STICK_SPEED_MULT        = 1.2

GLOBAL.MATERIALS.HARDWOODHAT = "hardwoodhat"
local HARDWOODHAT_REPAIR_PERCENT = 0.5

AddComponentPostInit("repairable", function(self)
    local orig_Repair = self.Repair
    self.Repair = function(self, doer, repair_item)
        if self.repairmaterial ~= GLOBAL.MATERIALS.HARDWOODHAT then
            return orig_Repair(self, doer, repair_item)
        end

        local repairer = repair_item.components.repairer
        if not repairer or repairer.repairmaterial ~= GLOBAL.MATERIALS.HARDWOODHAT then
            return false
        end

        local armor = self.inst.components.armor
        if armor == nil or armor:GetPercent() >= 1 then
            return false
        end

        armor:Repair(armor.maxcondition * HARDWOODHAT_REPAIR_PERCENT)

        if repair_item.components.stackable then
            repair_item.components.stackable:Get():Remove()
        else
            repair_item:Remove()
        end

        return true
    end
end)

AddPrefabPostInit("woodcarvedhat", function(inst)
    if not GLOBAL.TheWorld.ismastersim then return end

    if not inst.components.repairable then
        inst:AddComponent("repairable")
    end
    inst.components.repairable.repairmaterial = GLOBAL.MATERIALS.HARDWOODHAT

    local function RefreshRepairable(inst)
        inst.components.repairable:SetHealthRepairable(
            inst.components.armor ~= nil and inst.components.armor:IsDamaged()
        )
    end
    inst:ListenForEvent("percentusedchange", RefreshRepairable)
    RefreshRepairable(inst)
end)

AddPrefabPostInit("log", function(inst)
    if not GLOBAL.TheWorld.ismastersim then return end

    if not inst.components.repairer then
        inst:AddComponent("repairer")
    end
    inst.components.repairer.repairmaterial = GLOBAL.MATERIALS.HARDWOODHAT
    inst.components.repairer.healthrepairpercent = 0.0001
end)

----------------------------------------------------------------------------------
-- Curse group rework
----------------------------------------------------------------------------------

TUNING.BEAVER_LEIF_CHANCE_MOD          = 1
TUNING.BEAVER_DECID_MONSTER_CHANCE_MOD = 1

STRINGS.SKILLTREE.WOODIE.WOODIE_CURSE_SAFER_TRANSFORM_TITLE = "Safe-r Transformation"
STRINGS.SKILLTREE.WOODIE.WOODIE_CURSE_SAFER_TRANSFORM_DESC  =
    "When transforming back to human, all mobs will momentarily stop targeting Woodie."

STRINGS.SKILLTREE.WOODIE.WOODIE_CURSE_GOOSE_2_TITLE = "Water-Repellent Transformations"
STRINGS.SKILLTREE.WOODIE.WOODIE_CURSE_GOOSE_2_DESC  = "Become completely waterproof while transformed."

TUNING.SKILLS.WOODIE.WEREMETER[1] = 1.8
STRINGS.SKILLTREE.WOODIE.WOODIE_CURSE_WEREMETER_1_TITLE = "Transformation Timer"
STRINGS.SKILLTREE.WOODIE.WOODIE_CURSE_WEREMETER_1_DESC  = "Were-forms last much longer."

STRINGS.SKILLTREE.WOODIE.WOODIE_CURSE_GOOSE_3_TITLE      = "The Weregoose II"
STRINGS.SKILLTREE.WOODIE.WOODIE_CURSE_EPIC_GOOSE_TITLE   = "The Weregoose III"
STRINGS.SKILLTREE.WOODIE.WOODIE_CURSE_GOOSE_MASTERY_TITLE = "Weregoose Mastery"
STRINGS.SKILLTREE.WOODIE.WOODIE_CURSE_GOOSE_MASTERY_DESC  =
    "The Weregoose can now choose to fly to an explored part of the map. This costs 50 Wereness."

TUNING.SKILLS.WOODIE.WEREGOOSE_MASTERY_WERENESS_COST = 50

STRINGS.ACTIONS.USE_WEREFORM_SKILL.GOOSE = "Takeoff (Random)"

STRINGS.SKILLTREE.WOODIE.WOODIE_CURSE_BEAVER_1_DESC = "Mine and chop faster in your Werebeaver form."
STRINGS.SKILLTREE.WOODIE.WOODIE_CURSE_BEAVER_2_DESC = "Move faster while passively collecting resources on the ground."
STRINGS.SKILLTREE.WOODIE.WOODIE_CURSE_BEAVER_3_DESC = "Chop mine and break hard materials in your Werebeaver form, and deal double the damage with each bite. Nasty!"

TUNING.SKILLS.WOODIE.BEAVER_LAZY_FORAGE_RANGE      = 4
TUNING.SKILLS.WOODIE.BEAVER_LAZY_FORAGE_PERIOD     = 0.33
TUNING.SKILLS.WOODIE.BEAVER_LAZY_FORAGE_SPEED_MULT = 125 / 110
TUNING.SKILLS.WOODIE.BEAVER_BITE_DAMAGE_MULT       = 2

----------------------------------------------------------------------------------

local BEAVER_LAZY_FORAGE_SPEED_KEY = "beaver_lazy_forage_speed"

local function BeaverLazyForagePickup(inst)
    local item = FindPickupableItem(inst, TUNING.SKILLS.WOODIE.BEAVER_LAZY_FORAGE_RANGE, false)
    if item == nil then return end

    SpawnPrefab("sand_puff").Transform:SetPosition(item.Transform:GetWorldPosition())

    if item.components.trap ~= nil then
        item.components.trap:Harvest(inst)
        return
    end

    local item_pos = item:GetPosition()
    if item.components.stackable ~= nil then
        item = item.components.stackable:Get()
    end
    inst.components.inventory:GiveItem(item, nil, item_pos)
end

local function RefreshBeaverLazyForaging(inst)
    local stu = inst.components.skilltreeupdater
    local active = inst:IsWerebeaver() and stu and stu:IsActivated("woodie_curse_beaver_2")

    if active then
        inst.components.locomotor:SetExternalSpeedMultiplier(inst, BEAVER_LAZY_FORAGE_SPEED_KEY, TUNING.SKILLS.WOODIE.BEAVER_LAZY_FORAGE_SPEED_MULT)
        if inst._beaverlazyforagetask == nil then
            inst._beaverlazyforagetask = inst:DoPeriodicTask(TUNING.SKILLS.WOODIE.BEAVER_LAZY_FORAGE_PERIOD, BeaverLazyForagePickup)
        end
    else
        inst.components.locomotor:RemoveExternalSpeedMultiplier(inst, BEAVER_LAZY_FORAGE_SPEED_KEY)
        if inst._beaverlazyforagetask ~= nil then
            inst._beaverlazyforagetask:Cancel()
            inst._beaverlazyforagetask = nil
        end
    end
end

----------------------------------------------------------------------------------

local BEAVER_BITE_DAMAGE_KEY = "beaver_bite_damage"

local function RefreshBeaverBiteDamage(inst)
    local stu = inst.components.skilltreeupdater
    local active = inst:IsWerebeaver() and stu and stu:IsActivated("woodie_curse_beaver_3")

    if active then
        inst.components.combat.externaldamagemultipliers:SetModifier(inst, TUNING.SKILLS.WOODIE.BEAVER_BITE_DAMAGE_MULT, BEAVER_BITE_DAMAGE_KEY)
    else
        inst.components.combat.externaldamagemultipliers:RemoveModifier(inst, BEAVER_BITE_DAMAGE_KEY)
    end
end

----------------------------------------------------------------------------------

local function RefreshBeaverWorkSpeed(inst)
    if not inst:IsWerebeaver() or inst.components.worker == nil then return end

    local stu = inst.components.skilltreeupdater
    local buffed = stu and stu:IsActivated("woodie_curse_beaver_1")
    local modifiers = TUNING.SKILLS.WOODIE.BEAVER_WORK_MULTIPLIER

    inst.components.worker:SetAction(ACTIONS.MINE, .5 * (buffed and modifiers.MINE or 1))
    inst.components.worker:SetAction(ACTIONS.CHOP, 4 * (buffed and modifiers.CHOP or 1))
end

----------------------------------------------------------------------------------

TUNING.SKILLS.WOODIE.BEAVER_SHOCKWAVE_RADIUS_MULT = 2

local function DoubleBeaverShockwaveRadii(inst)
    if not inst:IsWerebeaver() then return end

    local gp = inst.components.groundpounder
    if gp == nil then return end

    gp.initialRadius = gp.initialRadius * TUNING.SKILLS.WOODIE.BEAVER_SHOCKWAVE_RADIUS_MULT
    gp.radiusStepDistance = gp.radiusStepDistance * TUNING.SKILLS.WOODIE.BEAVER_SHOCKWAVE_RADIUS_MULT
    -- The rings only touch each other if their width scales along with their spacing.
    gp.ringWidth = gp.ringWidth * TUNING.SKILLS.WOODIE.BEAVER_SHOCKWAVE_RADIUS_MULT
    gp.damageRings = gp.destructionRings
end

----------------------------------------------------------------------------------

local SAFER_TRANSFORM_RADIUS   = 30
local SAFER_TRANSFORM_DURATION = 3

local function StopAvoidingWoodie(inst, targeters)
    for _, mob in ipairs(targeters) do
        if mob:IsValid() and mob.components.combat then
            mob.components.combat:RemoveShouldAvoidAggro(inst)
        end
    end
end

local function DoSaferTransformation(inst)
    local x, y, z = inst.Transform:GetWorldPosition()
    local ents = GLOBAL.TheSim:FindEntities(x, y, z, SAFER_TRANSFORM_RADIUS, nil, { "player", "INLIMBO" })
    local targeters = {}

    for _, ent in ipairs(ents) do
        local combat = ent.components.combat
        if combat ~= nil then
            if combat:TargetIs(inst) then
                combat:DropTarget()
            end
            combat:SetShouldAvoidAggro(inst)
            table.insert(targeters, ent)
        end
    end

    inst:DoTaskInTime(SAFER_TRANSFORM_DURATION, StopAvoidingWoodie, targeters)
end

----------------------------------------------------------------------------------

local function RefreshWereformWaterproofness(inst)
    if not (inst:IsWerebeaver() or inst:IsWeremoose() or inst:IsWeregoose()) then return end

    local stu = inst.components.skilltreeupdater
    local waterproof = stu and stu:IsActivated("woodie_curse_goose_2")
    inst.components.moisture:SetInherentWaterproofness(
        waterproof and TUNING.WATERPROOFNESS_ABSOLUTE or TUNING.WATERPROOFNESS_LARGE
    )
end

----------------------------------------------------------------------------------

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

AddPrefabPostInit("woodie", function(inst)
    if not GLOBAL.TheWorld.ismastersim then return end

    inst:ListenForEvent("transform_person", function(inst)
        local stu = inst.components.skilltreeupdater
        if stu and stu:IsActivated("woodie_curse_safer_transform") then
            DoSaferTransformation(inst)
        end
    end)

    inst:ListenForEvent("weremodedirty", RefreshWereformWaterproofness)
    inst:ListenForEvent("woodie_water_repellent_changed", RefreshWereformWaterproofness)

    inst:ListenForEvent("weremodedirty", RefreshBeaverLazyForaging)
    inst:ListenForEvent("woodie_beaver_lazy_forage_changed", RefreshBeaverLazyForaging)

    inst:ListenForEvent("weremodedirty", RefreshBeaverBiteDamage)
    inst:ListenForEvent("woodie_beaver_bite_damage_changed", RefreshBeaverBiteDamage)

    inst:ListenForEvent("weremodedirty", RefreshBeaverWorkSpeed)
    inst:ListenForEvent("woodie_beaver_work_speed_changed", RefreshBeaverWorkSpeed)

    inst:ListenForEvent("weremodedirty", DoubleBeaverShockwaveRadii)
end)

----------------------------------------------------------------------------------
-- Skill tree registration
----------------------------------------------------------------------------------
local SkillTreeDefs   = require("prefabs/skilltree_defs")
local BuildSkillsData = require("prefabs/skilltree_woodie_rework")
local data            = BuildSkillsData(SkillTreeDefs.FN)
SkillTreeDefs.CreateSkillTreeFor("woodie", data.SKILLS)
SkillTreeDefs.SKILLTREE_ORDERS["woodie"] = data.ORDERS
