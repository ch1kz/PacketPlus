--!strict

return function(registry)
	local marker = registry.arrayTypeMarker

	local function array(valueType: any)
		if valueType == nil then
			error("packet.array(valueType) requires valueType", 2)
		end

		return {
			[marker] = true,
			value = valueType,
		}
	end

	registry.types.array = array
end
