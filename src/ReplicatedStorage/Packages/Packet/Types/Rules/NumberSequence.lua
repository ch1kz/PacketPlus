--!strict
--!native

return function(registry)
	local context = registry.context
	local descriptor = ("NumberSequence" :: any) :: NumberSequence

	local function readNumberSequence(): NumberSequence
		local length = context.readU8()
		local keypoints = table.create(length)

		for _ = 1, length do
			table.insert(keypoints, NumberSequenceKeypoint.new(
				context.readU8() / 255,
				context.readU8() / 255,
				context.readU8() / 255
			))
		end

		return NumberSequence.new(keypoints)
	end

	local function writeNumberSequence(value: NumberSequence)
		local length = #value.Keypoints

		context.allocate(1 + length * 3)
		context.writeU8(length)

		for _, keypoint in value.Keypoints do
			context.writeU8(keypoint.Time * 255 + 0.5)
			context.writeU8(keypoint.Value * 255 + 0.5)
			context.writeU8(keypoint.Envelope * 255 + 0.5)
		end
	end

	registry.registerType("NumberSequence", descriptor, readNumberSequence, writeNumberSequence)
	registry.registerAnyAlias(25, "NumberSequence", descriptor)
end
