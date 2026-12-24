-- Keep these 5 base constants in sync with the CURRENT shipped scripts.zip, not a cached copy.
local POS_Y_1 =  171
local POS_Y_2 = POS_Y_1 - 39
local POS_Y_3 = POS_Y_1 - (39 * 2)
local POS_Y_4 = POS_Y_1 - (39 * 3)
local POS_Y_5 = POS_Y_1 - (39 * 4)

local HUMAN_POS_Y_1 = POS_Y_1
local HUMAN_POS_Y_2 = HUMAN_POS_Y_1 - 37
local HUMAN_POS_Y_3 = HUMAN_POS_Y_2 - 37
local HUMAN_POS_Y_4 = HUMAN_POS_Y_3 - 49
local HUMAN_POS_Y_5 = HUMAN_POS_Y_4 - 39

local ALLEGIANCE_POS_Y_1 = POS_Y_1
local ALLEGIANCE_POS_Y_2 = 128
local ALLEGIANCE_POS_Y_3 = 84
local ALLEGIANCE_POS_Y_4 = 38

local WEREMETER_POS_X = -207

local BEAVER_POS_X = WEREMETER_POS_X + 65
local MOOSE_POS_X = BEAVER_POS_X + 44.5
local GOOSE_POS_X = MOOSE_POS_X  + 43.5

local LUCY_COMBAT_POS_X = 35
local QUICKPICKER_TREEGUARD_POS_X = LUCY_COMBAT_POS_X + 40 + 32

local LUCY_POS_X_1 = (LUCY_COMBAT_POS_X + QUICKPICKER_TREEGUARD_POS_X) * .5
local LUCY_POS_X_2 = LUCY_POS_X_1 - 28
local LUCY_POS_X_3 = LUCY_POS_X_1 + 31

local ALLEGIANCE_LOCK_X = 199
local ALLEGIANCE_SHADOW_X = ALLEGIANCE_LOCK_X - 23
local ALLEGIANCE_LUNAR_X  = ALLEGIANCE_LOCK_X + 24

local CURSE_TITLE_X = (GOOSE_POS_X + WEREMETER_POS_X) * .5
local HUMAN_TITLE_X = LUCY_POS_X_1
local ALLEGIANCE_TILE_X = ALLEGIANCE_LOCK_X

local TITLE_Y = POS_Y_1 + 30

local function CreateAddTagFn(tag)
    return function(inst) inst:AddTag(tag) end
end

local function CreateRemoveTagFn(tag)
    return function(inst) inst:RemoveTag(tag) end
end

local function CustomIcon(tex_name)
    local atlas = "images/skilltree/" .. tex_name .. ".xml"
    local tex   = tex_name .. ".tex"
    return {
        init = function(button, root, fromfrontend, prefabname, activatedskills)
            local orig_SetTextures = button.SetTextures
            button.SetTextures = function(self_btn, atlas_arg, normal_tex, ...)
                self_btn._current_ring_tex = normal_tex
                return orig_SetTextures(self_btn, atlas_arg, normal_tex, ...)
            end

            local Image = require("widgets/image")
            local icon = button:AddChild(Image(atlas, tex))
            icon:ScaleToSize(28, 28)
            icon:MoveToFront()
            button._skill_icon = icon
        end,
        onlocked = function(button, initial)
            if button._skill_icon then
                if button._current_ring_tex == "selectable.tex" then
                    button._skill_icon:SetTint(1, 1, 1, 1)
                else
                    button._skill_icon:SetTint(0.4, 0.4, 0.4, 1)
                end
            end
        end,
        onunlocked = function(button, initial)
            if button._skill_icon then button._skill_icon:SetTint(1, 1, 1, 1) end
        end,
    }
end

local function AddTreeguardDamageBonus(inst)
    local damagetypebonus = inst.components.damagetypebonus
    if damagetypebonus ~= nil then
        local full_bonus = TUNING.SKILLS.WOODIE.DAMAGE_BONUS_VS_TREEGUARDS * TUNING.SKILLS.WOODIE.DAMAGE_BONUS_VS_TREEGUARDS
        damagetypebonus:AddBonus("evergreens", inst, full_bonus, "woodie_treeguard_feller_rework")
    end
end

local function RemoveTreeguardDamageBonus(inst)
    local damagetypebonus = inst.components.damagetypebonus
    if damagetypebonus ~= nil then
        damagetypebonus:RemoveBonus("evergreens", inst, "woodie_treeguard_feller_rework")
    end
end

local function RecalculateWereformSpeed(inst)
    inst:RecalculateWereformSpeed()
