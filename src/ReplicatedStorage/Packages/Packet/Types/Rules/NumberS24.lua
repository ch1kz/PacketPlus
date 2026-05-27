--!strict

local RuleBuilders = require(script.Parent.Parent.RuleBuilders)

return RuleBuilders.fixed("NumberS24", ("NumberS24" :: any) :: number, 3, "ReadS24", "WriteS24")
