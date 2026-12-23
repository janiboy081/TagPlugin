--!strict
-- Rows "icon name [bar] value" for speed, acceleration and handling. Used by garage and shop.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local VehicleMath = require(ReplicatedStorage.Shared.VehicleMath)
local VehicleUpgrades = require(ReplicatedStorage.Shared.Config.VehicleUpgrades)
local Client = script.Parent.Parent
local Theme = require(Client.UI.Theme)
local UIKit = require(Client.UI.UIKit)

export type Row = { Frame: Frame, Set: (vehicleId: string, level: number) -> () }

local StatRows = {}

-- pips: also show the upgrade level as dots below the bar. right: space kept free on the right side.
function StatRows.Create(parent: Instance, y: number, rowHeight: number, right: number, pips: boolean): { [string]: Row }
	local rows: { [string]: Row } = {}
	for i, stat in VehicleUpgrades.StatOrder do
		local info = VehicleUpgrades.Stats[stat]
		local frame = UIKit.New("Frame", {
			Name = stat,
			BackgroundTransparency = 1,
			Position = UDim2.fromOffset(0, y + (i - 1) * rowHeight),
			Size = UDim2.new(1, 0, 0, rowHeight),
			Parent = parent,
		}) :: Frame
		UIKit.Text({
			Text = `{info.Icon}  {info.Name}`, FontFace = Theme.Fonts.Bold, TextSize = 16, TextWrapped = false,
			Size = UDim2.new(0, 160, 1, if pips then -6 else 0), Parent = frame,
		})
		local _, setBar = UIKit.ProgressBar({
			Color = info.Color,
			Position = UDim2.new(0, 164, 0.5, if pips then -15 else -9),
			Size = UDim2.new(1, -164 - right, 0, 18),
			Parent = frame,
		})
		local dots: { Frame } = {}
		if pips then
			local holder = UIKit.New("Frame", {
				BackgroundTransparency = 1, Position = UDim2.new(0, 164, 0.5, 8), Size = UDim2.new(1, -164 - right, 0, 8), Parent = frame,
			}, { UIKit.List({ FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 6) }) })
			for level = 1, VehicleMath.MAX_LEVEL do
				dots[level] = UIKit.New("Frame", {
					Size = UDim2.fromOffset(26, 7), LayoutOrder = level, BackgroundColor3 = Theme.Colors.SurfaceAlt, Parent = holder,
				}, { UIKit.Corner(4) })
			end
		end
		rows[stat] = {
			Frame = frame,
			Set = function(vehicleId, level)
				local value = VehicleMath.Value(vehicleId, stat, level)
				local text = if stat == "Speed" then `{VehicleMath.ToKmh(value)} km/h` else string.format("%.0f", value)
				setBar(VehicleMath.BarFraction(stat, value), text)
				for l, dot in dots do
					dot.BackgroundColor3 = if l <= level then info.Color else Theme.Colors.SurfaceAlt
				end
			end,
		}
	end
	return rows
end

return StatRows
