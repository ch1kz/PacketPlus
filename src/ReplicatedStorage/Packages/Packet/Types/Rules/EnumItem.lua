--!strict
--!native

return function(registry)
	local context = registry.context
	local descriptor = ("EnumItem" :: any) :: EnumItem
	local enumIndices = {}
	local enums = require(script.Parent.Parent.Enums)

	for index, static in enums do
		enumIndices[static] = index
	end

	local function readEnumItem(): EnumItem
		return enums[context.readU8()]:FromValue(context.readU16())
	end

	local function writeEnumItem(value: EnumItem)
		context.allocate(3)
		context.writeU8(enumIndices[value.EnumType])
		context.writeU16(value.Value)
	end

	registry.registerType("EnumItem", descriptor, readEnumItem, writeEnumItem)
	registry.registerAnyAlias(27, "EnumItem", descriptor)
end
