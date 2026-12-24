local STRINGS            = GLOBAL.STRINGS
local ACTIONS            = GLOBAL.ACTIONS
local FindPickupableItem = GLOBAL.FindPickupableItem
local SpawnPrefab        = GLOBAL.SpawnPrefab

-- The Werebeaver.
TUNING.BEAVER_LEIF_CHANCE_MOD          = 1
TUNING.BEAVER_DECID_MONSTER_CHANCE_MOD = 1

STRINGS.SKILLTREE.WOODIE.WOODIE_CURSE_BEAVER_1_DESC = "Mine and chop faster in your Werebeaver form."
STRINGS.SKILLTREE.WOODIE.WOODIE_CURSE_BEAVER_2_DESC = "Move faster while passively collecting resources on the ground."
STRINGS.SKILLTREE.WOODIE.WOODIE_CURSE_BEAVER_3_DESC = "Chop, mine and break hard materials in your Werebeaver form, and deal double the damage with each bite. Nasty!"

TUNING.SKILLS.WOODIE.BEAVER_LAZY_FORAGE_RANGE      = 4
TUNING.SKILLS.WOODIE.BEAVER_LAZY_FORAGE_PERIOD     = 0.33
TUNING.SKILLS.WOODIE.BEAVER_LAZY_FORAGE_SPEED_MULT = 125 / 110
TUNING.SKILLS.WOODIE.BEAVER_BITE_DAMAGE_MULT       = 2

----------------------------------------------------------------------------------

-- Woodie keeps his were-form when he dies, also as a ghost.
local function IsBeaverSkillActive(inst, skill)
    local stu = inst.components.skilltreeupdater
    return inst:IsWerebeaver() and stu ~= nil and stu:IsActivated(skill)
        and not inst:HasTag("playerghost")
        and not inst.components.health:IsDead()
end

----------------------------------------------------------------------------------

local BEAVER_LAZY_FORAGE_SPEED_KEY = "beaver_lazy_forage_speed"

local function BeaverLazyForagePickup(inst)
    local item = FindPickupableItem(inst, TUNING.SKILLS.WOODIE.BEAVER_LAZY_FORAGE_RANGE, false)
    if item == nil then return end

    -- Same as vanilla's The Lazy Forager: the Pig King notices when you cheat in his minigame.
    local participator = inst.components.minigame_participator
    local minigame = participator and participator:GetMinigame()
    if minigame then
        minigame:PushEvent("pickupcheat", { cheater = inst, item = item })
    end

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
    if IsBeaverSkillActive(inst, "woodie_curse_beaver_2") then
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
    if IsBeaverSkillActive(inst, "woodie_curse_beaver_3") then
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

-- Intended: the shockwave also deals double damage, through BEAVER_BITE_DAMAGE_MULT.
TUNING.SKILLS.WOODIE.BEAVER_SHOCKWAVE_RADIUS_MULT = 2

local function DoubleBeaverShockwaveRadii(gp)
    gp.initialRadius = gp.initialRadius * TUNING.SKILLS.WOODIE.BEAVER_SHOCKWAVE_RADIUS_MULT
    gp.radiusStepDistance = gp.radiusStepDistance * TUNING.SKILLS.WOODIE.BEAVER_SHOCKWAVE_RADIUS_MULT
    -- The rings only touch each other if their width scales along with their spacing.
    gp.ringWidth = gp.ringWidth * TUNING.SKILLS.WOODIE.BEAVER_SHOCKWAVE_RADIUS_MULT
    gp.damageRings = gp.destructionRings
end

----------------------------------------------------------------------------------

AddPrefabPostInit("woodie", function(inst)
    if not GLOBAL.TheWorld.ismastersim then return end

    local refreshers = {
        woodie_beaver_lazy_forage_changed = RefreshBeaverLazyForaging,
        woodie_beaver_bite_damage_changed = RefreshBeaverBiteDamage,
        woodie_beaver_work_speed_changed  = RefreshBeaverWorkSpeed,
    }
    for skill_changed, Refresh in pairs(refreshers) do
        inst:ListenForEvent(skill_changed, Refresh)
        -- Vanilla resets the were-form on revival, but the form itself stays the same.
        for _, event in ipairs({ "weremodedirty", "death", "ms_becameghost", "ms_respawnedfromghost" }) do
            inst:ListenForEvent(event, Refresh)
        end
    end

    -- Vanilla calls this every time Woodie gets a new groundpounder.
    local orig_SetUpGroundPounder = inst.SetUpGroundPounder
    inst.SetUpGroundPounder = function(inst, ...)
        orig_SetUpGroundPounder(inst, ...)
        DoubleBeaverShockwaveRadii(inst.components.groundpounder)
    end
end)
