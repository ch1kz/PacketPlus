--!strict

return function(registry)
	local marker = registry.EnumTypeMarker

	local function enum(enumType: any)
		if typeof(enumType) ~= "Enum" then
			error("Packet.Enum(enumType) requires an Enum type", 2)
		end

		return {
			[marker] = true,
			Enum = enumType,
		}
	end

	registry.Types.Enum = enum
end
