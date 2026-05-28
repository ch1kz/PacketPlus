--!strict

local ruleBuilders = require(script.Parent.Parent.RuleBuilders)

return ruleBuilders.fixed("NumberU8", ("NumberU8" :: any) :: number, 1, "readU8", "writeU8")
