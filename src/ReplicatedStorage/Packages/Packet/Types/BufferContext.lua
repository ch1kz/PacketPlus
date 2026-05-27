--!strict
--!native
--!optimize 2

export type Cursor = {
	Buffer: buffer,
	BufferLength: number,
	BufferOffset: number,
	Instances: { Instance },
	InstancesOffset: number,
	AnyValues: { any },
	AnyValuesOffset: number,
}

export type Context = {
	Import: (cursor: Cursor) -> (),
	Export: () -> Cursor,
	Truncate: () -> (buffer, { Instance }?),
	Ended: () -> boolean,
	Allocate: (bytes: number) -> (),
	GetBuffer: () -> buffer,
	GetBitOffset: () -> number,
	AdvanceBytes: (bytes: number) -> (),
	ReadAnyValue: () -> any,
	WriteAnyValue: (value: any) -> (),
	ReadS8: () -> number,
	WriteS8: (value: number) -> (),
	ReadS16: () -> number,
	WriteS16: (value: number) -> (),
	ReadS24: () -> number,
	WriteS24: (value: number) -> (),
	ReadS32: () -> number,
	WriteS32: (value: number) -> (),
	ReadU8: () -> number,
	WriteU8: (value: number) -> (),
	ReadU16: () -> number,
	WriteU16: (value: number) -> (),
	ReadU24: () -> number,
	WriteU24: (value: number) -> (),
	ReadU32: () -> number,
	WriteU32: (value: number) -> (),
	ReadF16: () -> number,
	WriteF16: (value: number) -> (),
	ReadF24: () -> number,
	WriteF24: (value: number) -> (),
	ReadF32: () -> number,
	WriteF32: (value: number) -> (),
	ReadF64: () -> number,
	WriteF64: (value: number) -> (),
	ReadString: (length: number) -> string,
	WriteString: (value: string) -> (),
	ReadBuffer: (length: number) -> buffer,
	WriteBuffer: (value: buffer) -> (),
	ReadInstance: () -> Instance,
	WriteInstance: (value: Instance) -> (),
}

local activeCursor: Cursor
local activeBuffer: buffer
local bufferLength: number
local bufferOffset: number
local instances: { Instance }
local instancesOffset: number
local anyValues: { any }
local anyValuesOffset: number

local function Allocate(bytes: number)
	local targetLength = bufferOffset + bytes

	if bufferLength >= targetLength then
		return
	end

	while bufferLength < targetLength do
		bufferLength *= 2
	end

	local newBuffer = buffer.create(bufferLength)
	buffer.copy(newBuffer, 0, activeBuffer, 0, bufferOffset)

	activeCursor.Buffer = newBuffer
	activeBuffer = newBuffer
end

local function GetBuffer(): buffer
	return activeBuffer
end

local function GetBitOffset(): number
	return bufferOffset * 8
end

local function AdvanceBytes(bytes: number)
	bufferOffset += bytes
end

local function ReadS8(): number
	local value = buffer.readi8(activeBuffer, bufferOffset)
	bufferOffset += 1
	return value
end

local function WriteS8(value: number)
	buffer.writei8(activeBuffer, bufferOffset, value)
	bufferOffset += 1
end

local function ReadS16(): number
	local value = buffer.readi16(activeBuffer, bufferOffset)
	bufferOffset += 2
	return value
end

local function WriteS16(value: number)
	buffer.writei16(activeBuffer, bufferOffset, value)
	bufferOffset += 2
end

local function ReadS24(): number
	local value = buffer.readbits(activeBuffer, bufferOffset * 8, 24) - 8388608
	bufferOffset += 3
	return value
end

local function WriteS24(value: number)
	buffer.writebits(activeBuffer, bufferOffset * 8, 24, value + 8388608)
	bufferOffset += 3
end

local function ReadS32(): number
	local value = buffer.readi32(activeBuffer, bufferOffset)
	bufferOffset += 4
	return value
end

local function WriteS32(value: number)
	buffer.writei32(activeBuffer, bufferOffset, value)
	bufferOffset += 4
end

local function ReadU8(): number
	local value = buffer.readu8(activeBuffer, bufferOffset)
	bufferOffset += 1
	return value
end

local function WriteU8(value: number)
	buffer.writeu8(activeBuffer, bufferOffset, value)
	bufferOffset += 1
end

