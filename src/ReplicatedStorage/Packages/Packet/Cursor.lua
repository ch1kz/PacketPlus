--!strict

local Types = require(script.Parent.Types)

local DEFAULT_BUFFER_BYTES = 128

local Cursor = {}

function Cursor.new(sourceBuffer: buffer?, sourceInstances: { Instance }?, sourceAnyValues: { any }?): Types.Cursor
	return {
		Buffer = sourceBuffer or buffer.create(DEFAULT_BUFFER_BYTES),
		BufferLength = if sourceBuffer then buffer.len(sourceBuffer) else DEFAULT_BUFFER_BYTES,
		BufferOffset = 0,
		Instances = sourceInstances or {},
		InstancesOffset = 0,
		AnyValues = sourceAnyValues or {},
		AnyValuesOffset = 0,
	}
end

return table.freeze(Cursor)
