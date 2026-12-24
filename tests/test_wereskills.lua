-- Skills that change the were-forms, and Safe-r Transformation.
local T = {}

-- A Woodie whose were-form changes the way vanilla does it. Vanilla resets everything on every
-- transformation, and also when Woodie is revived, but it only pushes "weremodedirty" if the form changed.
local function new_were(...)
    local w = new_woodie(...)
    local c = w.components
    w.speed, w.bite, w.periodic, w.dead = {}, {}, nil, false
    c.locomotor = {
        SetExternalSpeedMultiplier = function(_, _, key, mult) w.speed[key] = mult end,
        RemoveExternalSpeedMultiplier = function(_, _, key) w.speed[key] = nil end,
    }
    c.combat = { externaldamagemultipliers = {
        SetModifier = function(_, _, mult, key) w.bite[key] = mult end,
        RemoveModifier = function(_, _, key) w.bite[key] = nil end,
    } }
    c.moisture = { SetInherentWaterproofness = function(_, value) w.waterproof = value end }
    c.health = { IsDead = function() return w.dead end }
    w.DoPeriodicTask = function(_, _, fn)
        w.periodic = fn
        return { Cancel = function() w.periodic = nil end }
    end

    function w:Reset()
        self.waterproof = self.form and TUNING.WATERPROOFNESS_LARGE or 0
        c.worker, c.groundpounder = nil, nil
        if self.form == "Werebeaver" then
            local mult = TUNING.SKILLS.WOODIE.BEAVER_WORK_MULTIPLIER
            self.work = {
                CHOP = 4 * (self.skills.woodie_curse_beaver_2 and mult.CHOP or 1),
                MINE = .5 * (self.skills.woodie_curse_beaver_1 and mult.MINE or 1),
            }
            c.worker = { SetAction = function(_, action, value) self.work[action.id] = value end }
            self:AddComponent("groundpounder")
            self:SetUpGroundPounder()
        end
    end
    function w:Become(form)
        self.form = form
        self:Reset()
        self:PushEvent("weremodedirty")
    end
    function w:Die()
        self.dead = true
        self:PushEvent("death")
    end
    function w:BecomeGhost()
        self.dead = false
        self:AddTag("playerghost")
        self:PushEvent("ms_becameghost")
    end
    function w:Revive()
        self:RemoveTag("playerghost")
        self:Reset()
        self:PushEvent("ms_respawnedfromghost")
    end
    return w
end

local ALL = {
    "woodie_curse_goose_2", "woodie_curse_beaver_1", "woodie_curse_beaver_2", "woodie_curse_beaver_3",
    "woodie_curse_epic_beaver",
}

local function assert_beaver(w, what)
    assert_equal(w.waterproof, TUNING.WATERPROOFNESS_ABSOLUTE, what .. ", waterproofness")
    assert_equal(w.work.CHOP, 7.2, what .. ", chopping")
    assert_equal(w.work.MINE, 1.25, what .. ", mining")
    assert_equal(w.speed.beaver_lazy_forage_speed, 125 / 110, what .. ", speed")
    assert_equal(w.bite.beaver_bite_damage, 2, what .. ", bite")
    assert(w.periodic, what .. ", not picking up items")
    local gp = w.components.groundpounder
    assert_equal(gp.initialRadius + (gp.numRings - 1) * gp.radiusStepDistance + gp.ringWidth, 16, what .. ", shockwave")
    assert_equal(gp.damageRings, 3, what .. ", rings with damage")
end

local function assert_no_beaver(w, what)
    assert_equal(w.speed.beaver_lazy_forage_speed, nil, what .. ", speed")
    assert_equal(w.bite.beaver_bite_damage, nil, what .. ", bite")
    assert_equal(w.periodic, nil, what .. ", picking up items")
end

T["the Werebeaver gets all his skills when transforming"] = function()
    local w = new_were(unpack(ALL))
    w:Become("Werebeaver")
    assert_beaver(w, "transformed")
    w:Become(nil)
    assert_no_beaver(w, "human")
    assert_equal(w.waterproof, 0, "human, waterproofness")
    w:Become("Werebeaver")
    assert_beaver(w, "transformed again")
end

T["the Werebeaver gets all his skills after loading"] = function()
    local w = new_were()
    w:Become("Werebeaver")
    assert_no_beaver(w, "before the skills are loaded")
    for _, id in ipairs(ALL) do set_skill(w, id, true) end
    assert_beaver(w, "loaded")
end

T["the Werebeaver keeps his skills after dying and being revived"] = function()
    local w = new_were(unpack(ALL))
    w:Become("Werebeaver")
    w:Die()
    assert_no_beaver(w, "dead")
    w:BecomeGhost()
    assert_no_beaver(w, "ghost")
    w:Revive()
    assert_beaver(w, "revived")
end

T["a Werebeaver loaded as a ghost does not pick up items"] = function()
    local w = new_were()
    w:Become("Werebeaver")
    w:BecomeGhost()
    for _, id in ipairs(ALL) do set_skill(w, id, true) end
    assert_no_beaver(w, "ghost")
end

T["without skills the Werebeaver only has the bigger shockwave"] = function()
    local w = new_were()
    w:Become("Werebeaver")
    assert_no_beaver(w, "no skills")
    assert_equal(w.work.CHOP, 4, "chopping")
    assert_equal(w.work.MINE, .5, "mining")
end

T["Water-Repellent Transformations works in every were-form, also when revived"] = function()
    for _, form in ipairs({ "Werebeaver", "Weremoose", "Weregoose" }) do
        local w = new_were("woodie_curse_goose_2")
        w:Become(form)
        assert_equal(w.waterproof, TUNING.WATERPROOFNESS_ABSOLUTE, form)
        w:Die()
        w:BecomeGhost()
        w:Revive()
        assert_equal(w.waterproof, TUNING.WATERPROOFNESS_ABSOLUTE, form .. " revived")
    end
end

T["foraging takes one item at a time and reports it to a minigame"] = function()
    local w = new_were("woodie_curse_beaver_2")
    local cheated, given
    w.components.inventory.GiveItem = function(_, item) given = item end
    w.components.minigame_participator = { GetMinigame = function()
        return { PushEvent = function(_, event, data) cheated = event == "pickupcheat" and data.item end }
    end }
    local item, single = new_entity("goldnugget"), new_entity("goldnugget")
    item.GetPosition = function() return Vector3(0, 0, 0) end
    item.components.stackable = { Get = function() return single end }
    fake.FindPickupableItem = function() return item end
    fake.SpawnPrefab = function() return { Transform = { SetPosition = function() end } } end
    w:Become("Werebeaver")
    w.periodic(w)
    assert_equal(given, single, "given")
    assert_equal(cheated, item, "reported")
end

T["Safe-r Transformation makes mobs forget Woodie for a while"] = function()
    for _, skill in ipairs({ "woodie_curse_safer_transform", "none" }) do
        local w, mob = new_were(skill), new_entity("hound")
        mob:AddComponent_Combat(w)
        TheSim = { FindEntities = function() return { mob, new_entity("rock") } end }
        w:PushEvent("transform_person")
        local combat, active = mob.components.combat, skill ~= "none"
        assert_equal(combat.target == nil, active, skill .. ", target dropped")
        assert_equal(combat:ShouldAggro(w), not active, skill .. ", may attack")
        w:RunTasks()
        assert_equal(combat:ShouldAggro(w), true, skill .. ", may attack afterwards")
    end
end

return T
