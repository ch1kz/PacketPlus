# PacketPlus

PacketPlus — это сетевая библиотека для Roblox, основанная на идее Packet:
https://devforum.roblox.com/t/packet-networking-library/3573907

## Что это

PacketPlus заменяет прямую работу с `RemoteEvent` и `UnreliableRemoteEvent`
на именованные пакеты с заранее описанной схемой аргументов.

```lua
local packet = require(game.ReplicatedStorage.Packages.Packet)

local damage = packet({
	name = "Combat.damage",
	arguments = { packet.NumberU16, packet.NumberU16 },
})
```

Такой пакет можно отправлять с клиента:

```lua
damage:fire(targetId, amount)
```

И принимать на сервере:

```lua
damage.onServerEvent:connect(function(player, targetId, amount)
	print(player.Name, targetId, amount)
end)
```

PacketPlus сам назначает числовые идентификаторы, передает их клиенту через
атрибуты, упаковывает сообщения в буфер, сериализует значения, читает их на
другой стороне и вызывает нужный обработчик.

## Отличия от оригинала

Оригинальный Packet был компактным модулем с одним `RemoteEvent`, конструктором
вида `Packet("Name", Type1, Type2)` и общей таблицей типов.

PacketPlus отличается так:

- конструктор теперь принимает таблицу конфигурации;
- есть обычный, ненадежный, сырой и сырой ненадежный каналы;
- типы вынесены в отдельные правила в `Types/Rules`;
- добавлены `packet.array`, `packet.map`, `packet.struct`, `packet.optional`, `packet.oneOf`,
  `packet.enum`;
- добавлен сырой режим без сериализации PacketPlus;
- добавлен `UnreliableRemoteEvent` для устаревающих данных;
- добавлены ответы через поле `response`;
- добавлен лимит входящих вызовов через `rateLimit`;
- добавлено отладочное состояние `packet.debug`;
- `Any` умеет компактно кодировать часть значений и иметь запасной путь;
- код разделен на `PacketFactory`, `Runtime`, `PacketRegistry`,
  `ParameterBuilder`, `BufferContext` и правила типов.

## Установка

Проект разложен под Rojo. После синхронизации модуль должен быть доступен и
серверу, и клиенту:

```lua
local packet = require(game.ReplicatedStorage.Packages.Packet)
```

Лучше держать объявления пакетов в общем модуле в `ReplicatedStorage`, чтобы
клиент и сервер создавали одинаковые пакеты.

## Быстрый старт

Общий модуль `packets`:

```lua
local replicatedStorage = game:GetService("ReplicatedStorage")
local packet = require(replicatedStorage.Packages.Packet)

return {
	hit = packet({
		name = "Combat.Hit",
		rateLimit = 30,
		arguments = { packet.NumberU16, packet.NumberU16 },
	}),

	look = packet({
		name = "Player.look",
		unreliable = true,
		arguments = { packet.Vector3F32 },
	}),
}
```

Сервер:

```lua
local packets = require(game.ReplicatedStorage.packets)

packets.hit.onServerEvent:connect(function(player, targetId, damage)
	print("hit", player, targetId, damage)
end)
```

Клиент:

```lua
local packets = require(game.ReplicatedStorage.packets)

packets.hit:fire(42, 15)
packets.look:fire(workspace.CurrentCamera.CFrame.LookVector)
```

## Конфигурация пакета

Минимальная форма:

```lua
local ready = packet({ name = "Player.ready" })
```

С несколькими аргументами:

```lua
local move = packet({
	name = "Player.move",
	arguments = { packet.Vector3F32, packet.NumberU16 },
})
```

С одним аргументом:

```lua
local rename = packet({
	name = "Profile.rename",
	arguments = packet.String,
})
```

Поля конфигурации:

| Поле | Назначение |
| --- | --- |
| `name` | строковое имя пакета |
| `arguments` | один тип аргумента или список типов аргументов |
| `raw` | включает сырой режим |
| `unreliable` | включает ненадежный канал |
| `rateLimit` | лимит входящих вызовов в секунду |
| `debug` | отладочный вывод для пакета |
| `response` | типы возвращаемых значений |

`arguments` можно не указывать для пакета без сериализованных аргументов. Для одного
простого значения пишите сам дескриптор, для нескольких — массив дескрипторов.
Структуру можно передать напрямую: `arguments = packet.struct({ health = packet.NumberU8 })`.
Сырой пакет не принимает `arguments`, потому что его аргументы не сериализуются PacketPlus.

Если пакет с тем же именем уже создан, повторный вызов вернет тот же объект.
Если режимы не совпадают, будет ошибка: это защита от рассинхронизации клиента
и сервера.

## Отправка

Клиент отправляет на сервер:

```lua
packetObject:fire(...)
```

Сервер отправляет конкретному игроку:

```lua
packetObject:fireClient(player, ...)
```

На сервере слушайте:

```lua
packetObject.onServerEvent:connect(function(player, ...)
end)
```

На клиенте слушайте:

```lua
packetObject.onClientEvent:connect(function(...)
end)
```

Сервер всегда получает `player` первым аргументом. Клиент получает только
полезные аргументы пакета.

