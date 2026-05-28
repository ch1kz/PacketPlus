--!strict

local cursorModule = require(script.Parent.Cursor)
local parameterBuilder = require(script.Parent.ParameterBuilder)
local runtime = require(script.Parent.Runtime)
local signal = require(script.Parent.Signal)
local types = require(script.Parent.Types)

export type Packet<A... = (), B... = ()> = {
	type: "Packet",
	id: number?,
	name: string,
	isRaw: boolean,
	isUnreliable: boolean,
	rateLimit: number?,
	debug: boolean,
	reads: { () -> any },
	writes: { (any) -> () },
	responseTimeout: number,
	responseTimeoutValue: any,
	responseReads: { () -> any },
	responseWrites: { (any) -> () },
	onServerEvent: signal.Signal<(Player, A...)>,
	onClientEvent: signal.Signal<A...>,
	onServerInvoke: nil | (player: Player, A...) -> B...,
	onClientInvoke: nil | (A...) -> B...,
	fire: (self: Packet<A..., B...>, A...) -> B...,
	fireClient: (self: Packet<A..., B...>, player: Player, A...) -> B...,
	serialize: (self: Packet<A..., B...>, A...) -> (buffer, { Instance }?),
	deserialize: (self: Packet<A..., B...>, serializeBuffer: buffer, instances: { Instance }?) -> A...,
}

local packet = {} :: any

packet.__index = packet
packet.type = "Packet"

local importCursor = types.importCursor
local truncate = types.truncate
local parameterListsToFunctions = parameterBuilder.parametersToFunctions
local readParameters = parameterBuilder.readParameters
local writeParameters = parameterBuilder.writeParameters

function packet.new<A..., B...>(name: string): Packet<A..., B...>
	local packetObject = (setmetatable({}, packet) :: any) :: Packet<A..., B...>
	packetObject.name = name
	return packetObject
end

function packet.setResponse(packetObject: Packet<...any, ...any>, ...)
	packetObject.responseTimeout = packetObject.responseTimeout or 10

	if packetObject.isRaw then
		if select("#", ...) > 0 then
			error("Raw packet response cannot define serialized parameters", 2)
		end

		packetObject.responseReads = {}
		packetObject.responseWrites = {}
	else
		packetObject.responseReads, packetObject.responseWrites = parameterListsToFunctions(table.pack(...))
	end
end

function packet:fire(...)
	return runtime.fire(self, ...)
end

function packet:fireClient(player: Player, ...)
	return runtime.fireClient(self, player, ...)
end

function packet:serialize(...)
	if self.isRaw then
		error("serialize() is not supported for raw packets", 2)
	end

	importCursor(cursorModule.new())
	writeParameters(self.writes, { ... })

	return truncate()
end

function packet:deserialize(serializeBuffer: buffer, instances: { Instance }?)
	if self.isRaw then
		error("deserialize() is not supported for raw packets", 2)
	end

	importCursor(cursorModule.new(serializeBuffer, instances or {}, {}))
	return readParameters(self.reads)
end

return packet
