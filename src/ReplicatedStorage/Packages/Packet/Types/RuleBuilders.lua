--!strict
--!native

local ruleBuilders = {}

function ruleBuilders.fixed(name: string, descriptor: any, bytes: number, readMethod: string, writeMethod: string)
	return function(registry)
		local context = registry.context
		local readRaw = context[readMethod]
		local writeRaw = context[writeMethod]

		local function readValue()
			return readRaw()
		end

		local function writeValue(value: any)
			context.allocate(bytes)
			writeRaw(value)
		end

		registry.registerType(name, descriptor, readValue, writeValue)
	end
end

function ruleBuilders.staticList(name: string, descriptor: any, values: { any })
	return function(registry)
		local context = registry.context
		local indices = {}

		for index, value in values do
			indices[value] = index
		end

		local function readValue()
			return values[context.readU8()]
		end

		local function writeValue(value: any)
			context.allocate(1)
			context.writeU8(indices[value] or 0)
		end

		registry.registerType(name, descriptor, readValue, writeValue)
	end
end

return table.freeze(ruleBuilders)