end

--------------------------------------------------------------------------------------------------

local ORDERS =
{
    {"curse",       { CURSE_TITLE_X,     TITLE_Y }},
    {"human",       { HUMAN_TITLE_X,     TITLE_Y }},
    {"allegiance",  { ALLEGIANCE_TILE_X, TITLE_Y }},
}

--------------------------------------------------------------------------------------------------

local function BuildSkillsData(SkillTreeFns)
    local skills =
    {
        --------------------------------------------------------------------
        -- CURSE
        --------------------------------------------------------------------

        woodie_curse_safer_transform = {
            pos = {WEREMETER_POS_X, POS_Y_1},
            group = "curse",
            tags = {"curse"},
            button_decorations = CustomIcon("scared_mob"),
            root = true,
            connects = {
                "woodie_curse_goose_2",
            },
        },

        woodie_curse_goose_2 = {
            pos = {WEREMETER_POS_X, POS_Y_2},
            group = "curse",
            tags = {"curse"},
            button_decorations = CustomIcon("no_wetness"),
            connects = {
                "woodie_curse_weremeter_1",
            },
            onactivate   = function(inst) inst:PushEvent("woodie_water_repellent_changed") end,
            ondeactivate = function(inst) inst:PushEvent("woodie_water_repellent_changed") end,
        },

        woodie_curse_weremeter_1 = {
            pos = {WEREMETER_POS_X, POS_Y_3},
            group = "curse",
            tags = {"curse", "weremeter"},
            icon = "woodie_curse_weremeter_3",
        },

        --------------------------------------------------------------------

        woodie_curse_master_lock = {
            pos = {WEREMETER_POS_X, POS_Y_4},
            group = "curse",
            tags = {"curse", "lock"},
            root = true,
            lock_open = function(prefabname, activatedskills, readonly)
                return SkillTreeFns.CountTags(prefabname, "curse", activatedskills) >= 6
            end,
            connects = {
                "woodie_curse_master",
            },
        },

        woodie_curse_master = {
            pos = {WEREMETER_POS_X, POS_Y_5},
            group = "curse",
            tags = {"cursemaster"},
            onactivate   = CreateAddTagFn("cursemaster"),
            ondeactivate = CreateRemoveTagFn("cursemaster"),
        },

        --------------------------------------------------------------------

        woodie_curse_beaver_1 = {
            pos = {BEAVER_POS_X, POS_Y_1},
            group = "curse",
            tags = {"curse", "beaver"},
            icon = "woodie_curse_beaver_2",
            root = true,
            connects = {
                "woodie_curse_beaver_2",
            },
            onactivate   = function(inst) inst:PushEvent("woodie_beaver_work_speed_changed") end,
            ondeactivate = function(inst) inst:PushEvent("woodie_beaver_work_speed_changed") end,
        },

        woodie_curse_beaver_2 = {
            pos = {BEAVER_POS_X, POS_Y_2},
            group = "curse",
            tags = {"curse", "beaver"},
            button_decorations = CustomIcon("werebeaver_run"),
            connects = {
                "woodie_curse_beaver_3",
            },
            onactivate   = function(inst) inst:PushEvent("woodie_beaver_lazy_forage_changed") end,
            ondeactivate = function(inst) inst:PushEvent("woodie_beaver_lazy_forage_changed") end,
        },

        woodie_curse_beaver_3 = {
            pos = {BEAVER_POS_X, POS_Y_3},
            group = "curse",
            tags = {"curse", "beaver", "recoilimmune"},
            connects = {
                "woodie_curse_beaver_lock",
            },
            onactivate = function(inst)
                if inst:IsWerebeaver() then
                    inst:AddTag("toughworker")
                end
                inst:PushEvent("woodie_beaver_bite_damage_changed")
            end,
            ondeactivate = function(inst) inst:PushEvent("woodie_beaver_bite_damage_changed") end,
        },

        woodie_curse_beaver_lock = {
            pos = {BEAVER_POS_X, POS_Y_4},
            group = "curse",
            tags = {"curse", "lock"},
            lock_open = function(prefabname, activatedskills, readonly)
                return
                    SkillTreeFns.CountTags(prefabname, "beaver", activatedskills) >= 3 and
                    SkillTreeFns.CountTags(prefabname, "moose_epic", activatedskills) == 0 and
                    SkillTreeFns.CountTags(prefabname, "goose_mastery", activatedskills) == 0
            end,
            connects = {
                "woodie_curse_epic_beaver",
            },
        },

        woodie_curse_epic_beaver = {
            pos = {BEAVER_POS_X, POS_Y_5},
            group = "curse",
            tags = {"curse", "beaver_epic"},
        },

        --------------------------------------------------------------------

        woodie_curse_moose_1 = {
            pos = {MOOSE_POS_X, POS_Y_1},
            group = "curse",
            tags = {"curse", "moose"},
            root = true,
            onactivate   = RecalculateWereformSpeed,
            ondeactivate = RecalculateWereformSpeed,
            connects = {
                "woodie_curse_moose_2",
            },
        },

        woodie_curse_moose_2 = {
            pos = {MOOSE_POS_X, POS_Y_2},
            group = "curse",
            tags = {"curse", "moose"},
            connects = {
                "woodie_curse_moose_3",
            },
            onactivate = function(inst)
                if inst:IsWeremoose() then
                    local regendata = TUNING.SKILLS.WOODIE.MOOSE_HEALTH_REGEN
                    inst.components.health:AddRegenSource(inst, regendata.amount, regendata.period, "weremoose_skill")
                end
            end,
        },

        woodie_curse_moose_3 = {
            pos = {MOOSE_POS_X, POS_Y_3},
            group = "curse",
            tags = {"curse", "moose"},
            connects = {
                "woodie_curse_moose_lock",
            },
        },

        woodie_curse_moose_lock = {
            pos = {MOOSE_POS_X, POS_Y_4},
            group = "curse",
            tags = {"curse", "lock"},
            lock_open = function(prefabname, activatedskills, readonly)
                return
                    SkillTreeFns.CountTags(prefabname, "moose", activatedskills) >= 3 and
                    SkillTreeFns.CountTags(prefabname, "beaver_epic", activatedskills) == 0 and
                    SkillTreeFns.CountTags(prefabname, "goose_mastery", activatedskills) == 0
            end,
            connects = {
                "woodie_curse_epic_moose",
            },
        },

        woodie_curse_epic_moose = {
            pos = {MOOSE_POS_X, POS_Y_5},
            group = "curse",
            tags = {"curse", "moose_epic"},
            onactivate = function(inst)
                inst:AddTag("weremoosecombo")

                if inst:IsWeremoose() then
                    inst.components.planardefense:AddBonus(inst, TUNING.SKILLS.WOODIE.MOOSE_PLANAR_DEF, "weremoose_skill")
                end
            end,
            ondeactivate = CreateRemoveTagFn("weremoosecombo"),
        },

        --------------------------------------------------------------------

        woodie_curse_goose_1 = {
            pos = {GOOSE_POS_X, POS_Y_1},
            group = "curse",
            tags = {"curse", "goose"},
            root = true,
            onactivate   = RecalculateWereformSpeed,
            ondeactivate = RecalculateWereformSpeed,
            connects = {
                "woodie_curse_goose_3",
            },
        },

        woodie_curse_goose_3 = {
            pos = {GOOSE_POS_X, POS_Y_2},
            group = "curse",
            tags = {"curse", "goose"},
            connects = {
                "woodie_curse_epic_goose",
            },
            onactivate = function(inst)
                if inst:IsWeregoose() and not inst.components.attackdodger then
                    inst:AddComponent("attackdodger")
                    inst.components.attackdodger:SetCooldownTime(TUNING.SKILLS.WOODIE.GOOSE_DODGE_COOLDOWN_TIME)
                    inst.components.attackdodger:SetOnDodgeFn(inst.OnDodgeAttack)
                end
            end,
        },

        woodie_curse_epic_goose = {
            pos = {GOOSE_POS_X, POS_Y_3},
            group = "curse",
            tags = {"curse", "goose", "goose_epic"},
            connects = {
                "woodie_curse_goose_lock",
            },
        },

        woodie_curse_goose_lock = {
            pos = {GOOSE_POS_X, POS_Y_4},
            group = "curse",
            tags = {"curse", "lock"},
            lock_open = function(prefabname, activatedskills, readonly)
                return
                    SkillTreeFns.CountTags(prefabname, "goose", activatedskills) >= 3 and
                    SkillTreeFns.CountTags(prefabname, "beaver_epic", activatedskills) == 0 and
                    SkillTreeFns.CountTags(prefabname, "moose_epic", activatedskills) == 0
            end,
            connects = {
                "woodie_curse_goose_mastery",
            },
        },

        woodie_curse_goose_mastery = {
            pos = {GOOSE_POS_X, POS_Y_5},
            group = "curse",
            tags = {"curse", "goose_epic", "goose_mastery"},
            button_decorations = CustomIcon("weregoose_mastery"),
        },

        --------------------------------------------------------------------
        -- HUMAN
        --------------------------------------------------------------------

        woodie_human_lucy_1 = {
            pos = {LUCY_POS_X_1, HUMAN_POS_Y_4},
            group = "human",
            tags = {"human", "lucy"},
            root = true,
            connects = {
                "woodie_human_lucy_2",
                "woodie_human_lucy_3",
            },
        },

        woodie_human_lucy_2 = {
            pos = {LUCY_POS_X_2, HUMAN_POS_Y_5},
            group = "human",
            tags = {"human", "lucy"},
        },

        woodie_human_lucy_3 = {
            pos = {LUCY_POS_X_3, HUMAN_POS_Y_5},
            group = "human",
            tags = {"human", "lucy"},
        },

        --------------------------------------------------------------------

        woodie_human_lucy_revenge = {
            pos = {LUCY_COMBAT_POS_X, HUMAN_POS_Y_1},
            group = "human",
            tags = {"human", "lucy"},
            button_decorations = CustomIcon("lucy_icon_one"),
            root = true,
            connects = {
                "woodie_human_lucy_effectiveness",
            },
            onactivate = function(inst, fromload)
                if not fromload then inst:PushEvent("woodie_lucy_skill_changed") end
            end,
            ondeactivate = function(inst, fromload)
                if not fromload then inst:PushEvent("woodie_lucy_skill_changed") end
            end,
        },

        woodie_human_lucy_effectiveness = {
            pos = {LUCY_COMBAT_POS_X, HUMAN_POS_Y_2},
            group = "human",
            tags = {"human", "lucy"},
            button_decorations = CustomIcon("lucy_icon_two"),
            connects = {
                "woodie_human_lucy_utility",
            },
            onactivate = function(inst, fromload)
                if not fromload then inst:PushEvent("woodie_lucy_skill_changed") end
            end,
            ondeactivate = function(inst, fromload)
                if not fromload then inst:PushEvent("woodie_lucy_skill_changed") end
            end,
        },

        woodie_human_lucy_utility = {
            pos = {LUCY_COMBAT_POS_X, HUMAN_POS_Y_3},
            group = "human",
            tags = {"human", "lucy"},
            button_decorations = CustomIcon("lucy_icon_three"),
            onactivate = function(inst, fromload)
                if not fromload then inst:PushEvent("woodie_lucy_skill_changed") end
            end,
            ondeactivate = function(inst, fromload)
                if not fromload then inst:PushEvent("woodie_lucy_skill_changed") end
            end,
        },

        --------------------------------------------------------------------

        woodie_human_quickpicker = {
            pos = {QUICKPICKER_TREEGUARD_POS_X, HUMAN_POS_Y_1},
            group = "human",
            tags = {"human", "quickpicker"},
            icon = "woodie_human_quickpicker_3",
            onactivate   = CreateAddTagFn("woodiequickpicker"),
            ondeactivate = CreateRemoveTagFn("woodiequickpicker"),
            root = true,
            connects = {
                "woodie_human_treeguard",
            },
            defaultfocus = true,
        },

        woodie_human_treeguard = {
            pos = {QUICKPICKER_TREEGUARD_POS_X, HUMAN_POS_Y_2},
            group = "human",
            tags = {"human", "treeguard"},
            icon = "woodie_human_treeguard_2",
            onactivate   = AddTreeguardDamageBonus,
            ondeactivate = RemoveTreeguardDamageBonus,
            connects = {
                "woodie_human_treeguard_max",
            },
        },

        woodie_human_treeguard_max = {
            pos = {QUICKPICKER_TREEGUARD_POS_X, HUMAN_POS_Y_3},
            group = "human",
            tags = {"human", "treeguard"},
        },

        --------------------------------------------------------------------
        -- ALLEGIANCE (unchanged from vanilla)
        --------------------------------------------------------------------

        woodie_allegiance_lock_1 = {
            pos = {ALLEGIANCE_LOCK_X, ALLEGIANCE_POS_Y_1},
            group = "allegiance",
            tags = {"allegiance","lock"},
            root = true,
            lock_open = function(prefabname, activatedskills, readonly)
                return SkillTreeFns.CountSkills(prefabname, activatedskills) >= 12
            end,
        },

        woodie_allegiance_lock_2 = SkillTreeFns.MakeFuelWeaverLock(
            { pos = {ALLEGIANCE_SHADOW_X, ALLEGIANCE_POS_Y_2} }
        ),

        woodie_allegiance_lock_4 = SkillTreeFns.MakeNoLunarLock(
            { pos = {ALLEGIANCE_SHADOW_X, ALLEGIANCE_POS_Y_3} }
        ),

        woodie_allegiance_shadow = {
            icon = "wilson_favor_shadow",
            pos = {ALLEGIANCE_SHADOW_X , ALLEGIANCE_POS_Y_4},
            group = "allegiance",
            tags = {"allegiance","shadow","shadow_favor"},
            locks = {"woodie_allegiance_lock_1", "woodie_allegiance_lock_2", "woodie_allegiance_lock_4"},

            onactivate = function(inst, fromload)
                inst:AddTag("player_shadow_aligned")
                inst:UpdateShadowDominanceState()

                local damagetyperesist = inst.components.damagetyperesist
                if damagetyperesist then
                    damagetyperesist:AddResist("shadow_aligned", inst, TUNING.SKILLS.WOODIE.ALLEGIANCE_SHADOW_RESIST, "allegiance_shadow")
                end
                local damagetypebonus = inst.components.damagetypebonus
                if damagetypebonus then
                    damagetypebonus:AddBonus("lunar_aligned", inst, TUNING.SKILLS.WOODIE.ALLEGIANCE_VS_LUNAR_BONUS, "allegiance_shadow")
                end
            end,
            ondeactivate = function(inst, fromload)
                inst:RemoveTag("player_shadow_aligned")
                inst:UpdateShadowDominanceState()

                local damagetyperesist = inst.components.damagetyperesist
                if damagetyperesist then
                    damagetyperesist:RemoveResist("shadow_aligned", inst, "allegiance_shadow")
                end
                local damagetypebonus = inst.components.damagetypebonus
                if damagetypebonus then
                    damagetypebonus:RemoveBonus("lunar_aligned", inst, "allegiance_shadow")
                end
            end,
        },

        woodie_allegiance_lock_3 = SkillTreeFns.MakeCelestialChampionLock(
            { pos = {ALLEGIANCE_LUNAR_X, ALLEGIANCE_POS_Y_2} }
        ),

        woodie_allegiance_lock_5 = SkillTreeFns.MakeNoShadowLock(
            { pos = {ALLEGIANCE_LUNAR_X, ALLEGIANCE_POS_Y_3} }
        ),

        woodie_allegiance_lunar = {
            icon = "wilson_favor_lunar",
            pos = {ALLEGIANCE_LUNAR_X , ALLEGIANCE_POS_Y_4},
            group = "allegiance",
            tags = {"allegiance","lunar","lunar_favor"},
            locks = {"woodie_allegiance_lock_1", "woodie_allegiance_lock_3", "woodie_allegiance_lock_5"},

            onactivate = function(inst, fromload)
                inst:AddTag("player_lunar_aligned")

                local damagetyperesist = inst.components.damagetyperesist
                if damagetyperesist then
                    damagetyperesist:AddResist("lunar_aligned", inst, TUNING.SKILLS.WOODIE.ALLEGIANCE_LUNAR_RESIST, "allegiance_lunar")
                end
                local damagetypebonus = inst.components.damagetypebonus
                if damagetypebonus then
                    damagetypebonus:AddBonus("shadow_aligned", inst, TUNING.SKILLS.WOODIE.ALLEGIANCE_VS_SHADOW_BONUS, "allegiance_lunar")
                end
            end,
            ondeactivate = function(inst, fromload)
                inst:RemoveTag("player_lunar_aligned")

                local damagetyperesist = inst.components.damagetyperesist
                if damagetyperesist then
                    damagetyperesist:RemoveResist("lunar_aligned", inst, "allegiance_lunar")
                end
                local damagetypebonus = inst.components.damagetypebonus
                if damagetypebonus then
                    damagetypebonus:RemoveBonus("shadow_aligned", inst, "allegiance_lunar")
                end
            end,
        },
    }

    local WOODIE_SKILL_STRINGS = STRINGS.SKILLTREE.WOODIE

    for name, data in pairs(skills) do
        local uppercase_name = string.upper(name)

        if not data.desc then
            data.desc = WOODIE_SKILL_STRINGS[uppercase_name.."_DESC"]
        end

        if not data.lock_open then
            if not data.title then
                data.title = WOODIE_SKILL_STRINGS[uppercase_name.."_TITLE"]
            end

            if not data.icon and not data.button_decorations then
                data.icon = name
            end
        end
    end

    return {
        SKILLS = skills,
        ORDERS = ORDERS,
    }
end

--------------------------------------------------------------------------------------------------

return BuildSkillsData
