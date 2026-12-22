--!strict
--[[
	Townspeople and animals, rendered only on the client: shopkeepers at "NpcSpot" markers, pets at "PetSpot"
	markers and people strolling along WorldLayout.NpcPaths. Walkers are a pure function of the server time, so
	all players see them at the same place without any network traffic.
	Characters are built when the camera comes near and taken out of the world when it leaves.
]]
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local PetModelBuilder = require(ReplicatedStorage.Shared.Builders.PetModelBuilder)
local WorldLayout = require(ReplicatedStorage.Shared.Config.WorldLayout)
local ClientData = require(script.Parent.Parent.ClientData)
local Theme = require(script.Parent.Parent.UI.Theme)

local SHOW_RANGE, SHOW_RANGE_LOW = 150, 80
local SMOOTH_RANGE = 70 -- beyond that characters move with reduced frame rate
local TALK_RANGE = 13
local TALK_TIME, TALK_PAUSE = 5, 14
local WALK_SPEED = 5.5

local rgb = Color3.fromRGB
local localPlayer = Players.LocalPlayer

local NpcController = {}

type Look = { Name: string, Skin: Color3, Hair: Color3, Shirt: Color3, Pants: Color3, Style: string, Hat: string?, HatColor: Color3?, Apron: Color3? }
type Person = Look & { Lines: { string } }

local SKIN = { rgb(255, 214, 180), rgb(236, 184, 140), rgb(190, 132, 92), rgb(132, 88, 62) }

local function person(name: string, skin: number, hair: Color3, style: string, shirt: Color3, pants: Color3, extra: { [string]: any }, lines: { string }): Person
	return {
		Name = name, Skin = SKIN[skin], Hair = hair, Style = style, Shirt = shirt, Pants = pants,
		Hat = extra.Hat, HatColor = extra.HatColor, Apron = extra.Apron, Lines = lines,
	}
end

local BROWN, BLACK, BLOND, RED, GREY = rgb(112, 72, 46), rgb(48, 40, 48), rgb(244, 208, 116), rgb(208, 92, 52), rgb(206, 206, 214)
local JEANS, DARK = rgb(84, 110, 170), rgb(70, 66, 92)

