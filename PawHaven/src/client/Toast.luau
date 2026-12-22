--!strict
-- Short messages at the top of the screen. Toast.Show(text, "info"|"success"|"error"|"reward")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Net = require(ReplicatedStorage.Shared.Net)
local Theme = require(script.Parent.UI.Theme)
local UIKit = require(script.Parent.UI.UIKit)

local MAX_VISIBLE = 4
local DURATION = 3.5

local STYLES: { [string]: { Icon: string, Color: Color3 } } = {
	info = { Icon = "💬", Color = Theme.Colors.Secondary },
	success = { Icon = "✅", Color = Theme.Colors.Success },
	error = { Icon = "⚠️", Color = Theme.Colors.Danger },
	reward = { Icon = "🎉", Color = Theme.Colors.Warning },
}

local Toast = {}
local holder: Frame? = nil
local active: { Frame } = {}
local order = 0

local function getHolder(): Frame
	if holder then
		return holder
	end
	local _, root = UIKit.Screen("Toasts", Theme.Layer.Toast)
	local frame = UIKit.New("Frame", {
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, if UIKit.IsPhone() then 130 else 118),
		Size = UDim2.fromOffset(460, 300),
		Parent = root,
	}, { UIKit.List({ HorizontalAlignment = Enum.HorizontalAlignment.Center }) }) :: Frame
	holder = frame
	return frame
end

local function remove(toast: Frame)
	local i = table.find(active, toast)
	if i then
		table.remove(active, i)
		toast:Destroy()
	end
end

function Toast.Show(text: string, kind: string?)
	local style = STYLES[kind or "info"] or STYLES.info
	order += 1
	local toast = UIKit.Panel({
		AutomaticSize = Enum.AutomaticSize.XY,
		Size = UDim2.fromOffset(0, 44),
		Radius = 22,
		Stroke = style.Color,
		LayoutOrder = order,
		Parent = getHolder(),
	}, { UIKit.Padding(10, 20) })
	UIKit.Text({
		Text = style.Icon .. "  " .. text,
		FontFace = Theme.Fonts.Bold,
		AutomaticSize = Enum.AutomaticSize.XY,
		Size = UDim2.new(),
		Parent = toast,
	})
	UIKit.New("UISizeConstraint", { MaxSize = Vector2.new(460, 200), Parent = toast })
	local scale = UIKit.New("UIScale", { Scale = 0.6, Parent = toast })
	UIKit.Tween(scale, Theme.Tween.Bounce, { Scale = 1 })
	table.insert(active, toast)
	while #active > MAX_VISIBLE do
		remove(active[1])
	end
	task.delay(DURATION, remove, toast)
end

-- Calls a server function and shows the message on failure. Returns (ok, result).
function Toast.Call(remote: string, ...: any): (boolean, any)
	local ok, result = Net.Call(remote, ...)
	if not ok and type(result) == "string" then
		Toast.Show(result, "error")
	end
	return ok, result
end

Net.Listen("Notify", function(text, kind)
	Toast.Show(text, kind)
end)

return Toast
