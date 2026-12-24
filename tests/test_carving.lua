-- Repairing with Logs, with vanilla's own repair code.
local T = {}


local function new_material(prefab, material)
    local item = new_entity(prefab)
    item.Remove = function() item.used = true end
    item:AddComponent("repairer")
    item.components.repairer.repairmaterial = material
    item.components.repairer.healthrepairvalue = 12.5
    return apply_hooks(item)
end

local function IsRepairOffered(item, target)
    local actions = {}
    RepairerActions(item, { replica = {} }, target, actions, true)
    return #actions == 1
end

local function new_repairable(target)
    target:AddComponent("repairable")
    component_hooks.repairable(target.components.repairable)
end

local function new_hat(condition)
    local hat = new_entity("woodcarvedhat")
    hat:AddComponent("armor")
    hat.components.armor:InitCondition(300, .75)
    local AddComponent = hat.AddComponent
    hat.AddComponent = function(self, name)
        if name == "repairable" then hat.AddComponent = AddComponent new_repairable(self) else AddComponent(self, name) end
    end
    apply_hooks(hat)
    hat.components.armor:SetCondition(condition)
    return hat
end

T["a Log repairs half of a Hardwood Hat"] = function()
    for before, after in pairs({ [30] = 180, [200] = 300 }) do
        local hat, log = new_hat(before), new_material("log", MATERIALS.WOOD)
        assert_equal(IsRepairOffered(log, hat), true, "offered")
        assert_equal(hat.components.repairable:Repair(nil, log), true, "repaired")
        assert_equal(hat.components.armor.condition, after, "durability from " .. before)
        assert_equal(log.used, true, "Log used")
    end
end

T["a full Hardwood Hat and other wood are refused"] = function()
    local hat, log = new_hat(300), new_material("log", MATERIALS.WOOD)
    assert_equal(IsRepairOffered(log, hat), false, "full hat, offered")
    assert_equal(hat.components.repairable:Repair(nil, log), false, "full hat, repaired")
    local damaged, boards = new_hat(30), new_material("boards", MATERIALS.WOOD)
    assert_equal(IsRepairOffered(boards, damaged), false, "Boards, offered")
    assert_equal(damaged.components.repairable:Repair(nil, boards), false, "Boards, repaired")
    assert_equal(boards.used, nil, "Boards used")
end

T["a Log still repairs other wooden things"] = function()
    local wall, log = new_entity("wall_wood"), new_material("log", MATERIALS.WOOD)
    local health = { currenthealth = 50, maxhealth = 100 }
    function health:GetPercent() return self.currenthealth / self.maxhealth end
    function health:DoDelta(amount) self.currenthealth = self.currenthealth + amount end
    wall.components.health = health
    new_repairable(wall)
    wall.components.repairable.repairmaterial = MATERIALS.WOOD
    assert_equal(IsRepairOffered(log, wall), true, "offered")
    assert_equal(wall.components.repairable:Repair(nil, log), true, "repaired")
    assert_equal(health.currenthealth, 62.5, "health")
end

return T
