--!strict
--!native

local playersService = game:GetService("Players")
local runService = game:GetService("RunService")

local cursorModule = require(script.Parent.Cursor)
local packetRegistry = require(script.Parent.PacketRegistry)
local parameterBuilder = require(script.Parent.ParameterBuilder)
local taskRunner = require(script.Parent.Task)
local types = require(script.Parent.Types)

type ResponseThread = {
	yielded: thread,
	timeout: thread,
}

type ThreadStore = {
	[number]: ResponseThread,
	index: number,
}

type RateCounter = {
	startedAt: number,
	count: number,
	warnedAt: number,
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

local maxYieldedThreads = 128
local clientFlushInterval = 1 / 60
local unreliableCursorByteLimit = 700
local playerRateLimitBytes = 8_000
local playerEventByteFloor = 800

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

local runtime = {} :: any
runtime.debug = debugState

local packageScript = script.Parent
local isServer = runService:IsServer()
local started = false

local remoteEvent: RemoteEvent
local unreliableRemoteEvent: any
local rawRemoteEvent: RemoteEvent
local rawUnreliableRemoteEvent: any
local cursor = cursorModule.new()
local unreliableCursor = cursorModule.new()

local threads: ThreadStore
local playerCursors: { [Player]: types.Cursor }
local playerUnreliableCursors: { [Player]: types.Cursor }
local playerThreads: { [Player]: ThreadStore }
local playerBytes: { [Player]: number }
local playerRates: { [Player]: { [string]: RateCounter } }

local importCursor = types.importCursor
local exportCursor = types.exportCursor
local ended = types.ended
local readU8 = types.reads.NumberU8
local writeU8 = types.writes.NumberU8
local readParameters = parameterBuilder.readParameters
local writeParameters = parameterBuilder.writeParameters

local function debugEnabled(packet: any): boolean
	return debugState.global or packet.debug == true
end

local function recordDebug(kind: "send" | "receive", packet: any, direction: string, details: any?)
	local entry = {
		packet = packet.name,
		id = packet.id,
		raw = packet.isRaw,
		unreliable = packet.isUnreliable,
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
		print("[PacketPlus]", kind, direction, packet.name, "id:", packet.id, "raw:", packet.isRaw, "unreliable:", packet.isUnreliable)
	end
end

function runtime.isServer(): boolean
	return isServer
end

function runtime.getAttributesRemote(isRaw: boolean, isUnreliable: boolean): Instance
	if isRaw then
		return if isUnreliable then rawUnreliableRemoteEvent else rawRemoteEvent
	end

	return if isUnreliable then unreliableRemoteEvent else remoteEvent
end

local function reserveThread(store: ThreadStore, timeoutSeconds: number, timeoutValue: any): number
	local responseThread: ResponseThread?

	for _ = 1, maxYieldedThreads do
		responseThread = store[store.index]

		if responseThread == nil then
			break
		end

		store.index = (store.index + 1) % maxYieldedThreads
	end

	if responseThread ~= nil then
		error("Cannot have more than 128 yielded threads", 2)
	end

	local threadIndex = store.index
	store[threadIndex] = {
		yielded = coroutine.running(),
		timeout = taskRunner:delay(timeoutSeconds, runtime.timeoutThread, store, threadIndex, timeoutValue),
	}
	store.index = (store.index + 1) % maxYieldedThreads

	return threadIndex
end

local function getPlayerThreadStore(player: Player): ThreadStore
	local store = playerThreads[player]

	if store == nil then
		store = { index = 0 }
		playerThreads[player] = store
	end

	return store
end

local function clearCursor(flushedCursor: types.Cursor)
	if flushedCursor.instancesOffset > 0 then
		flushedCursor.instancesOffset = 0
		table.clear(flushedCursor.instances)
	end

	if flushedCursor.anyValuesOffset > 0 then
		flushedCursor.anyValuesOffset = 0
		table.clear(flushedCursor.anyValues)
	end

	flushedCursor.bufferOffset = 0
end

local function fireCursor(send: (buffer, { Instance }?, { any }?) -> (), flushedCursor: types.Cursor)
	if flushedCursor.bufferOffset <= 0 then
		return
	end

	local truncatedBuffer = buffer.create(flushedCursor.bufferOffset)
	buffer.copy(truncatedBuffer, 0, flushedCursor.buffer, 0, flushedCursor.bufferOffset)

	if flushedCursor.instancesOffset == 0 then
		if flushedCursor.anyValuesOffset == 0 then
			send(truncatedBuffer)
		else
			send(truncatedBuffer, nil, flushedCursor.anyValues)
		end
	else
		if flushedCursor.anyValuesOffset == 0 then
			send(truncatedBuffer, flushedCursor.instances)
		else
			send(truncatedBuffer, flushedCursor.instances, flushedCursor.anyValues)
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

local function flushPlayerUnreliableCursor(player: Player, flushedCursor: types.Cursor)
	fireCursor(function(...)
		unreliableRemoteEvent:FireClient(player, ...)
	end, flushedCursor)
end

local function getRawRemote(packet: any): any
	return if packet.isUnreliable then rawUnreliableRemoteEvent else rawRemoteEvent
end

local function exceedsRateLimit(player: Player, packet: any): boolean
	local rateLimit = packet.rateLimit

	if rateLimit == nil then
		return false
	end

	local rates = playerRates[player]

	if rates == nil then
		rates = {}
		playerRates[player] = rates
	end

	local now = os.clock()
	local counter = rates[packet.name]

	if counter == nil or now - counter.startedAt >= 1 then
		counter = {
			startedAt = now,
			count = 0,
			warnedAt = 0,
		}
		rates[packet.name] = counter
	end

	counter.count += 1

	if counter.count <= rateLimit then
		return false
	end

	debugState.lastRateLimit = {
		packet = packet.name,
		player = player.Name,
		limit = rateLimit,
		count = counter.count,
		at = now,
	}
	debugState.counters.rateLimited += 1

	if runService:IsStudio() and now - counter.warnedAt >= 1 then
		counter.warnedAt = now
		warn(player.Name, "exceeded rate limit for packet:", packet.name)
	end

	return true
end

function runtime.timeoutThread(store: ThreadStore, threadIndex: number, value: any)
	local responseThread = store[threadIndex]

	if responseThread == nil then
		return
	end

	task.defer(responseThread.yielded, value)
	store[threadIndex] = nil
end

function runtime.fire(packet: any, ...): ...any
	if packet.isRaw then
		if isServer then
			error("You must use fireClient(player)", 2)
		end

		if packet.responseReads then
			local threadIndex = reserveThread(threads, packet.responseTimeout, packet.responseTimeoutValue)
			recordDebug("send", packet, "client->server request", { thread = threadIndex })
			getRawRemote(packet):FireServer(packet.id, threadIndex, ...)
			return coroutine.yield()
		end

		recordDebug("send", packet, "client->server event", nil)
		getRawRemote(packet):FireServer(packet.id, ...)
		return
	end

	if packet.responseReads then
		if isServer then
			error("You must use fireClient(player)", 2)
		end

		local threadIndex = reserveThread(threads, packet.responseTimeout, packet.responseTimeoutValue)

		local targetCursor = if packet.isUnreliable then unreliableCursor else cursor
		if packet.isUnreliable and targetCursor.bufferOffset >= unreliableCursorByteLimit then
			flushClientUnreliableCursor()
		end

		importCursor(targetCursor)
		writeU8(packet.id)
		writeU8(threadIndex)
		writeParameters(packet.writes, { ... })

		if packet.isUnreliable then
			unreliableCursor = exportCursor()
			if unreliableCursor.bufferOffset >= unreliableCursorByteLimit then
				flushClientUnreliableCursor()
			end
		else
			cursor = exportCursor()
		end

		recordDebug("send", packet, "client->server request", { thread = threadIndex })
		return coroutine.yield()
	end

	local targetCursor = if packet.isUnreliable then unreliableCursor else cursor
	if packet.isUnreliable and targetCursor.bufferOffset >= unreliableCursorByteLimit then
		flushSharedUnreliableCursor()
	end

	importCursor(targetCursor)
	writeU8(packet.id)
	writeParameters(packet.writes, { ... })

	if packet.isUnreliable then
		unreliableCursor = exportCursor()
		if unreliableCursor.bufferOffset >= unreliableCursorByteLimit then
			flushSharedUnreliableCursor()
		end
	else
		cursor = exportCursor()
	end

	recordDebug("send", packet, if isServer then "server->clients event" else "client->server event", nil)
end

function runtime.fireClient(packet: any, player: Player, ...): ...any
	if player.Parent == nil then
		return
	end

	if packet.isRaw then
		if packet.responseReads then
			local threadStore = getPlayerThreadStore(player)
			local threadIndex = reserveThread(threadStore, packet.responseTimeout, packet.responseTimeoutValue)

			recordDebug("send", packet, "server->client request", { player = player.Name, thread = threadIndex })
			getRawRemote(packet):FireClient(player, packet.id, threadIndex, ...)
			return coroutine.yield()
		end

		recordDebug("send", packet, "server->client event", { player = player.Name })
		getRawRemote(packet):FireClient(player, packet.id, ...)
		return
	end

	local cursors = if packet.isUnreliable then playerUnreliableCursors else playerCursors

	if packet.responseReads then
		local threadStore = getPlayerThreadStore(player)
		local threadIndex = reserveThread(threadStore, packet.responseTimeout, packet.responseTimeoutValue)
		local targetCursor = cursors[player] or cursorModule.new()

		if packet.isUnreliable and targetCursor.bufferOffset >= unreliableCursorByteLimit then
			flushPlayerUnreliableCursor(player, targetCursor)
		end

		importCursor(targetCursor)
		writeU8(packet.id)
		writeU8(threadIndex)
		writeParameters(packet.writes, { ... })
		cursors[player] = exportCursor()

		if packet.isUnreliable and cursors[player].bufferOffset >= unreliableCursorByteLimit then
			flushPlayerUnreliableCursor(player, cursors[player])
		end

		recordDebug("send", packet, "server->client request", { player = player.Name, thread = threadIndex })
		return coroutine.yield()
	end

	local targetCursor = cursors[player] or cursorModule.new()

	if packet.isUnreliable and targetCursor.bufferOffset >= unreliableCursorByteLimit then
		flushPlayerUnreliableCursor(player, targetCursor)
	end

	importCursor(targetCursor)
	writeU8(packet.id)
	writeParameters(packet.writes, { ... })
	cursors[player] = exportCursor()

	if packet.isUnreliable and cursors[player].bufferOffset >= unreliableCursorByteLimit then
		flushPlayerUnreliableCursor(player, cursors[player])
	end

	recordDebug("send", packet, "server->client event", { player = player.Name })
end

local function respondToClient(packet: any, player: Player, threadIndex: number, ...)
	if packet.onServerInvoke == nil then
		if runService:IsStudio() then
			warn("onServerInvoke not found for packet:", packet.name, "discarding event:", ...)
		end

		return
	end

	local values = { packet.onServerInvoke(player, ...) }

	if player.Parent == nil then
		return
	end

	local cursors = if packet.isUnreliable then playerUnreliableCursors else playerCursors
	local targetCursor = cursors[player] or cursorModule.new()

	if packet.isUnreliable and targetCursor.bufferOffset >= unreliableCursorByteLimit then
		flushPlayerUnreliableCursor(player, targetCursor)
	end

	importCursor(targetCursor)
	writeU8(packet.id)
	writeU8(threadIndex + maxYieldedThreads)
	writeParameters(packet.responseWrites, values)
	cursors[player] = exportCursor()

	if packet.isUnreliable and cursors[player].bufferOffset >= unreliableCursorByteLimit then
		flushPlayerUnreliableCursor(player, cursors[player])
	end

	recordDebug("send", packet, "server->client response", { player = player.Name, thread = threadIndex })
end

local function respondRawToClient(packet: any, player: Player, threadIndex: number, ...)
	if packet.onServerInvoke == nil then
		if runService:IsStudio() then
			warn("onServerInvoke not found for packet:", packet.name, "discarding event:", ...)
		end

		return
	end

	if player.Parent == nil then
		return
	end

	local values = table.pack(packet.onServerInvoke(player, ...))
	recordDebug("send", packet, "server->client response", { player = player.Name, thread = threadIndex })
	getRawRemote(packet):FireClient(player, packet.id, threadIndex + maxYieldedThreads, table.unpack(values, 1, values.n))
end

local function onServerEvent(player: Player, receivedBuffer: buffer, instances: { Instance }?, anyValues: { any }?)
	local bytes = (playerBytes[player] or 0) + math.max(buffer.len(receivedBuffer), playerEventByteFloor)

	if bytes > playerRateLimitBytes then
		if runService:IsStudio() then
			warn(player.Name, "is exceeding the data/rate limit; some events may be dropped")
		end

		return
	end

	playerBytes[player] = bytes

	importCursor(cursorModule.new(receivedBuffer, instances or {}, anyValues or {}))

	while not ended() do
		local packet = packetRegistry.get(readU8())

		if packet == nil then
			error("Packet not found while reading client payload", 2)
		end

		if packet.responseReads then
			local threadIndex = readU8()

			if threadIndex < maxYieldedThreads then
				recordDebug("receive", packet, "client->server request", { player = player.Name, thread = threadIndex })
				if exceedsRateLimit(player, packet) then
					readParameters(packet.reads)
				else
					taskRunner:defer(respondToClient, packet, player, threadIndex, readParameters(packet.reads))
				end
			else
				threadIndex -= maxYieldedThreads
				recordDebug("receive", packet, "client->server response", { player = player.Name, thread = threadIndex })

				local threadStore = playerThreads[player]
				local responseThread = if threadStore ~= nil then threadStore[threadIndex] else nil

				if responseThread ~= nil then
					task.cancel(responseThread.timeout)
					task.defer(responseThread.yielded, readParameters(packet.responseReads))
					local activeThreadStore = threadStore :: ThreadStore
					activeThreadStore[threadIndex] = nil
				elseif runService:IsStudio() then
					warn("Response thread not found for packet:", packet.name, "discarding response:", readParameters(packet.responseReads))
				else
					readParameters(packet.responseReads)
				end
			end
		else
			recordDebug("receive", packet, "client->server event", { player = player.Name })
			if exceedsRateLimit(player, packet) then
				readParameters(packet.reads)
			else
				packet.onServerEvent:fire(player, readParameters(packet.reads))
			end
		end
	end
end

local function onRawServerEvent(player: Player, packetId: number, ...)
	if type(packetId) ~= "number" then
		return
	end

	local packet = packetRegistry.get(packetId)

	if packet == nil or packet.isRaw ~= true then
		if runService:IsStudio() then
			warn("Raw packet not found for id:", packetId, "discarding event:", ...)
		end

		return
	end

	if packet.responseReads then
		local arguments = table.pack(...)
		local threadIndex = arguments[1]

		if type(threadIndex) ~= "number" then
			if runService:IsStudio() then
				warn("Raw packet received invalid thread index:", packet.name, threadIndex)
			end

			return
		end

		if threadIndex < maxYieldedThreads then
			recordDebug("receive", packet, "client->server request", { player = player.Name, thread = threadIndex })
			if not exceedsRateLimit(player, packet) then
				taskRunner:defer(respondRawToClient, packet, player, threadIndex, table.unpack(arguments, 2, arguments.n))
			end
		else
			threadIndex -= maxYieldedThreads
			recordDebug("receive", packet, "client->server response", { player = player.Name, thread = threadIndex })

			local threadStore = playerThreads[player]
			local responseThread = if threadStore ~= nil then threadStore[threadIndex] else nil

			if responseThread ~= nil then
				task.cancel(responseThread.timeout)
				task.defer(responseThread.yielded, table.unpack(arguments, 2, arguments.n))
				local activeThreadStore = threadStore :: ThreadStore
				activeThreadStore[threadIndex] = nil
			elseif runService:IsStudio() then
				warn("Raw response thread not found for packet:", packet.name, "discarding response:", table.unpack(arguments, 2, arguments.n))
			end
		end
	else
		recordDebug("receive", packet, "client->server event", { player = player.Name })
		if not exceedsRateLimit(player, packet) then
			packet.onServerEvent:fire(player, ...)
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

		if not success and errorMessage ~= nil and runService:IsStudio() then
			warn(player.Name, errorMessage)
		end
	end)

	rawRemoteEvent.OnServerEvent:Connect(onRawServerEvent)
	unreliableRemoteEvent.OnServerEvent:Connect(function(player: Player, ...)
		local success, errorMessage: string? = pcall(onServerEvent, player, ...)

		if not success and errorMessage ~= nil and runService:IsStudio() then
			warn(player.Name, errorMessage)
		end
	end)
	rawUnreliableRemoteEvent.OnServerEvent:Connect(onRawServerEvent)

	playersService.PlayerRemoving:Connect(function(player)
		playerCursors[player] = nil
		playerUnreliableCursors[player] = nil
		playerThreads[player] = nil
		playerBytes[player] = nil
		playerRates[player] = nil
	end)

	runService.Heartbeat:Connect(function()
		task.defer(flushThread)
	end)
end

local function respondToServer(packet: any, threadIndex: number, ...)
	if packet.onClientInvoke == nil then
		warn("onClientInvoke not found for packet:", packet.name, "discarding event:", ...)
		return
	end

	local values = { packet.onClientInvoke(...) }

	local targetCursor = if packet.isUnreliable then unreliableCursor else cursor
	if packet.isUnreliable and targetCursor.bufferOffset >= unreliableCursorByteLimit then
		flushClientUnreliableCursor()
	end

	importCursor(targetCursor)
	writeU8(packet.id)
	writeU8(threadIndex + maxYieldedThreads)
	writeParameters(packet.responseWrites, values)

	if packet.isUnreliable then
		unreliableCursor = exportCursor()
		if unreliableCursor.bufferOffset >= unreliableCursorByteLimit then
			flushClientUnreliableCursor()
		end
	else
		cursor = exportCursor()
	end

	recordDebug("send", packet, "client->server response", { thread = threadIndex })
end

local function respondRawToServer(packet: any, threadIndex: number, ...)
	if packet.onClientInvoke == nil then
		warn("onClientInvoke not found for packet:", packet.name, "discarding event:", ...)
		return
	end

	local values = table.pack(packet.onClientInvoke(...))
	recordDebug("send", packet, "client->server response", { thread = threadIndex })
	getRawRemote(packet):FireServer(packet.id, threadIndex + maxYieldedThreads, table.unpack(values, 1, values.n))
end

local function onClientEvent(receivedBuffer: buffer, instances: { Instance }?, anyValues: { any }?)
	importCursor(cursorModule.new(receivedBuffer, instances or {}, anyValues or {}))

	while not ended() do
		local packet = packetRegistry.get(readU8())

		if packet == nil then
			error("Packet not found while reading server payload", 2)
		end

		if packet.responseReads then
			local threadIndex = readU8()

			if threadIndex < maxYieldedThreads then
				recordDebug("receive", packet, "server->client request", { thread = threadIndex })
				taskRunner:defer(respondToServer, packet, threadIndex, readParameters(packet.reads))
			else
				threadIndex -= maxYieldedThreads
				recordDebug("receive", packet, "server->client response", { thread = threadIndex })

				local responseThread = threads[threadIndex]

				if responseThread ~= nil then
					task.cancel(responseThread.timeout)
					task.defer(responseThread.yielded, readParameters(packet.responseReads))
					threads[threadIndex] = nil
				else
					warn("Response thread not found for packet:", packet.name, "discarding response:", readParameters(packet.responseReads))
				end
			end
		else
			recordDebug("receive", packet, "server->client event", nil)
			packet.onClientEvent:fire(readParameters(packet.reads))
		end
	end
end

local function onRawClientEvent(packetId: number, ...)
	if type(packetId) ~= "number" then
		return
	end

	local packet = packetRegistry.get(packetId)

	if packet == nil or packet.isRaw ~= true then
		warn("Raw packet not found for id:", packetId, "discarding event:", ...)
		return
	end

	if packet.responseReads then
		local arguments = table.pack(...)
		local threadIndex = arguments[1]

		if type(threadIndex) ~= "number" then
			warn("Raw packet received invalid thread index:", packet.name, threadIndex)
			return
		end

		if threadIndex < maxYieldedThreads then
			recordDebug("receive", packet, "server->client request", { thread = threadIndex })
			taskRunner:defer(respondRawToServer, packet, threadIndex, table.unpack(arguments, 2, arguments.n))
		else
			threadIndex -= maxYieldedThreads
			recordDebug("receive", packet, "server->client response", { thread = threadIndex })

			local responseThread = threads[threadIndex]

			if responseThread ~= nil then
				task.cancel(responseThread.timeout)
				task.defer(responseThread.yielded, table.unpack(arguments, 2, arguments.n))
				threads[threadIndex] = nil
			else
				warn("Raw response thread not found for packet:", packet.name, "discarding response:", table.unpack(arguments, 2, arguments.n))
			end
		end
	else
		recordDebug("receive", packet, "server->client event", nil)
		packet.onClientEvent:fire(...)
	end
end

local function refreshPacketId(name: string, expectsRaw: boolean, expectsUnreliable: boolean, attributesRemote: Instance)
	local packet = packetRegistry.get(name)

	if packet == nil or packet.isRaw ~= expectsRaw or packet.isUnreliable ~= expectsUnreliable then
		return
	end

	local packetId = attributesRemote:GetAttribute(name)
	packetRegistry.replacePacketId(packet, if type(packetId) == "number" then packetId else nil)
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
	threads = { index = 0 }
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

	runService.Heartbeat:Connect(function(deltaTime)
		totalTime += deltaTime

		if totalTime > clientFlushInterval then
			totalTime %= clientFlushInterval
			task.defer(flushThread)
		end
	end)
end

function runtime.start()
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

return table.freeze(runtime)
