--!strict
--!native

return function(registry)
	local context = registry.Context
	local descriptor = ("Rect" :: any) :: Rect

	local function readRect(): Rect
		return Rect.new(context.ReadF32(), context.ReadF32(), context.ReadF32(), context.ReadF32())
	end

	local function writeRect(value: Rect)
		context.Allocate(16)
		context.WriteF32(value.Min.X)
		context.WriteF32(value.Min.Y)
		context.WriteF32(value.Max.X)
		context.WriteF32(value.Max.Y)
	end

	registry.RegisterType("Rect", descriptor, readRect, writeRect)
	registry.RegisterAnyAlias(20, "Rect", descriptor)
end
