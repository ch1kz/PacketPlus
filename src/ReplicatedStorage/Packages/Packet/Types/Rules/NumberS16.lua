--!strict

local ruleBuilders = require(script.Parent.Parent.RuleBuilders)

return ruleBuilders.fixed("NumberS16", ("NumberS16" :: any) :: number, 2, "readS16", "writeS16")
