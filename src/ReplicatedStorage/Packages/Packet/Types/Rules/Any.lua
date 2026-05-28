--!strict
--!native

return function(registry)
	local context = registry.context
	local anyReads = registry.anyReads

	local function readAny()
		local typeId = context.readU8()
		local read = anyReads[typeId]

		if read == nil then
			error("Unknown Any type id: " .. tostring(typeId), 2)
		end

		return read()
	end

	local function writeAny(value: any)
		local valueType = typeof(value)
		local write = registry.anyWrites[valueType]

		if write ~= nil then
			write(value)
			return
		end

		if valueType == "function" or valueType == "thread" then
			error("Unsupported Any type for raw fallback: " .. valueType, 2)
		end

		context.allocate(1)
		context.writeU8(255)
		context.writeAnyValue(value)
	end

	local function readNegativeU8(): number
		return -context.readU8()
	end

	local function readNegativeU16(): number
		return -context.readU16()
	end

	local function readNegativeU24(): number
		return -context.readU24()
	end

	local function readNegativeU32(): number
		return -context.readU32()
	end

	local function writeNumber(value: number)
		if value % 1 == 0 then
			if value < 0 then
				if value > -256 then
					context.allocate(2)
					context.writeU8(1)
					context.writeU8(-value)
				elseif value > -65536 then
					context.allocate(3)
					context.writeU8(2)
					context.writeU16(-value)
				elseif value > -16777216 then
					context.allocate(4)
					context.writeU8(3)
					context.writeU24(-value)
				elseif value > -4294967296 then
					context.allocate(5)
					context.writeU8(4)
					context.writeU32(-value)
				else
					context.allocate(9)
					context.writeU8(10)
					context.writeF64(value)
				end
			else
				if value < 256 then
					context.allocate(2)
					context.writeU8(5)
					context.writeU8(value)
				elseif value < 65536 then
					context.allocate(3)
					context.writeU8(6)
					context.writeU16(value)
				elseif value < 16777216 then
					context.allocate(4)
					context.writeU8(7)
					context.writeU24(value)
				elseif value < 4294967296 then
					context.allocate(5)
					context.writeU8(8)
					context.writeU32(value)
				else
					context.allocate(9)
					context.writeU8(10)
					context.writeF64(value)
				end
			end
		elseif value > -1048576 and value < 1048576 then
			context.allocate(5)
			context.writeU8(9)
			context.writeF32(value)
		else
			context.allocate(9)
			context.writeU8(10)
			context.writeF64(value)
		end
	end

	local function readTable(): { [any]: any }
		local value = {}

		while true do
			local keyTypeId = context.readU8()

			if keyTypeId == 0 then
				return value
			end

			local readKey = anyReads[keyTypeId]

			if readKey == nil then
				error("Unknown Any table key type id", 2)
			end

			local key = readKey()
			local valueTypeId = context.readU8()
			local readValue = anyReads[valueTypeId]

			if readValue == nil then
				error("Unknown Any table value type id", 2)
			end

			value[key] = readValue()
		end
	end

	local function writeTable(value: { [any]: any })
		context.allocate(1)
		context.writeU8(28)

		for tableKey, tableValue in value do
			writeAny(tableKey)
			writeAny(tableValue)
		end

		context.allocate(1)
		context.writeU8(0)
	end

	local function readRawFallback(): any
		return context.readAnyValue()
	end

	registry.registerType("Any", "Any" :: any, readAny, writeAny)

	registry.registerAny(1, nil, readNegativeU8, nil)
	registry.registerAny(2, nil, readNegativeU16, nil)
	registry.registerAny(3, nil, readNegativeU24, nil)
	registry.registerAny(4, nil, readNegativeU32, nil)
	registry.registerAny(5, nil, context.readU8, nil)
	registry.registerAny(6, nil, context.readU16, nil)
	registry.registerAny(7, nil, context.readU24, nil)
	registry.registerAny(8, nil, context.readU32, nil)
	registry.registerAny(9, nil, context.readF32, nil)
	registry.registerAny(10, "number", context.readF64, writeNumber)
	registry.registerAny(28, "table", readTable, writeTable)
	registry.registerAny(255, nil, readRawFallback, nil)
end
