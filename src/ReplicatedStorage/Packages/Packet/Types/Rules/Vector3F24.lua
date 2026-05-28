--!strict
--!native

return function(registry)
	local context = registry.context

	local function readVector3F24(): Vector3
		return Vector3.new(context.readF24(), context.readF24(), context.readF24())
	end

	local function writeVector3F24(value: Vector3)
		context.allocate(9)
		context.writeF24(value.X)
		context.writeF24(value.Y)
		context.writeF24(value.Z)
	end

	registry.registerType("Vector3F24", ("Vector3F24" :: any) :: Vector3, readVector3F24, writeVector3F24)
end
