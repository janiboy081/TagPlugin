--!strict
--[[
	Trade album: three pages (give away, maybe, looking for). The own album can be edited; with args.UserId the album
	of another player is shown together with a button for a trade request.
]]
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Client = script.Parent.Parent
local Shared = ReplicatedStorage.Shared

local Catalog = require(Shared.Config.Catalog)
local ClientData = require(Client.ClientData)
local Live = require(Client.UI.Pet.Live)
local Maid = require(Shared.Util.Maid)
local MenuController = require(Client.MenuController)
local Net = require(Shared.Net)
local PetInfo = require(Client.UI.Pet.PetInfo)
local PetMath = require(Shared.PetMath)
local Pets = require(Shared.Config.Pets)
local PickPopup = require(Client.UI.PickPopup)
local Rarities = require(Shared.Config.Rarities)
local Theme = require(Client.UI.Theme)
local Toast = require(Client.Toast)
local Trade = require(script.Parent.Trade)
local TradeController = require(Client.Controllers.TradeController)
local TradeRules = require(Shared.Config.TradeRules)
local Types = require(Shared.Types)
local UIKit = require(Client.UI.UIKit)

type TradeItem = TradeRules.TradeItem

local PAGE_HEIGHT, TILE = 156, 100
local COLORS: { [string]: Color3 } = { Offer = Theme.Colors.Success, Maybe = Theme.Colors.Warning, Want = Theme.Colors.Gems }

local Album = {}

local function species(id: string): TradeItem
	return { Type = "Species", Id = id, Rarity = (Catalog.Get(id) :: Catalog.Entry).Rarity, Count = 1 }
end

local function owned(pet: Types.PetData): TradeItem
	return {
		Type = "Pet", Uid = pet.Uid, Id = pet.Id, Kind = pet.Kind, Level = PetMath.Level(pet.Xp), Age = PetMath.Age(pet.Xp), Name = pet.Name,
		Rarity = Pets[pet.Id].Rarity, Count = 1,
	}
end

local function sorted(items: { TradeItem }): { TradeItem }
	table.sort(items, function(a: TradeItem, b: TradeItem): boolean
		local ra, rb = Rarities.Info[a.Rarity].Rank, Rarities.Info[b.Rarity].Rank
		if ra ~= rb then
			return ra > rb
		elseif a.Id ~= b.Id then
			return a.Id < b.Id
		end
		return (a.Uid or "") < (b.Uid or "")
	end)
	return items
end

-- What the own pages show, computed like on the server.
function Album.Own(data: Types.PlayerData): { [string]: { TradeItem } }
	local out: { [string]: { TradeItem } } = {}
	for _, page in TradeRules.AlbumPages do
		local list: { TradeItem } = {}
		for id in data.Album[page.Id] do
			if page.Species then
				if Pets[id] then
					table.insert(list, species(id))
				end
			else
				local pet = data.Pets[id]
				if pet and Pets[pet.Id] and not pet.Favorite then
					table.insert(list, owned(pet))
				end
			end
		end
		out[page.Id] = sorted(list)
	end
	return out
end

local function pick(content: Frame, page: any)
	local data = ClientData.Get()
	local entries: { PickPopup.Entry } = {}
	if page.Species then
		local all: { TradeItem } = {}
		for id in Pets do
			if not data.Album[page.Id][id] then
				table.insert(all, species(id))
			end
		end
		for _, item in sorted(all) do
			table.insert(entries, { Key = item.Id, Name = Pets[item.Id].Name, Value = item })
		end
	else
		for _, pet in PetInfo.List(data) do
			if not pet.Favorite and not data.Album[page.Id][pet.Uid] then
				table.insert(entries, { Key = pet.Uid, Name = PetInfo.DisplayName(pet), Value = owned(pet) })
			end
		end
	end
	PickPopup.Open(content, {
		Title = `{page.Icon} {page.Name}`,
		Empty = "Hier ist nichts Passendes. Favoriten ⭐ sind geschützt und werden nicht gezeigt.",
		Entries = entries,
		Build = Trade.Tile,
		OnPick = function(item: TradeItem)
			Toast.Call("Album_Set", page.Id, item.Uid or item.Id, true)
		end,
	})
end

