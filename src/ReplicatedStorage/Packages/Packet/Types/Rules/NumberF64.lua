--!strict

local ruleBuilders = require(script.Parent.Parent.RuleBuilders)

return ruleBuilders.fixed("NumberF64", ("NumberF64" :: any) :: number, 8, "readF64", "writeF64")
