--!strict

local ruleBuilders = require(script.Parent.Parent.RuleBuilders)

return ruleBuilders.fixed("NumberF32", ("NumberF32" :: any) :: number, 4, "readF32", "writeF32")
