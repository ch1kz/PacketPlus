--!strict

local RuleBuilders = require(script.Parent.Parent.RuleBuilders)

return RuleBuilders.fixed("NumberS32", ("NumberS32" :: any) :: number, 4, "ReadS32", "WriteS32")
