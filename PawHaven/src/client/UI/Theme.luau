--!strict
-- Visual constants of the interface. Use these instead of literal colors and sizes.
local Theme = {
	Colors = {
		Background = Color3.fromRGB(255, 251, 243), -- warm paper: window body
		Surface = Color3.fromRGB(255, 255, 255), -- cards
		SurfaceAlt = Color3.fromRGB(243, 236, 224), -- wells, inactive tabs
		Text = Color3.fromRGB(62, 48, 74),
		TextSoft = Color3.fromRGB(134, 120, 146),
		TextOnColor = Color3.fromRGB(255, 255, 255),
		Primary = Color3.fromRGB(255, 122, 89), -- coral
		Secondary = Color3.fromRGB(64, 178, 191), -- lagoon
		Success = Color3.fromRGB(78, 190, 112),
		Danger = Color3.fromRGB(233, 84, 94),
		Warning = Color3.fromRGB(250, 183, 62),
		Cash = Color3.fromRGB(78, 190, 112),
		Gems = Color3.fromRGB(150, 104, 240),
		Neon = Color3.fromRGB(90, 235, 255),
		Mega = Color3.fromRGB(255, 96, 208),
		Disabled = Color3.fromRGB(196, 189, 201),
		Shade = Color3.fromRGB(38, 26, 50),
		Ink = Color3.fromRGB(58, 42, 76), -- outline of windows and symbols
	},
	-- header colour of each window; everything else uses Secondary
	Accents = {
		Inventory = Color3.fromRGB(255, 122, 89), Backpack = Color3.fromRGB(255, 122, 89), PetDetails = Color3.fromRGB(255, 122, 89),
		PetShop = Color3.fromRGB(255, 122, 89), Journal = Color3.fromRGB(255, 122, 89), Fusion = Color3.fromRGB(233, 92, 190),
		Main = Color3.fromRGB(255, 104, 160), Shop = Color3.fromRGB(255, 104, 160), Daily = Color3.fromRGB(245, 160, 40),
		Tasks = Color3.fromRGB(245, 160, 40), EggShop = Color3.fromRGB(245, 160, 40), Housing = Color3.fromRGB(66, 178, 100),
		FurnitureShop = Color3.fromRGB(66, 178, 100), Trade = Color3.fromRGB(140, 96, 232), Album = Color3.fromRGB(140, 96, 232),
		TradeHistory = Color3.fromRGB(140, 96, 232), Vehicles = Color3.fromRGB(66, 146, 240), VehicleShop = Color3.fromRGB(66, 146, 240),
		Profile = Color3.fromRGB(66, 146, 240), Settings = Color3.fromRGB(116, 104, 140),
	} :: { [string]: Color3 },
	Fonts = {
		Title = Font.new("rbxasset://fonts/families/FredokaOne.json", Enum.FontWeight.Regular),
		Bold = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.Bold),
		Body = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.Medium),
	},
	TextSize = { Title = 28, Heading = 21, Body = 17, Small = 14 },
	Corner = { Window = 24, Card = 16, Button = 14, Pill = 999 },
	Padding = 12,
	Tween = {
		Fast = TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		Normal = TweenInfo.new(0.22, Enum.EasingStyle.Quint, Enum.EasingDirection.Out),
		Bounce = TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
	},
	-- DisplayOrder of ScreenGuis
	Layer = { World = 0, Hud = 10, Menu = 20, Overlay = 30, Dialog = 40, Toast = 50 },
}

return Theme
