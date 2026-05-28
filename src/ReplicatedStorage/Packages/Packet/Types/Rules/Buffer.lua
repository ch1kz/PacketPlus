--!strict
--!native

return function(registry)
	local context = registry.context
	local descriptor = ("Buffer" :: any) :: buffer

	local function readBuffer(): buffer
		return context.readBuffer(context.readU8())
	end

	local function writeBuffer(value: buffer)
		local length = buffer.len(value)

		context.allocate(1 + length)
		context.writeU8(length)
		context.writeBuffer(value)
	end

	registry.registerType("Buffer", descriptor, readBuffer, writeBuffer)
	registry.registerAnyAlias(12, "buffer", descriptor)
end
