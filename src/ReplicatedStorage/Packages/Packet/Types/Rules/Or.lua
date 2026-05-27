--!strict

return function(registry)
	local marker = registry.OrTypeMarker

	local function orType(...)
		local valueTypes = table.pack(...)

		if valueTypes.n == 0 then
			error("Packet.Or(...types) requires at least one type", 2)
		end

		if valueTypes.n > 255 then
			error("Packet.Or(...types) supports up to 255 variants", 2)
		end

		return {
			[marker] = true,
			Types = valueTypes,
		}
	end

	registry.Types.Or = orType
end
