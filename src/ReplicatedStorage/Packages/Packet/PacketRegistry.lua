--!strict

local PacketRegistry = {}

local packets = {}
local packetCounter = 0

function PacketRegistry.get(identifier: string | number): any
	return packets[identifier]
end

function PacketRegistry.set(identifier: string | number, packet: any)
	packets[identifier] = packet
end

function PacketRegistry.remove(identifier: string | number)
	packets[identifier] = nil
end

function PacketRegistry.assignServerId(name: string, packet: any, attributesRemote: Instance): number
	local packetId = packetCounter

	packetCounter += 1
	packet.Id = packetId
	attributesRemote:SetAttribute(name, packetId)
	packets[packetId] = packet

	return packetId
end

function PacketRegistry.replacePacketId(packet: any, packetId: number?)
	if packet.Id ~= nil then
		packets[packet.Id] = nil
	end

	packet.Id = packetId

	if packetId ~= nil then
		packets[packetId] = packet
	end
end

return table.freeze(PacketRegistry)
