--!strict
-- Trade album: pets a player would give away and species they look for. Everybody on the server may look at it.
-- It is only a notice board: nothing in here is locked or reserved.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Catalog = require(ReplicatedStorage.Shared.Config.Catalog)
local Net = require(ReplicatedStorage.Shared.Net)
local TradeRules = require(ReplicatedStorage.Shared.Config.TradeRules)
local Types = require(ReplicatedStorage.Shared.Types)
local TradeGoods = require(script.Parent.Parent.Trade.TradeGoods)
local DataService = require(script.Parent.DataService)

local AlbumService = {}

local function isPage(id: string): (boolean, boolean) -- (exists, holds species)
	for _, page in TradeRules.AlbumPages do
		if page.Id == id then
			return true, page.Species
		end
	end
	return false, false
end

local function problem(data: Types.PlayerData, species: boolean, id: string): string?
	if species then
		local entry = Catalog.Get(id)
		return if entry and entry.Category == "Pet" then nil else "Diese Tierart gibt es nicht."
	end
	return TradeGoods.PetProblem(data, id)
end

-- Forgets pets that are gone or have become favourites. Returns the number of entries left.
local function tidy(data: Types.PlayerData, pageId: string, species: boolean): number
	local count = 0
	for id in table.clone(data.Album[pageId]) do
		if problem(data, species, id) then
			data.Album[pageId][id] = nil
		else
			count += 1
		end
	end
	return count
end

function AlbumService.Set(player: Player, pageId: string, id: string, on: boolean): (boolean, string?)
	local data = DataService.Get(player)
	if not data then
		return false, "Deine Daten werden noch geladen."
	end
	local exists, species = isPage(pageId)
	if not exists then
		return false, "Diese Seite gibt es nicht."
	end
	local count = tidy(data, pageId, species)
	if on and not data.Album[pageId][id] then
		local message = problem(data, species, id)
		if message then
			return false, message
		elseif count >= TradeRules.AlbumLimit then
			return false, `Auf eine Seite passen nur {TradeRules.AlbumLimit} Einträge.`
		end
		if not species then -- a pet stands on one page only
			for _, page in TradeRules.AlbumPages do
				if not page.Species and data.Album[page.Id][id] then
					data.Album[page.Id][id] = nil
					DataService.MarkDirty(player, "Album", page.Id)
				end
			end
		end
	end
	data.Album[pageId][id] = if on then true else nil
	DataService.MarkDirty(player, "Album", pageId)
	return true, nil
end

function AlbumService.View(player: Player): any
	local data = DataService.Get(player)
	if not data then
		return nil
	end
	local view: any = { UserId = player.UserId, DisplayName = player.DisplayName }
	for _, page in TradeRules.AlbumPages do
		local list: { any } = {}
		for id in data.Album[page.Id] do
			if problem(data, page.Species, id) == nil then
				table.insert(list, if page.Species then id else TradeGoods.Describe(data, { Type = "Pet", Id = id, Count = 1 }))
			end
		end
		view[page.Id] = list
	end
	return view
end

function AlbumService.Init()
	Net.OnFunction("Album_Set", AlbumService.Set)
	Net.OnFunction("Album_Get", function(_, userId)
		local target = Players:GetPlayerByUserId(userId)
		local view = target and AlbumService.View(target)
		if not view then
			return false, "Dieser Spieler ist nicht mehr da."
		end
		return true, view
	end)
end

return AlbumService
