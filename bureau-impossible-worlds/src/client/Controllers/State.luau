--[[
	State — копия профиля игрока на клиенте (только для показа в интерфейсе).
	Сервер присылает изменения через RemoteEvent "Data". Подписка:
	  State.OnChange("Coins", function(value) ... end)
	  State.OnChange("*", function() ... end)  -- любое изменение
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Net = require(ReplicatedStorage:WaitForChild("Shared").Net)

local State = {}
State.Data = nil
State.Team = nil
State.Expedition = nil
State.Rejoinable = false
local listeners = {}

local function emit(key, value)
	for _, fn in listeners[key] or {} do
		task.spawn(fn, value)
	end
	for _, fn in listeners["*"] or {} do
		task.spawn(fn, key, value)
	end
end
State.Emit = emit

function State.OnChange(key: string, fn)
	listeners[key] = listeners[key] or {}
	table.insert(listeners[key], fn)
	if State.Data and key ~= "*" and State.Data[key] ~= nil then
		task.spawn(fn, State.Data[key])
	end
end

function State.Get(key: string)
	return State.Data and State.Data[key]
end

function State.WaitForData()
	while not State.Data do
		task.wait(0.1)
	end
	return State.Data
end

function State.Init()
	Net.Get("Data").OnClientEvent:Connect(function(key, value)
		if key == "*" then
			State.Data = value
			for k, v in value do
				emit(k, v)
			end
			emit("Loaded", value)
		elseif State.Data then
			State.Data[key] = value
			emit(key, value)
		end
	end)
	Net.Get("Team").OnClientEvent:Connect(function(payload)
		if payload and payload.Invite then
			emit("Invite", payload)
			return
		end
		State.Team = payload
		emit("Team", payload)
	end)
	Net.Get("Expedition").OnClientEvent:Connect(function(info)
		if info and info.Rejoinable then
			State.Rejoinable = true
			emit("Rejoinable", true)
			return
		end
		State.Expedition = info
		emit("Expedition", info)
	end)
end

return State
