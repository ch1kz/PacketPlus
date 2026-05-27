--!strict

local RuleBuilders = require(script.Parent.Parent.RuleBuilders)

return RuleBuilders.fixed("NumberU8", ("NumberU8" :: any) :: number, 1, "ReadU8", "WriteU8")
