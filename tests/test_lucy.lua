-- Lucy's skills, Nightmare Lucy and Enlightened Lucy.
local T = {}

local NIGHTMARE, ENLIGHTENED, NORMAL = "0.5 0.35 0.65 1", "0.65 0.9 1 1", "1 1 1 1"

local function IsOffered(food, doer, target)
    local actions = {}
    component_actions["USEITEM/spellcaster"](food, doer, target, actions)
    return #actions == 1 and actions[1] == ACTIONS.FEED_LUCY
end

local function Feed(food, doer, target)
    return ACTIONS.FEED_LUCY.fn({ doer = doer, invobject = food, target = target }) == true
end

local function assert_refused(food, doer, target, what)
    local stack = food.stack
    assert_equal(IsOffered(food, doer, target), false, what .. ", offered")
    assert_equal(Feed(food, doer, target), false, what .. ", fed")
    assert_equal(food.stack, stack, what .. ", food left")
end

local function SaveAndLoad(lucy, owner)
    local data = {}
    lucy:OnSave(data)
    local loaded = new_lucy(owner)
    loaded:OnLoad(data)
    return loaded
end

local function new_tile(item)
    local tile = { item = item, inst = new_entity("tile"), image = {} }
    function tile.image:SetTint(...) self.tint = table.concat({ ... }, " ") end
    class_hooks["widgets/itemtile"](tile)
    return tile
end

T["a skill bought with Lucy in hand works at once"] = function()
    local w = new_woodie()
    local lucy = new_lucy(w)
    lucy:Equip()
    lucy:RunTasks()
    assert_equal(lucy.damage, 13.6, "damage without skill")
    set_skill(w, "woodie_human_lucy_utility", false)
    assert_equal(lucy.damage, 40.8, "damage with skill")
end

T["skills work right after loading"] = function()
    local w = new_woodie()
    local lucy = new_lucy(w)
    lucy:Equip()
    lucy:RunTasks()
    for _, id in ipairs({ "revenge", "effectiveness", "utility" }) do set_skill(w, "woodie_human_lucy_" .. id, true) end
    w:PushEvent("ms_skilltreeinitialized")
    assert_equal(lucy.damage, 40.8, "damage")
    assert_equal(lucy.components.tool.actions[ACTIONS.DIG], 1, "dig")
    assert_equal(lucy.components.tool.actions[ACTIONS.MINE], 1.5, "mine")
end

T["feeding needs the right allegiance, food and target"] = function()
    local none, shadow = new_woodie(), new_woodie("woodie_allegiance_shadow")
    local lunar = new_woodie("woodie_allegiance_lunar")
    local horror, brilliance = new_food("horrorfuel"), new_food("purebrilliance")
    assert_refused(horror, none, new_lucy(none), "no allegiance")
    assert_refused(horror, lunar, new_lucy(lunar), "Pure Horror with lunar")
    assert_refused(brilliance, shadow, new_lucy(shadow), "Pure Brilliance with shadow")
    assert_refused(new_food("nightmarefuel"), shadow, new_lucy(shadow), "other food")
    assert_refused(horror, shadow, new_entity("axe"), "regular Axe")
end

T["feeding uses one item and gives name and Planar Damage"] = function()
    for skill, case in pairs({
        woodie_allegiance_shadow = { "horrorfuel", "Nightmare Lucy" },
        woodie_allegiance_lunar  = { "purebrilliance", "Enlightened Lucy" },
    }) do
        local w = new_woodie(skill)
        local lucy, food = new_lucy(w), new_food(case[1])
        assert_equal(lucy:displaynamefn(), nil, "name before")
        assert_equal(lucy.components.planardamage, nil, "Planar Damage before")
        assert_equal(IsOffered(food, w, lucy), true, "offered")
        assert_equal(Feed(food, w, lucy), true, "fed")
        assert_equal(food.stack, 2, "food left")
        assert_equal(lucy:displaynamefn(), case[2], "name")
        assert_equal(lucy.components.planardamage:GetDamage(), 15, "Planar Damage")
        assert_refused(food, w, lucy, "same food again")
    end
end

T["the form survives saving, even without the skill"] = function()
    local w = new_woodie("woodie_allegiance_shadow")
    local lucy = new_lucy(w)
    Feed(new_food("horrorfuel"), w, lucy)
    local loaded = SaveAndLoad(lucy, new_woodie())
    assert_equal(loaded:displaynamefn(), "Nightmare Lucy", "name")
    assert_equal(loaded.components.planardamage:GetDamage(), 15, "Planar Damage")
end

T["a normal Lucy stays normal after saving"] = function()
    local w = new_woodie()
    local loaded = SaveAndLoad(new_lucy(w), w)
    loaded:OnLoad(nil)
    assert_equal(loaded:displaynamefn(), nil, "name")
    assert_equal(loaded.components.planardamage, nil, "Planar Damage")
end

