--!strict

return function(registry)
	local marker = registry.MapTypeMarker

	local function map(keyType: any, valueType: any)
		if keyType == nil or valueType == nil then
			error("Packet.Map(keyType, valueType) requires both key and value types", 2)
		end

		return {
			[marker] = true,
			Key = keyType,
			Value = valueType,
		}
	end

	registry.Types.Map = map
end
