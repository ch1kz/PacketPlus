--!strict
--!optimize 2

local BufferContext = require(script.BufferContext)
local Registry = require(script.Registry)

export type Cursor = BufferContext.Cursor

local registry = Registry.new(BufferContext)
local rulesFolder = script:WaitForChild("Rules")

for _, module in pairs(rulesFolder:GetChildren()) do
	if module:IsA("ModuleScript") then
		require(module)(registry)
	end
end

return table.freeze({
	Import = BufferContext.Import,
	Export = BufferContext.Export,
	Truncate = BufferContext.Truncate,
	Ended = BufferContext.Ended,
	ArrayTypeMarker = registry.ArrayTypeMarker,
	MapTypeMarker = registry.MapTypeMarker,
	OptionalTypeMarker = registry.OptionalTypeMarker,
	OrTypeMarker = registry.OrTypeMarker,
	EnumTypeMarker = registry.EnumTypeMarker,
	Types = registry.Types,
	Reads = registry.Reads,
	Writes = registry.Writes,
})
