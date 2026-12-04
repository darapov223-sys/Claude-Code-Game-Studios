--[[
	SecurityService — единая точка приёма запросов от клиентов.
	Каждое сетевое действие проходит:
	  1) ограничение частоты (антиспам) на игрока и действие;
	  2) проверку, что профиль игрока загружен;
	  3) проверку типов и длины аргументов;
	  4) защищённый вызов (ошибка в обработчике не ломает сервер).
	Клиенту никогда не доверяем: сервер сам решает, что можно сделать.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared.Net)
local GameConfig = require(Shared.Config.GameConfig)
local RateLimiter = require(Shared.Logic.RateLimiter)

local SecurityService = {}
SecurityService.Limiters = {}
SecurityService.Strikes = {} -- [player] = число нарушений
SecurityService.Remotes = nil

local services

function SecurityService:Init(registry)
	services = registry
	self.Remotes = Net.Setup()
	Players.PlayerRemoving:Connect(function(player)
		self.Strikes[player] = nil
		for _, limiter in self.Limiters do
			limiter:Forget(player)
		end
	end)
end

function SecurityService:Start() end

local function checkArg(value, spec: string): boolean
	local optional = string.sub(spec, -1) == "?"
	local kind = optional and string.sub(spec, 1, -2) or spec
	if value == nil then
		return optional
	end
	if kind == "any" then
		return true
	end
	if type(value) ~= kind then
		return false
	end
	if kind == "string" and #value > GameConfig.Security.MaxStringLength then
		return false
	end
	if kind == "number" and (value ~= value or value == math.huge or value == -math.huge) then
		return false -- NaN и бесконечность
	end
	return true
end

function SecurityService:Flag(player: Player, reason: string)
	self.Strikes[player] = (self.Strikes[player] or 0) + 1
	if self.Strikes[player] % 20 == 1 then
		warn(string.format("[Security] %s (%d): %s", player.Name, player.UserId, reason))
	end
end

--[[
	Подписка на событие клиента.
	options.Args — список типов, например { "string", "number?" }
	options.Rate — запросов в секунду (по умолчанию из GameConfig)
	options.RequireData — нужен ли загруженный профиль (по умолчанию true)
]]
function SecurityService:OnEvent(name: string, options, handler)
	local remote = self.Remotes:FindFirstChild(name)
	assert(remote and remote:IsA("RemoteEvent"), "Нет RemoteEvent " .. name)
	local rate = options.Rate or GameConfig.Security.DefaultRatePerSecond
	local limiter = RateLimiter.new(rate, math.max(rate, GameConfig.Security.BurstAllowance), os.clock)
	table.insert(self.Limiters, limiter)
	local argSpec = options.Args or {}
	local requireData = options.RequireData ~= false

	remote.OnServerEvent:Connect(function(player: Player, ...)
		if not limiter:Allow(player) then
			self:Flag(player, "слишком частые запросы: " .. name)
			return
		end
		local count = select("#", ...)
		if count > #argSpec then
			self:Flag(player, "лишние аргументы: " .. name)
			return
		end
		local args = { ... }
		for i, spec in argSpec do
			if not checkArg(args[i], spec) then
				self:Flag(player, "неверный аргумент " .. i .. ": " .. name)
				return
			end
		end
		if requireData and not services.PlayerDataService:IsLoaded(player) then
			return
		end
		local ok, err = pcall(handler, player, table.unpack(args, 1, #argSpec))
		if not ok then
			warn("[Security] Ошибка обработчика " .. name .. ": " .. tostring(err))
		end
	end)
end

function SecurityService:OnQuery(queryName: string, handler)
	self.QueryHandlers = self.QueryHandlers or {}
	self.QueryHandlers[queryName] = handler
	if self.QueryConnected then
		return
	end
	self.QueryConnected = true
	local remote = self.Remotes:FindFirstChild("Query")
	local limiter = RateLimiter.new(4, 8, os.clock)
	remote.OnServerInvoke = function(player: Player, kind, arg)
		if type(kind) ~= "string" or not limiter:Allow(player) then
			return nil
		end
		local h = self.QueryHandlers[kind]
		if not h or not services.PlayerDataService:IsLoaded(player) then
			return nil
		end
		if arg ~= nil and not (type(arg) == "string" or type(arg) == "number") then
			return nil
		end
		local ok, result = pcall(h, player, arg)
		if ok then
			return result
		end
		warn("[Security] Ошибка запроса " .. kind .. ": " .. tostring(result))
		return nil
	end
end

function SecurityService:Fire(player: Player, name: string, ...)
	local remote = self.Remotes:FindFirstChild(name)
	if remote and player.Parent then
		remote:FireClient(player, ...)
	end
end

function SecurityService:FireAll(name: string, ...)
	local remote = self.Remotes:FindFirstChild(name)
	if remote then
		remote:FireAllClients(...)
	end
end

-- Уведомление игроку. Kind: "Info" | "Reward" | "Error" | "Quest" | "Level" | "Pet"
function SecurityService:Notify(player: Player, text: string, kind: string?, icon: string?)
	self:Fire(player, "Notify", { Text = text, Kind = kind or "Info", Icon = icon })
end

-- Игрок стоит рядом с точкой?
function SecurityService:IsNear(player: Player, position: Vector3, maxDistance: number?): boolean
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not root then
		return false
	end
	return (root.Position - position).Magnitude <= (maxDistance or GameConfig.Security.InteractDistance)
end

return SecurityService
