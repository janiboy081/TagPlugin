--!strict
-- "Choose one" layer above a menu: title, search field and a grid. The caller builds the tiles.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Client = script.Parent.Parent
local Maid = require(ReplicatedStorage.Shared.Util.Maid)
local PetInfo = require(Client.UI.Pet.PetInfo)
local Theme = require(Client.UI.Theme)
local UIKit = require(Client.UI.UIKit)
local VirtualGrid = require(Client.UI.Pet.VirtualGrid)

export type Entry = { Key: string, Name: string, Value: any }
export type Config = {
	Title: string,
	Empty: string,
	Entries: { Entry },
	Build: (value: any, props: { [string]: any }, onClick: () -> ()) -> GuiObject,
	OnPick: (value: any) -> (), -- the popup is already closed
}

local PickPopup = {}

-- Returns a close function. Also closes when parent goes away.
function PickPopup.Open(parent: Instance, config: Config): () -> ()
	local maid = Maid.new()
	local backdrop = UIKit.New("TextButton", {
		Name = "Pick", Text = "", AutoButtonColor = false, BackgroundColor3 = Theme.Colors.Shade, BackgroundTransparency = 0.5,
		Size = UDim2.fromScale(1, 1), ZIndex = 40, Parent = parent,
	}, { UIKit.Corner(Theme.Corner.Window) }) :: TextButton
	local closed = false
	local function close()
		if not closed then
			closed = true
			maid:Clean()
			backdrop:Destroy()
		end
	end
	backdrop.Activated:Connect(close)
	backdrop.Destroying:Connect(function()
		if not closed then
			closed = true
			maid:Clean()
		end
	end)
	local panel = UIKit.Panel({
		Name = "Panel", Active = true, BackgroundColor3 = Theme.Colors.Background, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(620, 440), Radius = Theme.Corner.Window, Parent = backdrop,
	})
	UIKit.Text({
		Style = "Heading", Text = config.Title, TextWrapped = false, TextTruncate = Enum.TextTruncate.AtEnd,
		Position = UDim2.fromOffset(20, 16), Size = UDim2.fromOffset(300, 34), Parent = panel,
	})
	local input = UIKit.TextInput({
		Name = "Search", PlaceholderText = "Suchen ...", Position = UDim2.fromOffset(330, 14), Size = UDim2.fromOffset(212, 40), Parent = panel,
	})
	UIKit.Button({
		Name = "ClosePick", Text = "✕", Color = Theme.Colors.Danger, Position = UDim2.fromOffset(556, 14), Size = UDim2.fromOffset(48, 40),
		Parent = panel, OnClick = close,
	})
	local empty = UIKit.Text({
		Name = "Empty", Text = config.Empty, TextColor3 = Theme.Colors.TextSoft, TextXAlignment = Enum.TextXAlignment.Center,
		Position = UDim2.fromOffset(60, 160), Size = UDim2.fromOffset(500, 90), Parent = panel,
	})
	local grid = VirtualGrid.new(maid, {
		Parent = panel,
		Position = UDim2.fromOffset(10, 64),
		Size = Vector2.new(600, 366),
		Cell = Vector2.new(108, 108),
		Gap = 8,
		Key = function(entry: Entry)
			return entry.Key
		end,
		Signature = function(entry: Entry)
			return entry.Key
		end,
		Build = function(entry: Entry, props)
			return config.Build(entry.Value, props, function()
				close()
				config.OnPick(entry.Value)
			end)
		end,
	})
	local function render()
		local wanted = PetInfo.Lower(input.Text:match("^%s*(.-)%s*$") or "")
		local list: { Entry } = {}
		for _, entry in config.Entries do
			if wanted == "" or PetInfo.Lower(entry.Name):find(wanted, 1, true) then
				table.insert(list, entry)
			end
		end
		grid.SetItems(list)
		empty.Visible = #list == 0
	end
	input:GetPropertyChangedSignal("Text"):Connect(render)
	render()
	return close
end

return PickPopup
