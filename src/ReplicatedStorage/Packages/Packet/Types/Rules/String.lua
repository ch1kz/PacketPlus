--!strict
--!native

return function(registry)
	local context = registry.context
	local descriptor = ("String" :: any) :: string

	local function readString(): string
		return context.readString(context.readU8())
	end

	local function writeString(value: string)
		local length = #value

		context.allocate(1 + length)
		context.writeU8(length)
		context.writeString(value)
	end

	registry.registerType("String", descriptor, readString, writeString)
	registry.registerAnyAlias(11, "string", descriptor)
end
