--!strict
--!native

return function(registry)
	local context = registry.Context
	local descriptor = ("BrickColor" :: any) :: BrickColor

	local function readBrickColor(): BrickColor
		return BrickColor.new(context.ReadU16())
	end

	local function writeBrickColor(value: BrickColor)
		context.Allocate(2)
		context.WriteU16(value.Number)
	end

	registry.RegisterType("BrickColor", descriptor, readBrickColor, writeBrickColor)
	registry.RegisterAnyAlias(16, "BrickColor", descriptor)
end
