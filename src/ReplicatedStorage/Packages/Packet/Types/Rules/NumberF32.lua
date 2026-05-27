--!strict

local RuleBuilders = require(script.Parent.Parent.RuleBuilders)

return RuleBuilders.fixed("NumberF32", ("NumberF32" :: any) :: number, 4, "ReadF32", "WriteF32")
