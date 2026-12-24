-- Skill tree structure, strings and icons.
local T = {}

T["vanilla validation reports no FIXME"] = function()
    for _, line in ipairs(output) do assert(not line:find("FIXME:"), line) end
end

T["every skill has strings and an icon, every lock a description"] = function()
    for id, s in pairs(tree) do
        assert(type(s.desc) == "string" and s.desc ~= "", id .. " has no desc")
        if not s.lock_open then
            assert(type(s.title) == "string" and s.title ~= "", id .. " has no title")
            assert(s.icon or s.button_decorations, id .. " has no icon")
        end
    end
end

T["assets exist and custom icons are declared"] = function()
    local paths = {}
    for _, a in ipairs(modenv.Assets) do
        paths[a.file] = true
        assert(read_mod(a.file), "asset is missing or differs in case: " .. a.file)
    end
    local source = read_mod("scripts/prefabs/skilltree_woodie_rework.lua")
    for icon in source:gmatch('CustomIcon%("([^"]+)"%)') do
        for _, ext in ipairs({ ".tex", ".xml" }) do
            assert(paths["images/skilltree/" .. icon .. ext], "not in Assets: " .. icon .. ext)
        end
    end
end

T["only one were-form can be mastered"] = function()
    local forms = {
        beaver = { "woodie_curse_beaver_1", "woodie_curse_beaver_2", "woodie_curse_beaver_3", mastery = "woodie_curse_epic_beaver" },
        moose  = { "woodie_curse_moose_1", "woodie_curse_moose_2", "woodie_curse_moose_3", mastery = "woodie_curse_epic_moose" },
        goose  = { "woodie_curse_goose_1", "woodie_curse_goose_3", "woodie_curse_epic_goose", mastery = "woodie_curse_goose_mastery" },
    }
    for name, form in pairs(forms) do
        local lock, active = tree["woodie_curse_" .. name .. "_lock"], {}
        assert_equal(lock.lock_open("woodie", active, false), false, name .. " without skills")
        for _, id in ipairs(form) do active[id] = true end
        assert_equal(lock.lock_open("woodie", active, false), true, name .. " with 3 skills")
        for other, data in pairs(forms) do
            if other ~= name then
                active[data.mastery] = true
                assert_equal(lock.lock_open("woodie", active, false), false, name .. " after " .. other .. " mastery")
                active[data.mastery] = nil
            end
        end
    end
end

return T
