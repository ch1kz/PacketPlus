--!strict

local ruleBuilders = require(script.Parent.Parent.RuleBuilders)

return ruleBuilders.fixed("NumberS32", ("NumberS32" :: any) :: number, 4, "readS32", "writeS32")
