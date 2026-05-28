--!strict
--!native

return function(registry)
	local context = registry.context
	local descriptor = ("NumberRange" :: any) :: NumberRange

	local function readNumberRange(): NumberRange
		return NumberRange.new(context.readF32(), context.readF32())
	end

	local function writeNumberRange(value: NumberRange)
		context.allocate(8)
		context.writeF32(value.Min)
		context.writeF32(value.Max)
	end

	registry.registerType("NumberRange", descriptor, readNumberRange, writeNumberRange)
	registry.registerAnyAlias(15, "NumberRange", descriptor)
end
