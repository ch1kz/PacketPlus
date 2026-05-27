--!strict
--!native

local PlayersService = game:GetService("Players")
local RunService = game:GetService("RunService")

local Cursor = require(script.Parent.Cursor)
local PacketRegistry = require(script.Parent.PacketRegistry)
local ParameterBuilder = require(script.Parent.ParameterBuilder)
local Task = require(script.Parent.Task)
local Types = require(script.Parent.Types)

type ResponseThread = {
	Yielded: thread,
	Timeout: thread,
}

type ThreadStore = {
	[number]: ResponseThread,
	Index: number,
}

type RateCounter = {
	StartedAt: number,
	Count: number,
	WarnedAt: number,
}

type DebugState = {
	global: boolean,
	lastSend: any?,
	lastReceive: any?,
	lastRequest: any?,
	lastRateLimit: any?,
	counters: {
		sent: number,
		received: number,
		rateLimited: number,
	},
}

local MAX_YIELDED_THREADS = 128
local CLIENT_FLUSH_INTERVAL = 1 / 60
local UNRELIABLE_CURSOR_BYTE_LIMIT = 700
local PLAYER_RATE_LIMIT_BYTES = 8_000
local PLAYER_EVENT_BYTE_FLOOR = 800

local debugState: DebugState = {
	global = false,
	lastSend = nil,
	lastReceive = nil,
	lastRequest = nil,
	lastRateLimit = nil,
	counters = {
		sent = 0,
		received = 0,
		rateLimited = 0,
	},
}

local Runtime = {} :: any
Runtime.debug = debugState

local packageScript = script.Parent
local isServer = RunService:IsServer()
local started = false

local remoteEvent: RemoteEvent
local unreliableRemoteEvent: any
local rawRemoteEvent: RemoteEvent
local rawUnreliableRemoteEvent: any
local cursor = Cursor.new()
local unreliableCursor = Cursor.new()

local threads: ThreadStore
local playerCursors: { [Player]: Types.Cursor }
local playerUnreliableCursors: { [Player]: Types.Cursor }
local playerThreads: { [Player]: ThreadStore }
local playerBytes: { [Player]: number }
local playerRates: { [Player]: { [string]: RateCounter } }

local Import = Types.Import
local Export = Types.Export
local Ended = Types.Ended
local ReadU8 = Types.Reads.NumberU8
local WriteU8 = Types.Writes.NumberU8
local readParameters = ParameterBuilder.readParameters
local writeParameters = ParameterBuilder.writeParameters

local function debugEnabled(packet: any): boolean
	return debugState.global or packet.Debug == true
end

local function recordDebug(kind: "send" | "receive", packet: any, direction: string, details: any?)
	local entry = {
		packet = packet.Name,
		id = packet.Id,
		raw = packet.IsRaw,
		unreliable = packet.IsUnreliable,
		direction = direction,
		details = details,
		at = os.clock(),
	}

	if kind == "send" then
		debugState.lastSend = entry
		debugState.counters.sent += 1
	else
		debugState.lastReceive = entry
		debugState.counters.received += 1

		if string.find(direction, "request", 1, true) ~= nil then
			debugState.lastRequest = entry
		end
	end

	if debugEnabled(packet) then
		print("[PacketPlus]", kind, direction, packet.Name, "id:", packet.Id, "raw:", packet.IsRaw, "unreliable:", packet.IsUnreliable)
	end
end

function Runtime.isServer(): boolean
	return isServer
end

function Runtime.getAttributesRemote(isRaw: boolean, isUnreliable: boolean): Instance
	if isRaw then
		return if isUnreliable then rawUnreliableRemoteEvent else rawRemoteEvent
	end

	return if isUnreliable then unreliableRemoteEvent else remoteEvent
end

