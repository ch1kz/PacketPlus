--!strict

local ruleBuilders = require(script.Parent.Parent.RuleBuilders)

return ruleBuilders.fixed("NumberS8", ("NumberS8" :: any) :: number, 1, "readS8", "writeS8")
