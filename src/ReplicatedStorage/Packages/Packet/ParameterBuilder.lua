--!strict
--!native

local types = require(script.Parent.Types)

local reads = types.reads
local writes = types.writes
local packetTypes = types.types
local arrayTypeMarker = types.arrayTypeMarker
local mapTypeMarker = types.mapTypeMarker
local structTypeMarker = types.structTypeMarker
local optionalTypeMarker = types.optionalTypeMarker
local orTypeMarker = types.orTypeMarker
local enumTypeMarker = types.enumTypeMarker

local readU8 = reads.NumberU8
local writeU8 = writes.NumberU8
local readU16 = reads.NumberU16
local writeU16 = writes.NumberU16

local parameterBuilder = {}

local descriptorValueTypes = {
	[packetTypes.Nil] = "nil",

	[packetTypes.NumberS8] = "number",
	[packetTypes.NumberS16] = "number",
	[packetTypes.NumberS24] = "number",
	[packetTypes.NumberS32] = "number",
	[packetTypes.NumberU8] = "number",
	[packetTypes.NumberU16] = "number",
	[packetTypes.NumberU24] = "number",
	[packetTypes.NumberU32] = "number",
	[packetTypes.NumberF16] = "number",
	[packetTypes.NumberF24] = "number",
	[packetTypes.NumberF32] = "number",
	[packetTypes.NumberF64] = "number",

	[packetTypes.String] = "string",
	[packetTypes.StringLong] = "string",
	[packetTypes.Buffer] = "buffer",
	[packetTypes.BufferLong] = "buffer",
	[packetTypes.Instance] = "Instance",
	[packetTypes.Boolean8] = "boolean",

	[packetTypes.NumberRange] = "NumberRange",
	[packetTypes.BrickColor] = "BrickColor",
	[packetTypes.Color3] = "Color3",
	[packetTypes.UDim] = "UDim",
	[packetTypes.UDim2] = "UDim2",
	[packetTypes.Rect] = "Rect",
	[packetTypes.Vector2S16] = "Vector2",
	[packetTypes.Vector2F24] = "Vector2",
	[packetTypes.Vector2F32] = "Vector2",
	[packetTypes.Vector3S16] = "Vector3",
	[packetTypes.Vector3F24] = "Vector3",
	[packetTypes.Vector3F32] = "Vector3",
	[packetTypes.CFrameF24U8] = "CFrame",
	[packetTypes.CFrameF32U8] = "CFrame",
	[packetTypes.CFrameF32U16] = "CFrame",
	[packetTypes.Region3] = "Region3",
	[packetTypes.NumberSequence] = "NumberSequence",
	[packetTypes.ColorSequence] = "ColorSequence",
	[packetTypes.Characters] = "string",
	[packetTypes.EnumItem] = "EnumItem",

	[packetTypes.NumberU4] = "table",
	[packetTypes.BooleanNumber] = "table",
	[packetTypes.Boolean1] = "table",

	[packetTypes.Any] = "any",
}

local function descriptorMatches(parameter: any, value: any): boolean
	if type(parameter) == "table" then
		if rawget(parameter, optionalTypeMarker) == true then
			return value == nil or descriptorMatches(rawget(parameter, "value"), value)
		end

		if rawget(parameter, orTypeMarker) == true then
			local valueTypes = rawget(parameter, "types")

			for index = 1, valueTypes.n do
				if descriptorMatches(valueTypes[index], value) then
					return true
				end
			end

			return false
		end

		if rawget(parameter, enumTypeMarker) == true then
			return typeof(value) == "EnumItem" and value.EnumType == rawget(parameter, "enum")
		end

		return typeof(value) == "table"
	end

	local valueType = descriptorValueTypes[parameter]

	if valueType == "any" then
		return true
	end

	return valueType ~= nil and typeof(value) == valueType
end

function parameterBuilder.parameterToFunctions(parameter: any): (() -> any, (any) -> ())
	if type(parameter) == "table" then
		return parameterBuilder.tableToFunctions(parameter)
	end

	local readFunction = reads[parameter]
	local writeFunction = writes[parameter]

	if readFunction == nil or writeFunction == nil then
		error("Unknown packet parameter type: " .. tostring(parameter), 3)
	end

	return readFunction, writeFunction
end

