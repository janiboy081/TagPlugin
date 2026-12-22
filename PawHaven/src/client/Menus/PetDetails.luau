--!strict
-- Everything about one pet. args: { Uid }
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Client = script.Parent.Parent
local Shared = ReplicatedStorage.Shared

local Catalog = require(Shared.Config.Catalog)
local ClientData = require(Client.ClientData)
local Live = require(Client.UI.Pet.Live)
local MenuController = require(Client.MenuController)
local ModelPreview = require(Shared.Builders.ModelPreview)
local Needs = require(Shared.Config.Needs)
local PetActions = require(Client.UI.Pet.PetActions)
local PetCard = require(Client.UI.Pet.PetCard)
local PetInfo = require(Client.UI.Pet.PetInfo)
local PetMath = require(Shared.PetMath)
local PetRules = require(Shared.PetRules)
local Popup = require(Client.UI.Pet.Popup)
local Theme = require(Client.UI.Theme)
local Toast = require(Client.Toast)
local Types = require(Shared.Types)
local UIKit = require(Client.UI.UIKit)

local WIDTH, HEIGHT = 880, 536
local LEFT = 330
local RIGHT = WIDTH - LEFT - 20
local WHITE = Color3.new(1, 1, 1)

type PetData = Types.PetData

local function sectionTitle(parent: Instance, y: number, text: string)
	UIKit.Text({
		Text = text,
		FontFace = Theme.Fonts.Title,
		TextSize = 17,
		Position = UDim2.fromOffset(0, y),
		Size = UDim2.new(1, 0, 0, 22),
		Parent = parent,
	})
end

local function timeline(parent: Instance, y: number, xp: number)
	local age = PetMath.Age(xp)
	local count = #PetMath.Ages
	local step = RIGHT / count
	local holder = UIKit.New("Frame", {
		Name = "Timeline",
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(0, y),
		Size = UDim2.fromOffset(RIGHT, 60),
		Parent = parent,
	})
	UIKit.Panel({
		BackgroundColor3 = Theme.Colors.SurfaceAlt,
		Position = UDim2.fromOffset(step / 2, 11),
		Size = UDim2.fromOffset(step * (count - 1), 8),
		Parent = holder,
	})
	if age > 1 then
		UIKit.Panel({
			BackgroundColor3 = Theme.Colors.Success,
			Position = UDim2.fromOffset(step / 2, 11),
			Size = UDim2.fromOffset(step * (age - 1), 8),
			ZIndex = 2,
			Parent = holder,
		})
	end
	for i, stage in PetMath.Ages do
		local reached = i <= age
		PetCard.Pill({
			Text = if i < age then "✓" else tostring(stage.Level),
			TextSize = 14,
			TextColor3 = if reached then Theme.Colors.TextOnColor else Theme.Colors.TextSoft,
			Color = if i == age then Theme.Colors.Primary elseif reached then Theme.Colors.Success else Theme.Colors.SurfaceAlt,
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.fromOffset(step * (i - 0.5), 0),
			Size = UDim2.fromOffset(30, 30),
			ZIndex = 3,
			Parent = holder,
		})
		UIKit.Text({
			Style = "Small",
			Text = stage.Name,
			TextSize = 12,
			FontFace = if i == age then Theme.Fonts.Bold else Theme.Fonts.Body,
			TextColor3 = if i == age then Theme.Colors.Text else Theme.Colors.TextSoft,
			TextWrapped = false,
			TextXAlignment = Enum.TextXAlignment.Center,
			Position = UDim2.fromOffset(step * (i - 1), 34),
			Size = UDim2.fromOffset(step, 18),
			Parent = holder,
		})
	end
end

