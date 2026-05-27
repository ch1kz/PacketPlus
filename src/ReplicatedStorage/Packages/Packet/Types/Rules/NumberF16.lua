--!strict

local RuleBuilders = require(script.Parent.Parent.RuleBuilders)

return RuleBuilders.fixed("NumberF16", ("NumberF16" :: any) :: number, 2, "ReadF16", "WriteF16")
