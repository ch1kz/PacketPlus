--!strict
--!native

return function(registry)
	local context = registry.Context
	local descriptor = ("Boolean8" :: any) :: boolean

	local function readBoolean8(): boolean
		return context.ReadU8() == 1
	end

	local function writeBoolean8(value: boolean)
		context.Allocate(1)
		context.WriteU8(if value then 1 else 0)
	end

	registry.RegisterType("Boolean8", descriptor, readBoolean8, writeBoolean8)
	registry.RegisterAnyAlias(14, "boolean", descriptor)
end