local function reserveThread(store: ThreadStore, timeoutSeconds: number, timeoutValue: any): number
	local responseThread: ResponseThread?

	for _ = 1, MAX_YIELDED_THREADS do
		responseThread = store[store.Index]

		if responseThread == nil then
			break
		end

		store.Index = (store.Index + 1) % MAX_YIELDED_THREADS
	end

	if responseThread ~= nil then
		error("Cannot have more than 128 yielded threads", 2)
	end

	local threadIndex = store.Index
	store[threadIndex] = {
		Yielded = coroutine.running(),
		Timeout = Task:Delay(timeoutSeconds, Runtime.timeoutThread, store, threadIndex, timeoutValue),
	}
	store.Index = (store.Index + 1) % MAX_YIELDED_THREADS

	return threadIndex
end

local function getPlayerThreadStore(player: Player): ThreadStore
	local store = playerThreads[player]

	if store == nil then
		store = { Index = 0 }
		playerThreads[player] = store
	end

	return store
end

local function clearCursor(flushedCursor: Types.Cursor)
	if flushedCursor.InstancesOffset > 0 then
		flushedCursor.InstancesOffset = 0
		table.clear(flushedCursor.Instances)
	end

	if flushedCursor.AnyValuesOffset > 0 then
		flushedCursor.AnyValuesOffset = 0
		table.clear(flushedCursor.AnyValues)
	end

	flushedCursor.BufferOffset = 0
end

local function fireCursor(send: (buffer, { Instance }?, { any }?) -> (), flushedCursor: Types.Cursor)
	if flushedCursor.BufferOffset <= 0 then
		return
	end

	local truncatedBuffer = buffer.create(flushedCursor.BufferOffset)
	buffer.copy(truncatedBuffer, 0, flushedCursor.Buffer, 0, flushedCursor.BufferOffset)

	if flushedCursor.InstancesOffset == 0 then
		if flushedCursor.AnyValuesOffset == 0 then
			send(truncatedBuffer)
		else
			send(truncatedBuffer, nil, flushedCursor.AnyValues)
		end
	else
		if flushedCursor.AnyValuesOffset == 0 then
			send(truncatedBuffer, flushedCursor.Instances)
		else
			send(truncatedBuffer, flushedCursor.Instances, flushedCursor.AnyValues)
		end
	end

	clearCursor(flushedCursor)
end

local function flushClientUnreliableCursor()
	fireCursor(function(...)
		unreliableRemoteEvent:FireServer(...)
	end, unreliableCursor)
end

local function flushServerUnreliableCursor()
	fireCursor(function(...)
		unreliableRemoteEvent:FireAllClients(...)
	end, unreliableCursor)
end

local function flushSharedUnreliableCursor()
	if isServer then
		flushServerUnreliableCursor()
	else
		flushClientUnreliableCursor()
	end
end

local function flushPlayerUnreliableCursor(player: Player, flushedCursor: Types.Cursor)
	fireCursor(function(...)
		unreliableRemoteEvent:FireClient(player, ...)
	end, flushedCursor)
end

local function getRawRemote(packet: any): any
	return if packet.IsUnreliable then rawUnreliableRemoteEvent else rawRemoteEvent
end

local function exceedsRateLimit(player: Player, packet: any): boolean
	local rateLimit = packet.RateLimit

	if rateLimit == nil then
		return false
	end

	local rates = playerRates[player]

	if rates == nil then
		rates = {}
		playerRates[player] = rates
	end

	local now = os.clock()
	local counter = rates[packet.Name]

	if counter == nil or now - counter.StartedAt >= 1 then
		counter = {
			StartedAt = now,
			Count = 0,
			WarnedAt = 0,
		}
		rates[packet.Name] = counter
	end

	counter.Count += 1

	if counter.Count <= rateLimit then
		return false
	end

	debugState.lastRateLimit = {
		packet = packet.Name,
		player = player.Name,
		limit = rateLimit,
		count = counter.Count,
		at = now,
	}
	debugState.counters.rateLimited += 1

	if RunService:IsStudio() and now - counter.WarnedAt >= 1 then
		counter.WarnedAt = now
		warn(player.Name, "exceeded rate limit for packet:", packet.Name)
	end

	return true
end

function Runtime.timeoutThread(store: ThreadStore, threadIndex: number, value: any)
	local responseThread = store[threadIndex]

	if responseThread == nil then
		return
	end

	task.defer(responseThread.Yielded, value)
	store[threadIndex] = nil
end

