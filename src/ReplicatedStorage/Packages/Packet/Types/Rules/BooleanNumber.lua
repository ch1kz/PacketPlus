--!strict
--!native

return function(registry)
	local context = registry.context

	local function readBooleanNumber(): { booleanValue: boolean, numberValue: number }
		local activeBuffer = context.getBuffer()
		local bitOffset = context.getBitOffset()

		context.advanceBytes(1)

		return {
			booleanValue = buffer.readbits(activeBuffer, bitOffset, 1) == 1,
			numberValue = buffer.readbits(activeBuffer, bitOffset + 1, 7),
		}
	end

	local function writeBooleanNumber(value: { booleanValue: boolean, numberValue: number })
		context.allocate(1)

		local activeBuffer = context.getBuffer()
		local bitOffset = context.getBitOffset()

		context.advanceBytes(1)
		buffer.writebits(activeBuffer, bitOffset, 1, if value.booleanValue then 1 else 0)
		buffer.writebits(activeBuffer, bitOffset + 1, 7, value.numberValue)
	end

	registry.registerType(
		"BooleanNumber",
		("BooleanNumber" :: any) :: { booleanValue: boolean, numberValue: number },
		readBooleanNumber,
		writeBooleanNumber
	)
end
