
-- Items carved by Lucy: Hardwood Hat and Wooden Walking Stick.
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
