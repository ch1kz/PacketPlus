--!strict
--!native

return function(registry)
	local context = registry.Context
	local descriptor = ("Buffer" :: any) :: buffer

	local function readBuffer(): buffer
		return context.ReadBuffer(context.ReadU8())
	end

	local function writeBuffer(value: buffer)
		local length = buffer.len(value)

		context.Allocate(1 + length)
		context.WriteU8(length)
		context.WriteBuffer(value)
	end

	registry.RegisterType("Buffer", descriptor, readBuffer, writeBuffer)
	registry.RegisterAnyAlias(12, "buffer", descriptor)
end
