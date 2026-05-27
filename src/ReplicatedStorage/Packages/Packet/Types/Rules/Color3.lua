--!strict
--!native

return function(registry)
	local context = registry.Context
	local descriptor = ("Color3" :: any) :: Color3

	local function readColor3(): Color3
		return Color3.fromRGB(context.ReadU8(), context.ReadU8(), context.ReadU8())
	end

	local function writeColor3(value: Color3)
		context.Allocate(3)
		context.WriteU8(value.R * 255 + 0.5)
		context.WriteU8(value.G * 255 + 0.5)
		context.WriteU8(value.B * 255 + 0.5)
	end

	registry.RegisterType("Color3", descriptor, readColor3, writeColor3)
	registry.RegisterAnyAlias(17, "Color3", descriptor)
end