function Runtime.fire(packet: any, ...): ...any
	if packet.IsRaw then
		if isServer then
			error("You must use FireClient(player)", 2)
		end

		if packet.ResponseReads then
			local threadIndex = reserveThread(threads, packet.ResponseTimeout, packet.ResponseTimeoutValue)
			recordDebug("send", packet, "client->server request", { thread = threadIndex })
			getRawRemote(packet):FireServer(packet.Id, threadIndex, ...)
			return coroutine.yield()
		end

		recordDebug("send", packet, "client->server event", nil)
		getRawRemote(packet):FireServer(packet.Id, ...)
		return
	end

	if packet.ResponseReads then
		if isServer then
			error("You must use FireClient(player)", 2)
		end

		local threadIndex = reserveThread(threads, packet.ResponseTimeout, packet.ResponseTimeoutValue)

		local targetCursor = if packet.IsUnreliable then unreliableCursor else cursor
		if packet.IsUnreliable and targetCursor.BufferOffset >= UNRELIABLE_CURSOR_BYTE_LIMIT then
			flushClientUnreliableCursor()
		end

		Import(targetCursor)
		WriteU8(packet.Id)
		WriteU8(threadIndex)
		writeParameters(packet.Writes, { ... })

		if packet.IsUnreliable then
			unreliableCursor = Export()
			if unreliableCursor.BufferOffset >= UNRELIABLE_CURSOR_BYTE_LIMIT then
				flushClientUnreliableCursor()
			end
		else
			cursor = Export()
		end

		recordDebug("send", packet, "client->server request", { thread = threadIndex })
		return coroutine.yield()
	end

	local targetCursor = if packet.IsUnreliable then unreliableCursor else cursor
	if packet.IsUnreliable and targetCursor.BufferOffset >= UNRELIABLE_CURSOR_BYTE_LIMIT then
		flushSharedUnreliableCursor()
	end

	Import(targetCursor)
	WriteU8(packet.Id)
	writeParameters(packet.Writes, { ... })

	if packet.IsUnreliable then
		unreliableCursor = Export()
		if unreliableCursor.BufferOffset >= UNRELIABLE_CURSOR_BYTE_LIMIT then
			flushSharedUnreliableCursor()
		end
	else
		cursor = Export()
	end

	recordDebug("send", packet, if isServer then "server->clients event" else "client->server event", nil)
end

function Runtime.fireClient(packet: any, player: Player, ...): ...any
	if player.Parent == nil then
		return
	end

	if packet.IsRaw then
		if packet.ResponseReads then
			local threadStore = getPlayerThreadStore(player)
			local threadIndex = reserveThread(threadStore, packet.ResponseTimeout, packet.ResponseTimeoutValue)

			recordDebug("send", packet, "server->client request", { player = player.Name, thread = threadIndex })
			getRawRemote(packet):FireClient(player, packet.Id, threadIndex, ...)
			return coroutine.yield()
		end

		recordDebug("send", packet, "server->client event", { player = player.Name })
		getRawRemote(packet):FireClient(player, packet.Id, ...)
		return
	end

	local cursors = if packet.IsUnreliable then playerUnreliableCursors else playerCursors

	if packet.ResponseReads then
		local threadStore = getPlayerThreadStore(player)
		local threadIndex = reserveThread(threadStore, packet.ResponseTimeout, packet.ResponseTimeoutValue)
		local targetCursor = cursors[player] or Cursor.new()

		if packet.IsUnreliable and targetCursor.BufferOffset >= UNRELIABLE_CURSOR_BYTE_LIMIT then
			flushPlayerUnreliableCursor(player, targetCursor)
		end

		Import(targetCursor)
		WriteU8(packet.Id)
		WriteU8(threadIndex)
		writeParameters(packet.Writes, { ... })
		cursors[player] = Export()

		if packet.IsUnreliable and cursors[player].BufferOffset >= UNRELIABLE_CURSOR_BYTE_LIMIT then
			flushPlayerUnreliableCursor(player, cursors[player])
		end

		recordDebug("send", packet, "server->client request", { player = player.Name, thread = threadIndex })
		return coroutine.yield()
	end

	local targetCursor = cursors[player] or Cursor.new()

	if packet.IsUnreliable and targetCursor.BufferOffset >= UNRELIABLE_CURSOR_BYTE_LIMIT then
		flushPlayerUnreliableCursor(player, targetCursor)
	end

	Import(targetCursor)
	WriteU8(packet.Id)
	writeParameters(packet.Writes, { ... })
	cursors[player] = Export()

	if packet.IsUnreliable and cursors[player].BufferOffset >= UNRELIABLE_CURSOR_BYTE_LIMIT then
		flushPlayerUnreliableCursor(player, cursors[player])
	end

	recordDebug("send", packet, "server->client event", { player = player.Name })
