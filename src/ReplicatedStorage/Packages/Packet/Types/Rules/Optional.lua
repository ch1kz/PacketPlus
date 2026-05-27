--!strict

return function(registry)
	local marker = registry.OptionalTypeMarker

	local function optional(valueType: any)
		if valueType == nil then
			error("Packet.Optional(valueType) requires valueType", 2)
		end

		return {
			[marker] = true,
			Value = valueType,
		}
	end

	registry.Types.Optional = optional
end
