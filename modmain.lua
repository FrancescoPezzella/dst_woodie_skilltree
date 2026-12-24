Assets = {
    Asset("IMAGE", "images/lucy_icon_one.tex"),
    Asset("ATLAS", "images/lucy_icon_one.xml"),
    Asset("IMAGE", "images/lucy_icon_two.tex"),
    Asset("ATLAS", "images/lucy_icon_two.xml"),
    Asset("IMAGE", "images/lucy_icon_three.tex"),
    Asset("ATLAS", "images/lucy_icon_three.xml"),
    Asset("IMAGE", "images/scared_mob.tex"),
    Asset("ATLAS", "images/scared_mob.xml"),
    Asset("IMAGE", "images/no_wetness.tex"),
    Asset("ATLAS", "images/no_wetness.xml"),
    Asset("IMAGE", "images/weregoose_mastery.tex"),
    Asset("ATLAS", "images/weregoose_mastery.xml"),
    Asset("IMAGE", "images/werebeaver_run.tex"),
    Asset("ATLAS", "images/werebeaver_run.xml"),
}

-- Each feature has its own file with its strings, tuning and hooks.
modimport("modmain/lumberjack")
modimport("modmain/lucy")
modimport("modmain/allegiance")
modimport("modmain/carving")
modimport("modmain/wereforms")
modimport("modmain/werebeaver")
modimport("modmain/weregoose")

-- Register the tree last: BuildSkillsData reads the STRINGS set above.
local SkillTreeDefs   = require("prefabs/skilltree_defs")
local BuildSkillsData = require("prefabs/skilltree_woodie_rework")
local data            = BuildSkillsData(SkillTreeDefs.FN)
SkillTreeDefs.CreateSkillTreeFor("woodie", data.SKILLS)
SkillTreeDefs.SKILLTREE_ORDERS["woodie"] = data.ORDERS
