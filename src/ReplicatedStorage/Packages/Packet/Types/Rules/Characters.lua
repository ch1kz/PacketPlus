--!strict
--!native

return function(registry)
	local context = registry.Context
	local characterIndices = {}
	local characters = require(script.Parent.Parent.Characters)

	for index, value in characters do
		characterIndices[value] = index
	end

	local characterBits = math.ceil(math.log(#characters + 1, 2))
	local characterBytes = characterBits / 8

	local function readCharacters(): string
		local length = context.ReadU8()
		local characterArray = table.create(length)
		local activeBuffer = context.GetBuffer()
		local bitOffset = context.GetBitOffset()

		context.AdvanceBytes(math.ceil(length * characterBytes))

		for _ = 1, length do
			table.insert(characterArray, characters[buffer.readbits(activeBuffer, bitOffset, characterBits)])
			bitOffset += characterBits
		end

		return table.concat(characterArray)
	end

	local function writeCharacters(value: string)
		local length = #value
		local bytes = math.ceil(length * characterBytes)

		context.Allocate(1 + bytes)
		context.WriteU8(length)

		local activeBuffer = context.GetBuffer()
		local bitOffset = context.GetBitOffset()

		for index = 1, length do
			buffer.writebits(activeBuffer, bitOffset, characterBits, characterIndices[value:sub(index, index)])
			bitOffset += characterBits
		end

		context.AdvanceBytes(bytes)
	end

	registry.RegisterType("Characters", ("Characters" :: any) :: string, readCharacters, writeCharacters)
end
