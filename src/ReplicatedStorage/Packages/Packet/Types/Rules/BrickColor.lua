--!strict
--!native

return function(registry)
	local context = registry.context
	local descriptor = ("BrickColor" :: any) :: BrickColor

	local function readBrickColor(): BrickColor
		return BrickColor.new(context.readU16())
	end

	local function writeBrickColor(value: BrickColor)
		context.allocate(2)
		context.writeU16(value.Number)
	end

	registry.registerType("BrickColor", descriptor, readBrickColor, writeBrickColor)
	registry.registerAnyAlias(16, "BrickColor", descriptor)
end
