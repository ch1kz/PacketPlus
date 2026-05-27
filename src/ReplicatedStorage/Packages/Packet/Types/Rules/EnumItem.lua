--!strict
--!native

return function(registry)
	local context = registry.Context
	local descriptor = ("EnumItem" :: any) :: EnumItem
	local enumIndices = {}
	local enums = require(script.Parent.Parent.Enums)

	for index, static in enums do
		enumIndices[static] = index
	end

	local function readEnumItem(): EnumItem
		return enums[context.ReadU8()]:FromValue(context.ReadU16())
	end

	local function writeEnumItem(value: EnumItem)
		context.Allocate(3)
		context.WriteU8(enumIndices[value.EnumType])
		context.WriteU16(value.Value)
	end

	registry.RegisterType("EnumItem", descriptor, readEnumItem, writeEnumItem)
	registry.RegisterAnyAlias(27, "EnumItem", descriptor)
end
