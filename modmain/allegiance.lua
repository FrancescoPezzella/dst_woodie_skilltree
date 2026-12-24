local STRINGS = GLOBAL.STRINGS
local ACTIONS = GLOBAL.ACTIONS

-- Shadow Wrangler and Lunar Renegade: Nightmare Lucy and Enlightened Lucy.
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