-- Lines are texts for players, so German.
NpcController.People = {
	egg = person("Frau Nest", 1, RED, "Bun", rgb(255, 240, 214), JEANS, { Apron = rgb(255, 122, 89) }, {
		"Willkommen im Eierladen! Hörst du, wie es knistert?", "Je seltener das Ei, desto größer die Überraschung.",
		"Kümmere dich gut um dein Tier, dann schlüpft das nächste Ei schneller!", "Psst … im Wald-Ei wohnt manchmal ein Fuchs.",
	}),
	pet = person("Herr Pfötchen", 2, BROWN, "Short", rgb(142, 224, 190), JEANS, { Apron = rgb(64, 178, 191) }, {
		"Hallo! Alle unsere Tiere sind frisch gestreichelt.", "Ein gutes Futter ist der Anfang jeder Freundschaft.", "Die Kätzchen haben heute schon dreimal geschlafen.",
	}),
	furniture = person("Lina Leiste", 3, BLACK, "Long", rgb(206, 182, 250), DARK, { Apron = rgb(158, 116, 236) }, {
		"Ein neues Sofa macht jedes Haus gemütlicher!", "Tipp: Mit Bett und Napf erfüllst du Bedürfnisse direkt zu Hause.", "Setz dich ruhig. Aber bitte nicht einschlafen!",
	}),
	market = person("Toni Tüte", 1, BLOND, "Short", rgb(160, 216, 104), JEANS, { Apron = rgb(70, 156, 90), Hat = "Cap", HatColor = rgb(70, 156, 90) }, {
		"Heute im Angebot: Äpfel, so rot wie eine Feuerwehr!", "Hat dein Tier sein Lieblingsfutter schon probiert?", "Tüte dazu?",
	}),
	lab = person("Professorin Funkel", 4, GREY, "Bun", rgb(250, 250, 255), DARK, { Hat = "Goggles", HatColor = rgb(90, 235, 255) }, {
		"Vier gleiche, ausgewachsene Tiere … und ZAPP! Neon!", "Nicht erschrecken, das Leuchten ist ganz normal.", "Vier Neon-Tiere ergeben ein Mega-Tier. Wissenschaft!",
	}),
	estate = person("Bürgermeister Baum", 2, GREY, "Short", rgb(64, 110, 160), DARK, { Hat = "Top", HatColor = rgb(52, 48, 68) }, {
		"Willkommen im Rathaus! Auf der Suche nach einem Traumhaus?", "Jedes Haus erzählt eine Geschichte. Welche erzählt deins?", "Unsere Stadt hat viele Geheimnisse. Halte die Augen offen!",
	}),
	gift = person("Mila Schleife", 1, rgb(255, 158, 196), "Long", rgb(255, 240, 246), rgb(236, 86, 140), { Apron = rgb(255, 158, 196) }, {
		"Schön, dass du da bist! Hast du dein Geschenk schon abgeholt?", "Komm jeden Tag vorbei, dann werden die Geschenke immer besser!", "Schleifen machen alles schöner.",
	}),
	dealer = person("Rudi Räderwerk", 3, BLACK, "Short", rgb(84, 146, 240), DARK, { Hat = "Cap", HatColor = rgb(255, 208, 84) }, {
		"Probesitzen kostet nichts!", "Mit Upgrades fliegst du förmlich über die Straße.", "Immer schön am Zebrastreifen anhalten, ja?",
	}),
	teacher = person("Frau Klug", 2, BROWN, "Bun", rgb(255, 208, 84), DARK, {}, {
		"Guten Morgen! Heute lernen wir, wie man Schildkröten zählt.", "Deine Tiere dürfen gern mitlernen.", "Kein Rennen auf dem Flur!",
	}),
	nurse = person("Schwester Ina", 1, BLOND, "Bun", rgb(250, 250, 255), rgb(64, 178, 191), { Hat = "Cap", HatColor = rgb(250, 250, 255) }, {
		"Wo tut es denn weh?", "Der Behandlungsraum ist gleich rechts.", "Ein Pflaster und ein Lächeln, das hilft fast immer.",
	}),
	doctor = person("Dr. Heilmann", 4, BLACK, "Short", rgb(250, 250, 255), rgb(64, 178, 191), {}, {
		"Leg dich hin, das haben wir gleich.", "Einmal Aaaaah sagen, bitte! Dein Tier auch.", "Viel trinken und viel kuscheln: ärztlicher Rat.",
	}),
	ranger = person("Ranger Moos", 2, BROWN, "Short", rgb(110, 150, 90), rgb(120, 92, 66), { Hat = "Wide", HatColor = rgb(150, 116, 78) }, {
		"Willkommen auf dem Campingplatz! Zelte sind frei.", "Nachts tanzen hier die Glühwürmchen.", "Folge im Wald den leuchtenden Pilzen, wenn du dich traust.",
	}),
	beach = person("Kai Kokos", 3, BLOND, "Short", rgb(255, 164, 72), rgb(134, 206, 250), { Hat = "Wide", HatColor = rgb(250, 232, 180) }, {
		"Eis! Limo! Gute Laune!", "Vom Steg aus kann man eine Insel sehen. Wer da wohl war?", "Der Leuchtturm hat den besten Ausblick der Stadt.",
	}),
	farmer = person("Bauer Hafer", 1, RED, "Short", rgb(236, 86, 92), JEANS, { Hat = "Wide", HatColor = rgb(255, 208, 84) }, {
		"Moin! Die Sonnenblumen sind dieses Jahr riesig.", "Im Heuhaufen hat neulich etwas geglitzert …", "Mein Ferkel mag dich!",
	}),
	miner = person("Gustav Glimmer", 2, GREY, "Short", rgb(150, 146, 160), DARK, { Hat = "Goggles", HatColor = rgb(255, 208, 84) }, {
		"Oh, Besuch! Hierher verirrt sich selten jemand.", "In der Ostnische soll einmal ein Drache geschlafen haben.", "Die Kristalle singen, wenn es ganz still ist.",
	}),
	fruit = person("Olga Obst", 1, BROWN, "Bun", rgb(255, 208, 84), JEANS, { Apron = rgb(236, 86, 92) }, { "Frische Beeren! Probier mal!", "Ein Apfel am Tag macht jedes Fell glänzend." }),
	juice = person("Sina Saft", 4, BLACK, "Long", rgb(255, 158, 196), JEANS, { Apron = rgb(255, 208, 84) }, { "Durst? Der Beerensaft ist ein Gedicht!", "Gerührt, nicht geschüttelt." }),
	baker = person("Bruno Brezel", 2, BROWN, "Short", rgb(250, 247, 240), DARK, { Apron = rgb(250, 247, 240), Hat = "Chef", HatColor = rgb(250, 250, 255) }, { "Vorsicht, die Brezeln sind noch warm!", "Der Duft lockt sogar die Enten aus dem Park an." }),
	walker_a = person("Emil", 1, BROWN, "Short", rgb(134, 206, 250), JEANS, {}, { "Schönes Wetter heute, oder?", "Ich suche einen Kristall. Angeblich ist einer hinter der Bühne." }),
	walker_b = person("Nora", 3, BLACK, "Long", rgb(255, 122, 89), DARK, {}, { "Mein Welpe braucht dringend Auslauf.", "Kennst du schon den Wasserfall im Park?" }),
	walker_c = person("Opa Karl", 2, GREY, "Short", rgb(150, 164, 130), DARK, { Hat = "Wide", HatColor = rgb(120, 110, 96) }, { "Früher war hier alles Wiese!", "Eine Runde um den Brunnen hält jung." }),
	walker_d = person("Jule", 1, RED, "Long", rgb(142, 224, 190), JEANS, {}, { "Ich wohne gleich da vorn. Komm mal vorbei!", "Hast du schon jemanden besucht heute?" }),
	walker_e = person("Ben", 4, BLACK, "Short", rgb(255, 208, 84), JEANS, { Hat = "Cap", HatColor = rgb(236, 86, 92) }, { "Wer zuerst am Strand ist!", "Auf dem Sportplatz liegt immer ein Ball." }),
	walker_f = person("Tante Rosa", 2, rgb(255, 158, 196), "Bun", rgb(206, 182, 250), rgb(158, 116, 236), {}, { "Die Blumen im Park riechen himmlisch.", "Bleib nicht zu lange auf, Schätzchen!" }),
	walker_g = person("Mats", 1, BLOND, "Short", rgb(84, 146, 240), DARK, {}, { "Mein Boot liegt am Steg. Es heißt Knurrhahn.", "Bei Sonnenuntergang ist es hier am schönsten." }),
} :: { [string]: Person }

