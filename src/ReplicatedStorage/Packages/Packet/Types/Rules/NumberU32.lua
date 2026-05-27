--!strict

local RuleBuilders = require(script.Parent.Parent.RuleBuilders)

return RuleBuilders.fixed("NumberU32", ("NumberU32" :: any) :: number, 4, "ReadU32", "WriteU32")
