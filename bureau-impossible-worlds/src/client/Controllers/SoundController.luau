--[[
	SoundController — музыка зон, атмосферные звуки и эффекты.
	Громкость музыки и эффектов берётся из настроек игрока.
	Пустой Id в Config/Sounds = звук не настроен, просто пропускаем.
]]

local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Sounds = require(Shared.Config.Sounds)
local State = require(script.Parent.State)
local Kit = require(script.Parent.Parent.UI.Kit)

local SoundController = {}
local musicVolume, sfxVolume = 0.6, 0.8
local currentMusic, currentAmbience
local musicGroup, sfxGroup

local function makeGroup(name)
	local group = Instance.new("SoundGroup")
	group.Name = name
	group.Parent = SoundService
	return group
end

local function crossfade(old: Sound?, def, group, loopName)
	if old then
		local fade = TweenService:Create(old, TweenInfo.new(1.5), { Volume = 0 })
		fade:Play()
		fade.Completed:Connect(function()
			old:Destroy()
		end)
	end
	if not def or def.Id == "" then
		return nil
	end
	local sound = Instance.new("Sound")
	sound.Name = loopName
	sound.SoundId = def.Id
	sound.Looped = true
	sound.Volume = 0
	sound.SoundGroup = group
	sound.Parent = SoundService
	sound:Play()
	TweenService:Create(sound, TweenInfo.new(2), { Volume = def.Volume }):Play()
	return sound
end

function SoundController.PlayMusic(musicKey: string?, ambienceKey: string?)
	local musicDef = musicKey and Sounds.Music[musicKey]
	if not currentMusic or currentMusic:GetAttribute("Key") ~= musicKey then
		currentMusic = crossfade(currentMusic, musicDef, musicGroup, "Music")
		if currentMusic then
			currentMusic:SetAttribute("Key", musicKey)
		end
	end
	local ambDef = ambienceKey and Sounds.Ambience[ambienceKey]
	if not currentAmbience or currentAmbience:GetAttribute("Key") ~= ambienceKey then
		currentAmbience = crossfade(currentAmbience, ambDef, sfxGroup, "Ambience")
		if currentAmbience then
			currentAmbience:SetAttribute("Key", ambienceKey)
		end
	end
end

-- Короткий звук. position — если задан, звук звучит в мире (3D)
function SoundController.Play(name: string, position: Vector3?, pitch: number?)
	local def = Sounds.Effects[name]
	if not def or def.Id == "" then
		return
	end
	local sound = Instance.new("Sound")
	sound.SoundId = def.Id
	sound.Volume = def.Volume
	sound.PlaybackSpeed = pitch or def.Pitch or 1
	sound.SoundGroup = sfxGroup
	if position then
		local holder = Instance.new("Attachment")
		holder.WorldPosition = position
		holder.Parent = workspace.Terrain
		sound.RollOffMaxDistance = 120
		sound.Parent = holder
		sound.Ended:Connect(function()
			holder:Destroy()
		end)
		task.delay(6, function()
			if holder.Parent then
				holder:Destroy()
			end
		end)
	else
		sound.Parent = SoundService
		sound.Ended:Connect(function()
			sound:Destroy()
		end)
	end
	sound:Play()
end

function SoundController.Init()
	musicGroup = makeGroup("Music")
	sfxGroup = makeGroup("Effects")
	Kit.Sound = function(name)
		SoundController.Play(name)
	end
	State.OnChange("Settings", function(settings)
		musicVolume = settings.Music
		sfxVolume = settings.Sfx
		musicGroup.Volume = musicVolume
		sfxGroup.Volume = sfxVolume
	end)
	SoundController.PlayMusic("LobbyMusic", nil)
end

return SoundController
