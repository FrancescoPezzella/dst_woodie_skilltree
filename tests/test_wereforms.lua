-- Werebeaver shockwave and Weregoose map flight.
local T = {}

local function new_goose(...)
    local goose = new_woodie(...)
    goose.form = "Weregoose"
    goose:AddTag("weregoose")
    return goose
end

local function GetFlight(goose, place)
    return ACTIONS_MAP_REMAP[ACTIONS.USE_WEREFORM_SKILL.code]({ doer = goose }, Vector3(PLACES[place], 0, 0))
end

T["the Weregoose can only fly to allowed places on land"] = function()
    local goose = new_goose("woodie_curse_goose_mastery")
    for place, allowed in pairs({ LAND = true, OCEAN = false, NO_TELEPORT = false, NO_CAVE_IN = false }) do
        assert_equal(GetFlight(goose, place) ~= nil, allowed, place)
    end
    no_teleport_from_start = true
    local flight = GetFlight(goose, "LAND")
    no_teleport_from_start = false
    assert_equal(flight, nil, "from a place without teleporting")
end

T["clients also refuse the ocean"] = function()
    local goose = new_goose("woodie_curse_goose_mastery")
    TheWorld.ismastersim = false
    local land, ocean = GetFlight(goose, "LAND"), GetFlight(goose, "OCEAN")
    TheWorld.ismastersim = true
    assert(land, "land refused")
    assert_equal(ocean, nil, "ocean")
end

T["the map flight needs Weregoose Mastery"] = function()
    assert_equal(GetFlight(new_goose(), "LAND"), nil)
end

T["the map flight costs 50 Wereness, or whatever is left"] = function()
    for before, after in pairs({ [100] = 50, [30] = 0 }) do
        local goose = new_goose("woodie_curse_goose_mastery")
        local wereness = before
        goose.components.wereness = { DoDelta = function(_, delta) wereness = math.max(0, wereness + delta) end }
        goose.Physics = { Teleport = function(_, x) goose.x = x end }
        goose.ResetMinimapOffset, goose.SnapCamera = function() end, function() end
        local flight = GetFlight(goose, "LAND")
        assert_equal(flight.action.fn(flight), true, "flown")
        assert_equal(goose.x, PLACES.LAND, "landed at")
        assert_equal(wereness, after, "Wereness left from " .. before)
    end
end

T["the map shows that you choose the destination"] = function()
    local goose = new_goose("woodie_curse_goose_mastery")
    -- Vanilla's Weregoose uses one text for all actions.
    goose.ActionStringOverride = function() return STRINGS.ACTIONS.USE_WEREFORM_SKILL.GOOSE, true end
    local text, overridden = GetFlight(goose, "LAND"):GetActionString()
    assert_equal(text, "Takeoff (Fixed)", "text")
    assert_equal(overridden, true, "without a target name")
end

T["the map flight also works with a controller"] = function()
    for _, case in ipairs({
        { true, true, "woodie_curse_goose_mastery" },
        { false, true, "woodie_curse_epic_goose" },
        { false, false, "woodie_curse_goose_mastery" },
    }) do
        local offered, on_map, skill = unpack(case)
        local goose = new_goose(skill)
        goose.checkingmapactions = on_map
        goose.components.playercontroller = { isclientcontrollerattached = true }
        local picker = { inst = goose, GetRightClickActions = function() return {} end }
        function picker:SortActionList(actions, pos)
            local t = {}
            for i, action in ipairs(actions) do t[i] = BufferedAction(self.inst, nil, action, nil, pos) end
            return t
        end
        component_hooks.playeractionpicker(picker)
        local actions = picker:GetRightClickActions(Vector3(0, 0, 0))
        assert_equal(actions[1] ~= nil and actions[1].action == ACTIONS.USE_WEREFORM_SKILL, offered,
            skill .. (on_map and " on the map" or " outside the map"))
    end
end

T["the map flight has an animation on server and client"] = function()
    for _, stategraph in ipairs({ "wilson", "wilson_client" }) do
        assert(action_handlers[stategraph][ACTIONS.USE_WEREFORM_SKILL_MAP], "no handler in " .. stategraph)
    end
end

-- Runs vanilla's shockwave with an object every 0.1 units.
T["the shockwave hits everything up to 16 units"] = function()
    local beaver = new_woodie("woodie_curse_epic_beaver")
    beaver.components.locomotor = { RemoveExternalSpeedMultiplier = function() end }
    beaver.components.health = { IsDead = function() return false end }
    beaver.components.combat = {
        externaldamagemultipliers = { RemoveModifier = function() end },
        EnableAreaDamage = function() end,
        CanTarget = function() return true end,
        IsAlly = function() return false end,
        DoAttack = function(_, target) target.hurt = true end,
    }
    beaver.components.moisture = { SetInherentWaterproofness = function() end }
    beaver.GetPosition = function() return Vector3(0, 0, 0) end
    beaver:AddComponent("groundpounder")
    beaver:SetUpGroundPounder()
    beaver.form = "Werebeaver"
    beaver:PushEvent("weremodedirty")

    local objects = {}
    for i = 0, 200 do
        local object = new_entity("object")
        object.distance = i / 10
        object.IsInLimbo = function() return false end
        object.GetDistanceSqToPoint = function() return object.distance ^ 2 end
        object.components.health = { IsDead = function() return false end }
        object.components.workable = {
            action = ACTIONS.CHOP,
            CanBeWorked = function() return true end,
            WorkedBy = function() object.worked = true end,
        }
        objects[#objects + 1] = object
    end
    TheSim = { FindEntities = function(_, _, _, _, radius, must_tags)
        local found = {}
        for _, object in ipairs(must_tags and {} or objects) do
            if object.distance <= radius then found[#found + 1] = object end
        end
        return found
    end }
    fake.SpawnPrefab = function()
        return { Transform = { SetPosition = function() end, SetScale = function() end } }
    end

    beaver.components.groundpounder:GroundPound()
    beaver:RunTasks()
    for _, object in ipairs(objects) do
        local expected = object.distance <= 16
        assert_equal(object.worked == true, expected, "worked at " .. object.distance)
        assert_equal(object.hurt == true, expected, "hurt at " .. object.distance)
    end
end

return T