local function factCard(parent: Instance, x: number, y: number, width: number, icon: string, title: string, value: string)
	local card = UIKit.Panel({
		BackgroundColor3 = Theme.Colors.Surface,
		Position = UDim2.fromOffset(x, y),
		Size = UDim2.fromOffset(width, 58),
		Parent = parent,
	})
	UIKit.Text({ Text = icon, TextSize = 28, TextXAlignment = Enum.TextXAlignment.Center, Position = UDim2.fromOffset(6, 9), Size = UDim2.fromOffset(40, 40), Parent = card })
	UIKit.Text({ Style = "Small", Text = title, TextSize = 13, TextWrapped = false, Position = UDim2.fromOffset(50, 9), Size = UDim2.fromOffset(width - 56, 18), Parent = card })
	UIKit.Text({
		Text = value,
		FontFace = Theme.Fonts.Bold,
		TextSize = 15,
		TextWrapped = false,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Position = UDim2.fromOffset(50, 28),
		Size = UDim2.fromOffset(width - 56, 20),
		Parent = card,
	})
end

-- Right column: facts that change with level and needs.
local function buildInfo(info: Frame, pet: PetData)
	info:ClearAllChildren()
	local def = PetInfo.Species(pet.Id)
	local rarity = PetInfo.Rarity(pet.Id)
	local level = PetMath.Level(pet.Xp)

	UIKit.Text({ Style = "Heading", Text = def.Name, TextWrapped = false, TextTruncate = Enum.TextTruncate.AtEnd, Size = UDim2.fromOffset(RIGHT - 240, 28), Parent = info })
	PetCard.Pill({ Text = rarity.Name, Color = rarity.Color, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, 2), Size = UDim2.fromOffset(118, 24), Parent = info })
	PetCard.Pill({
		Text = PetInfo.KindNames[pet.Kind],
		Color = PetInfo.KindColors[pet.Kind],
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -126, 0, 2),
		Size = UDim2.fromOffset(98, 24),
		Parent = info,
	})
	UIKit.Text({
		Text = def.Description,
		TextColor3 = Theme.Colors.TextSoft,
		TextSize = 16,
		TextYAlignment = Enum.TextYAlignment.Top,
		Position = UDim2.fromOffset(0, 32),
		Size = UDim2.new(1, 0, 0, 38),
		Parent = info,
	})

	-- level and age
	sectionTitle(info, 74, `Level {level}` .. (if level >= PetMath.MAX_LEVEL then " · ausgewachsen" else ` von {PetMath.MAX_LEVEL}`))
	local bar, set = UIKit.ProgressBar({ Name = "LevelBar", Color = Theme.Colors.Primary, Position = UDim2.fromOffset(0, 100), Size = UDim2.new(1, 0, 0, 22), Parent = info })
	bar.Name = "LevelBar"
	local progress = PetMath.LevelProgress(pet.Xp)
	local needed = PetMath.XpForLevel(level)
	set(progress, if level >= PetMath.MAX_LEVEL then "Höchstes Level erreicht!" else `{math.floor(progress * needed + 0.5)} / {needed} Erfahrung`)
	timeline(info, 134, pet.Xp)

	-- needs
	sectionTitle(info, 198, "Bedürfnisse")
	local needs = ClientData.Get().Needs[pet.Uid] or {}
	local active: { { Id: string, State: Types.NeedState } } = {}
	for needId, needState in needs do
		if Needs[needId] then
			table.insert(active, { Id = needId, State = needState })
		end
	end
	table.sort(active, function(a: any, b: any): boolean
		return a.State.StartedAt < b.State.StartedAt
	end)
	if #active == 0 then
		local calm = UIKit.Panel({ BackgroundColor3 = Theme.Colors.Success:Lerp(WHITE, 0.82), Position = UDim2.fromOffset(0, 226), Size = UDim2.new(1, 0, 0, 60), Parent = info })
		UIKit.Text({
			Text = if ClientData.Get().EquippedPets[pet.Uid]
				then "💚 Rundum glücklich! Gerade fehlt nichts."
				else "💤 Ruht sich aus. Nimm dein Tier mit, um es großzuziehen.",
			TextSize = 16,
			TextXAlignment = Enum.TextXAlignment.Center,
			Position = UDim2.fromOffset(12, 0),
			Size = UDim2.new(1, -24, 1, 0),
			Parent = calm,
		})
	else
		local scroll = UIKit.Scroll({ Name = "Needs", Position = UDim2.fromOffset(0, 220), Size = UDim2.new(1, 0, 0, 172), Parent = info })
		UIKit.List({ Padding = UDim.new(0, 6) }).Parent = scroll
		for i, need in active do
			local needDef = Needs[need.Id]
			local row = UIKit.Panel({ BackgroundColor3 = needDef.Color:Lerp(WHITE, 0.8), Size = UDim2.new(1, 0, 0, 48), Radius = 12, LayoutOrder = i, Parent = scroll })
			UIKit.Text({ Text = needDef.Icon, TextSize = 26, TextXAlignment = Enum.TextXAlignment.Center, Position = UDim2.fromOffset(4, 4), Size = UDim2.fromOffset(40, 40), Parent = row })
			UIKit.Text({ Text = needDef.Name, FontFace = Theme.Fonts.Bold, TextSize = 15, TextWrapped = false, Position = UDim2.fromOffset(48, 5), Size = UDim2.new(1, -190, 0, 19), Parent = row })
			UIKit.Text({ Style = "Small", Text = needDef.Hint, TextSize = 13, TextWrapped = false, TextTruncate = Enum.TextTruncate.AtEnd, Position = UDim2.fromOffset(48, 25), Size = UDim2.new(1, -190, 0, 18), Parent = row })
			local _, setNeed = UIKit.ProgressBar({ Color = needDef.Color, BackgroundColor3 = Theme.Colors.Surface, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -12, 0.5, 0), Size = UDim2.fromOffset(120, 16), Parent = row })
			setNeed(need.State.Progress or 0, nil)
		end
	end

	-- traits
	sectionTitle(info, 402, "Das mag " .. PetInfo.DisplayName(pet))
	local food = Catalog.Get(def.FavoriteFood)
	local favoriteNeed = Needs[def.FavoriteNeed]
	local third = (RIGHT - 20) / 3
	factCard(info, 0, 430, third, if food then food.Icon else "🍽️", "Leibspeise (2x)", if food then food.Name else "-")
	factCard(info, third + 10, 430, third, if favoriteNeed then favoriteNeed.Icon else "💛", "Liebt (+50 %)", if favoriteNeed then favoriteNeed.Name else "-")
	factCard(info, (third + 10) * 2, 430, third, "⭐", "Lerntempo", `{math.floor(def.XpRate * 100 + 0.5)} %`)
	UIKit.Text({
		Style = "Small",
		Text = `Bei dir seit {os.date("%d.%m.%Y", pet.ObtainedAt)}`,
		TextXAlignment = Enum.TextXAlignment.Right,
		Position = UDim2.fromOffset(0, 500),
		Size = UDim2.new(1, 0, 0, 20),
		Parent = info,
	})
