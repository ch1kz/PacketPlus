--!strict
--!native

return function(registry)
	local context = registry.context
	local descriptor = ("Boolean8" :: any) :: boolean

	local function readBoolean8(): boolean
		return context.readU8() == 1
	end

	local function writeBoolean8(value: boolean)
		context.allocate(1)
		context.writeU8(if value then 1 else 0)
	end

	registry.registerType("Boolean8", descriptor, readBoolean8, writeBoolean8)
	registry.registerAnyAlias(14, "boolean", descriptor)
end
