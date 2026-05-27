--!strict
--!native

return function(registry)
	local context = registry.Context

	local function readStringLong(): string
		return context.ReadString(context.ReadU16())
	end

	local function writeStringLong(value: string)
		local length = #value

		context.Allocate(2 + length)
		context.WriteU16(length)
		context.WriteString(value)
	end

	registry.RegisterType("StringLong", ("StringLong" :: any) :: string, readStringLong, writeStringLong)
end
