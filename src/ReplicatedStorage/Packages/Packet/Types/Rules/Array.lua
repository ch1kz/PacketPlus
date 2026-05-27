--!strict

return function(registry)
	local marker = registry.ArrayTypeMarker

	local function array(valueType: any)
		if valueType == nil then
			error("Packet.Array(valueType) requires valueType", 2)
		end

		return {
			[marker] = true,
			Value = valueType,
		}
	end

	registry.Types.Array = array
end