-- Offset = position on the path (0..1); Pet follows its owner.
local WALKERS = {
	{ Id = "walker_a", Path = "plaza", Offset = 0 },
	{ Id = "walker_b", Path = "plaza", Offset = 0.45, Pet = "puppy" },
	{ Id = "walker_c", Path = "fountain", Offset = 0.2 },
	{ Id = "walker_d", Path = "homes_north", Offset = 0.1, Pet = "kitten" },
	{ Id = "walker_e", Path = "homes_south", Offset = 0.6 },
	{ Id = "walker_f", Path = "park", Offset = 0.3, Pet = "bunny" },
	{ Id = "walker_c", Path = "park", Offset = 0.8 },
	{ Id = "walker_g", Path = "promenade", Offset = 0.2 },
	{ Id = "walker_b", Path = "promenade", Offset = 0.75, Pet = "duckling" },
	{ Id = "walker_e", Path = "school", Offset = 0.5 },
	{ Id = "walker_f", Path = "hospital", Offset = 0.2 },
} :: { { Id: string, Path: string, Offset: number, Pet: string? } }

-- CHARACTER MODEL ---------------------------------------------------------------------------------

type Piece = { Part: BasePart, Offset: CFrame, Group: number }
type Rig = { Model: Model, Head: BasePart, Pieces: { Piece }, Parts: { BasePart }, Frames: { CFrame } }

