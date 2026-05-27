--!strict
--!native

return function(registry)
	local context = registry.Context

	local function readVector2F24(): Vector2
		return Vector2.new(context.ReadF24(), context.ReadF24())
	end

	local function writeVector2F24(value: Vector2)
		context.Allocate(6)
		context.WriteF24(value.X)
		context.WriteF24(value.Y)
	end

	registry.RegisterType("Vector2F24", ("Vector2F24" :: any) :: Vector2, readVector2F24, writeVector2F24)
end
