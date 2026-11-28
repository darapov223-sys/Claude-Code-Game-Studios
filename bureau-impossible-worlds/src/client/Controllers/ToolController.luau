--[[
	ToolController — управление инструментами на всех устройствах.
	  ПК:       Q — сканер, F — фонарь, R — компас
	  Геймпад:  X — сканер, Y — фонарь, LB — компас
	  Телефон:  большие кнопки на экране (их рисует Hud и вызывает ToolController.Use)
	Показывает метки найденных аномалий, стрелку компаса и свет фонаря.
]]

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared.Net)
local Tools = require(Shared.Config.Tools)
local State = require(script.Parent.State)
local Kit = require(script.Parent.Parent.UI.Kit)

local ToolController = {}
ToolController.LanternOn = false
local localPlayer = Players.LocalPlayer
local markers = {} -- [anomalyId] = Part
local markerFolder
local compass = { Target = nil, Until = 0 }
local arrowFrame, arrowLabel, arrowIcon

local KIND_COLORS = {
	Common = Color3.fromRGB(140, 255, 200),
	Rare = Color3.fromRGB(110, 170, 255),
	Secret = Color3.fromRGB(255, 200, 90),
	UnderIce = Color3.fromRGB(150, 240, 255),
}
local KIND_NAMES = { Common = "Аномалия", Rare = "Редкая аномалия", Secret = "Секрет!", UnderIce = "Подо льдом" }

function ToolController.InExpedition(): boolean
	return State.Expedition ~= nil and State.Expedition.Active == true
end

function ToolController.Use(toolId: string)
	if not ToolController.InExpedition() then
		Kit.Play("Error")
		return
	end
	if toolId == "Lantern" then
		ToolController.LanternOn = not ToolController.LanternOn
		Net.Get("UseTool"):FireServer("Lantern", ToolController.LanternOn and "1" or "0")
		State.Emit("LanternToggled", ToolController.LanternOn)
	else
		Net.Get("UseTool"):FireServer(toolId)
	end
	Kit.Play("Click")
end

local function clearMarkers()
	for id, part in markers do
		part:Destroy()
		markers[id] = nil
	end
end

local function addMarker(a)
	if markers[a.Id] then
		return
	end
	local color = KIND_COLORS[a.Kind] or KIND_COLORS.Common
	local part = Instance.new("Part")
	part.Name = "Anomaly_" .. a.Id
	part.Shape = Enum.PartType.Ball
	part.Size = Vector3.one * 2.2
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.Material = Enum.Material.Neon
	part.Color = color
	part.Transparency = 0.25
	part.CFrame = CFrame.new(a.Position + Vector3.new(0, 1.5, 0))
	part.Parent = markerFolder
	local light = Instance.new("PointLight")
	light.Color = color
	light.Range = 14
	light.Brightness = 2
	light.Parent = part
	local highlight = Instance.new("Highlight")
	highlight.FillTransparency = 0.6
	highlight.OutlineColor = color
	highlight.FillColor = color
	highlight.Parent = part
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromOffset(220, 46)
	gui.StudsOffset = Vector3.new(0, 3, 0)
	gui.AlwaysOnTop = true
	gui.MaxDistance = 300
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Kit.Theme.Title
	label.TextScaled = true
	label.TextColor3 = color
	label.TextStrokeTransparency = 0.2
	label.Text = "📡 " .. (a.Label or KIND_NAMES[a.Kind] or "Аномалия")
	label.Parent = gui
	gui.Parent = part
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Изучить"
	prompt.ObjectText = KIND_NAMES[a.Kind] or "Аномалия"
	prompt.HoldDuration = 0.6
	prompt.MaxActivationDistance = 10
	prompt.RequiresLineOfSight = false
	prompt.Parent = part
	prompt.Triggered:Connect(function()
		Net.Get("UseTool"):FireServer("Sample", a.Id)
	end)
	markers[a.Id] = part
end

local function updateLanternLights()
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if root then
			local light = root:FindFirstChild("LanternLight")
			local on = player:GetAttribute("LanternOn") == true
			if on and not light then
				light = Instance.new("PointLight")
				light.Name = "LanternLight"
				light.Color = Color3.fromRGB(255, 240, 200)
				light.Shadows = true
				light.Parent = root
			end
			if light then
				light.Enabled = on
				light.Range = player:GetAttribute("LanternRange") or 18
				light.Brightness = player:GetAttribute("LanternBrightness") or 2
			end
		end
	end