local function open(content: Frame, maid: Maid.Maid, args: any?)
	local userId: number? = if type(args) == "table" and type(args.UserId) == "number" and args.UserId ~= Players.LocalPlayer.UserId
		then args.UserId
		else nil
	local mine = userId == nil
	local hint = UIKit.Text({
		Name = "Hint", TextColor3 = Theme.Colors.TextSoft, Size = UDim2.new(1, if mine then 0 else -190, 0, 40),
		Text = if mine then "Zeig den anderen, was du tauschen möchtest. Jeder auf dem Server kann dein Album ansehen." else "Album wird geladen ...",
		Parent = content,
	})
	local rows: { [string]: { Scroll: ScrollingFrame, Empty: TextLabel } } = {}
	local shown: { [string]: string } = {}
	for i, page in TradeRules.AlbumPages do
		local color = COLORS[page.Id]
		local panel = UIKit.Panel({
			Name = "Page_" .. page.Id, Stroke = color, Position = UDim2.fromOffset(0, 48 + (i - 1) * (PAGE_HEIGHT + 10)), Size = UDim2.new(1, 0, 0, PAGE_HEIGHT),
			Parent = content,
		})
		UIKit.Text({
			Style = "Heading", TextSize = 19, Text = `{page.Icon} {page.Name}`, Position = UDim2.fromOffset(14, 8), Size = UDim2.new(1, -28, 0, 26), Parent = panel,
		})
		local scroll = UIKit.Scroll({
			Name = "Row", Position = UDim2.fromOffset(8, 34), Size = UDim2.new(1, -16, 1, -38), AutomaticCanvasSize = Enum.AutomaticSize.X,
			ScrollingDirection = Enum.ScrollingDirection.X, ScrollBarThickness = 6, Parent = panel,
		})
		UIKit.List({ FillDirection = Enum.FillDirection.Horizontal }).Parent = scroll
		rows[page.Id] = {
			Scroll = scroll,
			Empty = UIKit.Text({
				Name = "Empty", Text = if mine then "Noch leer. Tippe auf +." else "Hier steht noch nichts.", TextColor3 = Theme.Colors.TextSoft, Visible = false,
				Position = UDim2.fromOffset(if mine then 134 else 20, 70), Size = UDim2.new(1, -160, 0, 30), Parent = panel,
			}),
		}
	end

	local function render(view: { [string]: { TradeItem } })
		for _, page in TradeRules.AlbumPages do
			local row, list = rows[page.Id], view[page.Id]
			local signature = tostring(#list)
			for _, item in list do
				signature ..= `|{item.Uid or item.Id}{item.Kind}{item.Level}{item.Name}`
			end
			if shown[page.Id] ~= signature then
				shown[page.Id] = signature
				for _, child in row.Scroll:GetChildren() do
					if child:IsA("GuiObject") then
						child:Destroy()
					end
				end
				if mine and #list < TradeRules.AlbumLimit then
					local add = UIKit.New("TextButton", {
						Name = "Add", Text = "+", FontFace = Theme.Fonts.Title, TextSize = 44, TextColor3 = Theme.Colors.TextSoft, AutoButtonColor = false,
						BackgroundColor3 = Theme.Colors.SurfaceAlt, Size = UDim2.fromOffset(TILE, TILE), LayoutOrder = 0, Parent = row.Scroll,
					}, { UIKit.Corner(14) }) :: TextButton
					UIKit.Interactive(add)
					add.Activated:Connect(function()
						pick(content, page)
					end)
				end
				for i, item in list do
					Trade.Tile(item, { Size = UDim2.fromOffset(TILE, TILE), LayoutOrder = i, Parent = row.Scroll }, function()
						Trade.Details(content, item, nil, if mine
							then function()
								Toast.Call("Album_Set", page.Id, item.Uid or item.Id, false)
							end
							else nil)
					end)
				end
			end
			row.Empty.Visible = #list == 0
		end
	end

	if mine then
		local function update()
			render(Album.Own(ClientData.Get()))
		end
		update()
		Live.Watch(maid, { "Album", "Pets" }, update)
		return
	end
	local ok, result = Net.Call("Album_Get", userId)
	if not content.Parent then
		return
	elseif not ok then
		hint.Text = if type(result) == "string" then result else "Das Album kann gerade nicht geladen werden."
		return
	end
	hint.Text = `Das Tauschalbum von {result.DisplayName}`
	local want: { TradeItem } = {}
	for _, id in result.Want do
		if Pets[id] then
			table.insert(want, species(id))
		end
	end
	render({ Offer = sorted(result.Offer), Maybe = sorted(result.Maybe), Want = sorted(want) })
	UIKit.Button({
		Name = "Request", Text = "🤝 Anfragen", Color = Theme.Colors.Success, AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0),
		Size = UDim2.fromOffset(170, 42), Parent = content, OnClick = function()
			TradeController.Request(userId :: number)
		end,
	})
end

function Album.Init()
	MenuController.Register({ Name = "Album", Title = "Tauschalbum", Icon = "📒", Size = Vector2.new(980, 640), Open = open })
end

return Album
