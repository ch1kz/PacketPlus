--!strict
--!native

local rotationScale = 40.58451048843331

return function(registry)
	local context = registry.context

	local function readCFrameF24U8(): CFrame
		return CFrame.fromEulerAnglesXYZ(
			context.readU8() / rotationScale,
			context.readU8() / rotationScale,
			context.readU8() / rotationScale
		) + Vector3.new(context.readF24(), context.readF24(), context.readF24())
	end

	local function writeCFrameF24U8(value: CFrame)
		local rx, ry, rz = value:ToEulerAnglesXYZ()

		context.allocate(12)
		context.writeU8(rx * rotationScale + 0.5)
		context.writeU8(ry * rotationScale + 0.5)
		context.writeU8(rz * rotationScale + 0.5)
		context.writeF24(value.X)
		context.writeF24(value.Y)
		context.writeF24(value.Z)
	end

	registry.registerType("CFrameF24U8", ("CFrameF24U8" :: any) :: CFrame, readCFrameF24U8, writeCFrameF24U8)
end
