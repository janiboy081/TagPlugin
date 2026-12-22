--!strict
-- Neon lab: four identical full grown pets become one Neon, four Neons become one Mega-Neon.
-- args: { Uid }? preselects a pet
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Client = script.Parent.Parent
local Shared = ReplicatedStorage.Shared

local ClientData = require(Client.ClientData)
local Live = require(Client.UI.Pet.Live)
local MenuController = require(Client.MenuController)
local ModelPreview = require(Shared.Builders.ModelPreview)
local PetCard = require(Client.UI.Pet.PetCard)
local PetInfo = require(Client.UI.Pet.PetInfo)
local PetMath = require(Shared.PetMath)
local PetRules = require(Shared.PetRules)
local Theme = require(Client.UI.Theme)
local Toast = require(Client.Toast)
local Types = require(Shared.Types)
local UIKit = require(Client.UI.UIKit)
local VirtualGrid = require(Client.UI.Pet.VirtualGrid)

type PetData = Types.PetData
type PlayerData = Types.PlayerData

local WIDTH, HEIGHT = 1000, 576
local SLOTS = PetRules.FusionCount
local SLOT = Vector2.new(138, 158)
local GRID_TOP = 226
local GRID_HEIGHT = HEIGHT - GRID_TOP - 60
local WHITE = Color3.new(1, 1, 1)

local Fusion = {}

-- A pet that could be used at all; with `like` only the same species and kind.
function Fusion.Eligible(pet: PetData, like: PetData?): boolean
	return PetInfo.Species(pet.Id) ~= nil
		and PetRules.NextKind[pet.Kind] ~= nil
		and PetMath.IsFullGrown(pet.Xp)
		and not pet.Favorite
		and (like == nil or (pet.Id == like.Id and pet.Kind == like.Kind))
end

