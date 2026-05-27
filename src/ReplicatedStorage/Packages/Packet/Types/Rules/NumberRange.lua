--!strict
--!native

return function(registry)
	local context = registry.Context
	local descriptor = ("NumberRange" :: any) :: NumberRange

	local function readNumberRange(): NumberRange
		return NumberRange.new(context.ReadF32(), context.ReadF32())
	end

	local function writeNumberRange(value: NumberRange)
		context.Allocate(8)
		context.WriteF32(value.Min)
		context.WriteF32(value.Max)
	end

	registry.RegisterType("NumberRange", descriptor, readNumberRange, writeNumberRange)
	registry.RegisterAnyAlias(15, "NumberRange", descriptor)
end