end

local function respondToClient(packet: any, player: Player, threadIndex: number, ...)
	if packet.OnServerInvoke == nil then
		if RunService:IsStudio() then
			warn("OnServerInvoke not found for packet:", packet.Name, "discarding event:", ...)
		end

		return
	end

	local values = { packet.OnServerInvoke(player, ...) }

	if player.Parent == nil then
		return
	end

	local cursors = if packet.IsUnreliable then playerUnreliableCursors else playerCursors
	local targetCursor = cursors[player] or Cursor.new()

	if packet.IsUnreliable and targetCursor.BufferOffset >= UNRELIABLE_CURSOR_BYTE_LIMIT then
		flushPlayerUnreliableCursor(player, targetCursor)
	end

	Import(targetCursor)
	WriteU8(packet.Id)
	WriteU8(threadIndex + MAX_YIELDED_THREADS)
	writeParameters(packet.ResponseWrites, values)
	cursors[player] = Export()

	if packet.IsUnreliable and cursors[player].BufferOffset >= UNRELIABLE_CURSOR_BYTE_LIMIT then
		flushPlayerUnreliableCursor(player, cursors[player])
	end

	recordDebug("send", packet, "server->client response", { player = player.Name, thread = threadIndex })
end

local function respondRawToClient(packet: any, player: Player, threadIndex: number, ...)
	if packet.OnServerInvoke == nil then
		if RunService:IsStudio() then
			warn("OnServerInvoke not found for packet:", packet.Name, "discarding event:", ...)
		end

		return
	end

	if player.Parent == nil then
		return
	end

	local values = table.pack(packet.OnServerInvoke(player, ...))
	recordDebug("send", packet, "server->client response", { player = player.Name, thread = threadIndex })
	getRawRemote(packet):FireClient(player, packet.Id, threadIndex + MAX_YIELDED_THREADS, table.unpack(values, 1, values.n))
end

local function onServerEvent(player: Player, receivedBuffer: buffer, instances: { Instance }?, anyValues: { any }?)
	local bytes = (playerBytes[player] or 0) + math.max(buffer.len(receivedBuffer), PLAYER_EVENT_BYTE_FLOOR)

	if bytes > PLAYER_RATE_LIMIT_BYTES then
		if RunService:IsStudio() then
			warn(player.Name, "is exceeding the data/rate limit; some events may be dropped")
		end

		return
	end

	playerBytes[player] = bytes

	Import(Cursor.new(receivedBuffer, instances or {}, anyValues or {}))

	while not Ended() do
		local packet = PacketRegistry.get(ReadU8())

		if packet == nil then
			error("Packet not found while reading client payload", 2)
		end

		if packet.ResponseReads then
			local threadIndex = ReadU8()

			if threadIndex < MAX_YIELDED_THREADS then
				recordDebug("receive", packet, "client->server request", { player = player.Name, thread = threadIndex })
				if exceedsRateLimit(player, packet) then
					readParameters(packet.Reads)
				else
					Task:Defer(respondToClient, packet, player, threadIndex, readParameters(packet.Reads))
				end
			else
				threadIndex -= MAX_YIELDED_THREADS
				recordDebug("receive", packet, "client->server response", { player = player.Name, thread = threadIndex })

				local threadStore = playerThreads[player]
				local responseThread = if threadStore ~= nil then threadStore[threadIndex] else nil

				if responseThread ~= nil then
					task.cancel(responseThread.Timeout)
					task.defer(responseThread.Yielded, readParameters(packet.ResponseReads))
					local activeThreadStore = threadStore :: ThreadStore
					activeThreadStore[threadIndex] = nil
				elseif RunService:IsStudio() then
					warn("Response thread not found for packet:", packet.Name, "discarding response:", readParameters(packet.ResponseReads))
				else
					readParameters(packet.ResponseReads)
				end
			end
		else
			recordDebug("receive", packet, "client->server event", { player = player.Name })
			if exceedsRateLimit(player, packet) then
				readParameters(packet.Reads)
			else
				packet.OnServerEvent:Fire(player, readParameters(packet.Reads))
			end
		end
	end