local BODY, HEAD, ARM_L, ARM_R, LEG_L, LEG_R = 1, 2, 3, 4, 5, 6
local PIVOTS = {
	[BODY] = CFrame.new(0, 2.1, 0), [HEAD] = CFrame.new(0, 4.1, 0), [ARM_L] = CFrame.new(-1.15, 3.8, 0), [ARM_R] = CFrame.new(1.15, 3.8, 0),
	[LEG_L] = CFrame.new(-0.5, 2.1, 0), [LEG_R] = CFrame.new(0.5, 2.1, 0),
}

-- 5.6 studs high, feet at y = 0 of the root frame, looks to -Z.
local function buildPerson(look: Look): Rig
	local model = Instance.new("Model")
	model.Name = "Npc_" .. look.Name
	local rig: Rig = { Model = model, Head = nil :: any, Pieces = {}, Parts = {}, Frames = {} }
	local function add(group: number, shape: string, size: Vector3, at: Vector3, color: Color3, rot: CFrame?): BasePart
		local part = Instance.new("Part")
		if shape == "Ball" then
			part.Shape = Enum.PartType.Ball
		elseif shape == "Cylinder" then
			part.Shape = Enum.PartType.Cylinder
		end
		part.Size = size
		part.Color = color
		part.Material = Enum.Material.SmoothPlastic
		part.Anchored = true
		part.CanCollide = false
		part.CanTouch = false
		part.CanQuery = false
		part.CastShadow = group == BODY
		part.Parent = model
		local offset = PIVOTS[group]:ToObjectSpace(CFrame.new(at) * (rot or CFrame.identity))
		table.insert(rig.Pieces, { Part = part, Offset = offset, Group = group })
		table.insert(rig.Parts, part)
		table.insert(rig.Frames, CFrame.identity)
		return part
	end
	local v3 = Vector3.new
	local UP = CFrame.Angles(0, 0, math.pi / 2)
	add(BODY, "Block", v3(1.9, 2, 1.1), v3(0, 3.05, 0), look.Shirt)
	add(BODY, "Block", v3(1.95, 0.35, 1.15), v3(0, 2.15, 0), look.Pants:Lerp(rgb(0, 0, 0), 0.25))
	if look.Apron then
		add(BODY, "Block", v3(1.5, 1.7, 0.12), v3(0, 2.75, -0.6), look.Apron)
		add(BODY, "Block", v3(0.7, 0.5, 0.06), v3(0, 2.4, -0.68), look.Apron:Lerp(rgb(255, 255, 255), 0.35))
	end
	rig.Head = add(HEAD, "Ball", Vector3.one * 1.7, v3(0, 4.75, 0), look.Skin)
	for _, side in { -1, 1 } do
		add(HEAD, "Ball", Vector3.one * 0.24, v3(side * 0.32, 4.85, -0.76), rgb(48, 40, 56))
		add(HEAD, "Ball", Vector3.one * 0.26, v3(side * 0.5, 4.55, -0.63), look.Skin:Lerp(rgb(255, 110, 120), 0.45))
		local arm = if side == -1 then ARM_L else ARM_R
		add(arm, "Block", v3(0.6, 1.5, 0.7), v3(side * 1.25, 3.2, 0), look.Shirt:Lerp(rgb(255, 255, 255), 0.08))
		add(arm, "Ball", Vector3.one * 0.66, v3(side * 1.25, 2.3, 0), look.Skin)
		local leg = if side == -1 then LEG_L else LEG_R
		add(leg, "Block", v3(0.85, 1.8, 0.95), v3(side * 0.5, 1.2, 0), look.Pants)
		add(leg, "Block", v3(0.9, 0.4, 1.25), v3(side * 0.5, 0.2, -0.12), rgb(74, 58, 70))
	end
	add(HEAD, "Block", v3(0.42, 0.09, 0.1), v3(0, 4.45, -0.8), rgb(176, 74, 84))
	-- hair
	add(HEAD, "Ball", Vector3.one * 1.8, v3(0, 4.92, 0.18), look.Hair)
	if look.Style == "Bun" then
		add(HEAD, "Ball", Vector3.one * 0.85, v3(0, 5.75, 0.4), look.Hair)
	elseif look.Style == "Long" then
		add(HEAD, "Block", v3(1.6, 1.7, 0.6), v3(0, 4.2, 0.6), look.Hair)
	end
	local hat = look.HatColor or rgb(255, 255, 255)
	if look.Hat == "Cap" then
		add(HEAD, "Cylinder", v3(0.6, 1.7, 1.7), v3(0, 5.6, 0.05), hat, UP)
		add(HEAD, "Block", v3(1.2, 0.14, 0.8), v3(0, 5.36, -1), hat)
	elseif look.Hat == "Wide" then
		add(HEAD, "Cylinder", v3(0.16, 2.9, 2.9), v3(0, 5.35, 0), hat, UP)
		add(HEAD, "Cylinder", v3(0.7, 1.6, 1.6), v3(0, 5.75, 0), hat, UP)
	elseif look.Hat == "Top" then
		add(HEAD, "Cylinder", v3(0.14, 2.3, 2.3), v3(0, 5.45, 0), hat, UP)
		add(HEAD, "Cylinder", v3(1.3, 1.5, 1.5), v3(0, 6.1, 0), hat, UP)
	elseif look.Hat == "Chef" then
		add(HEAD, "Cylinder", v3(0.8, 1.5, 1.5), v3(0, 5.8, 0), hat, UP)
		add(HEAD, "Ball", Vector3.one * 1.8, v3(0, 6.4, 0), hat)
	elseif look.Hat == "Goggles" then
		add(HEAD, "Block", v3(1.8, 0.3, 1.8), v3(0, 5.3, 0), rgb(80, 72, 92))
		for _, side in { -1, 1 } do
			add(HEAD, "Cylinder", v3(0.3, 0.6, 0.6), v3(side * 0.38, 5.32, -0.95), hat, CFrame.Angles(0, math.pi / 2, 0))
		end
	end
	return rig
