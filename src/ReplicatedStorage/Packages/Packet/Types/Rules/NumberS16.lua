--!strict

local RuleBuilders = require(script.Parent.Parent.RuleBuilders)

return RuleBuilders.fixed("NumberS16", ("NumberS16" :: any) :: number, 2, "ReadS16", "WriteS16")
