--!strict

local RuleBuilders = require(script.Parent.Parent.RuleBuilders)

return RuleBuilders.fixed("NumberF24", ("NumberF24" :: any) :: number, 3, "ReadF24", "WriteF24")
