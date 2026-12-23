-- Pet interface: menus, hatching, fusion, HUD and a numeric layout check.
local roblox = require("@lune/roblox")

local UIDS = 0

local function setup(Sim, prepare)
	local sim = Sim.new()
	sim:StartServer()
	local player = sim:AddPlayer("Anna")
	local data = sim:Require("Services.DataService").Get(player)
	if prepare then
		prepare(data, sim, player)
	end
	local client = sim:StartClient(player)
	return sim, player, data, client
end

local function pet(data, id, fields)
	UIDS += 1
	local uid = "test" .. UIDS
	data.Pets[uid] = { Uid = uid, Id = id, Kind = "Normal", Xp = 0, ObtainedAt = 1700000000 + UIDS, Origin = "shop" }
	for k, v in fields or {} do
		data.Pets[uid][k] = v
	end
	return data.Pets[uid]
end

local function gui(player, name)
	return player.PlayerGui:FindFirstChild(name)
end

local function named(root, name)
	return root:FindFirstChild(name, true)
end

local function press(sim, button)
	assert(button, "button missing")
	button.Activated:Fire()
	sim:Advance(0.4)
end

local function countCards(root, prefix)
	local n = 0
	for _, d in root:GetDescendants() do
		if d.Name:sub(1, #prefix) == prefix then
			n += 1
		end
	end
	return n
end

local function hasText(root, text)
	for _, d in root:GetDescendants() do
		if (d:IsA("TextLabel") or d:IsA("TextButton")) and d.Text:find(text, 1, true) then
			return true
		end
	end
	return false
end

-- Layout solver ------------------------------------------------------------------------------------
-- Resolves UDim2, AnchorPoint, UIPadding, list and grid layouts in design pixels. Reports children that leave
-- their parent, overlapping siblings and texts that are estimated to be larger than their label.

local function textWidth(label)
	local size = label.TextSize
	local w = 0
	for _, code in utf8.codes(label.Text) do
		w += if code > 0x2000 then (if code == 0xFE0F then 0 else size * 1.15) elseif code == 32 then size * 0.26 else size * 0.52
	end
	return w
end

local function layout(root, width, height)
	local problems = {}
	local function report(gui2, message)
		table.insert(problems, `{gui2:GetFullName():match("Content.*") or gui2:GetFullName()}: {message}`)
	end
	local function visit(parent, w, h)
		local left, top, right, bottom = 0, 0, 0, 0
		local list, grid
		for _, c in parent:GetChildren() do
			if c:IsA("UIPadding") then
				left, right, top, bottom = c.PaddingLeft.Offset, c.PaddingRight.Offset, c.PaddingTop.Offset, c.PaddingBottom.Offset
			elseif c:IsA("UIListLayout") then
				list = c
			elseif c:IsA("UIGridLayout") then
				grid = c
			end
		end
		local iw, ih = w - left - right, h - top - bottom
		local scrolling = parent:IsA("ScrollingFrame")
		local rects = {}
		local children = {}
		for _, c in parent:GetChildren() do
			-- the balance stands in the header above the content, see checkMenu
			if c:IsA("GuiObject") and c.Visible and not (c.Name == "Balance" and parent == root) then
				table.insert(children, c)
			end
		end
		if list or grid then
			table.sort(children, function(a, b)
				return a.LayoutOrder < b.LayoutOrder
			end)
		end
		local cursor = 0
		for i, c in children do
			local s = c.Size
			local cw, ch = s.X.Scale * iw + s.X.Offset, s.Y.Scale * ih + s.Y.Offset
			local x, y
			if grid then
				cw, ch = grid.CellSize.X.Offset, grid.CellSize.Y.Offset
				local gx, gy = grid.CellPadding.X.Offset, grid.CellPadding.Y.Offset
				local columns = math.max(1, (iw + gx) // (cw + gx))
				x, y = ((i - 1) % columns) * (cw + gx), ((i - 1) // columns) * (ch + gy)
			else
				if c.AutomaticSize == roblox.Enum.AutomaticSize.X and c:IsA("TextButton") then
					cw = math.max(cw, textWidth(c) + 28)
				end
				if list then
					local gap = list.Padding.Offset
					if list.FillDirection == roblox.Enum.FillDirection.Horizontal then
						x, y = cursor, 0
						cursor += cw + gap
					else
						x, y = 0, cursor
						cursor += ch + gap
					end
				else
					x = c.Position.X.Scale * iw + c.Position.X.Offset - c.AnchorPoint.X * cw
					y = c.Position.Y.Scale * ih + c.Position.Y.Offset - c.AnchorPoint.Y * ch
				end
			end
			if x < -left - 0.6 or x + cw > iw + right + 0.6 then
				report(c, `leaves parent horizontally ({x} .. {x + cw} of {iw})`)
			end
			if not scrolling and (y < -top - 0.6 or y + ch > ih + bottom + 0.6) then
				report(c, `leaves parent vertically ({y} .. {y + ch} of {ih})`)
			end
			if (c:IsA("TextLabel") or c:IsA("TextButton")) and c.Text ~= "" then
				local inner = cw - (if c:IsA("TextButton") then 8 else 0)
				local lines = 0
				for line in (c.Text .. "\n"):gmatch("(.-)\n") do
					local needed = textWidth({ Text = line, TextSize = c.TextSize })
					if not c.TextWrapped and c.TextTruncate == roblox.Enum.TextTruncate.None and needed > inner + 1 then
						report(c, `text "{line}" too wide ({needed} > {inner})`)
					end
					lines += if c.TextWrapped then math.max(1, math.ceil(needed * 1.06 / inner)) else 1
				end
				if lines * c.TextSize > ch + 2 then
					report(c, `text "{c.Text}" too high ({lines} lines, {ch} px)`)
				end
			end
			if c:IsA("GuiButton") and c.Parent and (cw < 40 or ch < 40) then
				report(c, `touch target too small ({cw} x {ch})`)
			end
			for _, r in rects do
				-- badges with a higher ZIndex and texts/previews on purpose lie above their card art
				if c.ZIndex == r.Gui.ZIndex and x < r.X + r.W - 0.6 and r.X < x + cw - 0.6 and y < r.Y + r.H - 0.6 and r.Y < y + ch - 0.6 then
					report(c, `overlaps {r.Gui.Name} "{if r.Gui:IsA("TextLabel") then r.Gui.Text else ""}" ({x},{y} {cw}x{ch} / {r.X},{r.Y} {r.W}x{r.H})`)
				end
			end
			table.insert(rects, { Gui = c, X = x, Y = y, W = cw, H = ch })
			-- the shapes of a symbol (UI/Icons) overlap on purpose
			if c.Name ~= "IconRow" and c.Name:sub(1, 5) ~= "Icon_" then
				visit(c, cw, ch)
			end
		end
	end
	visit(root, width, height)
	return problems
end

local function checkMenu(player, name)
	local content = named(assert(gui(player, "Menu_" .. name), name .. " not open"), "Content")
	local window = content.Parent
	local problems = layout(content, window.Size.X.Offset - 40, window.Size.Y.Offset - 84)
	local balance = content:FindFirstChild("Balance")
	if balance then
		local width, close = window.Size.X.Offset, window:FindFirstChild("Close") -- .Close is an event in the simulator
		local top = content.Position.Y.Offset + balance.Position.Y.Offset
		local right = content.Position.X.Offset + width - 40 + balance.Position.X.Offset
		assert(top >= 0 and top + balance.Size.Y.Offset <= 62, "balance leaves the header")
		assert(right <= width + close.Position.X.Offset - close.Size.X.Offset, "balance under the close button")
		assert(right - balance.Size.X.Offset >= window.Title.Position.X.Offset + textWidth(window.Title), "balance covers the title")
	end
	assert(window.Size.X.Offset <= 1160 and window.Size.Y.Offset <= 660, "window too large")
	assert(#problems == 0, name .. ":\n" .. table.concat(problems, "\n", 1, math.min(#problems, 25)))
end

local tests = {}

tests["list helpers: favourites first, search ignores umlaut case, sorting"] = function(Sim)
	local sim, _, data, client = setup(Sim)
	local PetInfo = client.Require("UI.Pet.PetInfo")
	data.Pets = {}
	local fav = pet(data, "puppy", { Favorite = true })
	pet(data, "lion", { Name = "Ärmel" })
	pet(data, "moss_dragon")
	local list = PetInfo.List(data)
	assert(list[1] == fav and list[2].Id == "moss_dragon" and list[3].Id == "lion")
	assert(#PetInfo.List(data, { Search = " ärM " }) == 1 and #PetInfo.List(data, { Search = "löwe" }) == 1)
	assert(#PetInfo.List(data, { Search = "%" }) == 0, "pattern characters must be plain")
	assert(#PetInfo.List(data, { Rarity = "Common" }) == 1)
	assert(PetInfo.List(data, { Sort = "Newest" })[2].Id == "moss_dragon")
	sim:AssertClean()
end

tests["egg chances add up and are formatted in German"] = function(Sim)
	local sim, _, data, client = setup(Sim)
	local PetInfo = client.Require("UI.Pet.PetInfo")
	for id in sim:Require("Shared.Config.Eggs") do
		local list, rarities = PetInfo.EggChances(id)
		local a, b = 0, 0
		for _, entry in list do
			a += entry.Chance
		end
		for _, chance in rarities do
			b += chance
		end
		assert(math.abs(a - 1) < 1e-6 and math.abs(b - 1) < 1e-6, id)
	end
	assert(PetInfo.Percent(0.015) == "1,5 %" and PetInfo.Percent(1 / 3) == "33,33 %" and PetInfo.Percent(0.2) == "20 %", PetInfo.Percent(0.2))
	assert(PetInfo.PityLeft(data, "egg_royal") == 30 and PetInfo.PityLeft(data, "egg_starter") == nil)
	data.Flags.Pity_egg_royal = 29
	assert(PetInfo.PityLeft(data, "egg_royal") == 1)
end

tests["all menus fit numerically, empty and filled"] = function(Sim)
	for _, filled in { false, true } do
		local uid
		local sim, player, data, client = setup(Sim, function(data)
			if filled then
				for i = 1, 9 do
					uid = pet(data, "coral_serpent", { Xp = 1e6, Name = if i == 9 then "WWWWWWWWWWWWWWWWWWWW" else nil }).Uid
				end
				data.EquippedPets[uid] = true
				data.Pets[uid].Favorite = true
				data.Needs[uid] = { hungry = { StartedAt = 1, Progress = 0.4 }, sleep = { StartedAt = 2, Progress = 0 } }
				for _, id in { "egg_royal", "egg_legendary", "food_cake", "toy_plush", "gift_big", "furn_bed_basic" } do
					data.Inventory[id] = 12
				end
				data.Journal = { puppy = { Normal = true, Neon = true }, kitten = { Normal = true } }
			else
				data.Inventory = {}
				data.Incubator = nil
			end
		end)
		local Menu = client.Require("MenuController")
		for _, tab in { "Pets", "Eggs", "Food", "Gifts", "Furniture" } do
			Menu.Open("Inventory", { Tab = tab })
			sim:Advance(0.6)
			checkMenu(player, "Inventory")
		end
		for _, name in { "Journal", "EggShop", "Fusion" } do
			Menu.Open(name)
			sim:Advance(0.8)
			checkMenu(player, name)
		end
		for id in sim:Require("Shared.Config.Eggs") do
			Menu.Open("EggShop", { Egg = id })
			sim:Advance(0.1)
			checkMenu(player, "EggShop")
		end
		if filled then
			Menu.Open("PetDetails", { Uid = uid })
			sim:Advance(0.3)
			checkMenu(player, "PetDetails")
		end
		sim:AssertClean()
	end
end

tests["500 pets: only visible cards are built, search and filters work"] = function(Sim)
	local sim, player, _, client = setup(Sim, function(data)
		for i = 1, 500 do
			pet(data, if i % 2 == 0 then "puppy" else "fox")
		end
	end)
	client.Require("MenuController").Open("Inventory", { Tab = "Pets" })
	local first = countCards(gui(player, "Menu_Inventory"), "Pet_")
	assert(first <= 8, "too many cards in the first frame: " .. first)
	sim:Advance(1)
	local menu = gui(player, "Menu_Inventory")
	local cards = countCards(menu, "Pet_")
	assert(cards >= 14 and cards <= 40, "cards: " .. cards)
	named(menu, "Search").Text = "welpe"
	sim:Advance(1)
	assert(named(menu, "Counter").Text:find("250 Treffer", 1, true), named(menu, "Counter").Text)
	press(sim, named(menu, "Rarity_Legendary"))
	assert(hasText(menu, "Kein Haustier passt"))
	sim:Click(player, "Filter zurücksetzen", menu)
	assert(named(menu, "Counter").Text:find("^500 von"), named(menu, "Counter").Text)
	-- scrolling down replaces the cards
	local grid = named(menu, "Grid")
	grid.CanvasPosition = roblox.Vector2.new(0, 3000)
	sim:Advance(1)
	assert(countCards(menu, "Pet_") <= 50)
	for _ = 1, 4 do
		press(sim, named(menu, "Sort"))
	end
	sim:AssertClean()
end

tests["pet details: equip, feed, trick, favourite, rename, release"] = function(Sim)
	local uid, other
	local sim, player, data, client = setup(Sim, function(data)
		uid = pet(data, "puppy").Uid
		other = pet(data, "fox").Uid
	end)
	local Menu = client.Require("MenuController")
	Menu.Open("PetDetails", { Uid = uid })
	sim:Advance(0.3)
	local menu = gui(player, "Menu_PetDetails")
	sim:Click(player, "Füttern", menu)
	assert(not named(menu, "Popup"), "feeding needs an equipped pet")
	press(sim, named(menu, "Equip"))
	assert(data.EquippedPets[uid], "not equipped")
	sim:Click(player, "Füttern", menu)
	checkMenu(player, "PetDetails")
	sim:Click(player, "Apfel", menu)
	assert(data.Inventory.food_apple == 4 and data.Pets[uid].Xp > 0, "not fed")
	assert(not named(menu, "Popup"))
	sim:Click(player, "Tricks", menu)
	checkMenu(player, "PetDetails")
	sim:Click(player, "Rolle", menu) -- too young: stays open
	assert(named(menu, "Popup"))
	sim:Click(player, "Sitz", menu)
	assert(sim._services.ReplicatedStorage.PetState:FindFirstChild(uid):GetAttribute("Action") == "Trick_sit")
	press(sim, named(menu, "Favorite"))
	assert(data.Pets[uid].Favorite == true)
	named(menu, "NameBox").Text = "Bello"
	press(sim, named(menu, "Rename"))
	sim:Advance(1)
	assert(data.Pets[uid].Name == "Bello", tostring(data.Pets[uid].Name))
	sim:Click(player, "Freilassen", menu)
	assert(not gui(player, "Confirm") and data.Pets[uid], "favourites are protected")

	Menu.Open("PetDetails", { Uid = other })
	sim:Advance(0.3)
	sim:Click(player, "Freilassen", gui(player, "Menu_PetDetails"))
	sim:Click(player, "Abbrechen", gui(player, "Confirm"))
	assert(data.Pets[other])
	sim:Click(player, "Freilassen", gui(player, "Menu_PetDetails"))
	sim:Click(player, "Freilassen", gui(player, "Confirm"))
	sim:Advance(0.5)
	assert(data.Pets[other] == nil and Menu.Current() == "Inventory", "menu must leave a released pet")

	Menu.Open("PetDetails", { Uid = "nope" })
	Menu.Open("PetDetails", nil)
	assert(hasText(gui(player, "Menu_PetDetails"), "nicht mehr bei dir"))
	sim:AssertClean()
end

tests["a third pet replaces the first one"] = function(Sim)
	local a, b, c
	local sim, player, data, client = setup(Sim, function(data)
		a, b, c = pet(data, "puppy").Uid, pet(data, "fox").Uid, pet(data, "wolf").Uid
	end)
	local Actions = client.Require("UI.Pet.PetActions")
	for _, uid in { a, b, c } do
		sim.task.spawn(Actions.Equip, uid)
		sim:Advance(0.5)
	end
	assert(not data.EquippedPets[a] and data.EquippedPets[b] and data.EquippedPets[c])
	assert(countCards(gui(player, "PetHud"), "PetCard") == 2)
	sim:AssertClean()
end

tests["items: egg into incubator and back, feed, gift"] = function(Sim)
	local sim, player, data, client = setup(Sim, function(data)
		data.Incubator = nil
		data.Inventory = { egg_forest = 2, food_bone = 1, gift_small = 1 }
		data.EquippedPets[pet(data, "puppy").Uid] = true
	end)
	local Menu = client.Require("MenuController")
	Menu.Open("Inventory", { Tab = "Eggs" })
	sim:Advance(0.3)
	sim:Click(player, "In den Brutkasten", gui(player, "Menu_Inventory"))
	assert(data.Incubator and data.Incubator.EggId == "egg_forest" and data.Inventory.egg_forest == 1)
	data.Incubator.Progress = 2
	sim:Require("Services.DataService").MarkDirty(player, "Incubator")
	sim:Advance(0.3)
	sim:Click(player, "Herausnehmen", gui(player, "Menu_Inventory"))
	sim:Click(player, "Herausnehmen", gui(player, "Confirm"))
	sim:Advance(0.3)
	assert(data.Incubator == nil and data.Inventory.egg_forest == 2, "egg not returned")
	Menu.Open("Inventory", { Tab = "Gifts" })
	sim:Advance(0.3)
	sim:Click(player, "Öffnen!", gui(player, "Menu_Inventory"))
	assert((data.Inventory.gift_small or 0) == 0 and data.Stats.GiftsOpened == 1)
	sim:AssertClean()
end

tests["journal shows silhouettes and progress"] = function(Sim)
	local sim, player, _, client = setup(Sim, function(data)
		data.Journal = { puppy = { Normal = true, Neon = true } }
	end)
	client.Require("MenuController").Open("Journal")
	sim:Advance(0.5)
	local menu = gui(player, "Menu_Journal")
	assert(hasText(menu, "1 / 59") and hasText(menu, "0 / 59"))
	assert(countCards(menu, "Species_") == 3 and hasText(menu, "???"))
	press(sim, named(menu, "Origin_ocean"))
	sim:Advance(0.5)
	assert(countCards(menu, "Species_") == 10 and hasText(menu, "Noch unentdeckt"))
	local total = 0
	for _, group in client.Require("Menus.Journal").Groups() do
		total += #group.Pets
	end
	assert(total == 59)
	sim:AssertClean()
end

tests["egg shop: buy, too little money, guarantee, starter not for sale"] = function(Sim)
	local sim, player, data, client = setup(Sim, function(data)
		data.Cash = 400
		data.Flags.Pity_egg_basic = 10
	end)
	client.Require("MenuController").Open("EggShop", { Egg = "egg_basic" })
	sim:Advance(0.3)
	local menu = gui(player, "Menu_EggShop")
	assert(hasText(menu, "Unter 90 Eiern") and hasText(menu, "spätestens in 80 Eiern"))
	assert(hasText(menu, "44 %") or hasText(menu, "48 %"), "rarity sum missing")
	press(sim, named(menu, "Buy5"))
	assert(not data.Inventory.egg_basic and data.Cash == 400)
	press(sim, named(menu, "Buy1"))
	assert(data.Inventory.egg_basic == 1 and data.Cash == 50)
	press(sim, named(menu, "Buy1"))
	assert(data.Inventory.egg_basic == 1)
	press(sim, named(menu, "Egg_egg_starter"))
	assert(named(menu, "NotForSale") and not named(menu, "Buy1"))
	sim:AssertClean()
end

tests["pixel egg: bought with coins, hatches a pixel pet"] = function(Sim)
	local sim, player, data, client = setup(Sim, function(data)
		data.Cash, data.Gems, data.Inventory = 1300, 0, {}
	end)
	client.Require("MenuController").Open("EggShop", { Egg = "egg_pixel" })
	sim:Advance(0.3)
	press(sim, named(gui(player, "Menu_EggShop"), "Buy1"))
	assert(data.Inventory.egg_pixel == 1 and data.Cash == 100 and data.Gems == 0)
	data.Incubator = { EggId = "egg_pixel", Progress = 9 }
	sim:Advance(1.5)
	local ok, result = sim:Call(player, "Egg_Hatch")
	assert(ok, result)
	assert(sim:Require("Shared.Config.Pets")[result.Pet.Id].Origin == "pixel")
	sim:AssertClean()
end

tests["fusion: rules, suggestion and animation"] = function(Sim)
	local uids = {}
	local loved
	local sim, player, data, client = setup(Sim, function(data)
		for i = 1, 5 do
			uids[i] = pet(data, "fox", { Xp = 1e6 }).Uid
		end
		loved = pet(data, "fox", { Xp = 1e6, Favorite = true }).Uid
		pet(data, "puppy", { Xp = 1e6 })
		pet(data, "wolf")
	end)
	client.Require("MenuController").Open("Fusion", { Uid = uids[5] })
	sim:Advance(0.6)
	local menu = gui(player, "Menu_Fusion")
	assert(hasText(menu, "1 von 4"))
	assert(countCards(menu, "Pet_") == 4, "only matching pets may be offered")
	press(sim, named(menu, "Fuse"))
	assert(not gui(player, "Confirm"), "must be disabled")
	press(sim, named(menu, "Auto"))
	assert(hasText(menu, "Bereit!"))
	checkMenu(player, "Fusion")
	press(sim, named(menu, "Fuse"))
	sim:Click(player, "Los!", gui(player, "Confirm"))
	sim:Advance(0.5)
	assert(data.Pets[uids[5]] == nil and data.Pets[loved])
	assert(client.Require("Controllers.HatchController").IsPlaying() and gui(player, "Hatch"))
	assert(not named(gui(player, "Hatch"), "Species"), "result shown too early")
	sim:Advance(5)
	assert(hasText(gui(player, "Hatch"), "Neon Fuchs"))
	press(sim, named(gui(player, "Hatch"), "RevealEquip"))
	sim:Advance(0.5)
	assert(not gui(player, "Hatch"))
	local neon = 0
	for uid, p in data.Pets do
		if p.Kind == "Neon" then
			neon += 1
			assert(data.EquippedPets[uid], "not equipped")
		end
	end
	assert(neon == 1)
	sim:AssertClean()
end

tests["hatching: every egg effect, skip, naming, no double hatch"] = function(Sim)
	local sim, player, data, client = setup(Sim, function(data)
		data.EquippedPets[pet(data, "puppy").Uid] = true
	end)
	local Hatch = client.Require("Controllers.HatchController")
	local Data = sim:Require("Services.DataService")
	sim.task.spawn(Hatch.Hatch)
	sim:Advance(0.5)
	assert(not gui(player, "Hatch"), "egg is not ready")
	local n = 0
	for id, egg in sim:Require("Shared.Config.Eggs") do
		n += 1
		data.Incubator = { EggId = id, Progress = egg.HatchTasks }
		Data.MarkDirty(player, "Incubator")
		sim:Advance(0.3)
		local before = 0
		for _ in data.Pets do
			before += 1
		end
		local button = named(gui(player, "PetHud"), "HatchButton")
		assert(button, "no hatch button for " .. id)
		button.Activated:Fire()
		sim.task.spawn(Hatch.Hatch) -- double click
		sim:Advance(1)
		local stage = assert(gui(player, "Hatch"), id)
		assert(not named(stage, "Species"), "result shown too early")
		if n % 2 == 0 then
			named(stage, "Backdrop").Activated:Fire()
			sim:Advance(0.3)
		else
			sim:Advance(3.5)
		end
		assert(named(stage, "Species"), "no reveal for " .. id)
		local problems = layout(named(stage, "Root"), 1280, 662)
		for _, p in problems do
			-- backdrop, flash, rays and flying particles may leave the screen or overlap
			assert(p:find("Backdrop") or p:find("Flash") or p:find("Rays") or p:find("Effects") or p:find("Bolts"), p)
		end
		if n == 1 then
			named(stage, "PetName").Text = "Krümel"
		end
		press(sim, named(stage, "RevealDone"))
		sim:Advance(0.6)
		assert(not gui(player, "Hatch") and not Hatch.IsPlaying())
		local after, renamed = 0, false
		for _, p in data.Pets do
			after += 1
			renamed = renamed or p.Name == "Krümel"
		end
		assert(after == before + 1, `{id}: {after - before} pets`)
		assert(renamed)
	end
	assert(n == 7)
	sim:AssertClean()
end

tests["hud: cards, tricks, hints and size"] = function(Sim)
	local a
	local sim, player, data, client = setup(Sim, function(data)
		a = pet(data, "puppy").Uid
		data.EquippedPets[a] = true
		data.EquippedPets[pet(data, "coral_serpent", { Name = "WWWWWWWWWWWWWWWWWWWW" }).Uid] = true
	end)
	-- equipped pets in the saved data are only picked up on load
	local hud = gui(player, "PetHud")
	local column = named(hud, "Column")
	assert(column.Position.X.Offset == 16 and column.Size.X.Offset <= 210)
	assert(countCards(hud, "PetCard") == 2 and named(hud, "IncubatorCard"))
	local problems = layout(column, column.Size.X.Offset, column.Size.Y.Offset)
	assert(#problems == 0, table.concat(problems, "\n"))
	press(sim, named(hud, "Trick"))
	local popup = assert(named(hud, "Popup"), "no trick picker")
	local panel = named(popup, "Panel")
	assert(panel.Position.X.Offset - panel.Size.X.Offset / 2 >= 16 + 210, "popup covers the cards")
	press(sim, named(hud, "Trick"))
	assert(not named(hud, "Popup"))
	local PetService = sim:Require("Services.PetService")
	for uid in table.clone(data.EquippedPets) do
		data.EquippedPets[uid] = nil
		assert(PetService.Equip(player, uid))
	end
	player:SetAttribute("TitleScreen", nil)
	press(sim, named(hud, "Stroke"))
	local stroked = 0
	for _, state in sim._services.ReplicatedStorage.PetState:GetChildren() do
		stroked += if state:GetAttribute("Action") == "Stroke" then 1 else 0
	end
	assert(stroked == 1, "hand button")
	press(sim, named(hud, "Details"))
	assert(client.Require("MenuController").Current() == "PetDetails")
	data.Incubator = nil
	data.EquippedPets = {}
	for _, key in { "Incubator", "EquippedPets" } do
		sim:Require("Services.DataService").MarkDirty(player, key)
	end
	sim:Advance(0.3)
	assert(countCards(hud, "PetCard") == 0 and named(hud, "NoPet") and named(hud, "NoEgg"))
	problems = layout(column, column.Size.X.Offset, column.Size.Y.Offset)
	assert(#problems == 0, table.concat(problems, "\n"))
	sim:AssertClean()
end

return tests
