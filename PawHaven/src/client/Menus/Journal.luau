--!strict
-- Collection book: every species by origin, silhouettes for undiscovered ones, collected kinds.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Client = script.Parent.Parent
local Shared = ReplicatedStorage.Shared

local Catalog = require(Shared.Config.Catalog)
local ClientData = require(Client.ClientData)
local Live = require(Client.UI.Pet.Live)
local MenuController = require(Client.MenuController)
local ModelPreview = require(Shared.Builders.ModelPreview)
local Needs = require(Shared.Config.Needs)
local PetCard = require(Client.UI.Pet.PetCard)
local PetInfo = require(Client.UI.Pet.PetInfo)
local Pets = require(Shared.Config.Pets)
local Theme = require(Client.UI.Theme)
local UIKit = require(Client.UI.UIKit)

local WIDTH, HEIGHT = 1060, 576
local SIDE = 280
local LIST = WIDTH - SIDE - 14
local KINDS = { "Normal", "Neon", "Mega" }
local WHITE = Color3.new(1, 1, 1)
local SHADOW = Color3.fromRGB(78, 66, 92)

local Journal = {}

-- origin id -> pet ids, common ones first. Unknown origins would still show up under their own id.
function Journal.Groups(): { { Id: string, Name: string, Icon: string, Pets: { string } } }
	local byOrigin: { [string]: { string } } = {}
	for petId, def in Pets do
		byOrigin[def.Origin] = byOrigin[def.Origin] or {}
		table.insert(byOrigin[def.Origin], petId)
	end
	local out = {}
	local function add(id: string, name: string, icon: string)
		local list = byOrigin[id]
		if not list then
			return
		end
		byOrigin[id] = nil
		table.sort(list, function(a: string, b: string): boolean
			local ra, rb = PetInfo.Rarity(a).Rank, PetInfo.Rarity(b).Rank
			if ra ~= rb then
				return ra < rb
			end
			return Pets[a].Name < Pets[b].Name
		end)
		table.insert(out, { Id = id, Name = name, Icon = icon, Pets = list })
	end
	for _, origin in PetInfo.Origins do
		add(origin.Id, origin.Name, origin.Icon)
	end
	for id in table.clone(byOrigin) do
		add(id, id, "🐾")
	end
	return out
end

-- Collected species per kind among petIds.
function Journal.Progress(journal: { [string]: { [string]: boolean } }, petIds: { string }): { [string]: number }
	local out: { [string]: number } = { Any = 0, Normal = 0, Neon = 0, Mega = 0 }
	for _, petId in petIds do
		local kinds = journal[petId]
		if kinds then
			out.Any += 1
			for _, kind in KINDS do
				if kinds[kind] then
					out[kind] += 1
				end
			end
		end
	end
	return out
end

-- Turns a preview model into a flat shadow.
local function silhouette(model: Model?): Model?
	if model then
		for _, part in model:GetDescendants() do
			if part:IsA("BasePart") then
				part.Color = SHADOW
				part.Material = Enum.Material.SmoothPlastic
				part.Reflectance = 0
			elseif part:IsA("Decal") or part:IsA("Light") or part:IsA("ParticleEmitter") then
				part:Destroy()
			end
		end
	end
	return model
end

local function preview(petId: string, found: boolean, kind: string?): Model?
	local model = ModelPreview.For(petId, { Kind = kind, Age = 6 })
	return if found then model else silhouette(model)
end

local function kindDots(parent: Instance, y: number, size: number, gap: number, kinds: { [string]: boolean })
	local total = #KINDS * size + (#KINDS - 1) * gap
	for i, kind in KINDS do
		local has = kinds[kind] == true
		PetCard.Pill({
			Name = "Kind_" .. kind,
			Text = if kind == "Mega" then "M" elseif kind == "Neon" then "N" else "✓",
			TextSize = size - 9,
			TextColor3 = if has then Theme.Colors.TextOnColor else Theme.Colors.Disabled,
			Color = if not has then Theme.Colors.SurfaceAlt elseif kind == "Normal" then Theme.Colors.Success else PetInfo.KindColors[kind],
			Position = UDim2.new(0.5, -total / 2 + (i - 1) * (size + gap), 0, y),
			Size = UDim2.fromOffset(size, size),
			Parent = parent,
		})
	end
end

