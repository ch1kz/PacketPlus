--!strict

return function(registry)
	local marker = registry.orTypeMarker

	local function oneOf(...)
		local valueTypes = table.pack(...)

		if valueTypes.n == 0 then
			error("packet.oneOf(...types) requires at least one type", 2)
		end

		if valueTypes.n > 255 then
			error("packet.oneOf(...types) supports up to 255 variants", 2)
		end

		return {
			[marker] = true,
			types = valueTypes,
		}
	end

	registry.types.oneOf = oneOf
end
