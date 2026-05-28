--!strict

local ruleBuilders = require(script.Parent.Parent.RuleBuilders)

return ruleBuilders.fixed("NumberS24", ("NumberS24" :: any) :: number, 3, "readS24", "writeS24")