end

local function onRawServerEvent(player: Player, packetId: number, ...)
	if type(packetId) ~= "number" then
		return
	end

	local packet = PacketRegistry.get(packetId)

	if packet == nil or packet.IsRaw ~= true then
		if RunService:IsStudio() then
			warn("Raw packet not found for id:", packetId, "discarding event:", ...)
		end

		return
	end

	if packet.ResponseReads then
		local arguments = table.pack(...)
		local threadIndex = arguments[1]

		if type(threadIndex) ~= "number" then
			if RunService:IsStudio() then
				warn("Raw packet received invalid thread index:", packet.Name, threadIndex)
			end

			return
		end

		if threadIndex < MAX_YIELDED_THREADS then
			recordDebug("receive", packet, "client->server request", { player = player.Name, thread = threadIndex })
			if not exceedsRateLimit(player, packet) then
				Task:Defer(respondRawToClient, packet, player, threadIndex, table.unpack(arguments, 2, arguments.n))
			end
		else
			threadIndex -= MAX_YIELDED_THREADS
			recordDebug("receive", packet, "client->server response", { player = player.Name, thread = threadIndex })

			local threadStore = playerThreads[player]
			local responseThread = if threadStore ~= nil then threadStore[threadIndex] else nil

			if responseThread ~= nil then
				task.cancel(responseThread.Timeout)
				task.defer(responseThread.Yielded, table.unpack(arguments, 2, arguments.n))
				local activeThreadStore = threadStore :: ThreadStore
				activeThreadStore[threadIndex] = nil
			elseif RunService:IsStudio() then
				warn("Raw response thread not found for packet:", packet.Name, "discarding response:", table.unpack(arguments, 2, arguments.n))
			end
		end
	else
		recordDebug("receive", packet, "client->server event", { player = player.Name })
		if not exceedsRateLimit(player, packet) then
			packet.OnServerEvent:Fire(player, ...)
		end
	end
end

local function flushServer()
	fireCursor(function(...)
		remoteEvent:FireAllClients(...)
	end, cursor)

	fireCursor(function(...)
		unreliableRemoteEvent:FireAllClients(...)
	end, unreliableCursor)

	for player, playerCursor in playerCursors do
		fireCursor(function(...)
			remoteEvent:FireClient(player, ...)
		end, playerCursor)
	end

	for player, playerCursor in playerUnreliableCursors do
		fireCursor(function(...)
			unreliableRemoteEvent:FireClient(player, ...)
		end, playerCursor)
	end

	table.clear(playerCursors)
	table.clear(playerUnreliableCursors)
	table.clear(playerBytes)
end

