--!strict

local RuleBuilders = require(script.Parent.Parent.RuleBuilders)

return RuleBuilders.fixed("NumberU24", ("NumberU24" :: any) :: number, 3, "ReadU24", "WriteU24")
