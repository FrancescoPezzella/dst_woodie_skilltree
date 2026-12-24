local STRINGS = GLOBAL.STRINGS

-- Skills shared by all were-forms.
STRINGS.SKILLTREE.WOODIE.WOODIE_CURSE_SAFER_TRANSFORM_TITLE = "Safe-r Transformation"
STRINGS.SKILLTREE.WOODIE.WOODIE_CURSE_SAFER_TRANSFORM_DESC  =
    "When transforming back to human, all mobs will momentarily stop targeting Woodie."

STRINGS.SKILLTREE.WOODIE.WOODIE_CURSE_GOOSE_2_TITLE = "Water-Repellent Transformations"
STRINGS.SKILLTREE.WOODIE.WOODIE_CURSE_GOOSE_2_DESC  = "Become completely waterproof while transformed."

TUNING.SKILLS.WOODIE.WEREMETER[1] = 1.8
STRINGS.SKILLTREE.WOODIE.WOODIE_CURSE_WEREMETER_1_TITLE = "Transformation Timer"
STRINGS.SKILLTREE.WOODIE.WOODIE_CURSE_WEREMETER_1_DESC  = "Were-forms last much longer."

----------------------------------------------------------------------------------

local SAFER_TRANSFORM_RADIUS   = 30
-- Intended: starts together with the animation, so Woodie is safe while he turns back.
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

AddPrefabPostInit("woodie", function(inst)
    if not GLOBAL.TheWorld.ismastersim then return end

    inst:ListenForEvent("transform_person", function(inst)
        local stu = inst.components.skilltreeupdater
        if stu and stu:IsActivated("woodie_curse_safer_transform") then
            DoSaferTransformation(inst)
        end
    end)

    inst:ListenForEvent("weremodedirty", RefreshWereformWaterproofness)
    -- Vanilla resets the were-form on revival, but the form itself stays the same.
    inst:ListenForEvent("ms_respawnedfromghost", RefreshWereformWaterproofness)
    inst:ListenForEvent("woodie_water_repellent_changed", RefreshWereformWaterproofness)
end)