end

local groups: { CFrame } = table.create(6, CFrame.identity)
local angles = CFrame.Angles

-- walk: 0 standing .. 1 walking; wave: 0..1; look = head yaw towards the player
local function pose(rig: Rig, root: CFrame, t: number, walk: number, wave: number, lookYaw: number)
	local step = math.sin(t * 7) * 0.65 * walk
	local breathe = math.sin(t * 1.8)
	local bob = CFrame.new(0, math.abs(math.cos(t * 7)) * 0.12 * walk + breathe * 0.03, 0)
	local base = root * bob
	groups[BODY] = base * PIVOTS[BODY] * angles(-0.05 * walk, 0, breathe * 0.012)
	groups[HEAD] = base * PIVOTS[HEAD] * angles(breathe * 0.02, lookYaw, 0)
	groups[ARM_L] = base * PIVOTS[ARM_L] * angles(-step, 0, -0.08 - breathe * 0.03)
	groups[ARM_R] = base * PIVOTS[ARM_R] * angles(step * (1 - wave), 0, 0.08 + wave * (2.5 + math.sin(t * 9) * 0.35))
	groups[LEG_L] = root * PIVOTS[LEG_L] * angles(step, 0, 0)
	groups[LEG_R] = root * PIVOTS[LEG_R] * angles(-step, 0, 0)
	for i, piece in rig.Pieces do
		rig.Frames[i] = groups[piece.Group] * piece.Offset
	end
	workspace:BulkMoveTo(rig.Parts, rig.Frames, Enum.BulkMoveMode.FireCFrameChanged)
end

-- SPEECH BUBBLES ----------------------------------------------------------------------------------