end

local function open(content: Frame, maid: any, args: any?)
	local uid: string? = if type(args) == "table" then args.Uid else nil
	local function current(): PetData?
		local pet = if uid then ClientData.Get().Pets[uid] else nil
		return if pet and PetInfo.Species(pet.Id) then pet else nil
	end
	local first = current()
	if not uid or not first then
		UIKit.Text({
			Text = "🐾 Dieses Tier ist nicht mehr bei dir.",
			TextXAlignment = Enum.TextXAlignment.Center,
			Position = UDim2.fromScale(0, 0.4),
			Size = UDim2.new(1, 0, 0, 40),
			Parent = content,
		})
		UIKit.Button({
			Text = "Zum Inventar",
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, 0, 0.4, 56),
			Size = UDim2.fromOffset(200, 46),
			Parent = content,
			OnClick = function()
				MenuController.Open("Inventory", { Tab = "Pets" })
			end,
		})
		return
	end

	local left = UIKit.New("Frame", { Name = "Left", BackgroundTransparency = 1, Size = UDim2.fromOffset(LEFT, HEIGHT), Parent = content })
	local info = UIKit.New("Frame", { Name = "Info", BackgroundTransparency = 1, Position = UDim2.fromOffset(LEFT + 20, 0), Size = UDim2.fromOffset(RIGHT, HEIGHT), Parent = content }) :: Frame

	local rarity = PetInfo.Rarity(first.Id)
	local stage = UIKit.Panel({
		Name = "Preview",
		BackgroundColor3 = rarity.Color:Lerp(WHITE, 0.7),
		Size = UDim2.fromOffset(LEFT, 278),
		Radius = 20,
		Parent = left,
	})
	UIKit.New("UIGradient", { Rotation = 90, Color = ColorSequence.new(WHITE, rarity.Color:Lerp(WHITE, 0.45)), Parent = stage })
	local preview: ViewportFrame? = nil
	local previewKey = ""

	UIKit.Button({
		Name = "Back",
		Text = "‹",
		TextSize = 28,
		Color = Theme.Colors.Surface,
		TextColor3 = Theme.Colors.Text,
		Position = UDim2.fromOffset(10, 10),
		Size = UDim2.fromOffset(44, 44),
		ZIndex = 3,
		Parent = stage,
		OnClick = function()
			MenuController.Open("Inventory", { Tab = "Pets" })
		end,
	})
	local star = UIKit.Button({
		Name = "Favorite",
		Text = "☆",
		TextSize = 26,
		Color = Theme.Colors.Surface,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -10, 0, 10),
		Size = UDim2.fromOffset(44, 44),
		ZIndex = 3,
		Parent = stage,
		OnClick = function()
			local pet = current()
			if pet then
				Toast.Call("Pet_Favorite", uid, not (pet.Favorite == true))
			end
		end,
	})

	-- name
	local nameBox = UIKit.TextInput({
		Name = "NameBox",
		FontFace = Theme.Fonts.Title,
		TextSize = 20,
		Text = PetInfo.DisplayName(first),
		PlaceholderText = PetInfo.Species(first.Id).Name,
		Position = UDim2.fromOffset(0, 288),
		Size = UDim2.fromOffset(LEFT - 60, 46),
		Parent = left,
	})
	local saving = false
	local function saveName()
		local pet = current()
		if saving or not pet or nameBox.Text == PetInfo.DisplayName(pet) then
			return
		end
		saving = true
		local ok, result = Toast.Call("Pet_Rename", uid, nameBox.Text:sub(1, 60))
		saving = false
		if ok then
			Toast.Show(`Dein Tier heißt jetzt {result}.`, "success")
		end
		local now = current()
		if now then
			nameBox.Text = PetInfo.DisplayName(now)
		end
	end
	maid:Add(nameBox.FocusLost:Connect(function(enter)
		if enter then
			saveName()
		end
	end))
	UIKit.Button({
		Name = "Rename",
		Text = "✏️",
		Color = Theme.Colors.Secondary,
		Position = UDim2.fromOffset(LEFT - 52, 288),
		Size = UDim2.fromOffset(52, 46),
		Parent = left,
		OnClick = saveName,
	})

	-- actions
	local half = (LEFT - 10) / 2
	local equip = UIKit.Button({
		Name = "Equip",
		Text = "",
		Position = UDim2.fromOffset(0, 344),
		Size = UDim2.fromOffset(LEFT, 48),
		Parent = left,
		OnClick = function()
			if ClientData.Get().EquippedPets[uid] then
				PetActions.Unequip(uid)
			else
				PetActions.Equip(uid)
			end
		end,
	})
	local function needsEquipped(action: (PetData) -> ()): () -> ()
		return function()
			local pet = current()
			if not pet then
				return
			elseif not ClientData.Get().EquippedPets[uid] then
				Toast.Show("Nimm dein Tier zuerst mit.", "info")
				return
			end
			action(pet)
		end
	end
	UIKit.Button({
		Text = "🍎 Füttern",
		Color = Theme.Colors.Success,
		Position = UDim2.fromOffset(0, 402),
		Size = UDim2.fromOffset(half, 46),
		Parent = left,
		OnClick = needsEquipped(function(pet)
			Popup.Feed(content, ClientData.Get(), pet)
		end),
	})
	UIKit.Button({
		Text = "🎪 Tricks",
		Color = Theme.Colors.Warning,
		Position = UDim2.fromOffset(half + 10, 402),
		Size = UDim2.fromOffset(half, 46),
		Parent = left,
		OnClick = needsEquipped(function(pet)
			Popup.Tricks(content, pet)
		end),
	})
	local fusion = UIKit.Button({
		Name = "Fusion",
		Text = "✨ Neon-Labor",
		Position = UDim2.fromOffset(0, 458),
		Size = UDim2.fromOffset(half, 46),
		Parent = left,
		OnClick = function()
			MenuController.Open("Fusion", { Uid = uid })
		end,
	})
	UIKit.Button({
		Text = "🍃 Freilassen",
		Color = Theme.Colors.SurfaceAlt,
		TextColor3 = Theme.Colors.Danger,
		Position = UDim2.fromOffset(half + 10, 458),
		Size = UDim2.fromOffset(half, 46),
		Parent = left,
		OnClick = function()
			local pet = current()
			if not pet then
				return
			elseif pet.Favorite then
				Toast.Show("Favoriten können nicht freigelassen werden.", "info")
				return
			end
			local name = PetInfo.DisplayName(pet)
			if UIKit.Confirm(`{name} freilassen?`, `{name} zieht in die weite Welt und kommt nicht zurück. Möchtest du das wirklich?`, "Freilassen", true) then
				local ok, message = Toast.Call("Pet_Release", uid)
				if ok then
					Toast.Show(if type(message) == "string" then message else `{name} wurde freigelassen.`, "info")
				end
			end
		end,
	})

	local leaving = false
	local function render()
		local pet = current()
		if not pet then
			if not leaving then
				leaving = true
				MenuController.Open("Inventory", { Tab = "Pets" })
			end
			return
		end
		local key = `{pet.Id}|{pet.Kind}|{PetMath.Age(pet.Xp)}`
		if key ~= previewKey then
			previewKey = key
			if preview then
				preview:Destroy()
			end
			preview = UIKit.ModelView(
				{ Position = UDim2.fromOffset(20, 14), Size = UDim2.fromOffset(LEFT - 40, 250), Parent = stage },
				ModelPreview.For(pet.Id, { Kind = pet.Kind, Age = PetMath.Age(pet.Xp) }),
				true
			)
		end
		local equipped = ClientData.Get().EquippedPets[uid] == true
		star.Text = if pet.Favorite then "⭐" else "☆"
		star.TextColor3 = Theme.Colors.Warning
		equip.Text = if equipped then "Ausruhen lassen" else "🐾 Mitnehmen"
		equip.BackgroundColor3 = if equipped then Theme.Colors.TextSoft else Theme.Colors.Primary
		UIKit.SetEnabled(fusion, PetRules.NextKind[pet.Kind] ~= nil, Theme.Colors.Mega)
		buildInfo(info, pet)
	end
	Live.Watch(maid, { "Pets", "EquippedPets", "Needs" }, render)
	render()
end

local Menu = {}

function Menu.Init()
	MenuController.Register({
		Name = "PetDetails",
		Title = "Haustier",
		Icon = "🐾",
		Size = Vector2.new(WIDTH + 40, HEIGHT + 84),
		Open = open,
	})
end

return Menu
