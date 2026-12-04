--[[
	AmbientController — "живой" мир на стороне клиента:
	  * тег Pulse — неоновые детали мягко "дышат";
	  * тег Float — предметы парят и вращаются;
	  * дракон Борей медленно дышит во сне;
	  * свет, туман, цвет и музыка плавно меняются по зонам;
	  * в галерее неоткрытые существа видны как тёмные силуэты;
	  * уже пойманные дикие существа больше не появляются у тебя в мире;
	  * упрощённая графика: меньше частиц и теней на слабых устройствах.
	Анимации считаются только рядом с камерой (экономим кадры на телефонах).
]]

local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared.Net)
local Zones = require(Shared.Config.Zones)
local State = require(script.Parent.State)
local SoundController = require(script.Parent.SoundController)

local AmbientController = {}
local pulses = {} -- [part] = { Base, Speed, Phase }
local floats = {} -- [instance] = { Base, Amp, Spin, Phase }
local lowGraphics = false

local function track(tag, store, makeEntry)
	for _, inst in CollectionService:GetTagged(tag) do
		store[inst] = makeEntry(inst)
	end
	CollectionService:GetInstanceAddedSignal(tag):Connect(function(inst)
		store[inst] = makeEntry(inst)
	end)
	CollectionService:GetInstanceRemovedSignal(tag):Connect(function(inst)
		store[inst] = nil
	end)
end

local function pivotOf(inst: Instance): CFrame?
	if inst:IsA("BasePart") then
		return inst.CFrame
	elseif inst:IsA("Model") then
		return inst:GetPivot()
	end
	return nil
end

local function applyLighting(settings, seconds: number)
	local info = TweenInfo.new(seconds, Enum.EasingStyle.Sine)
	TweenService:Create(Lighting, info, {
		Ambient = settings.Ambient,
		OutdoorAmbient = settings.Ambient,
		Brightness = settings.Brightness,
		ClockTime = settings.ClockTime,
	}):Play()
	local atmosphere = Lighting:FindFirstChildOfClass("Atmosphere")
	if atmosphere then
		TweenService:Create(atmosphere, info, { Color = settings.FogColor, Density = settings.Density }):Play()
	end
	local grade = Lighting:FindFirstChild("Grade")
	if grade and grade:IsA("ColorCorrectionEffect") then
		TweenService:Create(grade, info, { TintColor = settings.Tint }):Play()
	end
end

function AmbientController.SetZone(zoneId: string?)
	if zoneId and Zones.List[zoneId] then
		local zone = Zones.List[zoneId]
		applyLighting(zone.Lighting, 3)
		SoundController.PlayMusic(zone.Music, zone.Ambience)
	else
		applyLighting(Zones.Lobby, 2)
		SoundController.PlayMusic("LobbyMusic", nil)
	end
end

local function refreshGallery()
	local data = State.Data
	if not data then
		return
	end
	for _, creature in CollectionService:GetTagged("GalleryCreature") do
		local petId = creature:GetAttribute("GalleryPet")
		local known = data.Pets[petId] ~= nil or data.Discovered.Creatures[petId] == true
		for _, d in creature:GetDescendants() do
			if d:IsA("BasePart") and d.Name ~= "Root" then
				if d:GetAttribute("OrigColor") == nil then
					d:SetAttribute("OrigColor", d.Color)
					d:SetAttribute("OrigMaterial", d.Material.Name)
				end
				d.Color = known and d:GetAttribute("OrigColor") or Color3.fromRGB(20, 24, 40)
				d.Material = known and Enum.Material[d:GetAttribute("OrigMaterial")] or Enum.Material.SmoothPlastic
			elseif d:IsA("PointLight") or d:IsA("ParticleEmitter") then
				d.Enabled = known
			end
		end
	end
	-- Пойманные дикие существа исчезают у этого игрока
	for _, wild in CollectionService:GetTagged("WildCreature") do
		local petId = wild:GetAttribute("WildPet")
		local owned = data.Pets[petId] ~= nil
		for _, d in wild:GetDescendants() do
			if d:IsA("BasePart") and d.Name ~= "Root" then
				if d:GetAttribute("WildT") == nil then
					d:SetAttribute("WildT", d.Transparency)
				end
				d.LocalTransparencyModifier = owned and 1 or 0
			elseif d:IsA("PointLight") or d:IsA("ParticleEmitter") then
				d.Enabled = not owned
			end
		end
	end
