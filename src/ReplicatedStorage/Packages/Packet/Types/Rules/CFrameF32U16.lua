--!strict
--!native

local rotationScale = 10430.219195527361

return function(registry)
	local context = registry.context
	local descriptor = ("CFrameF32U16" :: any) :: CFrame

	local function readCFrameF32U16(): CFrame
		return CFrame.fromEulerAnglesXYZ(
			context.readU16() / rotationScale,
			context.readU16() / rotationScale,
			context.readU16() / rotationScale
		) + Vector3.new(context.readF32(), context.readF32(), context.readF32())
	end

	local function writeCFrameF32U16(value: CFrame)
		local rx, ry, rz = value:ToEulerAnglesXYZ()

		context.allocate(18)
		context.writeU16(rx * rotationScale + 0.5)
		context.writeU16(ry * rotationScale + 0.5)
		context.writeU16(rz * rotationScale + 0.5)
		context.writeF32(value.X)
		context.writeF32(value.Y)
		context.writeF32(value.Z)
	end

	registry.registerType("CFrameF32U16", descriptor, readCFrameF32U16, writeCFrameF32U16)
	registry.registerAnyAlias(23, "CFrame", descriptor)
end