-- Best complete set of four: keeps the already chosen pets, prefers high rarity and pets that are not in use.
function Fusion.Suggest(data: PlayerData, chosen: { PetData }?): { PetData }?
	local like = if chosen then chosen[1] else nil
	local taken: { [string]: boolean } = {}
	for _, pet in chosen or {} do
		taken[pet.Uid] = true
	end
	local groups: { [string]: { PetData } } = {}
	for _, pet in PetInfo.List(data, { Sort = "Newest" }) do
		if Fusion.Eligible(pet, like) and not taken[pet.Uid] then
			local key = pet.Id .. "|" .. pet.Kind
			groups[key] = groups[key] or {}
			table.insert(groups[key], pet)
		end
	end
	local need = SLOTS - #(chosen or {})
	local best: { PetData }? = nil
	local bestScore = -1
	for _, group in groups do
		if #group >= need then
			local score = PetInfo.Rarity(group[1].Id).Rank * 10 + (if group[1].Kind == "Neon" then 5 else 0) + math.min(#group, 40) / 50
			if score > bestScore then
				best, bestScore = group, score
			end
		end
	end
	if not best then
		return nil
	end
	table.sort(best, function(a: PetData, b: PetData): boolean
		local ea, eb = data.EquippedPets[a.Uid] == true, data.EquippedPets[b.Uid] == true
		if ea ~= eb then
			return not ea
		end
		local na, nb = a.Name ~= nil, b.Name ~= nil
		if na ~= nb then
			return not na -- named pets are probably loved
		end
		return a.Uid < b.Uid
	end)
	local out = table.clone(chosen or {})
	for i = 1, need do
		table.insert(out, best[i])
	end
	return out
end

local function open(content: Frame, maid: any, args: any?)
	local chosen: { PetData } = {}
	local render: () -> ()
	local working = false

	UIKit.Text({
		Text = `Vier gleiche, ausgewachsene Tiere verschmelzen zu einem leuchtenden Neon-Baby. Vier Neon-Tiere werden zu einem Mega-Neon!`,
		TextColor3 = Theme.Colors.TextSoft,
		TextXAlignment = Enum.TextXAlignment.Center,
		TextSize = 16,
		Size = UDim2.fromOffset(WIDTH, 24),
		Parent = content,
	})
	local slots: { TextButton } = {}
	local rowWidth = SLOTS * SLOT.X + (SLOTS - 1) * 12 + 70 + 170
	local x0 = (WIDTH - rowWidth) / 2
	for i = 1, SLOTS do
		local slot = UIKit.New("TextButton", {
			Name = "Slot" .. i,
			Text = "",
			AutoButtonColor = false,
			BackgroundColor3 = Theme.Colors.SurfaceAlt,
			Position = UDim2.fromOffset(x0 + (i - 1) * (SLOT.X + 12), 34),
			Size = UDim2.fromOffset(SLOT.X, SLOT.Y),
			Parent = content,
		}, { UIKit.Corner(Theme.Corner.Card) })
		slot.Activated:Connect(function()
			if chosen[i] and not working then
				table.remove(chosen, i)
				render()
			end
		end)
		slots[i] = slot
	end
	UIKit.Text({ Text = "➜", FontFace = Theme.Fonts.Title, TextSize = 40, TextColor3 = Theme.Colors.Mega, TextXAlignment = Enum.TextXAlignment.Center, Position = UDim2.fromOffset(x0 + rowWidth - 240, 88), Size = UDim2.fromOffset(70, 50), Parent = content })
	local result = UIKit.Panel({
		Name = "Result",
		BackgroundColor3 = Theme.Colors.Shade:Lerp(Theme.Colors.Gems, 0.25),
		Position = UDim2.fromOffset(x0 + rowWidth - 170, 34),
		Size = UDim2.fromOffset(170, SLOT.Y),
		Parent = content,
	})
	local resultKey: string? = nil

	local hint = UIKit.Text({ Name = "Hint", FontFace = Theme.Fonts.Bold, TextXAlignment = Enum.TextXAlignment.Center, Position = UDim2.fromOffset(0, 200), Size = UDim2.fromOffset(WIDTH, 24), Parent = content })

	local grid = VirtualGrid.new(maid, {
		Parent = content,
		Position = UDim2.fromOffset(0, GRID_TOP),
		Size = Vector2.new(WIDTH, GRID_HEIGHT),
		Cell = Vector2.new(130, 156),
		Key = function(pet)
			return pet.Uid
		end,
		Signature = function(pet)
			return PetInfo.Signature(pet, ClientData.Get().EquippedPets[pet.Uid] == true)
		end,
		Build = function(pet, props)
			return PetCard.Build(pet, ClientData.Get().EquippedPets[pet.Uid] == true, props, function()
				if working then
					return
				elseif #chosen >= SLOTS then
					Toast.Show("Alle Plätze sind schon belegt.", "info")
					return
				end
				table.insert(chosen, pet)
				render()
			end)
		end,
	})
	local empty = UIKit.Text({
		Name = "Empty",
		TextColor3 = Theme.Colors.TextSoft,
		TextXAlignment = Enum.TextXAlignment.Center,
		Position = UDim2.fromOffset(150, GRID_TOP + 40),
		Size = UDim2.fromOffset(WIDTH - 300, 200),
		Parent = content,
	})

	local function button(name: string, text: string, color: Color3, x: number, width: number, onClick: () -> ()): TextButton
		return UIKit.Button({
			Name = name,
			Text = text,
			Color = color,
			Position = UDim2.fromOffset(x, HEIGHT - 50),
			Size = UDim2.fromOffset(width, 48),
			Parent = content,
			OnClick = onClick,
		})
	end
	button("Auto", "🪄 Automatisch füllen", Theme.Colors.Secondary, 0, 240, function()
		local suggestion = Fusion.Suggest(ClientData.Get(), chosen) or Fusion.Suggest(ClientData.Get())
		if suggestion then
			chosen = suggestion
			render()
		else
			Toast.Show("Du hast noch keine vier gleichen, ausgewachsenen Tiere.", "info")
		end
	end)
	button("Clear", "Leeren", Theme.Colors.TextSoft, 252, 120, function()
		chosen = {}
		render()
	end)
	local confirm = button("Fuse", "✨ Verschmelzen", Theme.Colors.Mega, WIDTH - 280, 280, function()
		local ok, reason = PetRules.CanFuse(chosen)
		if not ok then
			Toast.Show(reason or "Wähle zuerst vier Tiere aus.", "info")
			return
		end
		local name = PetInfo.Species(chosen[1].Id).Name
		local nextKind = PetRules.NextKind[chosen[1].Kind] :: string
		if not UIKit.Confirm("Verschmelzen?", `Deine vier Tiere ({name}) werden zu einem {PetInfo.KindNames[nextKind]}-Baby. Das lässt sich nicht rückgängig machen.`, "✨ Los!") then
			return
		end
		local uids: { string } = {}
		for _, pet in chosen do
			table.insert(uids, pet.Uid)
		end
		working = true
		local done, pet = Toast.Call("Pet_Fuse", uids)
		working = false
		if done and type(pet) == "table" then
			(require(Client.Controllers.HatchController) :: any).PlayFusion(pet)
		else
			render()
		end
	end)

	local function renderResult()
		local first = chosen[1]
		local kind = if first then PetRules.NextKind[first.Kind] else nil
		local key = if first then `{first.Id}|{kind}` else "none"
		if key == resultKey then
			return
		end
		resultKey = key
		result:ClearAllChildren()
		UIKit.Corner(Theme.Corner.Card).Parent = result
		if not first or not kind then
			UIKit.Text({ Text = "?", FontFace = Theme.Fonts.Title, TextSize = 70, TextColor3 = Theme.Colors.TextOnColor, TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.fromScale(1, 1), Parent = result })
			return
		end
		UIKit.Stroke(PetInfo.KindColors[kind], 4).Parent = result
		UIKit.ModelView({ Position = UDim2.fromOffset(10, 6), Size = UDim2.new(1, -20, 1, -44), Parent = result }, ModelPreview.For(first.Id, { Kind = kind, Age = 6 }), true)
		UIKit.Text({
			Text = `{PetInfo.KindNames[kind]} {PetInfo.Species(first.Id).Name}`,
			FontFace = Theme.Fonts.Bold,
			TextSize = 15,
			TextColor3 = Theme.Colors.TextOnColor,
			TextWrapped = false,
			TextTruncate = Enum.TextTruncate.AtEnd,
			TextXAlignment = Enum.TextXAlignment.Center,
			Position = UDim2.new(0, 6, 1, -34),
			Size = UDim2.new(1, -12, 0, 24),
			Parent = result,
		})
	end

	render = function()
		if working then
			return -- the chosen pets are vanishing right now
		end
		local data = ClientData.Get()
		-- drop pets that are gone or were changed in the meantime
		for i = #chosen, 1, -1 do
			local now = data.Pets[chosen[i].Uid]
			if now and Fusion.Eligible(now, nil) then
				chosen[i] = now
			else
				table.remove(chosen, i)
			end
		end
		for i, slot in slots do
			slot:ClearAllChildren()
			UIKit.Corner(Theme.Corner.Card).Parent = slot
			local pet = chosen[i]
			slot.BackgroundColor3 = if pet then Theme.Colors.Surface else Theme.Colors.SurfaceAlt
			if pet then
				UIKit.Stroke(PetInfo.Rarity(pet.Id).Color, 3).Parent = slot
				UIKit.ModelView({ Position = UDim2.fromOffset(8, 8), Size = UDim2.new(1, -16, 1, -44), Parent = slot }, ModelPreview.For(pet.Id, { Kind = pet.Kind, Age = 6 }))
				UIKit.Text({ Text = PetInfo.DisplayName(pet), FontFace = Theme.Fonts.Bold, TextSize = 15, TextWrapped = false, TextTruncate = Enum.TextTruncate.AtEnd, TextXAlignment = Enum.TextXAlignment.Center, Position = UDim2.new(0, 6, 1, -32), Size = UDim2.new(1, -12, 0, 22), Parent = slot })
			else
				UIKit.Stroke(Theme.Colors.Disabled, 2, 0.3).Parent = slot
				UIKit.Text({ Text = "+", FontFace = Theme.Fonts.Title, TextSize = 48, TextColor3 = Theme.Colors.Disabled, TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.fromScale(1, 1), Parent = slot })
			end
		end
		renderResult()

		local used: { [string]: boolean } = {}
		for _, pet in chosen do
			used[pet.Uid] = true
		end
		local list = {}
		for _, pet in PetInfo.List(data) do
			if not used[pet.Uid] and Fusion.Eligible(pet, chosen[1]) then
				table.insert(list, pet)
			end
		end
		grid.SetItems(list)
		empty.Visible = #list == 0 and #chosen < SLOTS
		empty.Text = if #chosen > 0
			then `Noch {SLOTS - #chosen}x {PetInfo.Species(chosen[1].Id).Name} ({PetInfo.KindNames[chosen[1].Kind]}, ausgewachsen) gesucht.\nBrüte, tausche oder ziehe weitere groß!`
			else `🌱 Noch keine passenden Tiere.\nErfülle Bedürfnisse, bis deine Tiere Level {PetMath.MAX_LEVEL} erreichen. Favoriten sind geschützt und tauchen hier nicht auf.`
		local ready = PetRules.CanFuse(chosen)
		hint.Text = if ready
			then "Bereit! Das neue Tier startet als Baby und leuchtet."
			elseif #chosen == 0 then "Wähle unten das erste Tier aus."
			else `{#chosen} von {SLOTS} Plätzen belegt`
		UIKit.SetEnabled(confirm, ready, Theme.Colors.Mega)
	end

	local wanted = if type(args) == "table" and type(args.Uid) == "string" then ClientData.Get().Pets[args.Uid] else nil
	if wanted and Fusion.Eligible(wanted) then
		chosen = { wanted }
	elseif wanted then
		Toast.Show(
			if wanted.Favorite
				then "Favoriten sind vor dem Verschmelzen geschützt."
				else `{PetInfo.DisplayName(wanted)} muss zuerst ausgewachsen sein (Level {PetMath.MAX_LEVEL}).`,
			"info"
		)
	end
	Live.Watch(maid, { "Pets", "EquippedPets" }, function()
		render()
	end)
	render()
end

function Fusion.Init()
	MenuController.Register({
		Name = "Fusion",
		Title = "Neon-Labor",
		Icon = "✨",
		Size = Vector2.new(WIDTH + 40, HEIGHT + 84),
		Open = open,
	})
end

return Fusion
