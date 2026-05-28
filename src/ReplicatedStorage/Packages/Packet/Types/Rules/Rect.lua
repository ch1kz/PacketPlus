--!strict
--!native

return function(registry)
	local context = registry.context
	local descriptor = ("Rect" :: any) :: Rect

	local function readRect(): Rect
		return Rect.new(context.readF32(), context.readF32(), context.readF32(), context.readF32())
	end

	local function writeRect(value: Rect)
		context.allocate(16)
		context.writeF32(value.Min.X)
		context.writeF32(value.Min.Y)
		context.writeF32(value.Max.X)
		context.writeF32(value.Max.Y)
	end

	registry.registerType("Rect", descriptor, readRect, writeRect)
	registry.registerAnyAlias(20, "Rect", descriptor)
end