local function startServer()
	playerCursors = {}
	playerUnreliableCursors = {}
	playerThreads = {}
	playerBytes = {}
	playerRates = {}

	remoteEvent = Instance.new("RemoteEvent")
	remoteEvent.Name = "RemoteEvent"
	remoteEvent.Parent = packageScript

	unreliableRemoteEvent = Instance.new("UnreliableRemoteEvent")
	unreliableRemoteEvent.Name = "UnreliableRemoteEvent"
	unreliableRemoteEvent.Parent = packageScript

	rawRemoteEvent = Instance.new("RemoteEvent")
	rawRemoteEvent.Name = "RawRemoteEvent"
	rawRemoteEvent.Parent = packageScript

	rawUnreliableRemoteEvent = Instance.new("UnreliableRemoteEvent")
	rawUnreliableRemoteEvent.Name = "RawUnreliableRemoteEvent"
	rawUnreliableRemoteEvent.Parent = packageScript

	local flushThread = task.spawn(function()
		while true do
			coroutine.yield()
			flushServer()
		end
	end)

	remoteEvent.OnServerEvent:Connect(function(player: Player, ...)
		local success, errorMessage: string? = pcall(onServerEvent, player, ...)

		if not success and errorMessage ~= nil and RunService:IsStudio() then
			warn(player.Name, errorMessage)
		end
	end)

	rawRemoteEvent.OnServerEvent:Connect(onRawServerEvent)
	unreliableRemoteEvent.OnServerEvent:Connect(function(player: Player, ...)
		local success, errorMessage: string? = pcall(onServerEvent, player, ...)

		if not success and errorMessage ~= nil and RunService:IsStudio() then
			warn(player.Name, errorMessage)
		end
	end)
	rawUnreliableRemoteEvent.OnServerEvent:Connect(onRawServerEvent)

	PlayersService.PlayerRemoving:Connect(function(player)
		playerCursors[player] = nil
		playerUnreliableCursors[player] = nil
		playerThreads[player] = nil
		playerBytes[player] = nil
		playerRates[player] = nil
	end)

	RunService.Heartbeat:Connect(function()
		task.defer(flushThread)
	end)
end

local function respondToServer(packet: any, threadIndex: number, ...)
	if packet.OnClientInvoke == nil then
		warn("OnClientInvoke not found for packet:", packet.Name, "discarding event:", ...)
		return
	end

	local values = { packet.OnClientInvoke(...) }

	local targetCursor = if packet.IsUnreliable then unreliableCursor else cursor
	if packet.IsUnreliable and targetCursor.BufferOffset >= UNRELIABLE_CURSOR_BYTE_LIMIT then
		flushClientUnreliableCursor()
	end

	Import(targetCursor)
	WriteU8(packet.Id)
	WriteU8(threadIndex + MAX_YIELDED_THREADS)
	writeParameters(packet.ResponseWrites, values)

	if packet.IsUnreliable then
		unreliableCursor = Export()
		if unreliableCursor.BufferOffset >= UNRELIABLE_CURSOR_BYTE_LIMIT then
			flushClientUnreliableCursor()
		end
	else
		cursor = Export()
	end

	recordDebug("send", packet, "client->server response", { thread = threadIndex })
end

local function respondRawToServer(packet: any, threadIndex: number, ...)
	if packet.OnClientInvoke == nil then
		warn("OnClientInvoke not found for packet:", packet.Name, "discarding event:", ...)
		return
	end

	local values = table.pack(packet.OnClientInvoke(...))
	recordDebug("send", packet, "client->server response", { thread = threadIndex })
	getRawRemote(packet):FireServer(packet.Id, threadIndex + MAX_YIELDED_THREADS, table.unpack(values, 1, values.n))
end

local function onClientEvent(receivedBuffer: buffer, instances: { Instance }?, anyValues: { any }?)
	Import(Cursor.new(receivedBuffer, instances or {}, anyValues or {}))

	while not Ended() do
		local packet = PacketRegistry.get(ReadU8())

		if packet == nil then
			error("Packet not found while reading server payload", 2)
		end

		if packet.ResponseReads then
			local threadIndex = ReadU8()

			if threadIndex < MAX_YIELDED_THREADS then
				recordDebug("receive", packet, "server->client request", { thread = threadIndex })
				Task:Defer(respondToServer, packet, threadIndex, readParameters(packet.Reads))
			else
				threadIndex -= MAX_YIELDED_THREADS
				recordDebug("receive", packet, "server->client response", { thread = threadIndex })

				local responseThread = threads[threadIndex]

				if responseThread ~= nil then
					task.cancel(responseThread.Timeout)
					task.defer(responseThread.Yielded, readParameters(packet.ResponseReads))
					threads[threadIndex] = nil
				else
					warn("Response thread not found for packet:", packet.Name, "discarding response:", readParameters(packet.ResponseReads))
				end
			end
		else
			recordDebug("receive", packet, "server->client event", nil)
			packet.OnClientEvent:Fire(readParameters(packet.Reads))
		end
	end
end

