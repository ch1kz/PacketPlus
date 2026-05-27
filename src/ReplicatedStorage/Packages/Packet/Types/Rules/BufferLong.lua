--!strict
--!native

return function(registry)
	local context = registry.Context

	local function readBufferLong(): buffer
		return context.ReadBuffer(context.ReadU16())
	end

	local function writeBufferLong(value: buffer)
		local length = buffer.len(value)

		context.Allocate(2 + length)
		context.WriteU16(length)
		context.WriteBuffer(value)
	end

	registry.RegisterType("BufferLong", ("BufferLong" :: any) :: buffer, readBufferLong, writeBufferLong)
end