local function ReadU16(): number
	local value = buffer.readu16(activeBuffer, bufferOffset)
	bufferOffset += 2
	return value
end

local function WriteU16(value: number)
	buffer.writeu16(activeBuffer, bufferOffset, value)
	bufferOffset += 2
end

local function ReadU24(): number
	local value = buffer.readbits(activeBuffer, bufferOffset * 8, 24)
	bufferOffset += 3
	return value
end

local function WriteU24(value: number)
	buffer.writebits(activeBuffer, bufferOffset * 8, 24, value)
	bufferOffset += 3
end

local function ReadU32(): number
	local value = buffer.readu32(activeBuffer, bufferOffset)
	bufferOffset += 4
	return value
end

local function WriteU32(value: number)
	buffer.writeu32(activeBuffer, bufferOffset, value)
	bufferOffset += 4
end

local function ReadF32(): number
	local value = buffer.readf32(activeBuffer, bufferOffset)
	bufferOffset += 4
	return value
end

local function WriteF32(value: number)
	buffer.writef32(activeBuffer, bufferOffset, value)
	bufferOffset += 4
end

local function ReadF64(): number
	local value = buffer.readf64(activeBuffer, bufferOffset)
	bufferOffset += 8
	return value
end

local function WriteF64(value: number)
	buffer.writef64(activeBuffer, bufferOffset, value)
	bufferOffset += 8
end

local function ReadString(length: number): string
	local value = buffer.readstring(activeBuffer, bufferOffset, length)
	bufferOffset += length
	return value
end

local function WriteString(value: string)
	buffer.writestring(activeBuffer, bufferOffset, value)
	bufferOffset += #value
end

local function ReadBuffer(length: number): buffer
	local value = buffer.create(length)
	buffer.copy(value, 0, activeBuffer, bufferOffset, length)
	bufferOffset += length
	return value
end

local function WriteBuffer(value: buffer)
	buffer.copy(activeBuffer, bufferOffset, value)
	bufferOffset += buffer.len(value)
end

local function ReadInstance(): Instance
	instancesOffset += 1
	return instances[instancesOffset]
end

local function WriteInstance(value: Instance)
	instancesOffset += 1
	instances[instancesOffset] = value
end

local function ReadAnyValue(): any
	anyValuesOffset += 1
	return anyValues[anyValuesOffset]
end

local function WriteAnyValue(value: any)
	anyValuesOffset += 1
	anyValues[anyValuesOffset] = value
end

local function ReadF16(): number
	local bitOffset = bufferOffset * 8
	bufferOffset += 2

	local mantissa = buffer.readbits(activeBuffer, bitOffset, 10)
	local exponent = buffer.readbits(activeBuffer, bitOffset + 10, 5)
	local sign = buffer.readbits(activeBuffer, bitOffset + 15, 1)

	if mantissa == 0b0000000000 then
		if exponent == 0b00000 then
			return 0
		end

		if exponent == 0b11111 then
			return if sign == 0 then math.huge else -math.huge
		end
	elseif exponent == 0b11111 then
		return 0 / 0
	end

	local value = (mantissa / 1024 + 1) * 2 ^ (exponent - 15)
	return if sign == 0 then value else -value
end

local function WriteF16(value: number)
	local bitOffset = bufferOffset * 8
	bufferOffset += 2

	if value == 0 then
		buffer.writebits(activeBuffer, bitOffset, 16, 0b0_00000_0000000000)
	elseif value >= 65520 then
		buffer.writebits(activeBuffer, bitOffset, 16, 0b0_11111_0000000000)
	elseif value <= -65520 then
		buffer.writebits(activeBuffer, bitOffset, 16, 0b1_11111_0000000000)
	elseif value ~= value then
		buffer.writebits(activeBuffer, bitOffset, 16, 0b0_11111_0000000001)
	else
		local sign = 0
		if value < 0 then
			sign = 1
			value = -value
		end

		local mantissa, exponent = math.frexp(value)
		buffer.writebits(activeBuffer, bitOffset, 10, mantissa * 2048 - 1023.5)
		buffer.writebits(activeBuffer, bitOffset + 10, 5, exponent + 14)
		buffer.writebits(activeBuffer, bitOffset + 15, 1, sign)
	end
end

