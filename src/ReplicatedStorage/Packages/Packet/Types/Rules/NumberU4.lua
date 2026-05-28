--!strict
--!native

return function(registry)
	local context = registry.context

	local function readNumberU4(): { number }
		local activeBuffer = context.getBuffer()
		local bitOffset = context.getBitOffset()
		context.advanceBytes(1)

		return {
			buffer.readbits(activeBuffer, bitOffset, 4),
			buffer.readbits(activeBuffer, bitOffset + 4, 4),
		}
	end

	local function writeNumberU4(value: { number })
		context.allocate(1)

		local activeBuffer = context.getBuffer()
		local bitOffset = context.getBitOffset()
		context.advanceBytes(1)

		buffer.writebits(activeBuffer, bitOffset, 4, value[1])
		buffer.writebits(activeBuffer, bitOffset + 4, 4, value[2])
	end

	registry.registerType("NumberU4", ("NumberU4" :: any) :: { number }, readNumberU4, writeNumberU4)
end
