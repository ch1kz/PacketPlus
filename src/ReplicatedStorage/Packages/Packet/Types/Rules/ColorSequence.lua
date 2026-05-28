--!strict
--!native

return function(registry)
	local context = registry.context
	local descriptor = ("ColorSequence" :: any) :: ColorSequence

	local function readColorSequence(): ColorSequence
		local length = context.readU8()
		local keypoints = table.create(length)

		for _ = 1, length do
			table.insert(keypoints, ColorSequenceKeypoint.new(
				context.readU8() / 255,
				Color3.fromRGB(context.readU8(), context.readU8(), context.readU8())
			))
		end

		return ColorSequence.new(keypoints)
	end

	local function writeColorSequence(value: ColorSequence)
		local length = #value.Keypoints

		context.allocate(1 + length * 4)
		context.writeU8(length)

		for _, keypoint in value.Keypoints do
			context.writeU8(keypoint.Time * 255 + 0.5)
			context.writeU8(keypoint.Value.R * 255 + 0.5)
			context.writeU8(keypoint.Value.G * 255 + 0.5)
			context.writeU8(keypoint.Value.B * 255 + 0.5)
		end
	end

	registry.registerType("ColorSequence", descriptor, readColorSequence, writeColorSequence)
	registry.registerAnyAlias(26, "ColorSequence", descriptor)
end