## Ответы

Ответ описывается через `response`:

```lua
local getCoins = packet({
	name = "Profile.getCoins",
	response = { packet.NumberU32 },
})
```

Сервер:

```lua
getCoins.onServerInvoke = function(player)
	return 1250
end
```

Клиент:

```lua
local coins = getCoins:fire()
```

Запрос с сервера на клиент работает так же, только обработчик называется
`onClientInvoke`, а вызов идет через `fireClient`.

```lua
local askLoaded = packet({
	name = "Client.askLoaded",
	response = { packet.Boolean8 },
})

askLoaded.onClientInvoke = function()
	return true
end

local loaded = askLoaded:fireClient(player)
```

По умолчанию ожидание ответа длится 10 секунд. Можно настроить:

```lua
getCoins.responseTimeout = 3
getCoins.responseTimeoutValue = nil
```

Одновременно может ожидать не больше 128 потоков на одно направление.

## Сырой режим

Сырой режим включается полем `raw`:

```lua
local rawTelemetry = packet({
	name = "Debug.rawTelemetry",
	raw = true,
})
```

Сырой пакет не использует кодек PacketPlus. Аргументы идут через отдельный
`RawRemoteEvent` или `RawUnreliableRemoteEvent`, почти как в обычном Roblox
ремоуте.

PacketPlus при этом сохраняет имя пакета, идентификатор, маршрутизацию,
сигналы, ответы без описания параметров, лимиты и отладку.

Сырой режим полезен для переноса старого кода, отладки, совместимости с
произвольными значениями Roblox и случаев, где экономия трафика не важна.

Ограничения сырого режима:

- нельзя задавать `arguments`;
- нельзя задавать сериализованные параметры ответа;
- `serialize()` и `deserialize()` не поддерживаются;
- экономии размера полезной нагрузки сам по себе он не дает.

Сырой и ненадежный режимы можно совместить: `raw = true` вместе с
`unreliable = true` отправит пакет через `RawUnreliableRemoteEvent`.

## Ненадежный режим

Ненадежный режим включается полем `unreliable`:

```lua
local look = packet({
	name = "Player.look",
	unreliable = true,
	arguments = { packet.Vector3F32 },
})
```

Он использует `UnreliableRemoteEvent`. Подходит для данных, которые быстро
устаревают: взгляд, временное положение, прицел, визуальные эффекты,
потоковые состояния. Не используйте его для покупок, сохранений, наград,
инвентаря и критичных игровых действий.

## Ограничение частоты

`rateLimit = 5` ограничивает входящие вызовы от игрока
пятью событиями в секунду. При превышении сервер отбрасывает событие, а в
Studio выводит предупреждение не чаще одного раза в секунду. Внутри также
есть общий защитный лимит по входящим байтам игрока за кадр.

## Отладка

Глобальная отладка включается через `packet.globalDebug = true`, отладка
конкретного пакета — через `debug = true` в конфигурации. В `packet.debug`
хранятся `lastSend`, `lastReceive`, `lastRequest`, `lastRateLimit` и счетчики
`sent`, `received`, `rateLimited`.

## Основные типы

Целые со знаком: `NumberS8`, `NumberS16`, `NumberS24`, `NumberS32`.
Целые без знака: `NumberU8`, `NumberU16`, `NumberU24`, `NumberU32`.
Размеры идут от 1 до 4 байт, поэтому выбирайте самый маленький тип, который
покрывает реальный диапазон значения.

Дробные числа: `NumberF16`, `NumberF24`, `NumberF32`, `NumberF64`.

Строки и буферы: `String`, `StringLong`, `Buffer`, `BufferLong`,
`Characters`.

Логические и битовые типы: `Boolean8`, `Boolean1`, `BooleanNumber`,
`NumberU4`.

Векторы и геометрия: `Vector2S16`, `Vector2F24`, `Vector2F32`,
`Vector3S16`, `Vector3F24`, `Vector3F32`, `CFrameF24U8`, `CFrameF32U8`,
`CFrameF32U16`, `Region3`, `Rect`, `UDim`, `UDim2`.

Цвета и последовательности: `Color3`, `BrickColor`, `NumberRange`,
`NumberSequence`, `ColorSequence`.

Объекты Roblox: `Instance`, `EnumItem`, `packet.enum(enumType)`.

Гибкий тип: `Any`.

## Операторы типов

`packet.array(type)` описывает массив, длина хранится как `NumberU16`.

`packet.map(keyType, valueType)` описывает словарь, количество пар хранится
как `NumberU16`; порядок обхода словаря не должен иметь значения.

`packet.struct(fields)` описывает таблицу с фиксированными именованными полями.
Ключи структуры сортируются, поэтому порядок записи стабилен.

`packet.optional(type)` описывает значение или `nil`; перед значением пишется
один байт: `0` — значения нет, `1` — значение есть.

`packet.oneOf(typeA, typeB, ...)` описывает один из вариантов; перед значением
пишется индекс варианта, поддерживается до 255 вариантов.

`packet.enum(enumType)` принимает только конкретное перечисление и хранит его
значение как `NumberU16`.

