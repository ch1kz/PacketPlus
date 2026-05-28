--!strict

local ruleBuilders = require(script.Parent.Parent.RuleBuilders)

return ruleBuilders.fixed("NumberU32", ("NumberU32" :: any) :: number, 4, "readU32", "writeU32")
