--!strict

return function(registry)
	local marker = registry.structTypeMarker

	local function struct(fields: any)
		if type(fields) ~= "table" then
			error("packet.struct(fields) requires a fields table", 2)
		end

		return {
			[marker] = true,
			fields = fields,
		}
	end

	registry.types.struct = struct
end