end

local function applyHoldDurations()
	local data = State.Data
	if not data then
		return
	end
	local hold = Tools.GetLevelData("Extractor", data.Tools.Extractor).HoldSeconds
	for _, d in workspace:GetDescendants() do
		if d:IsA("ProximityPrompt") and d:GetAttribute("Harvest") then
			d.HoldDuration = hold
		end
	end
end

function ToolController.Init()
	markerFolder = Instance.new("Folder")
	markerFolder.Name = "LocalMarkers"
	markerFolder.Parent = workspace

	local function bind(name: string, toolId: string)
		local def = Tools.List[toolId]
		ContextActionService:BindAction(name, function(_, inputState)
			if inputState == Enum.UserInputState.Begin then
				ToolController.Use(toolId)
			end
			return Enum.ContextActionResult.Pass
		end, false, def.Key, def.Gamepad)
	end
	bind("BureauScanner", "Scanner")
	bind("BureauLantern", "Lantern")
	bind("BureauCompass", "Compass")

	Net.Get("ScanResult").OnClientEvent:Connect(function(list)
		for _, a in list or {} do
			addMarker(a)
		end
	end)
	Net.Get("Effect").OnClientEvent:Connect(function(name, params)
		if name == "Sampled" and params and markers[params.Id] then
			markers[params.Id]:Destroy()
			markers[params.Id] = nil
		end
	end)
	Net.Get("CompassResult").OnClientEvent:Connect(function(target)
		if target then
			compass.Target = target
			compass.Until = os.clock() + 15
		else
			compass.Target = nil
		end
	end)
	State.OnChange("Expedition", function(info)
		if not info then
			clearMarkers()
			compass.Target = nil
			ToolController.LanternOn = false
			State.Emit("LanternToggled", false)
		end
	end)
	State.OnChange("Tools", applyHoldDurations)
	workspace.DescendantAdded:Connect(function(d)
		if d:IsA("ProximityPrompt") then
			task.defer(function()
				if d:GetAttribute("Harvest") and State.Data then
					d.HoldDuration = Tools.GetLevelData("Extractor", State.Data.Tools.Extractor).HoldSeconds
				end
			end)
		end
	end)

	-- Стрелка компаса вверху экрана
	arrowFrame = Kit.Panel(Kit.Root, {
		Name = "Compass",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 8),
		Size = UDim2.fromOffset(260, 56),
		Visible = false,
	})
	arrowIcon = Kit.Text(arrowFrame, "⬆", 34, { Font = Kit.Theme.Title, Size = UDim2.fromOffset(48, 48), Position = UDim2.fromOffset(6, 4), TextXAlignment = Enum.TextXAlignment.Center })
	arrowLabel = Kit.Text(arrowFrame, "", 18, { Position = UDim2.fromOffset(58, 6), Size = UDim2.new(1, -64, 1, -12), TextYAlignment = Enum.TextYAlignment.Center })

	local tick = 0
	RunService.RenderStepped:Connect(function(dt)
		tick += dt
		if tick > 0.25 then
			tick = 0
			updateLanternLights()
		end
		local character = localPlayer.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if compass.Target and os.clock() < compass.Until and root then
			arrowFrame.Visible = true
			local camera = workspace.CurrentCamera
			local toTarget = compass.Target.Position - root.Position
			local flat = Vector3.new(toTarget.X, 0, toTarget.Z)
			local look = Vector3.new(camera.CFrame.LookVector.X, 0, camera.CFrame.LookVector.Z)
			if flat.Magnitude > 0.1 and look.Magnitude > 0.1 then
				local angle = math.atan2(look.Unit:Cross(flat.Unit).Y, look.Unit:Dot(flat.Unit))
				arrowIcon.Rotation = -math.deg(angle)
			end
			arrowLabel.Text = "🧭 " .. (compass.Target.Label or "Цель") .. " · " .. math.floor(flat.Magnitude) .. " м"
			if flat.Magnitude < 8 then
				compass.Target = nil
			end
		else
			arrowFrame.Visible = false
		end
	end)
end

return ToolController
