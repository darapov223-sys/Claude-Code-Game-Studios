--[[
	NotifyController — всплывающие уведомления сверху экрана.
	Не больше 4 одновременно, каждое живёт ~4 секунды. Не закрывают центр экрана.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Net = require(ReplicatedStorage:WaitForChild("Shared").Net)
local Kit = require(script.Parent.Parent.UI.Kit)

local NotifyController = {}
local T = Kit.Theme
local holder

local COLORS = {
	Info = T.Accent,
	Reward = T.Gold,
	Error = T.Red,
	Quest = T.Green,
	Level = T.Gold,
	Pet = T.Pink,
	Achievement = T.Gold,
	Zone = Color3.fromRGB(160, 200, 255),
	Puzzle = T.Green,
	Secret = Color3.fromRGB(200, 160, 255),
	Event = T.Pink,
}

function NotifyController.Show(text: string, kind: string?, icon: string?)
	local color = COLORS[kind or "Info"] or T.Accent
	local toast = Kit.Panel(holder, {
		Size = UDim2.new(1, 0, 0, 54),
		BackgroundColor3 = T.Bg,
		LayoutOrder = -os.clock() * 1000,
	})
	local stroke = toast:FindFirstChildOfClass("UIStroke")
	if stroke then
		stroke.Color = color
		stroke.Transparency = 0.1
	end
	Kit.Icon(toast, icon or "✨", 38, color).Position = UDim2.fromOffset(8, 8)
	Kit.Text(toast, text, 20, { Position = UDim2.fromOffset(56, 6), Size = UDim2.new(1, -64, 1, -12), TextYAlignment = Enum.TextYAlignment.Center })
	local scale = Kit.Make("UIScale", toast, { Scale = 0.6 })
	TweenService:Create(scale, TweenInfo.new(0.25, Enum.EasingStyle.Back), { Scale = 1 }):Play()
	if kind == "Reward" or kind == "Level" or kind == "Achievement" then
		Kit.Play("Reward")
	elseif kind == "Error" then
		Kit.Play("Error")
	end
	local children = {}
	for _, c in holder:GetChildren() do
		if c:IsA("Frame") then
			table.insert(children, c)
		end
	end
	if #children > 4 then
		table.sort(children, function(a, b)
			return a.LayoutOrder > b.LayoutOrder
		end)
		children[1]:Destroy()
	end
	task.delay(4.2, function()
		if toast.Parent then
			TweenService:Create(scale, TweenInfo.new(0.2), { Scale = 0 }):Play()
			task.wait(0.22)
			toast:Destroy()
		end
	end)
end

function NotifyController.Init()
	holder = Kit.Make("Frame", Kit.Root, {
		Name = "Notifications",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 70),
		Size = UDim2.fromOffset(520, 300),
		BackgroundTransparency = 1,
		ZIndex = 20,
	})
	Kit.List(holder, 6, false, Enum.HorizontalAlignment.Center)
	Net.Get("Notify").OnClientEvent:Connect(function(payload)
		if type(payload) == "table" and type(payload.Text) == "string" then
			NotifyController.Show(payload.Text, payload.Kind, payload.Icon)
		end
	end)
end

return NotifyController
