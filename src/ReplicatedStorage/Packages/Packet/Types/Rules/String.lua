--!strict
--!native

return function(registry)
	local context = registry.Context
	local descriptor = ("String" :: any) :: string

	local function readString(): string
		return context.ReadString(context.ReadU8())
	end

	local function writeString(value: string)
		local length = #value

		context.Allocate(1 + length)
		context.WriteU8(length)
		context.WriteString(value)
	end

	registry.RegisterType("String", descriptor, readString, writeString)
	registry.RegisterAnyAlias(11, "string", descriptor)
end