end

local function applyGraphics(low: boolean)
	lowGraphics = low
	Lighting.GlobalShadows = not low
	for _, d in workspace:GetDescendants() do
		if d:IsA("ParticleEmitter") then
			if d:GetAttribute("BaseRate") == nil then
				d:SetAttribute("BaseRate", d.Rate)
			end
			d.Rate = low and d:GetAttribute("BaseRate") * 0.3 or d:GetAttribute("BaseRate")
		end
	end
	local bloom = Lighting:FindFirstChildOfClass("BloomEffect")
	if bloom then
		bloom.Enabled = not low
	end
	local sunRays = Lighting:FindFirstChildOfClass("SunRaysEffect")
	if sunRays then
		sunRays.Enabled = not low
	end
end

function AmbientController.Init()
	track("Pulse", pulses, function(part)
		return { Base = part.Transparency, Speed = part:GetAttribute("PulseSpeed") or 1, Phase = math.random() * 6 }
	end)
	track("Float", floats, function(inst)
		return { Base = pivotOf(inst), Amp = inst:GetAttribute("FloatAmp") or 0.5, Spin = inst:GetAttribute("FloatSpin") or 0, Phase = math.random() * 6 }
	end)

	local frame = 0
	RunService.Heartbeat:Connect(function()
		frame += 1
		if lowGraphics and frame % 2 == 0 then
			return
		end
		local now = os.clock()
		local camPos = workspace.CurrentCamera.CFrame.Position
		for part, e in pulses do
			if part.Parent and (part.Position - camPos).Magnitude < 160 then
				part.Transparency = math.clamp(e.Base + (math.sin(now * e.Speed * 2 + e.Phase) + 1) * 0.18, 0, 0.95)
			end
		end
		for inst, e in floats do
			if inst.Parent and e.Base and (e.Base.Position - camPos).Magnitude < 160 then
				local cf = e.Base * CFrame.new(0, math.sin(now * 1.5 + e.Phase) * e.Amp, 0) * CFrame.Angles(0, now * e.Spin, 0)
				if inst:IsA("BasePart") then
					inst.CFrame = cf
				elseif inst:IsA("Model") then
					inst:PivotTo(cf)
				end
			end
		end
		-- Дыхание дракона
		for _, dragon in CollectionService:GetTagged("SleepingDragon") do
			local body = dragon:FindFirstChildWhichIsA("BasePart")
			local mesh = body and body:FindFirstChildOfClass("SpecialMesh")
			if mesh then
				local s = 1 + math.sin(now * 0.7) * 0.04
				mesh.Scale = Vector3.new(s, s, 1)
			end
		end
	end)

	Net.Get("Zone").OnClientEvent:Connect(function(zoneId)
		AmbientController.SetZone(zoneId)
	end)
	State.OnChange("Expedition", function(info)
		if not info then
			AmbientController.SetZone(nil)
		end
	end)
	State.OnChange("Pets", refreshGallery)
	State.OnChange("Discovered", refreshGallery)
	State.OnChange("Loaded", refreshGallery)
	CollectionService:GetInstanceAddedSignal("GalleryCreature"):Connect(function()
		task.wait(0.2)
		refreshGallery()
	end)
	CollectionService:GetInstanceAddedSignal("WildCreature"):Connect(function()
		task.wait(0.2)
		refreshGallery()
	end)
	State.OnChange("Settings", function(settings)
		if settings.LowGraphics ~= lowGraphics then
			applyGraphics(settings.LowGraphics)
		end
	end)
	AmbientController.SetZone(nil)
	-- Players нужен для будущих событий лобби, держим ссылку здесь
	AmbientController.LocalPlayer = Players.LocalPlayer
end

return AmbientController
