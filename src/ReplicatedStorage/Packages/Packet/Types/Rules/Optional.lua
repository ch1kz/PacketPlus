--!strict

return function(registry)
	local marker = registry.optionalTypeMarker

	local function optional(valueType: any)
		if valueType == nil then
			error("packet.optional(valueType) requires valueType", 2)
		end

		return {
			[marker] = true,
			value = valueType,
		}
	end

	registry.types.optional = optional
end