local function buildBubble(head: BasePart, name: string): (BillboardGui, TextLabel)
	local gui = Instance.new("BillboardGui")
	gui.Name = "Speech"
	gui.Size = UDim2.fromOffset(230, 74)
	gui.StudsOffsetWorldSpace = Vector3.new(0, 2.6, 0)
	gui.MaxDistance = 45
	gui.LightInfluence = 0
	gui.Enabled = false
	local frame = Instance.new("Frame")
	frame.AnchorPoint = Vector2.new(0.5, 1)
	frame.Position = UDim2.fromScale(0.5, 1)
	frame.Size = UDim2.fromScale(1, 1)
	frame.BackgroundColor3 = Theme.Colors.Surface
	frame.Parent = gui
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, Theme.Corner.Card)
	corner.Parent = frame
	local stroke = Instance.new("UIStroke")
	stroke.Color = Theme.Colors.Secondary
	stroke.Thickness = 2
	stroke.Parent = frame
	local title = Instance.new("TextLabel")
	title.BackgroundTransparency = 1
	title.Position = UDim2.fromOffset(12, 6)
	title.Size = UDim2.new(1, -24, 0, 16)
	title.FontFace = Theme.Fonts.Title
	title.TextSize = 14
	title.TextColor3 = Theme.Colors.Secondary
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.Text = name
	title.Parent = frame
	local label = Instance.new("TextLabel")
	label.Name = "Line"
	label.BackgroundTransparency = 1
	label.Position = UDim2.fromOffset(12, 23)
	label.Size = UDim2.new(1, -24, 1, -30)
	label.FontFace = Theme.Fonts.Body
	label.TextSize = 15
	label.TextWrapped = true
	label.TextColor3 = Theme.Colors.Text
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.TextYAlignment = Enum.TextYAlignment.Top
	label.Parent = frame
	gui.Parent = head
	return gui, label
end

-- ACTORS ------------------------------------------------------------------------------------------

type Actor = {
	Person: Person?,
	PetId: string?,
	PetAge: number,
	Radius: number,
	Seed: number,
	Where: (t: number) -> (CFrame, number), -- frame at the feet, walking 0..1
	Rig: Rig?,
	Pet: Model?,
	PetHeight: number,
	Visible: boolean,
	Next: number,
	Bubble: BillboardGui?,
	Label: TextLabel?,
	TalkUntil: number,
	TalkAgain: number,
	Line: number,
	Yaw: number,
}

local actors: { Actor } = {}
local bySpot: { [Instance]: Actor } = {}
local folder: Folder
local lowDetail = false

local function newActor(where: (number) -> (CFrame, number), someone: Person?, petId: string?, seed: number): Actor
	local actor: Actor = {
		Person = someone, PetId = petId, PetAge = 3, Radius = 0, Seed = seed, Where = where, Rig = nil, Pet = nil, PetHeight = 1,
		Visible = false, Next = 0, Bubble = nil, Label = nil, TalkUntil = 0, TalkAgain = 0, Line = math.floor(seed) % 5, Yaw = 0,
	}
	table.insert(actors, actor)
	return actor
end

local function removeActor(actor: Actor)
	local index = table.find(actors, actor)
	if index then
		table.remove(actors, index)
	end
	if actor.Rig then
		actor.Rig.Model:Destroy()
	end
	if actor.Pet then
		actor.Pet:Destroy()
	end
end

local function setVisible(actor: Actor, visible: boolean)
	if actor.Visible == visible then
		return
	end
	actor.Visible = visible
	if visible and actor.Person and not actor.Rig then
		actor.Rig = buildPerson(actor.Person)
	elseif visible and actor.PetId and not actor.Pet then
		local ok, model = pcall(PetModelBuilder.Build, actor.PetId, "Normal", actor.PetAge)
		if not ok then
			warn("[Npc]", actor.PetId, model)
			actor.PetId = nil
			return
		end
		for _, d in model:GetDescendants() do
			if d:IsA("BasePart") then
				d.CanCollide = false
				d.CanQuery = false
				d.CanTouch = false
			end
		end
		actor.PetHeight = (model:GetAttribute("GroundOffset") :: number?) or model:GetExtentsSize().Y / 2
		actor.Pet = model
	end
	local rig = actor.Rig :: Rig?
	local model = if rig then rig.Model else actor.Pet
	if model then
		model.Parent = if visible then folder else nil
	end
