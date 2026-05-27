# PacketPlus

PacketPlus — это сетевая библиотека для Roblox, основанная на идее Packet:
https://devforum.roblox.com/t/packet-networking-library/3573907

## Что это

PacketPlus заменяет прямую работу с `RemoteEvent` и `UnreliableRemoteEvent`
на именованные пакеты с заранее описанной схемой аргументов.

```lua
local Packet = require(game.ReplicatedStorage.Packages.Packet)

local Damage = Packet({
	name = "Combat.Damage",
	args = { Packet.NumberU16, Packet.NumberU16 },
})
```

Такой пакет можно отправлять с клиента:

```lua
Damage:Fire(targetId, amount)
```

И принимать на сервере:

```lua
Damage.OnServerEvent:Connect(function(player, targetId, amount)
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
- добавлены `Packet.Array`, `Packet.Map`, `Packet.Optional`, `Packet.Or`,
  `Packet.Enum`;
- добавлен сырой режим без сериализации PacketPlus;
- добавлен `UnreliableRemoteEvent` для устаревающих данных;
- добавлены ответы через поле `response`;
- добавлен лимит входящих вызовов через `rateLimit`;
- добавлено отладочное состояние `Packet.debug`;
- `Any` умеет компактно кодировать часть значений и иметь запасной путь;
- код разделен на `PacketFactory`, `Runtime`, `PacketRegistry`,
  `ParameterBuilder`, `BufferContext` и правила типов.

## Установка

Проект разложен под Rojo. После синхронизации модуль должен быть доступен и
серверу, и клиенту:

```lua
local Packet = require(game.ReplicatedStorage.Packages.Packet)
```

Лучше держать объявления пакетов в общем модуле в `ReplicatedStorage`, чтобы
клиент и сервер создавали одинаковые пакеты.

## Быстрый старт

Общий модуль `Packets`:

```lua
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Packet = require(ReplicatedStorage.Packages.Packet)

return {
	Hit = Packet({
		name = "Combat.Hit",
		rateLimit = 30,
		args = { Packet.NumberU16, Packet.NumberU16 },
	}),

	Look = Packet({
		name = "Player.Look",
		unreliable = true,
		args = { Packet.Vector3F32 },
	}),
}
```

Сервер:

```lua
local Packets = require(game.ReplicatedStorage.Packets)

Packets.Hit.OnServerEvent:Connect(function(player, targetId, damage)
	print("hit", player, targetId, damage)
end)
```

Клиент:

```lua
local Packets = require(game.ReplicatedStorage.Packets)

Packets.Hit:Fire(42, 15)
Packets.Look:Fire(workspace.CurrentCamera.CFrame.LookVector)
```

## Конфигурация пакета

Минимальная форма:

```lua
local Ready = Packet({ name = "Player.Ready" })
```

С несколькими аргументами:

```lua
local Move = Packet({
	name = "Player.Move",
	args = { Packet.Vector3F32, Packet.NumberU16 },
})
```

С одним аргументом:

```lua
local Rename = Packet({
	name = "Profile.Rename",
	arg = Packet.String,
})
```

Поля конфигурации:

| Поле | Назначение |
| --- | --- |
| `name` | строковое имя пакета |
| `args` | список типов аргументов |
| `arg` | один тип аргумента |
| `raw` | включает сырой режим |
| `unreliable` | включает ненадежный канал |
| `rateLimit` | лимит входящих вызовов в секунду |
| `debug` | отладочный вывод для пакета |
| `response` | типы возвращаемых значений |

`arg` и `args` нельзя использовать вместе. Сырой пакет не принимает `arg` и
`args`, потому что его аргументы не сериализуются PacketPlus.

Если пакет с тем же именем уже создан, повторный вызов вернет тот же объект.
Если режимы не совпадают, будет ошибка: это защита от рассинхронизации клиента
и сервера.

## Отправка

Клиент отправляет на сервер:

```lua
PacketObject:Fire(...)
```

Сервер отправляет конкретному игроку:

```lua
PacketObject:FireClient(player, ...)
```

На сервере слушайте:

```lua
PacketObject.OnServerEvent:Connect(function(player, ...)
end)
```

На клиенте слушайте:

```lua
PacketObject.OnClientEvent:Connect(function(...)
end)
```

Сервер всегда получает `player` первым аргументом. Клиент получает только
полезные аргументы пакета.

## Ответы

Ответ описывается через `response`:

```lua
local GetCoins = Packet({
	name = "Profile.GetCoins",
	response = { Packet.NumberU32 },
})
```

Сервер:

```lua
GetCoins.OnServerInvoke = function(player)
	return 1250
