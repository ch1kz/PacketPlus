--!strict

local RuleBuilders = require(script.Parent.Parent.RuleBuilders)

return RuleBuilders.fixed("NumberS8", ("NumberS8" :: any) :: number, 1, "ReadS8", "WriteS8")