end

local function talk(actor: Actor, distance: number, now: number)
	local someone, rig = actor.Person, actor.Rig
	if not someone or not rig then
		return
	end
	if now < actor.TalkUntil then
		return
	end
	if actor.Bubble and actor.Bubble.Enabled then
		actor.Bubble.Enabled = false
	end
	if distance < TALK_RANGE and now >= actor.TalkAgain then
		if not actor.Bubble then
			actor.Bubble, actor.Label = buildBubble(rig.Head, someone.Name)
		end
		actor.Line = actor.Line % #someone.Lines + 1
		local label, bubble = actor.Label :: TextLabel, actor.Bubble :: BillboardGui
		label.Text = someone.Lines[actor.Line]
		bubble.Enabled = true
		actor.TalkUntil = now + TALK_TIME
		actor.TalkAgain = now + TALK_TIME + TALK_PAUSE
	end
end

local function updateActor(actor: Actor, t: number, now: number, dt: number, camera: Vector3, player: Vector3?)
	local frame, walking = actor.Where(t)
	local distance = (frame.Position - camera).Magnitude
	setVisible(actor, distance < (if lowDetail then SHOW_RANGE_LOW else SHOW_RANGE))
	if not actor.Visible then
		actor.Next = now + 0.5
		return
	end
	actor.Next = if distance > SMOOTH_RANGE then now + 0.1 elseif lowDetail then now + 0.05 else 0
	if actor.Rig then
		local wave, yaw = 0, 0
		if player then
			local rel = frame:PointToObjectSpace(player)
			local gap = rel.Magnitude
			if gap < TALK_RANGE + 6 then
				yaw = math.clamp(math.atan2(-rel.X, -rel.Z), -1, 1)
			end
			talk(actor, gap, now)
			if now < actor.TalkUntil and actor.TalkUntil - now > TALK_TIME - 1.6 then
				wave = 1
			end
		end
		actor.Yaw += (yaw - actor.Yaw) * math.min(1, dt * 6)
		pose(actor.Rig, frame, t + actor.Seed, walking, wave, actor.Yaw)
	elseif actor.Pet then
		local hop = math.abs(math.sin((t + actor.Seed) * 6)) * 0.35 * walking
		local breathe = math.sin((t + actor.Seed) * 2) * 0.03
		actor.Pet:PivotTo(frame * CFrame.new(0, actor.PetHeight + hop + breathe, 0) * angles(0, 0, math.sin((t + actor.Seed) * 6) * 0.05 * walking))
	end
end

-- PATHS -------------------------------------------------------------------------------------------

type Track = { Points: { Vector3 }, Starts: { number }, Length: number }

