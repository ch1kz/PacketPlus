--!strict
--!native

return function(registry)
	local context = registry.context

	local function readBufferLong(): buffer
		return context.readBuffer(context.readU16())
	end

	local function writeBufferLong(value: buffer)
		local length = buffer.len(value)

		context.allocate(2 + length)
		context.writeU16(length)
		context.writeBuffer(value)
	end

	registry.registerType("BufferLong", ("BufferLong" :: any) :: buffer, readBufferLong, writeBufferLong)
end