local function onRawClientEvent(packetId: number, ...)
	if type(packetId) ~= "number" then
		return
	end

	local packet = PacketRegistry.get(packetId)

	if packet == nil or packet.IsRaw ~= true then
		warn("Raw packet not found for id:", packetId, "discarding event:", ...)
		return
	end

	if packet.ResponseReads then
		local arguments = table.pack(...)
		local threadIndex = arguments[1]

		if type(threadIndex) ~= "number" then
			warn("Raw packet received invalid thread index:", packet.Name, threadIndex)
			return
		end

		if threadIndex < MAX_YIELDED_THREADS then
			recordDebug("receive", packet, "server->client request", { thread = threadIndex })
			Task:Defer(respondRawToServer, packet, threadIndex, table.unpack(arguments, 2, arguments.n))
		else
			threadIndex -= MAX_YIELDED_THREADS
			recordDebug("receive", packet, "server->client response", { thread = threadIndex })

			local responseThread = threads[threadIndex]

			if responseThread ~= nil then
				task.cancel(responseThread.Timeout)
				task.defer(responseThread.Yielded, table.unpack(arguments, 2, arguments.n))
				threads[threadIndex] = nil
			else
				warn("Raw response thread not found for packet:", packet.Name, "discarding response:", table.unpack(arguments, 2, arguments.n))
			end
		end
	else
		recordDebug("receive", packet, "server->client event", nil)
		packet.OnClientEvent:Fire(...)
	end
end

local function refreshPacketId(name: string, expectsRaw: boolean, expectsUnreliable: boolean, attributesRemote: Instance)
	local packet = PacketRegistry.get(name)

	if packet == nil or packet.IsRaw ~= expectsRaw or packet.IsUnreliable ~= expectsUnreliable then
		return
	end

	local packetId = attributesRemote:GetAttribute(name)
	PacketRegistry.replacePacketId(packet, if type(packetId) == "number" then packetId else nil)
end

local function flushClient()
	fireCursor(function(...)
		remoteEvent:FireServer(...)
	end, cursor)

	fireCursor(function(...)
		unreliableRemoteEvent:FireServer(...)
	end, unreliableCursor)
end

local function startClient()
	threads = { Index = 0 }
	remoteEvent = packageScript:WaitForChild("RemoteEvent") :: RemoteEvent
	unreliableRemoteEvent = packageScript:WaitForChild("UnreliableRemoteEvent")
	rawRemoteEvent = packageScript:WaitForChild("RawRemoteEvent") :: RemoteEvent
	rawUnreliableRemoteEvent = packageScript:WaitForChild("RawUnreliableRemoteEvent")

	local totalTime = 0
	local flushThread = task.spawn(function()
		while true do
			coroutine.yield()
			flushClient()
		end
	end)

	remoteEvent.OnClientEvent:Connect(onClientEvent)
	unreliableRemoteEvent.OnClientEvent:Connect(onClientEvent)
	rawRemoteEvent.OnClientEvent:Connect(onRawClientEvent)
	rawUnreliableRemoteEvent.OnClientEvent:Connect(onRawClientEvent)

	remoteEvent.AttributeChanged:Connect(function(name)
		refreshPacketId(name, false, false, remoteEvent)
	end)

	unreliableRemoteEvent.AttributeChanged:Connect(function(name)
		refreshPacketId(name, false, true, unreliableRemoteEvent)
	end)

	rawRemoteEvent.AttributeChanged:Connect(function(name)
		refreshPacketId(name, true, false, rawRemoteEvent)
	end)

	rawUnreliableRemoteEvent.AttributeChanged:Connect(function(name)
		refreshPacketId(name, true, true, rawUnreliableRemoteEvent)
	end)

	RunService.Heartbeat:Connect(function(deltaTime)
		totalTime += deltaTime

		if totalTime > CLIENT_FLUSH_INTERVAL then
			totalTime %= CLIENT_FLUSH_INTERVAL
			task.defer(flushThread)
		end
	end)
end

function Runtime.start()
	if started then
		return
	end

	started = true

	if isServer then
		startServer()
	else
		startClient()
	end
end

return table.freeze(Runtime)
