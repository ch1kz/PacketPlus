--!strict
--!native
--!optimize 2

export type Cursor = {
	buffer: buffer,
	bufferLength: number,
	bufferOffset: number,
	instances: { Instance },
	instancesOffset: number,
	anyValues: { any },
	anyValuesOffset: number,
}

export type Context = {
	importCursor: (cursor: Cursor) -> (),
	exportCursor: () -> Cursor,
	truncate: () -> (buffer, { Instance }?),
	ended: () -> boolean,
	allocate: (bytes: number) -> (),
	getBuffer: () -> buffer,
	getBitOffset: () -> number,
	advanceBytes: (bytes: number) -> (),
	readAnyValue: () -> any,
	writeAnyValue: (value: any) -> (),
	readS8: () -> number,
	writeS8: (value: number) -> (),
	readS16: () -> number,
	writeS16: (value: number) -> (),
	readS24: () -> number,
	writeS24: (value: number) -> (),
	readS32: () -> number,
	writeS32: (value: number) -> (),
	readU8: () -> number,
	writeU8: (value: number) -> (),
	readU16: () -> number,
	writeU16: (value: number) -> (),
	readU24: () -> number,
	writeU24: (value: number) -> (),
	readU32: () -> number,
	writeU32: (value: number) -> (),
	readF16: () -> number,
	writeF16: (value: number) -> (),
	readF24: () -> number,
	writeF24: (value: number) -> (),
	readF32: () -> number,
	writeF32: (value: number) -> (),
	readF64: () -> number,
	writeF64: (value: number) -> (),
	readString: (length: number) -> string,
	writeString: (value: string) -> (),
	readBuffer: (length: number) -> buffer,
	writeBuffer: (value: buffer) -> (),
	readInstance: () -> Instance,
	writeInstance: (value: Instance) -> (),
}

local activeCursor: Cursor
local activeBuffer: buffer
local bufferLength: number
local bufferOffset: number
local instances: { Instance }
local instancesOffset: number
local anyValues: { any }
local anyValuesOffset: number

local function allocate(bytes: number)
	local targetLength = bufferOffset + bytes

	if bufferLength >= targetLength then
		return
	end

	while bufferLength < targetLength do
		bufferLength *= 2
	end

	local newBuffer = buffer.create(bufferLength)
	buffer.copy(newBuffer, 0, activeBuffer, 0, bufferOffset)

	activeCursor.buffer = newBuffer
	activeBuffer = newBuffer
end

local function getBuffer(): buffer
	return activeBuffer
end

local function getBitOffset(): number
	return bufferOffset * 8
end

local function advanceBytes(bytes: number)
	bufferOffset += bytes
end

local function readS8(): number
	local value = buffer.readi8(activeBuffer, bufferOffset)
	bufferOffset += 1
	return value
end

local function writeS8(value: number)
	buffer.writei8(activeBuffer, bufferOffset, value)
	bufferOffset += 1
end

local function readS16(): number
	local value = buffer.readi16(activeBuffer, bufferOffset)
	bufferOffset += 2
	return value
end

local function writeS16(value: number)
	buffer.writei16(activeBuffer, bufferOffset, value)
	bufferOffset += 2
end

local function readS24(): number
	local value = buffer.readbits(activeBuffer, bufferOffset * 8, 24) - 8388608
	bufferOffset += 3
	return value
end

local function writeS24(value: number)
	buffer.writebits(activeBuffer, bufferOffset * 8, 24, value + 8388608)
	bufferOffset += 3
end

local function readS32(): number
	local value = buffer.readi32(activeBuffer, bufferOffset)
	bufferOffset += 4
	return value
end

local function writeS32(value: number)
	buffer.writei32(activeBuffer, bufferOffset, value)
	bufferOffset += 4
end

local function readU8(): number
	local value = buffer.readu8(activeBuffer, bufferOffset)
	bufferOffset += 1
	return value
end

local function writeU8(value: number)
	buffer.writeu8(activeBuffer, bufferOffset, value)
	bufferOffset += 1
end

local function readU16(): number
	local value = buffer.readu16(activeBuffer, bufferOffset)
	bufferOffset += 2
	return value
end

local function writeU16(value: number)
	buffer.writeu16(activeBuffer, bufferOffset, value)
	bufferOffset += 2
end

local function readU24(): number
	local value = buffer.readbits(activeBuffer, bufferOffset * 8, 24)
	bufferOffset += 3
	return value
end

