--!strict

local RuleBuilders = require(script.Parent.Parent.RuleBuilders)

return RuleBuilders.fixed("NumberU16", ("NumberU16" :: any) :: number, 2, "ReadU16", "WriteU16")
