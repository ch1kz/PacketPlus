--!strict

local ruleBuilders = require(script.Parent.Parent.RuleBuilders)

return ruleBuilders.fixed("NumberF16", ("NumberF16" :: any) :: number, 2, "readF16", "writeF16")
