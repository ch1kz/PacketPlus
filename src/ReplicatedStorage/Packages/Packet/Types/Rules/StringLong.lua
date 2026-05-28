--!strict
--!native

return function(registry)
	local context = registry.context

	local function readStringLong(): string
		return context.readString(context.readU16())
	end

	local function writeStringLong(value: string)
		local length = #value

		context.allocate(2 + length)
		context.writeU16(length)
		context.writeString(value)
	end

	registry.registerType("StringLong", ("StringLong" :: any) :: string, readStringLong, writeStringLong)
end