local function ReadF24(): number
	local bitOffset = bufferOffset * 8
	bufferOffset += 3

	local mantissa = buffer.readbits(activeBuffer, bitOffset, 17)
	local exponent = buffer.readbits(activeBuffer, bitOffset + 17, 6)
	local sign = buffer.readbits(activeBuffer, bitOffset + 23, 1)

	if mantissa == 0b00000000000000000 then
		if exponent == 0b000000 then
			return 0
		end

		if exponent == 0b111111 then
			return if sign == 0 then math.huge else -math.huge
		end
	elseif exponent == 0b111111 then
		return 0 / 0
	end

	local value = (mantissa / 131072 + 1) * 2 ^ (exponent - 31)
	return if sign == 0 then value else -value
end

local function WriteF24(value: number)
	local bitOffset = bufferOffset * 8
	bufferOffset += 3

	if value == 0 then
		buffer.writebits(activeBuffer, bitOffset, 24, 0b0_000000_00000000000000000)
	elseif value >= 4294959104 then
		buffer.writebits(activeBuffer, bitOffset, 24, 0b0_111111_00000000000000000)
	elseif value <= -4294959104 then
		buffer.writebits(activeBuffer, bitOffset, 24, 0b1_111111_00000000000000000)
	elseif value ~= value then
		buffer.writebits(activeBuffer, bitOffset, 24, 0b0_111111_00000000000000001)
	else
		local sign = 0
		if value < 0 then
			sign = 1
			value = -value
		end

		local mantissa, exponent = math.frexp(value)
		buffer.writebits(activeBuffer, bitOffset, 17, mantissa * 262144 - 131071.5)
		buffer.writebits(activeBuffer, bitOffset + 17, 6, exponent + 30)
		buffer.writebits(activeBuffer, bitOffset + 23, 1, sign)
	end
end

local function Import(cursor: Cursor)
	activeCursor = cursor
	activeBuffer = cursor.Buffer
	bufferLength = cursor.BufferLength
	bufferOffset = cursor.BufferOffset
	instances = cursor.Instances
	instancesOffset = cursor.InstancesOffset
	anyValues = cursor.AnyValues
	anyValuesOffset = cursor.AnyValuesOffset
end

local function Export(): Cursor
	activeCursor.BufferLength = bufferLength
	activeCursor.BufferOffset = bufferOffset
	activeCursor.InstancesOffset = instancesOffset
	activeCursor.AnyValuesOffset = anyValuesOffset
	return activeCursor
end

local function Truncate(): (buffer, { Instance }?)
	if anyValuesOffset > 0 then
		error("Truncate() cannot export raw Any values; use Packet:Fire()", 2)
	end

	local truncatedBuffer = buffer.create(bufferOffset)
	buffer.copy(truncatedBuffer, 0, activeBuffer, 0, bufferOffset)

	if instancesOffset == 0 then
		return truncatedBuffer
	end

	return truncatedBuffer, instances
end

local function Ended(): boolean
	return bufferOffset >= bufferLength
end

return table.freeze({
	Import = Import,
	Export = Export,
	Truncate = Truncate,
	Ended = Ended,
	Allocate = Allocate,
	GetBuffer = GetBuffer,
	GetBitOffset = GetBitOffset,
	AdvanceBytes = AdvanceBytes,
	ReadAnyValue = ReadAnyValue,
	WriteAnyValue = WriteAnyValue,
	ReadS8 = ReadS8,
	WriteS8 = WriteS8,
	ReadS16 = ReadS16,
	WriteS16 = WriteS16,
	ReadS24 = ReadS24,
	WriteS24 = WriteS24,
	ReadS32 = ReadS32,
	WriteS32 = WriteS32,
	ReadU8 = ReadU8,
	WriteU8 = WriteU8,
	ReadU16 = ReadU16,
	WriteU16 = WriteU16,
	ReadU24 = ReadU24,
	WriteU24 = WriteU24,
	ReadU32 = ReadU32,
	WriteU32 = WriteU32,
	ReadF16 = ReadF16,
	WriteF16 = WriteF16,
	ReadF24 = ReadF24,
	WriteF24 = WriteF24,
	ReadF32 = ReadF32,
	WriteF32 = WriteF32,
	ReadF64 = ReadF64,
	WriteF64 = WriteF64,
	ReadString = ReadString,
	WriteString = WriteString,
	ReadBuffer = ReadBuffer,
	WriteBuffer = WriteBuffer,
	ReadInstance = ReadInstance,
	WriteInstance = WriteInstance,
})
