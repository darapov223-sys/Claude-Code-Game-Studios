--[[
	Net — единый список RemoteEvent/RemoteFunction.
	Сервер создаёт их при запуске (Net.Setup), клиент ждёт (Net.Get).
	Добавляя новое сетевое действие, впишите его имя сюда.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Net = {}

-- Клиент -> сервер
Net.ClientEvents = {
	"IntroFinished",
	"Expedition", -- (action, arg)
	"UseTool", -- (toolId, active?)
	"UpgradeTool", -- (toolId)
	"Pet", -- (action, arg)
	"Shop", -- (action, itemId)
	"Base", -- (action, a, b)
	"Settings", -- (settingsTable)
	"Emote", -- (emoteId)
	"ClaimDaily",
	"SellAll",
	"BuyRobux", -- (productKey)
	"ReturnToLobby",
	"Ping", -- клиент готов получать данные
}

-- Сервер -> клиент
Net.ServerEvents = {
	"Data", -- (key, value) или ("*", полный профиль)
	"Notify", -- ({ Text, Kind, Icon })
	"Team", -- (состояние команды или nil)
	"ScanResult", -- (список находок)
	"CompassResult", -- (цель или nil)
	"Effect", -- (имя, параметры)
	"Zone", -- (zoneId, isNew)
	"Expedition", -- (информация о текущей экспедиции или nil)
	"Puzzle", -- (puzzleId, состояние)
	"Dialog", -- (npcName, строки)
}

Net.Functions = {
	"Query", -- (тип запроса, аргумент) -> данные
}

local FOLDER_NAME = "Remotes"

function Net.Setup()
	assert(RunService:IsServer(), "Net.Setup вызывается только на сервере")
	local folder = ReplicatedStorage:FindFirstChild(FOLDER_NAME)
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = FOLDER_NAME
		folder.Parent = ReplicatedStorage
	end
	local function ensure(className: string, name: string)
		if not folder:FindFirstChild(name) then
			local remote = Instance.new(className)
			remote.Name = name
			remote.Parent = folder
		end
	end
	local seen = {}
	for _, name in Net.ClientEvents do
		seen[name] = true
		ensure("RemoteEvent", name)
	end
	for _, name in Net.ServerEvents do
		if not seen[name] then
			ensure("RemoteEvent", name)
		end
	end
	for _, name in Net.Functions do
		ensure("RemoteFunction", name)
	end
	return folder
end

function Net.Get(name: string): Instance
	local folder = ReplicatedStorage:WaitForChild(FOLDER_NAME)
	return folder:WaitForChild(name)
end

return Net
