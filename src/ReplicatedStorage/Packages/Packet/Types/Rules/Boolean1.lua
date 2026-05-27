--!strict
--!native

return function(registry)
	local context = registry.Context

	local function readBoolean1(): { boolean }
		local activeBuffer = context.GetBuffer()
		local bitOffset = context.GetBitOffset()

		context.AdvanceBytes(1)

		return {
			buffer.readbits(activeBuffer, bitOffset, 1) == 1,
			buffer.readbits(activeBuffer, bitOffset + 1, 1) == 1,
			buffer.readbits(activeBuffer, bitOffset + 2, 1) == 1,
			buffer.readbits(activeBuffer, bitOffset + 3, 1) == 1,
			buffer.readbits(activeBuffer, bitOffset + 4, 1) == 1,
			buffer.readbits(activeBuffer, bitOffset + 5, 1) == 1,
			buffer.readbits(activeBuffer, bitOffset + 6, 1) == 1,
			buffer.readbits(activeBuffer, bitOffset + 7, 1) == 1,
		}
	end

	local function writeBoolean1(value: { boolean })
		context.Allocate(1)

		local activeBuffer = context.GetBuffer()
		local bitOffset = context.GetBitOffset()

		context.AdvanceBytes(1)
		buffer.writebits(activeBuffer, bitOffset, 1, if value[1] then 1 else 0)
		buffer.writebits(activeBuffer, bitOffset + 1, 1, if value[2] then 1 else 0)
		buffer.writebits(activeBuffer, bitOffset + 2, 1, if value[3] then 1 else 0)
		buffer.writebits(activeBuffer, bitOffset + 3, 1, if value[4] then 1 else 0)
		buffer.writebits(activeBuffer, bitOffset + 4, 1, if value[5] then 1 else 0)
		buffer.writebits(activeBuffer, bitOffset + 5, 1, if value[6] then 1 else 0)
		buffer.writebits(activeBuffer, bitOffset + 6, 1, if value[7] then 1 else 0)
		buffer.writebits(activeBuffer, bitOffset + 7, 1, if value[8] then 1 else 0)
	end

	registry.RegisterType("Boolean1", ("Boolean1" :: any) :: { boolean }, readBoolean1, writeBoolean1)
end
