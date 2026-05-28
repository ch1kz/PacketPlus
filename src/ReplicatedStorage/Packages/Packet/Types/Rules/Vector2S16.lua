--!strict
--!native

return function(registry)
	local context = registry.context

	local function readVector2S16(): Vector2
		return Vector2.new(context.readS16(), context.readS16())
	end

	local function writeVector2S16(value: Vector2)
		context.allocate(4)
		context.writeS16(value.X)
		context.writeS16(value.Y)
	end

	registry.registerType("Vector2S16", ("Vector2S16" :: any) :: Vector2, readVector2S16, writeVector2S16)
end