function parameterBuilder.parametersToFunctions(parameters: { any }): ({ () -> any }, { (any) -> () })
	local readFunctions = table.create(#parameters)
	local writeFunctions = table.create(#parameters)

	for index, parameter in ipairs(parameters) do
		readFunctions[index], writeFunctions[index] = parameterBuilder.parameterToFunctions(parameter)
	end

	return readFunctions, writeFunctions
end

local function structToFunctions(fields: { [any]: any }): (() -> any, (any) -> ())
	local keys = {}

	for key in fields do
		table.insert(keys, key)
	end

	table.sort(keys)

	local readFunctions = table.create(#keys)
	local writeFunctions = table.create(#keys)

	for index, key in keys do
		local parameter = fields[key]
		readFunctions[index], writeFunctions[index] = parameterBuilder.parameterToFunctions(parameter)
	end

	local function readStruct()
		local values = {}

		for index, readFunction in readFunctions do
			values[keys[index]] = readFunction()
		end

		return values
	end

	local function writeStruct(values: { [any]: any })
		for index, writeFunction in writeFunctions do
			writeFunction(values[keys[index]])
		end
	end

	return readStruct, writeStruct
end

function parameterBuilder.tableToFunctions(parameters: { any }): (() -> any, (any) -> ())
	if rawget(parameters, optionalTypeMarker) == true then
		local valueType = rawget(parameters, "value")
		local readValue, writeValue = parameterBuilder.parameterToFunctions(valueType)

		local function readOptional()
			if readU8() == 0 then
				return nil
			end

			return readValue()
		end

		local function writeOptional(value: any)
			if value == nil then
				writeU8(0)
				return
			end

			writeU8(1)
			writeValue(value)
		end

		return readOptional, writeOptional
	end

	if rawget(parameters, orTypeMarker) == true then
		local valueTypes = rawget(parameters, "types")
		local readFunctions = table.create(valueTypes.n)
		local writeFunctions = table.create(valueTypes.n)

		for index = 1, valueTypes.n do
			readFunctions[index], writeFunctions[index] = parameterBuilder.parameterToFunctions(valueTypes[index])
		end

		local function readOr()
			local index = readU8()
			local readFunction = readFunctions[index]

			if readFunction == nil then
				error("packet.oneOf received unknown variant index: " .. tostring(index), 2)
			end

			return readFunction()
		end

		local function writeOr(value: any)
			for index = 1, valueTypes.n do
				if descriptorMatches(valueTypes[index], value) then
					writeU8(index)
					writeFunctions[index](value)
					return
				end
			end

			error("packet.oneOf could not match value type: " .. typeof(value), 2)
		end

		return readOr, writeOr
	end

	if rawget(parameters, enumTypeMarker) == true then
		local enumType = rawget(parameters, "enum")

		local function readEnum()
			return enumType:FromValue(readU16())
		end

		local function writeEnum(value: EnumItem)
			if typeof(value) ~= "EnumItem" or value.EnumType ~= enumType then
				error("packet.enum expected " .. tostring(enumType), 2)
			end

			writeU16(value.Value)
		end

		return readEnum, writeEnum
	end

	if rawget(parameters, arrayTypeMarker) == true then
		local valueType = rawget(parameters, "value")

		if valueType == nil then
			error("packet.array descriptor must contain a value type", 2)
		end

		local readFunction, writeFunction = parameterBuilder.parameterToFunctions(valueType)

		local function readArray()
			local length = readU16()
			local values = table.create(length)

			for index = 1, length do
				values[index] = readFunction()
			end

			return values
		end

		local function writeArray(values: { any })
			writeU16(#values)

			for _, value in values do
				writeFunction(value)
			end
		end

		return readArray, writeArray
	end

	if rawget(parameters, mapTypeMarker) == true then
		local keyType = rawget(parameters, "key")
		local valueType = rawget(parameters, "value")

		if keyType == nil or valueType == nil then
			error("packet.map descriptor must contain key and value types", 2)
		end

		local readKey, writeKey = parameterBuilder.parameterToFunctions(keyType)
		local readValue, writeValue = parameterBuilder.parameterToFunctions(valueType)

		local function readMap()
			local length = readU16()
			local values = {}

			for _ = 1, length do
				values[readKey()] = readValue()
			end

			return values
		end

		local function writeMap(values: { [any]: any })
			local length = 0

			for _ in values do
				length += 1
			end

			writeU16(length)

			for key, value in values do
				writeKey(key)
				writeValue(value)
			end
		end

		return readMap, writeMap
	end

	if rawget(parameters, structTypeMarker) == true then
		local fields = rawget(parameters, "fields")

		if type(fields) ~= "table" then
			error("packet.struct descriptor must contain fields", 2)
		end

		return structToFunctions(fields)
	end

	if #parameters == 1 then
		local parameter = parameters[1]
		local readFunction, writeFunction = parameterBuilder.parameterToFunctions(parameter)

		local function readArray()
			local length = readU16()
			local values = table.create(length)

			for index = 1, length do
				values[index] = readFunction()
			end

			return values
		end

		local function writeArray(values: { any })
			writeU16(#values)

			for _, value in values do
				writeFunction(value)
			end
		end

		return readArray, writeArray
	end

	return structToFunctions(parameters)
end

function parameterBuilder.readParameters(readFunctions: { () -> any }): ...any
	local values = table.create(#readFunctions)

	for index, readFunction in readFunctions do
		values[index] = readFunction()
	end

	return table.unpack(values, 1, #readFunctions)
end

function parameterBuilder.writeParameters(writeFunctions: { (any) -> () }, values: { any })
	for index, writeFunction in writeFunctions do
		writeFunction(values[index])
	end
end

return table.freeze(parameterBuilder)