local function writeU24(value: number)
	buffer.writebits(activeBuffer, bufferOffset * 8, 24, value)
	bufferOffset += 3
end

local function readU32(): number
	local value = buffer.readu32(activeBuffer, bufferOffset)
	bufferOffset += 4
	return value
end

local function writeU32(value: number)
	buffer.writeu32(activeBuffer, bufferOffset, value)
	bufferOffset += 4
end

local function readF32(): number
	local value = buffer.readf32(activeBuffer, bufferOffset)
	bufferOffset += 4
	return value
end

local function writeF32(value: number)
	buffer.writef32(activeBuffer, bufferOffset, value)
	bufferOffset += 4
end

local function readF64(): number
	local value = buffer.readf64(activeBuffer, bufferOffset)
	bufferOffset += 8
	return value
end

local function writeF64(value: number)
	buffer.writef64(activeBuffer, bufferOffset, value)
	bufferOffset += 8
end

local function readString(length: number): string
	local value = buffer.readstring(activeBuffer, bufferOffset, length)
	bufferOffset += length
	return value
end

local function writeString(value: string)
	buffer.writestring(activeBuffer, bufferOffset, value)
	bufferOffset += #value
end

local function readBuffer(length: number): buffer
	local value = buffer.create(length)
	buffer.copy(value, 0, activeBuffer, bufferOffset, length)
	bufferOffset += length
	return value
end

local function writeBuffer(value: buffer)
	buffer.copy(activeBuffer, bufferOffset, value)
	bufferOffset += buffer.len(value)
end

local function readInstance(): Instance
	instancesOffset += 1
	return instances[instancesOffset]
end

local function writeInstance(value: Instance)
	instancesOffset += 1
	instances[instancesOffset] = value
end

local function readAnyValue(): any
	anyValuesOffset += 1
	return anyValues[anyValuesOffset]
end

local function writeAnyValue(value: any)
	anyValuesOffset += 1
	anyValues[anyValuesOffset] = value
end

local function readF16(): number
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

local function writeF16(value: number)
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

local function readF24(): number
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

local function writeF24(value: number)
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

local function importCursor(cursor: Cursor)
	activeCursor = cursor
	activeBuffer = cursor.buffer
	bufferLength = cursor.bufferLength
	bufferOffset = cursor.bufferOffset
	instances = cursor.instances
	instancesOffset = cursor.instancesOffset
	anyValues = cursor.anyValues
	anyValuesOffset = cursor.anyValuesOffset
end

local function exportCursor(): Cursor
	activeCursor.bufferLength = bufferLength
	activeCursor.bufferOffset = bufferOffset
	activeCursor.instancesOffset = instancesOffset
	activeCursor.anyValuesOffset = anyValuesOffset
	return activeCursor
end

local function truncate(): (buffer, { Instance }?)
	if anyValuesOffset > 0 then
		error("truncate() cannot export raw Any values; use packet:fire()", 2)
	end

	local truncatedBuffer = buffer.create(bufferOffset)
	buffer.copy(truncatedBuffer, 0, activeBuffer, 0, bufferOffset)

	if instancesOffset == 0 then
		return truncatedBuffer
	end

	return truncatedBuffer, instances
end

local function ended(): boolean
	return bufferOffset >= bufferLength
end

return table.freeze({
	importCursor = importCursor,
	exportCursor = exportCursor,
	truncate = truncate,
	ended = ended,
	allocate = allocate,
	getBuffer = getBuffer,
	getBitOffset = getBitOffset,
	advanceBytes = advanceBytes,
	readAnyValue = readAnyValue,
	writeAnyValue = writeAnyValue,
	readS8 = readS8,
	writeS8 = writeS8,
	readS16 = readS16,
	writeS16 = writeS16,
	readS24 = readS24,
	writeS24 = writeS24,
	readS32 = readS32,
	writeS32 = writeS32,
	readU8 = readU8,
	writeU8 = writeU8,
	readU16 = readU16,
	writeU16 = writeU16,
	readU24 = readU24,
	writeU24 = writeU24,
	readU32 = readU32,
	writeU32 = writeU32,
	readF16 = readF16,
	writeF16 = writeF16,
	readF24 = readF24,
	writeF24 = writeF24,
	readF32 = readF32,
	writeF32 = writeF32,
	readF64 = readF64,
	writeF64 = writeF64,
	readString = readString,
	writeString = writeString,
	readBuffer = readBuffer,
	writeBuffer = writeBuffer,
	readInstance = readInstance,
	writeInstance = writeInstance,
})
