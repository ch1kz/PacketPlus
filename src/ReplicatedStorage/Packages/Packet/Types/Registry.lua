--!strict

export type TypeRegistry = {
	Context: any,
	Types: { [string]: any },
	Reads: { [any]: () -> any },
	Writes: { [any]: (any) -> () },
	AnyReads: { [number]: () -> any },
	AnyWrites: { [string]: (any) -> () },
	ArrayTypeMarker: {},
	MapTypeMarker: {},
	OptionalTypeMarker: {},
	OrTypeMarker: {},
	EnumTypeMarker: {},
	RegisterType: (name: string, descriptor: any, read: (() -> any)?, write: ((any) -> ())?) -> (),
	RegisterAny: (typeId: number, valueType: string?, read: () -> any, write: ((any) -> ())?) -> (),
	RegisterAnyAlias: (typeId: number, valueType: string, descriptor: any) -> (),
}

local Registry = {}

function Registry.new(context: any): TypeRegistry
	local registry = {
		Context = context,
		Types = {},
		Reads = {},
		Writes = {},
		AnyReads = {},
		AnyWrites = {},
		ArrayTypeMarker = {},
		MapTypeMarker = {},
		OptionalTypeMarker = {},
		OrTypeMarker = {},
		EnumTypeMarker = {},
	} :: any

	local function registerType(name: string, descriptor: any, read: (() -> any)?, write: ((any) -> ())?)
		registry.Types[name] = descriptor

		if read ~= nil then
			registry.Reads[descriptor] = read
		end

		if write ~= nil then
			registry.Writes[descriptor] = write
		end
	end

	local function registerAny(typeId: number, valueType: string?, read: () -> any, write: ((any) -> ())?)
		registry.AnyReads[typeId] = read

		if valueType ~= nil and write ~= nil then
			registry.AnyWrites[valueType] = write
		end
	end

	local function registerAnyAlias(typeId: number, valueType: string, descriptor: any)
		local read = registry.Reads[descriptor]
		local write = registry.Writes[descriptor]

		if read == nil or write == nil then
			error("Any alias is missing descriptor codec: " .. tostring(descriptor), 2)
		end

		local function readAlias()
			return read()
		end

		local function writeAlias(value: any)
			context.Allocate(1)
			context.WriteU8(typeId)
			write(value)
		end

		registerAny(typeId, valueType, readAlias, writeAlias)
	end

	registry.RegisterType = registerType
	registry.RegisterAny = registerAny
	registry.RegisterAnyAlias = registerAnyAlias

	return registry
end

return table.freeze(Registry)
