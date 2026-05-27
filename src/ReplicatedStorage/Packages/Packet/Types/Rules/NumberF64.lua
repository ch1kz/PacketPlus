--!strict

local RuleBuilders = require(script.Parent.Parent.RuleBuilders)

return RuleBuilders.fixed("NumberF64", ("NumberF64" :: any) :: number, 8, "ReadF64", "WriteF64")
