--!strict
--!native

return function(registry)
	local context = registry.context
	local descriptor = ("Color3" :: any) :: Color3

	local function readColor3(): Color3
		return Color3.fromRGB(context.readU8(), context.readU8(), context.readU8())
	end

	local function writeColor3(value: Color3)
		context.allocate(3)
		context.writeU8(value.R * 255 + 0.5)
		context.writeU8(value.G * 255 + 0.5)
		context.writeU8(value.B * 255 + 0.5)
	end

	registry.registerType("Color3", descriptor, readColor3, writeColor3)
	registry.registerAnyAlias(17, "Color3", descriptor)
end
