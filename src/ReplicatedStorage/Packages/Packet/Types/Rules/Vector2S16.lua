--!strict
--!native

return function(registry)
	local context = registry.Context

	local function readVector2S16(): Vector2
		return Vector2.new(context.ReadS16(), context.ReadS16())
	end

	local function writeVector2S16(value: Vector2)
		context.Allocate(4)
		context.WriteS16(value.X)
		context.WriteS16(value.Y)
	end

	registry.RegisterType("Vector2S16", ("Vector2S16" :: any) :: Vector2, readVector2S16, writeVector2S16)
end
