--!strict
--!native

return function(registry)
	local context = registry.context

	local function readVector2F24(): Vector2
		return Vector2.new(context.readF24(), context.readF24())
	end

	local function writeVector2F24(value: Vector2)
		context.allocate(6)
		context.writeF24(value.X)
		context.writeF24(value.Y)
	end

	registry.registerType("Vector2F24", ("Vector2F24" :: any) :: Vector2, readVector2F24, writeVector2F24)
end
