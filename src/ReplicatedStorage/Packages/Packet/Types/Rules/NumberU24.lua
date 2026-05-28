--!strict

local ruleBuilders = require(script.Parent.Parent.RuleBuilders)

return ruleBuilders.fixed("NumberU24", ("NumberU24" :: any) :: number, 3, "readU24", "writeU24")