local function buildCard(petId: string, kinds: { [string]: boolean }?, active: boolean, onClick: () -> ()): TextButton
	local found = kinds ~= nil
	local rarity = PetInfo.Rarity(petId)
	local card = UIKit.New("TextButton", {
		Name = "Species_" .. petId,
		Text = "",
		AutoButtonColor = false,
		BackgroundColor3 = if active then Theme.Colors.Secondary:Lerp(WHITE, 0.75) else Theme.Colors.Surface,
	}, { UIKit.Corner(Theme.Corner.Card), UIKit.Stroke(if found then rarity.Color else Theme.Colors.SurfaceAlt, 3) })
	local art = UIKit.Panel({
		BackgroundColor3 = if found then rarity.Color:Lerp(WHITE, 0.72) else Theme.Colors.SurfaceAlt,
		Position = UDim2.fromOffset(8, 8),
		Size = UDim2.new(1, -16, 0, 98),
		Radius = 12,
		Parent = card,
	})
	UIKit.ModelView({ Parent = art }, preview(petId, found))
	UIKit.Text({
		Text = if found then Pets[petId].Name else "???",
		FontFace = Theme.Fonts.Bold,
		TextSize = 15,
		TextWrapped = false,
		TextTruncate = Enum.TextTruncate.AtEnd,
		TextColor3 = if found then Theme.Colors.Text else Theme.Colors.TextSoft,
		TextXAlignment = Enum.TextXAlignment.Center,
		Position = UDim2.fromOffset(6, 109),
		Size = UDim2.new(1, -12, 0, 20),
		Parent = card,
	})
	kindDots(card, 133, 22, 6, kinds or {})
	UIKit.Interactive(card)
	card.Activated:Connect(onClick)
	return card
end

local function buildSide(side: Frame, petId: string, origin: string, kinds: { [string]: boolean }?)
	side:ClearAllChildren()
	UIKit.Corner(Theme.Corner.Card).Parent = side
	local def = Pets[petId]
	local rarity = PetInfo.Rarity(petId)
	local found = kinds ~= nil
	local best = if kinds and kinds.Mega then "Mega" elseif kinds and kinds.Neon then "Neon" else "Normal"
	local art = UIKit.Panel({
		BackgroundColor3 = rarity.Color:Lerp(WHITE, if found then 0.72 else 0.86),
		Position = UDim2.fromOffset(14, 14),
		Size = UDim2.new(1, -28, 0, 180),
		Parent = side,
	})
	UIKit.ModelView({ Parent = art }, preview(petId, found, best), true)
	UIKit.Text({
		Style = "Heading",
		Text = if found then def.Name else "Noch unentdeckt",
		TextXAlignment = Enum.TextXAlignment.Center,
		Position = UDim2.fromOffset(14, 200),
		Size = UDim2.new(1, -28, 0, 28),
		Parent = side,
	})
	PetCard.Pill({ Text = rarity.Name, Color = rarity.Color, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 232), Size = UDim2.fromOffset(124, 24), Parent = side })
	kindDots(side, 266, 30, 10, kinds or {})
	local text: string
	if found then
		local food, need = Catalog.Get(def.FavoriteFood), Needs[def.FavoriteNeed]
		text = `{def.Description}\n\n{if food then `{food.Icon} Leibspeise: {food.Name}` else ""}\n{if need then `{need.Icon} Am liebsten: {need.Name}` else ""}`
	elseif def.Origin == "shop" then
		text = "Dieses Tier wartet in der Tierhandlung auf dich."
	else
		text = `Dieses Tier schlüpft aus einem Ei der Gruppe „{origin}“. Brüte weiter, um es zu entdecken!`
	end
	UIKit.Text({
		Text = text,
		TextSize = 16,
		TextXAlignment = Enum.TextXAlignment.Center,
		TextYAlignment = Enum.TextYAlignment.Top,
		Position = UDim2.fromOffset(16, 308),
		Size = UDim2.new(1, -32, 1, -320),
		Parent = side,
	})
end

local lastTab: string? = nil

