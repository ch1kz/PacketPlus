--!strict

return function(registry)
	local marker = registry.enumTypeMarker

	local function enum(enumType: any)
		if typeof(enumType) ~= "Enum" then
			error("packet.enum(enumType) requires an Enum type", 2)
		end

		return {
			[marker] = true,
			enum = enumType,
		}
	end

	registry.types.enum = enum
end
