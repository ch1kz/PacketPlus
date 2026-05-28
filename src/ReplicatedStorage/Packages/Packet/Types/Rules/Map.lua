--!strict

return function(registry)
	local marker = registry.mapTypeMarker

	local function map(keyType: any, valueType: any)
		if keyType == nil or valueType == nil then
			error("packet.map(keyType, valueType) requires both key and value types", 2)
		end

		return {
			[marker] = true,
			key = keyType,
			value = valueType,
		}
	end

	registry.types.map = map
end