end
```

Клиент:

```lua
local coins = GetCoins:Fire()
```

Запрос с сервера на клиент работает так же, только обработчик называется
`OnClientInvoke`, а вызов идет через `FireClient`.

```lua
local AskLoaded = Packet({
	name = "Client.AskLoaded",
	response = { Packet.Boolean8 },
})

AskLoaded.OnClientInvoke = function()
	return true
end

local loaded = AskLoaded:FireClient(player)
```

По умолчанию ожидание ответа длится 10 секунд. Можно настроить:

```lua
GetCoins.ResponseTimeout = 3
GetCoins.ResponseTimeoutValue = nil
```

Одновременно может ожидать не больше 128 потоков на одно направление.

## Сырой режим

Сырой режим включается полем `raw`:

```lua
local RawTelemetry = Packet({
	name = "Debug.RawTelemetry",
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

- нельзя задавать `args` или `arg`;
- нельзя задавать сериализованные параметры ответа;
- `Serialize()` и `Deserialize()` не поддерживаются;
- экономии размера полезной нагрузки сам по себе он не дает.

Сырой и ненадежный режимы можно совместить: `raw = true` вместе с
`unreliable = true` отправит пакет через `RawUnreliableRemoteEvent`.

## Ненадежный режим

Ненадежный режим включается полем `unreliable`:

```lua
local Look = Packet({
	name = "Player.Look",
	unreliable = true,
	args = { Packet.Vector3F32 },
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

Глобальная отладка включается через `Packet.globalDebug = true`, отладка
конкретного пакета — через `debug = true` в конфигурации. В `Packet.debug`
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

Объекты Roblox: `Instance`, `EnumItem`, `Enum(enumType)`.

Гибкий тип: `Any`.

## Операторы типов

`Packet.Array(type)` описывает массив, длина хранится как `NumberU16`.

`Packet.Map(keyType, valueType)` описывает словарь, количество пар хранится
как `NumberU16`; порядок обхода словаря не должен иметь значения.

`Packet.Optional(type)` описывает значение или `nil`; перед значением пишется
один байт: `0` — значения нет, `1` — значение есть.

`Packet.Or(typeA, typeB, ...)` описывает один из вариантов; перед значением
пишется индекс варианта, поддерживается до 255 вариантов.

`Packet.Enum(enumType)` принимает только конкретное перечисление и хранит его
значение как `NumberU16`.

## Таблицы и структуры

Таблица с одним типом считается массивом: `args = { { Packet.NumberU16 } }`.
Для ясности лучше писать `Packet.Array(Packet.NumberU16)`.

Таблица с именованными полями считается структурой, например
`{ health = Packet.NumberU8, armor = Packet.NumberU8 }`. Ключи структуры
сортируются, поэтому порядок записи стабилен.

## Ручная сериализация

```lua
local bytes, instances = MyPacket:Serialize(10, "hello")
local numberValue, text = MyPacket:Deserialize(bytes, instances)
```

Это удобно для тестов, измерения размера и бенчмарков. Не работает для сырых
пакетов. Если `Any` ушел в запасной сырой путь, ручный `Serialize()` тоже
может быть неподходящим: такой пакет лучше отправлять через `Fire`.

## Добавление своих типов

Новые типы добавляются модулем в:

```text
src/ReplicatedStorage/Packages/Packet/Types/Rules
```

Правило возвращает функцию, которая получает реестр:

```lua
return function(registry)
	local context = registry.Context
	local descriptor = ("MyU8" :: any) :: number

	local function readMyU8()
		return context.ReadU8()
	end

	local function writeMyU8(value: number)
		context.Allocate(1)
		context.WriteU8(value)
	end

	registry.RegisterType("MyU8", descriptor, readMyU8, writeMyU8)
end
```

После загрузки тип доступен как:

```lua
Packet.MyU8
```

Важные правила:

- чтение и запись должны быть симметричны;
- перед записью вызывайте `context.Allocate(bytes)`;
- число записанных и прочитанных байт должно совпадать;
- тип должен существовать и на клиенте, и на сервере;
- проверяйте диапазоны значений, если тип ограничен;
- не регистрируйте два разных типа с одним именем.

Для простых фиксированных типов можно использовать `RuleBuilders.fixed`.
Для списков заранее известных значений есть `RuleBuilders.staticList`.

Чтобы добавить поддержку внутри `Any`, можно зарегистрировать псевдоним:

```lua
registry.RegisterAnyAlias(40, "Vector3", descriptor)
```

Идентификатор должен быть уникальным. Для полностью ручного варианта есть
`registry.RegisterAny(typeId, valueType, read, write)`.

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