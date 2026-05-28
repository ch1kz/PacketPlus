--!strict

local packetRegistry = {}

local packets = {}
local packetCounter = 0

function packetRegistry.get(identifier: string | number): any
	return packets[identifier]
end

function packetRegistry.set(identifier: string | number, packet: any)
	packets[identifier] = packet
end

function packetRegistry.remove(identifier: string | number)
	packets[identifier] = nil
end

function packetRegistry.assignServerId(name: string, packet: any, attributesRemote: Instance): number
	local packetId = packetCounter

	packetCounter += 1
	packet.id = packetId
	attributesRemote:SetAttribute(name, packetId)
	packets[packetId] = packet

	return packetId
end

function packetRegistry.replacePacketId(packet: any, packetId: number?)
	if packet.id ~= nil then
		packets[packet.id] = nil
	end

	packet.id = packetId

	if packetId ~= nil then
		packets[packetId] = packet
	end
end

return table.freeze(packetRegistry)
