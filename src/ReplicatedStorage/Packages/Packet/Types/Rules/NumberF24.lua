--!strict

local ruleBuilders = require(script.Parent.Parent.RuleBuilders)

return ruleBuilders.fixed("NumberF24", ("NumberF24" :: any) :: number, 3, "readF24", "writeF24")
