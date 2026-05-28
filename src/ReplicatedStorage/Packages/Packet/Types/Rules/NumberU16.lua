--!strict

local ruleBuilders = require(script.Parent.Parent.RuleBuilders)

return ruleBuilders.fixed("NumberU16", ("NumberU16" :: any) :: number, 2, "readU16", "writeU16")
