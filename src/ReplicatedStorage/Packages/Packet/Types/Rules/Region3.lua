--!strict
--!native

return function(registry)
	local context = registry.context
	local descriptor = ("Region3" :: any) :: Region3

	local function readRegion3(): Region3
		return Region3.new(
			Vector3.new(context.readF32(), context.readF32(), context.readF32()),
			Vector3.new(context.readF32(), context.readF32(), context.readF32())
		)
	end

	local function writeRegion3(value: Region3)
		local halfSize = value.Size / 2
		local minimum = value.CFrame.Position - halfSize
		local maximum = value.CFrame.Position + halfSize

		context.allocate(24)
		context.writeF32(minimum.X)
		context.writeF32(minimum.Y)
		context.writeF32(minimum.Z)
		context.writeF32(maximum.X)
		context.writeF32(maximum.Y)
		context.writeF32(maximum.Z)
	end

	registry.registerType("Region3", descriptor, readRegion3, writeRegion3)
	registry.registerAnyAlias(24, "Region3", descriptor)
end
