--!strict
-- Small picker that opens above a menu (or next to the HUD): title, grid of options, empty hint.
local PetInfo = require(script.Parent.PetInfo)
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local PetMath = require(ReplicatedStorage.Shared.PetMath)
local Theme = require(script.Parent.Parent.Theme)
local Toast = require(script.Parent.Parent.Parent.Toast)
local Tricks = require(ReplicatedStorage.Shared.Config.Tricks)
local Types = require(ReplicatedStorage.Shared.Types)
local UIKit = require(script.Parent.Parent.UIKit)

export type Option = {
	Icon: string,
	Title: string,
	Note: string?,
	Highlight: boolean?,
	Locked: string?, -- reason; shown as a toast
	OnClick: () -> (),
}

export type Config = {
	Parent: Instance,
	Title: string,
	Empty: string,
	Options: { Option },
	Position: UDim2?, -- centre of the panel, default: middle of the parent
	Backdrop: boolean?, -- default true
	OnClose: (() -> ())?,
}

local OPTION_SIZE = Vector2.new(108, 104)

local Popup = {}

-- Returns a function that closes the popup.
function Popup.Open(config: Config): () -> ()
	local holder = UIKit.New("Frame", {
		Name = "Popup",
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		ZIndex = 50,
		Parent = config.Parent,
	})
	local closed = false
	local function close()
		if closed then
			return
		end
		closed = true
		holder:Destroy()
		if config.OnClose then
			config.OnClose()
		end
	end
	if config.Backdrop ~= false then
		local backdrop = UIKit.New("TextButton", {
			Name = "Backdrop",
			Text = "",
			AutoButtonColor = false,
			BackgroundColor3 = Theme.Colors.Background,
			BackgroundTransparency = 0.25,
			Size = UDim2.fromScale(1, 1),
			Parent = holder,
		})
		backdrop.Activated:Connect(close)
	end

	local columns = math.clamp(#config.Options, 3, 4)
	local rows = math.clamp(math.ceil(#config.Options / columns), 1, 2)
	local width = columns * (OPTION_SIZE.X + 10) - 10 + 20 + 28
	local height = 14 + 40 + 8 + rows * (OPTION_SIZE.Y + 10) - 10 + 12 + 14
	local panel = UIKit.Panel({
		Name = "Panel",
		Active = true,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = config.Position or UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(width, height),
		Radius = 20,
		Stroke = Theme.Colors.Secondary,
		ZIndex = 2,
		Parent = holder,
	})
	UIKit.Text({
		Style = "Heading",
		Text = config.Title,
		TextWrapped = false,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Position = UDim2.fromOffset(18, 14),
		Size = UDim2.new(1, -80, 0, 40),
		Parent = panel,
	})
	UIKit.Button({
		Name = "ClosePopup",
		Text = "✕",
		Color = Theme.Colors.SurfaceAlt,
		TextColor3 = Theme.Colors.Text,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -14, 0, 14),
		Size = UDim2.fromOffset(40, 40),
		Parent = panel,
		OnClick = close,
	})
	if #config.Options == 0 then
		UIKit.Text({
			Text = config.Empty,
			TextColor3 = Theme.Colors.TextSoft,
			TextXAlignment = Enum.TextXAlignment.Center,
			Position = UDim2.fromOffset(18, 62),
			Size = UDim2.new(1, -36, 1, -76),
			Parent = panel,
		})
	else
		local scroll = UIKit.Scroll({
			Position = UDim2.fromOffset(14, 62),
			Size = UDim2.new(1, -28, 1, -76),
			Parent = panel,
		})
		UIKit.Grid(UDim2.fromOffset(OPTION_SIZE.X, OPTION_SIZE.Y), 10).Parent = scroll
		for i, option in config.Options do
			local button = UIKit.Button({
				Name = "Option",
				Text = "",
				Color = if option.Locked
					then Theme.Colors.SurfaceAlt
					elseif option.Highlight then Theme.Colors.Warning:Lerp(Color3.new(1, 1, 1), 0.65)
					else Theme.Colors.Secondary:Lerp(Color3.new(1, 1, 1), 0.82),
				LayoutOrder = i,
				Parent = scroll,
				OnClick = function()
					if option.Locked then
						Toast.Show(option.Locked, "info")
						return
					end
					close()
					option.OnClick()
				end,
			})
			UIKit.Text({
				Text = if option.Locked then "🔒" else option.Icon,
				TextSize = 32,
				TextXAlignment = Enum.TextXAlignment.Center,
				Position = UDim2.fromOffset(0, 8),
				Size = UDim2.new(1, 0, 0, 40),
				Parent = button,
			})
			UIKit.Text({
				Text = option.Title,
				FontFace = Theme.Fonts.Bold,
				TextSize = 15,
				TextWrapped = false,
				TextTruncate = Enum.TextTruncate.AtEnd,
				TextXAlignment = Enum.TextXAlignment.Center,
				Position = UDim2.fromOffset(4, 52),
				Size = UDim2.new(1, -8, 0, 20),
				Parent = button,
			})
			UIKit.Text({
				Style = "Small",
				Text = option.Note or "",
				TextSize = 13,
				TextWrapped = false,
				TextTruncate = Enum.TextTruncate.AtEnd,
				TextXAlignment = Enum.TextXAlignment.Center,
				Position = UDim2.fromOffset(4, 74),
				Size = UDim2.new(1, -8, 0, 18),
				Parent = button,
			})
		end
	end
	local scale = UIKit.New("UIScale", { Scale = 0.85, Parent = panel })
	UIKit.Tween(scale, Theme.Tween.Bounce, { Scale = 1 })
	return close
end

-- Food and toys from the inventory for one pet; the favourite food comes first.
function Popup.Feed(parent: Instance, data: Types.PlayerData, pet: Types.PetData): () -> ()
	local def = PetInfo.Species(pet.Id)
	local options: { Option } = {}
	for _, item in PetInfo.Items(data, { "Food", "Toy" }) do
		local favorite = item.Entry.Id == def.FavoriteFood
		table.insert(options, if favorite then 1 else #options + 1, {
			Icon = item.Entry.Icon,
			Title = item.Entry.Name,
			Note = (if favorite then "💛 " else "") .. "x" .. item.Count,
			Highlight = favorite,
			OnClick = function()
				Toast.Call("Pet_UseItem", pet.Uid, item.Entry.Id)
			end,
		})
	end
	return Popup.Open({
		Parent = parent,
		Title = "Was möchtest du geben?",
		Empty = "Du hast gerade kein Futter und kein Spielzeug. Im Supermarkt findest du Nachschub!",
		Options = options,
	})
end

function Popup.Tricks(parent: Instance, pet: Types.PetData, position: UDim2?, backdrop: boolean?, onClose: (() -> ())?): () -> ()
	local age = PetMath.Age(pet.Xp)
	local options: { Option } = {}
	for _, trick in Tricks.List do
		local stage = PetMath.Ages[trick.MinAge]
		table.insert(options, {
			Icon = trick.Icon,
			Title = trick.Name,
			Note = if age < trick.MinAge then `ab Level {stage.Level}` else "",
			Locked = if age < trick.MinAge
				then `{trick.Name} lernt dein Tier ab Level {stage.Level} ({stage.Name}).`
				else nil,
			OnClick = function()
				Toast.Call("Pet_Trick", pet.Uid, trick.Id)
			end,
		})
	end
	return Popup.Open({
		Parent = parent,
		Title = "Tricks",
		Empty = "Noch keine Tricks.",
		Options = options,
		Position = position,
		Backdrop = backdrop,
		OnClose = onClose,
	})
end

return Popup
