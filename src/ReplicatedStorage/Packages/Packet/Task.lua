--!strict

export type Task = {
	type: "Task",
	spawn: (self: Task, func: (...any) -> (), ...any) -> thread,
	defer: (self: Task, func: (...any) -> (), ...any) -> thread,
	delay: (self: Task, duration: number, func: (...any) -> (), ...any) -> thread,
}

local taskRunner = {} :: Task
local threads = {} :: { thread }

local function call(func: (...any) -> (), ...)
	func(...)
	table.insert(threads, coroutine.running())
end

local function threadLoop()
	while true do
		call(coroutine.yield())
	end
end

taskRunner.type = "Task"

function taskRunner:spawn(func, ...)
	return task.spawn(table.remove(threads) or task.spawn(threadLoop), func, ...)
end

function taskRunner:defer(func, ...)
	return task.defer(table.remove(threads) or task.spawn(threadLoop), func, ...)
end

function taskRunner:delay(duration, func, ...)
	return task.delay(duration, table.remove(threads) or task.spawn(threadLoop), func, ...)
end

return taskRunner
