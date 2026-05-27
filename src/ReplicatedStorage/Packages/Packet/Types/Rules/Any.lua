--!strict
--!native

return function(registry)
	local context = registry.Context
	local anyReads = registry.AnyReads

	local function readAny()
		local typeId = context.ReadU8()
		local read = anyReads[typeId]

		if read == nil then
			error("Unknown Any type id: " .. tostring(typeId), 2)
		end

		return read()
	end

	local function writeAny(value: any)
		local valueType = typeof(value)
		local write = registry.AnyWrites[valueType]

		if write ~= nil then
			write(value)
			return
		end

		if valueType == "function" or valueType == "thread" then
			error("Unsupported Any type for raw fallback: " .. valueType, 2)
		end

		context.Allocate(1)
		context.WriteU8(255)
		context.WriteAnyValue(value)
	end

	local function readNegativeU8(): number
		return -context.ReadU8()
	end

	local function readNegativeU16(): number
		return -context.ReadU16()
	end

	local function readNegativeU24(): number
		return -context.ReadU24()
	end

	local function readNegativeU32(): number
		return -context.ReadU32()
	end

	local function writeNumber(value: number)
		if value % 1 == 0 then
			if value < 0 then
				if value > -256 then
					context.Allocate(2)
					context.WriteU8(1)
					context.WriteU8(-value)
				elseif value > -65536 then
					context.Allocate(3)
					context.WriteU8(2)
					context.WriteU16(-value)
				elseif value > -16777216 then
					context.Allocate(4)
					context.WriteU8(3)
					context.WriteU24(-value)
				elseif value > -4294967296 then
					context.Allocate(5)
					context.WriteU8(4)
					context.WriteU32(-value)
				else
					context.Allocate(9)
					context.WriteU8(10)
					context.WriteF64(value)
				end
			else
				if value < 256 then
					context.Allocate(2)
					context.WriteU8(5)
					context.WriteU8(value)
				elseif value < 65536 then
					context.Allocate(3)
					context.WriteU8(6)
					context.WriteU16(value)
				elseif value < 16777216 then
					context.Allocate(4)
					context.WriteU8(7)
					context.WriteU24(value)
				elseif value < 4294967296 then
					context.Allocate(5)
					context.WriteU8(8)
					context.WriteU32(value)
				else
					context.Allocate(9)
					context.WriteU8(10)
					context.WriteF64(value)
				end
			end
		elseif value > -1048576 and value < 1048576 then
			context.Allocate(5)
			context.WriteU8(9)
			context.WriteF32(value)
		else
			context.Allocate(9)
			context.WriteU8(10)
			context.WriteF64(value)
		end
	end

	local function readTable(): { [any]: any }
		local value = {}

		while true do
			local keyTypeId = context.ReadU8()

			if keyTypeId == 0 then
				return value
			end

			local readKey = anyReads[keyTypeId]

			if readKey == nil then
				error("Unknown Any table key type id", 2)
			end

			local key = readKey()
			local valueTypeId = context.ReadU8()
			local readValue = anyReads[valueTypeId]

			if readValue == nil then
				error("Unknown Any table value type id", 2)
			end

			value[key] = readValue()
		end
	end

	local function writeTable(value: { [any]: any })
		context.Allocate(1)
		context.WriteU8(28)

		for tableKey, tableValue in value do
			writeAny(tableKey)
			writeAny(tableValue)
		end

		context.Allocate(1)
		context.WriteU8(0)
	end

	local function readRawFallback(): any
		return context.ReadAnyValue()
	end

	registry.RegisterType("Any", "Any" :: any, readAny, writeAny)

	registry.RegisterAny(1, nil, readNegativeU8, nil)
	registry.RegisterAny(2, nil, readNegativeU16, nil)
	registry.RegisterAny(3, nil, readNegativeU24, nil)
	registry.RegisterAny(4, nil, readNegativeU32, nil)
	registry.RegisterAny(5, nil, context.ReadU8, nil)
	registry.RegisterAny(6, nil, context.ReadU16, nil)
	registry.RegisterAny(7, nil, context.ReadU24, nil)
	registry.RegisterAny(8, nil, context.ReadU32, nil)
	registry.RegisterAny(9, nil, context.ReadF32, nil)
	registry.RegisterAny(10, "number", context.ReadF64, writeNumber)
	registry.RegisterAny(28, "table", readTable, writeTable)
	registry.RegisterAny(255, nil, readRawFallback, nil)
end