local function open(content: Frame, maid: any)
	local groups = Journal.Groups()
	local all: { string } = {}
	for _, group in groups do
		table.move(group.Pets, 1, #group.Pets, #all + 1, all)
	end

	-- totals
	local setters: { [string]: (number, string?) -> () } = {}
	local third = (WIDTH - 24) / 3
	for i, total in { { "Any", "🐾 Entdeckt", Theme.Colors.Success }, { "Neon", "✨ Neon", PetInfo.KindColors.Neon }, { "Mega", "🌈 Mega-Neon", PetInfo.KindColors.Mega } } do
		local panel = UIKit.Panel({ Position = UDim2.fromOffset((i - 1) * (third + 12), 0), Size = UDim2.fromOffset(third, 54), Parent = content })
		UIKit.Text({ Text = total[2] :: string, FontFace = Theme.Fonts.Bold, TextWrapped = false, Position = UDim2.fromOffset(14, 14), Size = UDim2.fromOffset(130, 26), Parent = panel })
		local _, set = UIKit.ProgressBar({ Color = (total[3] :: Color3):Lerp(WHITE, 0.25), Position = UDim2.fromOffset(150, 16), Size = UDim2.fromOffset(third - 164, 22), Parent = panel })
		setters[total[1] :: string] = set
	end

	local tabRow = UIKit.New("Frame", { Name = "Origins", BackgroundTransparency = 1, Position = UDim2.fromOffset(0, 66), Size = UDim2.fromOffset(WIDTH, 44), Parent = content }, {
		UIKit.List({ FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 8) }),
	})
	local listTop = 120
	local area = UIKit.Scroll({ Name = "Species", Position = UDim2.fromOffset(0, listTop), Size = UDim2.fromOffset(LIST, HEIGHT - listTop), Parent = content })
	local side = UIKit.Panel({ Name = "Side", Position = UDim2.fromOffset(WIDTH - SIDE, listTop), Size = UDim2.fromOffset(SIDE, HEIGHT - listTop), Parent = content })

	local current = groups[1]
	for _, group in groups do
		if group.Id == lastTab then
			current = group
		end
	end
	local selected = current.Pets[1]
	local tabs: { [string]: TextButton } = {}
	local cards: { [string]: TextButton } = {}
	local generation = 0

	local function paintSelection()
		local journal = ClientData.Get().Journal
		for petId, card in cards do
			card.BackgroundColor3 = if petId == selected then Theme.Colors.Secondary:Lerp(WHITE, 0.75) else Theme.Colors.Surface
		end
		buildSide(side, selected, current.Name, journal[selected])
	end

	local function render()
		local journal = ClientData.Get().Journal
		local totals = Journal.Progress(journal, all)
		for id, set in setters do
			set(totals[id] / #all, `{totals[id]} / {#all}`)
		end
		for _, group in groups do
			local progress = Journal.Progress(journal, group.Pets)
			local complete = progress.Any == #group.Pets
			local tab = tabs[group.Id]
			tab.Text = `{group.Icon} {group.Name} {if complete then "✓" else `{progress.Any}/{#group.Pets}`}`
			tab.BackgroundColor3 = if group == current then Theme.Colors.Secondary else Theme.Colors.SurfaceAlt
			tab.TextColor3 = if group == current then Theme.Colors.TextOnColor else Theme.Colors.Text
		end
		for _, card in cards do
			card:Destroy()
		end
		table.clear(cards)
		generation += 1
		local mine = generation
		-- spread the model building over a few frames
		task.spawn(function()
			for i, petId in current.Pets do
				if mine ~= generation then
					return
				end
				local card = buildCard(petId, journal[petId], petId == selected, function()
					selected = petId
					paintSelection()
				end)
				card.LayoutOrder = i
				card.Parent = area
				cards[petId] = card
				if i % 4 == 0 then
					task.wait()
				end
			end
		end)
		paintSelection()
	end
	maid:Add(function()
		generation += 1
	end)

	UIKit.Grid(UDim2.fromOffset(140, 164), 9).Parent = area
	local tabWidth = (WIDTH - 8 * (#groups - 1)) / #groups
	for i, group in groups do
		tabs[group.Id] = UIKit.Button({
			Name = "Origin_" .. group.Id,
			Text = "",
			TextSize = 14,
			Size = UDim2.fromOffset(tabWidth, 44),
			LayoutOrder = i,
			Parent = tabRow,
			OnClick = function()
				current = group
				lastTab = group.Id
				selected = group.Pets[1]
				area.CanvasPosition = Vector2.zero
				render()
			end,
		})
	end
	Live.Watch(maid, { "Journal" }, render)
	render()
end

function Journal.Init()
	MenuController.Register({
		Name = "Journal",
		Title = "Sammelbuch",
		Icon = "📖",
		Size = Vector2.new(WIDTH + 40, HEIGHT + 84),
		Open = open,
	})
end

return Journal
