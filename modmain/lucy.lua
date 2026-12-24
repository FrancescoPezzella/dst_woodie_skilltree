local STRINGS    = GLOBAL.STRINGS
local EQUIPSLOTS = GLOBAL.EQUIPSLOTS
local ACTIONS    = GLOBAL.ACTIONS

-- Lucy's tool skills: Lucy the Shovel, Lucy the Pickaxe and Lucy the Spear.
STRINGS.SKILLTREE.WOODIE.WOODIE_HUMAN_LUCY_REVENGE_TITLE = "Lucy the Shovel"
STRINGS.SKILLTREE.WOODIE.WOODIE_HUMAN_LUCY_REVENGE_DESC  =
    "Lucy gains the ability to dig. Chopping down a tree with Lucy instantly digs up the stump as well."

STRINGS.SKILLTREE.WOODIE.WOODIE_HUMAN_LUCY_EFFECTIVENESS_TITLE = "Lucy the Pickaxe"
STRINGS.SKILLTREE.WOODIE.WOODIE_HUMAN_LUCY_EFFECTIVENESS_DESC  =
    "Lucy gains the ability to mine. She does so at 150% effectiveness."

STRINGS.SKILLTREE.WOODIE.WOODIE_HUMAN_LUCY_UTILITY_TITLE = "Lucy the Spear"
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

local function DigUpStump(inst, stump)
    local workable = stump.components.workable
    if stump:HasTag("stump") and workable and workable:GetWorkAction() == ACTIONS.DIG then
        workable:WorkedBy(inst, workable:GetWorkLeft())
    end
end

local function DigUpBananaStump(inst, x, z)
    for _, stump in ipairs(GLOBAL.TheSim:FindEntities(x, 0, z, .1, { "stump" })) do
        if stump.prefab == "cave_banana_stump" then DigUpStump(inst, stump) end
    end
end

local function OnWoodieFinishedWork(inst, data)
    if data == nil or data.action ~= ACTIONS.CHOP or data.target == nil then return end

    local stu = inst.components.skilltreeupdater
    if not (stu and stu:IsActivated("woodie_human_lucy_revenge")) then return end

    local equip = inst.components.inventory and inst.components.inventory:GetEquippedItem(EQUIPSLOTS.HANDS)
    if not (equip and equip.prefab == "lucy") then return end

    if data.target.prefab == "cave_banana_tree" then
        -- This tree falls first and is then replaced by a separate stump.
        inst:ListenForEvent("onremove", function(tree)
            local x, _, z = tree.Transform:GetWorldPosition()
            inst:DoTaskInTime(0, DigUpBananaStump, x, z)
        end, data.target)
    else
        -- Intended: at once, so the tree disappears without falling over.
        DigUpStump(inst, data.target)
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