-- Closed track; back-and-forth paths get their way back appended.
local function buildTrack(path: WorldLayout.NpcPath): Track
	local points = table.clone(path.Points)
	if not path.Loop then
		for i = #path.Points - 1, 2, -1 do
			table.insert(points, path.Points[i])
		end
	end
	local starts, length = {}, 0
	for i, p in points do
		starts[i] = length
		length += (points[i % #points + 1] - p).Magnitude
	end
	return { Points = points, Starts = starts, Length = length }
end

local function along(track: Track, distance: number): Vector3
	local d = distance % track.Length
	for i = #track.Points, 1, -1 do
		if d >= track.Starts[i] then
			local a, b = track.Points[i], track.Points[i % #track.Points + 1]
			local span = (b - a).Magnitude
			return a:Lerp(b, (d - track.Starts[i]) / span)
		end
	end
	return track.Points[1]
end
NpcController._along = along
NpcController._buildTrack = buildTrack

local function trackFrame(track: Track, distance: number, side: number): CFrame
	local here = along(track, distance)
	local direction = along(track, distance + 1.4) - along(track, distance - 1.4)
	if direction.Magnitude < 0.2 then
		direction = Vector3.xAxis -- exactly at a turning point
	end
	return CFrame.lookAlong(here, direction.Unit) * CFrame.new(side, 0, 0)
end

-- Slow wandering inside a circle, deterministic and with breaks.
local function wander(base: CFrame, radius: number, seed: number): (number) -> (CFrame, number)
	return function(t: number)
		local s = t * 0.35 + seed
		-- progress stands still for a part of every cycle
		local cycle = s % 4
		local moving = math.clamp(math.min(cycle, 3 - cycle) * 4, 0, 1)
		local p = math.floor(s / 4) * 2.6 + math.min(cycle, 3) / 3 * 2.6
		local x, z = math.sin(p) * radius, math.sin(p * 1.7 + seed) * radius
		local dx, dz = math.cos(p), 1.7 * math.cos(p * 1.7 + seed)
		local direction = Vector3.new(dx, 0, dz)
		if direction.Magnitude < 0.05 then
			direction = Vector3.xAxis
		end
		return CFrame.lookAlong(base.Position + Vector3.new(x, 0, z), direction.Unit), moving
	end
end

-- START -------------------------------------------------------------------------------------------

local function addSpot(part: BasePart)
	if bySpot[part] then
		return
	end
	-- the marker stands on the floor: its lower edge is the ground
	local base = part.CFrame * CFrame.new(0, -part.Size.Y / 2, 0)
	local seed = (part.Position.X * 0.37 + part.Position.Z * 0.61) % 97
	local petId = part:GetAttribute("PetId") :: string?
	if petId then
		local radius = (part:GetAttribute("Radius") :: number?) or 2
		local actor = newActor(wander(base, radius, seed), nil, petId, seed)
		actor.PetAge = (part:GetAttribute("Age") :: number?) or 3
		bySpot[part] = actor
		return
	end
	local someone = NpcController.People[(part:GetAttribute("NpcId") :: string?) or ""]
	if someone then
		bySpot[part] = newActor(function()
			return base, 0
		end, someone, nil, seed)
	else
		warn("[Npc] unknown character", part:GetAttribute("NpcId"))
	end
end

local function removeSpot(part: BasePart)
	local actor = bySpot[part]
	if actor then
		bySpot[part] = nil
		removeActor(actor)
	end
end

function NpcController.Count(): (number, number)
	local visible = 0
	for _, actor in actors do
		if actor.Visible then
			visible += 1
		end
	end
	return #actors, visible
end

function NpcController.Start()
	folder = Instance.new("Folder")
	folder.Name = "LocalNpcs"
	folder.Parent = workspace
	lowDetail = ClientData.Get().Settings.LowDetail == true
	ClientData.OnChanged("Settings", function()
		lowDetail = ClientData.Get().Settings.LowDetail == true
	end)

	for _, tag in { "NpcSpot", "PetSpot" } do
		CollectionService:GetInstanceAddedSignal(tag):Connect(addSpot :: any)
		CollectionService:GetInstanceRemovedSignal(tag):Connect(removeSpot :: any)
		for _, part in CollectionService:GetTagged(tag) do
			addSpot(part :: BasePart)
		end
	end
	local tracks: { [string]: Track } = {}
	for name, path in WorldLayout.NpcPaths do
		tracks[name] = buildTrack(path)
	end
	for i, walker in WALKERS do
		local track = tracks[walker.Path]
		local function where(delay: number, side: number): (number) -> (CFrame, number)
			return function(t: number)
				return trackFrame(track, t * WALK_SPEED + walker.Offset * track.Length - delay, side), 1
			end
		end
		newActor(where(0, 0), NpcController.People[walker.Id], nil, i * 3.7)
		if walker.Pet then
			newActor(where(4, 1.2), nil, walker.Pet, i * 2.9)
		end
	end

	RunService.Heartbeat:Connect(function(dt)
		local camera = workspace.CurrentCamera
		if not camera then
			return
		end
		local character = localPlayer.Character
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		local now = os.clock()
		local t = workspace:GetServerTimeNow() % 86400
		for _, actor in actors do
			if now >= actor.Next then
				updateActor(actor, t, now, dt, camera.CFrame.Position, root and root.Position)
			end
		end
	end)
end

return NpcController
