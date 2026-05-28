--!strict
--!native

local rotationScale = 40.58451048843331

return function(registry)
	local context = registry.context

	local function readCFrameF32U8(): CFrame
		return CFrame.fromEulerAnglesXYZ(
			context.readU8() / rotationScale,
			context.readU8() / rotationScale,
			context.readU8() / rotationScale
		) + Vector3.new(context.readF32(), context.readF32(), context.readF32())
	end

	local function writeCFrameF32U8(value: CFrame)
		local rx, ry, rz = value:ToEulerAnglesXYZ()

		context.allocate(15)
		context.writeU8(rx * rotationScale + 0.5)
		context.writeU8(ry * rotationScale + 0.5)
		context.writeU8(rz * rotationScale + 0.5)
		context.writeF32(value.X)
		context.writeF32(value.Y)
		context.writeF32(value.Z)
	end

	registry.registerType("CFrameF32U8", ("CFrameF32U8" :: any) :: CFrame, readCFrameF32U8, writeCFrameF32U8)
end