## Таблицы и структуры

Таблица с одним типом считается массивом: `arguments = { { packet.NumberU16 } }`.
Для ясности лучше писать `packet.array(packet.NumberU16)`.

Таблица с именованными полями считается структурой, например
`packet.struct({ health = packet.NumberU8, armor = packet.NumberU8 })`.
Неявная форма `{ health = packet.NumberU8, armor = packet.NumberU8 }` тоже
поддерживается, но `packet.struct` лучше показывает намерение.

## Ручная сериализация

```lua
local bytes, instances = myPacket:serialize(10, "hello")
local numberValue, text = myPacket:deserialize(bytes, instances)
```

Это удобно для тестов, измерения размера и бенчмарков. Не работает для сырых
пакетов. Если `Any` ушел в запасной сырой путь, ручный `serialize()` тоже
может быть неподходящим: такой пакет лучше отправлять через `fire`.

## Добавление своих типов

Новые типы добавляются модулем в:

```text
src/ReplicatedStorage/Packages/Packet/Types/Rules
```

Правило возвращает функцию, которая получает реестр:

```lua
return function(registry)
	local context = registry.context
	local descriptor = ("MyU8" :: any) :: number

	local function readMyU8()
		return context.readU8()
	end

	local function writeMyU8(value: number)
		context.allocate(1)
		context.writeU8(value)
	end

	registry.registerType("MyU8", descriptor, readMyU8, writeMyU8)
end
```

После загрузки тип доступен как:

```lua
packet.MyU8
```

Чтобы `packet.MyU8` появлялся в автодополнении и типах Luau, добавьте его в
`PacketModuleFields` в:

```text
src/ReplicatedStorage/Packages/Packet/init.lua
```

Например:

```lua
type PacketModuleFields = {
	-- ...
	MyU8: number,
}
```

Важные правила:

- чтение и запись должны быть симметричны;
- перед записью вызывайте `context.allocate(bytes)`;
- число записанных и прочитанных байт должно совпадать;
- тип должен существовать и на клиенте, и на сервере;
- для подсказок и typecheck добавляйте публичное поле в `PacketModuleFields`;
- проверяйте диапазоны значений, если тип ограничен;
- не регистрируйте два разных типа с одним именем.

Для простых фиксированных типов можно использовать `ruleBuilders.fixed`.
Для списков заранее известных значений есть `ruleBuilders.staticList`.

Чтобы добавить поддержку внутри `Any`, можно зарегистрировать псевдоним:

```lua
registry.registerAnyAlias(40, "Vector3", descriptor)
```

Идентификатор должен быть уникальным. Для полностью ручного варианта есть
`registry.registerAny(typeId, valueType, read, write)`.

## Бенчмарки

Запуск:

```lua
require(game.ReplicatedStorage.PacketBenchmarkClient).run()
```

Бенчмарк сравнивает локальный кодек PacketPlus, короткие пачки и сетевую
стрессовую фазу с обычными `RemoteEvent` и `UnreliableRemoteEvent`.

Короткая выжимка локального кодека на 1000 сообщений:

| Нагрузка | Packet байт/сообщение | Remote байт/сообщение | Экономия |
| --- | ---: | ---: | ---: |
| `NumberU16 x3` | 7.00 | 24.00 | 70.83% |
| `Vector3F32` | 15.00 | 20.00 | 25.00% |
| `CFrame+Color+Bool` | 25.00 | 69.00 | 63.77% |
| `Array<NumberU16>` | 37.00 | 136.00 | 72.79% |
| `Boolean1+NumberU4` | 5.00 | 80.00 | 93.75% |
| `EnumItem` | 6.00 | 16.00 | 62.50% |
| `Any mixed` | 17.44 | 72.00 | 75.78% |
| `Unreliable Vector3F32` | 15.00 | 20.00 | 25.00% |

Сырые режимы не уменьшают полезную нагрузку сами по себе:

| Нагрузка | Packet байт/сообщение | Remote байт/сообщение | Экономия |
| --- | ---: | ---: | ---: |
| `Raw CFrame+Color+Bool` | 69.00 | 69.00 | 0.00% |
| `Raw Unreliable Vector3` | 20.00 | 20.00 | 0.00% |

В короткой пачке по 720 сообщений потери были `0.00%` во всех сценариях.
Снижение сырого трафика PacketPlus относительно Roblox-ремоутов составило от
`81.37%` до `99.43%` для обычных типизированных сценариев, `86.76%` для
ненадежного `Vector3F32`, `17.19%` для сырого `CFrame+Color+Bool` и `32.06%`
для сырого ненадежного `Vector3`.

В стрессовой фазе потери также были `0.00%` во всех сценариях. Снижение
сырого трафика для типизированных сценариев было примерно `98.85%`-`99.98%`.
По скорости доставки PacketPlus был быстрее в ряде компактных сценариев:
`NumberU16 x3` на `34.58%`, `Vector3F32` на `22.05%`,
`CFrame+Color+Bool` на `27.26%`, `Boolean1+NumberU4` на `36.54%`,
`EnumItem` на `33.45%`, `Unreliable Vector3F32` на `23.35%`.
