--!strict
--!native

return function(registry)
	local context = registry.Context

	local function readBooleanNumber(): { Boolean: boolean, Number: number }
		local activeBuffer = context.GetBuffer()
		local bitOffset = context.GetBitOffset()

		context.AdvanceBytes(1)

		return {
			Boolean = buffer.readbits(activeBuffer, bitOffset, 1) == 1,
			Number = buffer.readbits(activeBuffer, bitOffset + 1, 7),
		}
	end

	local function writeBooleanNumber(value: { Boolean: boolean, Number: number })
		context.Allocate(1)

		local activeBuffer = context.GetBuffer()
		local bitOffset = context.GetBitOffset()

		context.AdvanceBytes(1)
		buffer.writebits(activeBuffer, bitOffset, 1, if value.Boolean then 1 else 0)
		buffer.writebits(activeBuffer, bitOffset + 1, 7, value.Number)
	end

	registry.RegisterType(
		"BooleanNumber",
		("BooleanNumber" :: any) :: { Boolean: boolean, Number: number },
		readBooleanNumber,
		writeBooleanNumber
	)
end
