--!strict
--!native

return function(registry)
	local context = registry.Context

	local function readNumberU4(): { number }
		local activeBuffer = context.GetBuffer()
		local bitOffset = context.GetBitOffset()
		context.AdvanceBytes(1)

		return {
			buffer.readbits(activeBuffer, bitOffset, 4),
			buffer.readbits(activeBuffer, bitOffset + 4, 4),
		}
	end

	local function writeNumberU4(value: { number })
		context.Allocate(1)

		local activeBuffer = context.GetBuffer()
		local bitOffset = context.GetBitOffset()
		context.AdvanceBytes(1)

		buffer.writebits(activeBuffer, bitOffset, 4, value[1])
		buffer.writebits(activeBuffer, bitOffset + 4, 4, value[2])
	end

	registry.RegisterType("NumberU4", ("NumberU4" :: any) :: { number }, readNumberU4, writeNumberU4)
end
