--!strict

local Cursor = require(script.Parent.Cursor)
local ParameterBuilder = require(script.Parent.ParameterBuilder)
local Runtime = require(script.Parent.Runtime)
local Signal = require(script.Parent.Signal)
local Types = require(script.Parent.Types)

export type Packet<A... = (), B... = ()> = {
	Type: "Packet",
	Id: number?,
	Name: string,
	IsRaw: boolean,
	IsUnreliable: boolean,
	RateLimit: number?,
	Debug: boolean,
	Reads: { () -> any },
	Writes: { (any) -> () },
	ResponseTimeout: number,
	ResponseTimeoutValue: any,
	ResponseReads: { () -> any },
	ResponseWrites: { (any) -> () },
	OnServerEvent: Signal.Signal<(Player, A...)>,
	OnClientEvent: Signal.Signal<A...>,
	OnServerInvoke: nil | (player: Player, A...) -> B...,
	OnClientInvoke: nil | (A...) -> B...,
	Fire: (self: Packet<A..., B...>, A...) -> B...,
	FireClient: (self: Packet<A..., B...>, player: Player, A...) -> B...,
	Serialize: (self: Packet<A..., B...>, A...) -> (buffer, { Instance }?),
	Deserialize: (self: Packet<A..., B...>, serializeBuffer: buffer, instances: { Instance }?) -> A...,
}

local Packet = {} :: any

Packet.__index = Packet
Packet.Type = "Packet"

local Import = Types.Import
local Truncate = Types.Truncate
local parameterListsToFunctions = ParameterBuilder.parametersToFunctions
local readParameters = ParameterBuilder.readParameters
local writeParameters = ParameterBuilder.writeParameters

function Packet.new<A..., B...>(name: string): Packet<A..., B...>
	local packet = (setmetatable({}, Packet) :: any) :: Packet<A..., B...>
	packet.Name = name
	return packet
end

function Packet.setResponse(packet: Packet<...any, ...any>, ...)
	packet.ResponseTimeout = packet.ResponseTimeout or 10

	if packet.IsRaw then
		if select("#", ...) > 0 then
			error("Raw packet response cannot define serialized parameters", 2)
		end

		packet.ResponseReads = {}
		packet.ResponseWrites = {}
	else
		packet.ResponseReads, packet.ResponseWrites = parameterListsToFunctions(table.pack(...))
	end
end

function Packet:Fire(...)
	return Runtime.fire(self, ...)
end

function Packet:FireClient(player: Player, ...)
	return Runtime.fireClient(self, player, ...)
end

function Packet:Serialize(...)
	if self.IsRaw then
		error("Serialize() is not supported for Raw packets", 2)
	end

	Import(Cursor.new())
	writeParameters(self.Writes, { ... })

	return Truncate()
end

function Packet:Deserialize(serializeBuffer: buffer, instances: { Instance }?)
	if self.IsRaw then
		error("Deserialize() is not supported for Raw packets", 2)
	end

	Import(Cursor.new(serializeBuffer, instances or {}, {}))
	return readParameters(self.Reads)
end

return Packet