T["the other food replaces the form"] = function()
    local w = new_woodie("woodie_allegiance_shadow")
    local lucy = new_lucy(w)
    Feed(new_food("horrorfuel"), w, lucy)
    w.skills = { woodie_allegiance_lunar = true }
    assert_equal(Feed(new_food("purebrilliance"), w, lucy), true, "fed")
    assert_equal(lucy:displaynamefn(), "Enlightened Lucy", "name")
    assert_equal(lucy.components.planardamage:GetDamage(), 15, "Planar Damage")
    assert_equal(lucy.AnimState.mult, ENLIGHTENED, "tint")
end

T["while riding only a carried Lucy can be fed"] = function()
    local w = new_woodie("woodie_allegiance_shadow")
    w.replica.rider = { IsRiding = function() return true end }
    assert_equal(IsOffered(new_food("horrorfuel"), w, new_lucy(w)), true, "carried")
    assert_equal(IsOffered(new_food("horrorfuel"), w, new_lucy(nil)), false, "on the ground")
end

T["feeding has an animation on server and client"] = function()
    for _, stategraph in ipairs({ "wilson", "wilson_client" }) do
        assert(action_handlers[stategraph][ACTIONS.FEED_LUCY], "no handler in " .. stategraph)
    end
end

T["feeding a held Lucy tints hand, ground and icon"] = function()
    local w = new_woodie("woodie_allegiance_shadow")
    local lucy = new_lucy(w)
    local tile = new_tile(lucy)
    lucy:Equip()
    assert_equal(w.AnimState.symbols["swap_object mult"], nil, "hand before")
    assert_equal(tile.image.tint, nil, "icon before")
    Feed(new_food("horrorfuel"), w, lucy)
    assert_equal(w.AnimState.symbols["swap_object mult"], NIGHTMARE, "hand")
    assert_equal(lucy.AnimState.mult, NIGHTMARE, "ground")
    assert_equal(tile.image.tint, NIGHTMARE, "icon")
end

T["the tint is back after loading"] = function()
    local w = new_woodie("woodie_allegiance_shadow")
    local lucy = new_lucy(w)
    Feed(new_food("horrorfuel"), w, lucy)
    local loaded = SaveAndLoad(lucy, w)
    loaded:Equip()
    assert_equal(w.AnimState.symbols["swap_object mult"], NIGHTMARE, "hand")
    assert_equal(loaded.AnimState.mult, NIGHTMARE, "ground")
    assert_equal(new_tile(loaded).image.tint, NIGHTMARE, "icon")
end

T["the hand loses the tint when Lucy becomes a regular Axe"] = function()
    local w = new_woodie("woodie_allegiance_shadow")
    local lucy = new_lucy(w)
    lucy:Equip()
    Feed(new_food("horrorfuel"), w, lucy)
    lucy.listeners = {} -- vanilla removes these before Lucy is unequipped
    lucy:Unequip()
    assert_equal(w.AnimState.symbols["swap_object mult"], NORMAL, "mult")
    assert_equal(w.AnimState.symbols["swap_object add"], "0 0 0 0", "add")
end

T["vanilla equip code still runs"] = function()
    local lucy = new_lucy(new_woodie())
    lucy:Equip()
    lucy:Unequip()
    assert(lucy.vanilla_equip and lucy.vanilla_unequip)
end

T["other items keep their icon"] = function()
    assert_equal(new_tile(new_entity("axe")).image.tint, nil)
end

local function new_stump(prefab)
    local stump = new_entity(prefab)
    stump:AddTag("stump")
    stump.components.workable = {
        GetWorkAction = function() return ACTIONS.DIG end,
        GetWorkLeft = function() return 1 end,
        WorkedBy = function() stump.dug = true end,
    }
    return stump
end

T["Improved Shovel digs up the stump, but only with Lucy and the skill"] = function()
    for _, case in ipairs({
        { true, true, "woodie_human_lucy_revenge", "CHOP" },
        { nil, true, "none", "CHOP" },
        { nil, false, "woodie_human_lucy_revenge", "CHOP" },
        { nil, true, "woodie_human_lucy_revenge", "MINE" },
    }) do
        local dug, equipped, skill, action = unpack(case, 1, 4)
        local w = new_woodie(skill)
        local lucy = new_lucy(w)
        if equipped then lucy:Equip() end
        local stump = new_stump("evergreen")
        w:PushEvent("finishedwork", { target = stump, action = ACTIONS[action] })
        assert_equal(stump.dug, dug, skill .. ", " .. action .. ", equipped " .. tostring(equipped))
    end
end

T["Improved Shovel digs up the stump of a cave banana tree after it falls"] = function()
    local w = new_woodie("woodie_human_lucy_revenge")
    new_lucy(w):Equip()
    local tree, stump, other = new_entity("cave_banana_tree"), new_stump("cave_banana_stump"), new_stump("evergreen")
    tree.x = 40
    TheSim = { FindEntities = function(_, x) return x == 40 and { other, stump } or {} end }
    w:PushEvent("finishedwork", { target = tree, action = ACTIONS.CHOP })
    w:RunTasks()
    assert_equal(stump.dug, nil, "while falling")
    tree:PushEvent("onremove")
    w:RunTasks()
    assert_equal(stump.dug, true, "after falling")
    assert_equal(other.dug, nil, "another stump")
end

return T
