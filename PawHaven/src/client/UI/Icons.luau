--!strict
--[[
	PawHaven's own symbols (coin, gem, close, backpack ...), drawn from rounded frames so nothing has to be uploaded.
	Texts keep their emoji as a short name: UIKit.Text and UIKit.Button replace every emoji in BY_EMOJI by the drawing.

	Own picture instead of a drawing: upload the PNG (square, transparent background) in Studio's Asset Manager and
	enter its id in IMAGES, for example  coin = "rbxassetid://1234567890".
]]
local Icons = {}

local IMAGES: { [string]: string } = {}

local BY_EMOJI: { [string]: string } = {
	["✕"] = "close", ["✓"] = "check", ["✔"] = "check", ["☰"] = "menu", ["💵"] = "coin", ["💰"] = "coin", ["💎"] = "gem", ["🎒"] = "backpack",
	["🛍"] = "bag", ["📋"] = "clipboard", ["🏠"] = "house", ["🏡"] = "house", ["🤝"] = "trade", ["🎁"] = "gift", ["📖"] = "journal", ["🗺"] = "map",
	["🚗"] = "car", ["📒"] = "album", ["😀"] = "smile", ["🙂"] = "smile", ["⚙"] = "gear", ["✏"] = "pencil", ["🐾"] = "paw", ["🥚"] = "egg",
	["🍎"] = "apple", ["💧"] = "drop", ["🎾"] = "ball", ["🛋"] = "sofa", ["📚"] = "books", ["🚿"] = "shower", ["😴"] = "sleep",
	["🌳"] = "tree", ["🏕"] = "tent", ["🎪"] = "circus", ["🏖"] = "beach", ["🛝"] = "slide", ["🤒"] = "sick", ["🛒"] = "cart", ["🔑"] = "key",
	["🔍"] = "search", ["🤚"] = "hand", ["✋"] = "hand", ["✨"] = "sparkle", ["🔒"] = "lock", ["🎟"] = "ticket", ["👤"] = "profile", ["📍"] = "pin",
	["💛"] = "heart", ["💖"] = "heart", ["❤"] = "heart", ["🧡"] = "heart",
}

local function rgb(hex: number): Color3
	return Color3.fromRGB(hex // 65536, hex // 256 % 256, hex % 256)
end
local INK = rgb(0x3A2A4C) -- outline of every symbol
local WHITE, CREAM = rgb(0xFFFFFF), rgb(0xFFF3D9)
local GOLD, GOLD_LIGHT, GOLD_DARK = rgb(0xFFC83D), rgb(0xFFE694), rgb(0xEE9A22)
local RED, CORAL, PINK = rgb(0xF0525F), rgb(0xFF7A59), rgb(0xFF7FB4)
local GREEN, LEAF = rgb(0x4EBE70), rgb(0x8BDD7C)
local BLUE, SKY = rgb(0x4C9DF5), rgb(0xA9DCFF)
local TEAL, PURPLE, LILAC = rgb(0x40B2BF), rgb(0x9668F0), rgb(0xCDB2FF)
local BROWN, GREY, SILVER = rgb(0xA8693F), rgb(0x8D83A0), rgb(0xD9D5E6)

--[[
	One shape on a 100 x 100 sheet; X and Y are its centre.
	box: rounded rectangle (Radius 0..0.5 of the shorter side). up / down: triangle with a right angle at the tip, a
	trapezoid if it is lower than half its width. Shapes with Plain have no outline (highlights and details).
]]
type Shape = { Kind: string, X: number, Y: number, W: number, H: number, Color: Color3?, Radius: number, Rotation: number, Plain: boolean }

local function box(x: number, y: number, w: number, h: number, color: Color3?, radius: number?, rotation: number?): Shape
	return { Kind = "box", X = x, Y = y, W = w, H = h, Color = color, Radius = radius or 0.2, Rotation = rotation or 0, Plain = false }
end
local function dot(x: number, y: number, size: number, color: Color3?): Shape
	return box(x, y, size, size, color, 0.5)
end
local function up(x: number, y: number, w: number, h: number, color: Color3?): Shape
	return { Kind = "up", X = x, Y = y, W = w, H = h, Color = color, Radius = 0, Rotation = 0, Plain = false }
end
local function down(x: number, y: number, w: number, h: number, color: Color3?): Shape
	return { Kind = "down", X = x, Y = y, W = w, H = h, Color = color, Radius = 0, Rotation = 0, Plain = false }
end
local function plain(shape: Shape): Shape
	shape.Plain = true
	return shape
end
local function face(color: Color3, ...: Shape): { Shape }
	return { dot(50, 50, 80, color), plain(box(36, 24, 22, 9, WHITE, 0.5, -28)), ... }
end

-- Shapes without a colour take the text colour of the label (close, check, menu ...).
local DRAWINGS: { [string]: { Shape } } = {
	close = { plain(box(50, 50, 88, 22, nil, 0.5, 45)), plain(box(50, 50, 88, 22, nil, 0.5, -45)) },
	check = { plain(box(30, 60, 44, 18, nil, 0.5, 45)), plain(box(61, 49, 74, 18, nil, 0.5, -50)) },
	menu = { plain(box(50, 24, 76, 15, nil, 0.5)), plain(box(50, 50, 76, 15, nil, 0.5)), plain(box(50, 76, 76, 15, nil, 0.5)) },
	plus = { plain(box(50, 50, 76, 22, nil, 0.5)), plain(box(50, 50, 22, 76, nil, 0.5)) },
	coin = {
		dot(50, 53, 84, GOLD_DARK), dot(50, 47, 84, GOLD), plain(dot(50, 47, 66, GOLD_DARK)), plain(dot(50, 49, 62, GOLD_LIGHT)),
		plain(box(50, 59, 30, 23, GOLD_DARK, 0.5)), plain(dot(31, 47, 12, GOLD_DARK)), plain(dot(43, 36, 13, GOLD_DARK)),
		plain(dot(57, 36, 13, GOLD_DARK)), plain(dot(69, 47, 12, GOLD_DARK)), plain(box(24, 24, 20, 7, WHITE, 0.5, -45)),
	},
	gem = {
		up(50, 32, 84, 24, PURPLE), down(50, 65, 84, 42, PURPLE), plain(up(50, 32, 46, 23, LILAC)), plain(down(29, 32, 42, 21, rgb(0xB48BFF))),
		plain(down(71, 32, 42, 21, rgb(0xB48BFF))), plain(down(50, 55, 42, 21, LILAC)), plain(box(33, 27, 14, 6, WHITE, 0.5, -45)),
	},
	backpack = {
		box(50, 17, 30, 20, GOLD, 0.5), box(17, 62, 18, 34, GOLD_DARK, 0.4), box(83, 62, 18, 34, GOLD_DARK, 0.4), box(50, 54, 64, 70, CORAL, 0.36),
		plain(box(50, 34, 40, 8, rgb(0xD9573A), 0.5)), box(50, 69, 42, 28, GOLD, 0.25), plain(box(50, 62, 42, 5, GOLD_DARK, 0)), plain(box(50, 65, 9, 13, WHITE, 0.4)),
	},
	bag = {
		box(50, 28, 38, 38, PINK, 0.5), plain(box(50, 32, 22, 28, INK, 0.5)), box(50, 61, 74, 58, PINK, 0.2), plain(box(50, 38, 74, 9, rgb(0xE8558F), 0.4)),
		plain(dot(50, 70, 20, WHITE)), plain(dot(38, 58, 9, WHITE)), plain(dot(50, 53, 9, WHITE)), plain(dot(62, 58, 9, WHITE)),
	},
	clipboard = {
		box(50, 54, 68, 80, BROWN, 0.16), plain(box(50, 57, 54, 64, WHITE, 0.1)), box(50, 17, 34, 16, SILVER, 0.4),
		plain(dot(35, 43, 11, GREEN)), plain(box(58, 43, 28, 7, SILVER, 0.5)), plain(dot(35, 59, 11, GREEN)), plain(box(58, 59, 28, 7, SILVER, 0.5)),
		plain(dot(35, 75, 11, GOLD)), plain(box(58, 75, 28, 7, SILVER, 0.5)),
	},
	house = {
		box(72, 26, 13, 26, GREY, 0.1), box(50, 66, 62, 46, CREAM, 0.12), up(50, 31, 84, 42, RED), box(50, 74, 20, 30, BROWN, 0.2),
		plain(dot(56, 75, 5, GOLD)), plain(dot(50, 38, 14, SKY)),
	},
	trade = {
		box(42, 32, 52, 18, GREEN, 0.3), box(78, 32, 28, 28, GREEN, 0.15, 45), plain(box(44, 32, 56, 18, GREEN, 0.3)),
		box(58, 69, 52, 18, GOLD, 0.3), box(22, 69, 28, 28, GOLD, 0.15, 45), plain(box(56, 69, 56, 18, GOLD, 0.3)),
	},
	gift = {
		box(36, 20, 28, 20, GOLD, 0.5, 25), box(64, 20, 28, 20, GOLD, 0.5, -25), box(50, 66, 68, 50, RED, 0.12), box(50, 38, 82, 22, rgb(0xFF7480), 0.25),
		plain(box(50, 60, 16, 62, GOLD, 0)), plain(box(50, 38, 16, 22, GOLD_LIGHT, 0)),
	},
	journal = {
		box(50, 57, 88, 62, CORAL, 0.12), box(30, 50, 38, 58, WHITE, 0.12), box(70, 50, 38, 58, WHITE, 0.12), plain(box(30, 38, 24, 6, SILVER, 0.5)),
		plain(box(30, 50, 24, 6, SILVER, 0.5)), plain(box(30, 62, 16, 6, SILVER, 0.5)), plain(box(70, 57, 19, 14, CORAL, 0.5)),
		plain(dot(60, 47, 7, CORAL)), plain(dot(70, 42, 8, CORAL)), plain(dot(80, 47, 7, CORAL)),
	},
	map = {
		box(50, 54, 84, 68, LEAF, 0.1), plain(box(50, 54, 28, 68, rgb(0x6FCB6B), 0)), plain(box(29, 66, 26, 18, SKY, 0.5)), plain(box(66, 72, 38, 6, CREAM, 0.5, -24)),
		box(66, 34, 22, 22, RED, 0.5), box(66, 47, 12, 12, RED, 0.1, 45), plain(box(66, 40, 14, 14, RED, 0.5)), plain(dot(66, 34, 9, WHITE)),
	},
	car = {
		box(50, 38, 54, 40, RED, 0.35), dot(27, 74, 24, INK), dot(73, 74, 24, INK), box(50, 59, 88, 30, RED, 0.4), plain(box(50, 40, 42, 24, SKY, 0.3)),
		plain(box(50, 40, 5, 24, RED, 0)), plain(dot(27, 75, 12, SILVER)), plain(dot(73, 75, 12, SILVER)), plain(dot(15, 56, 10, GOLD_LIGHT)), plain(dot(85, 56, 10, GOLD_LIGHT)),
	},
	album = {
		box(53, 50, 68, 84, PURPLE, 0.14), plain(box(28, 50, 12, 84, rgb(0x7448D0), 0.2)), box(57, 45, 40, 40, WHITE, 0.15),
		plain(dot(57, 49, 17, GOLD)), plain(dot(47, 39, 8, GOLD)), plain(dot(57, 35, 8, GOLD)), plain(dot(67, 39, 8, GOLD)), plain(box(57, 77, 32, 7, LILAC, 0.5)),
	},
	smile = face(
		GOLD, plain(box(50, 62, 40, 32, INK, 0.5)), plain(box(50, 72, 20, 9, RED, 0.5)), plain(box(50, 53, 46, 16, GOLD, 0)),
		plain(box(36, 43, 10, 16, INK, 0.5)), plain(box(64, 43, 10, 16, INK, 0.5)),
		plain(dot(22, 58, 11, CORAL)), plain(dot(78, 58, 11, CORAL))
	),
	sleep = {
		dot(44, 57, 72, LILAC), plain(box(30, 53, 17, 6, INK, 0.5)), plain(box(56, 53, 17, 6, INK, 0.5)), plain(dot(43, 72, 13, INK)),
		plain(box(79, 13, 22, 7, INK, 0.3)), plain(box(79, 23, 24, 7, INK, 0.3, -45)), plain(box(79, 33, 22, 7, INK, 0.3)),
	},
	sick = face(
		LEAF, plain(dot(35, 45, 11, INK)), plain(dot(65, 45, 11, INK)), plain(box(46, 68, 26, 7, INK, 0.5)), box(68, 72, 34, 9, WHITE, 0.5, 30), plain(dot(80, 79, 9, RED))
	),
	gear = {
		box(50, 50, 20, 88, SILVER, 0.25), box(50, 50, 20, 88, SILVER, 0.25, 45), box(50, 50, 20, 88, SILVER, 0.25, 90), box(50, 50, 20, 88, SILVER, 0.25, 135),
		plain(dot(50, 50, 64, SILVER)), plain(dot(50, 50, 32, INK)), plain(dot(50, 50, 20, TEAL)),
	},
	pencil = {
		box(56, 44, 24, 66, GOLD, 0.12, 45), box(76, 24, 24, 15, PINK, 0.35, 45), box(29, 71, 20, 16, CREAM, 0.3, 45), plain(box(56, 44, 7, 62, GOLD_LIGHT, 0, 45)), plain(dot(23, 77, 12, INK)),
	},
	paw = { box(50, 67, 54, 42, CORAL, 0.5), dot(17, 45, 21, CORAL), dot(38, 24, 23, CORAL), dot(62, 24, 23, CORAL), dot(83, 45, 21, CORAL), plain(box(42, 58, 18, 8, rgb(0xFFB39C), 0.5, -20)) },
	egg = {
		dot(50, 40, 58, CREAM), dot(50, 59, 70, CREAM), plain(dot(50, 40, 58, CREAM)), plain(dot(36, 64, 14, TEAL)), plain(dot(61, 72, 17, CORAL)), plain(dot(62, 43, 13, GOLD)), plain(box(35, 32, 17, 8, WHITE, 0.5, -50)),
	},
	apple = {
		dot(36, 56, 56, RED), dot(64, 56, 56, RED), box(50, 70, 52, 44, RED, 0.5), plain(dot(36, 56, 56, RED)), plain(dot(64, 56, 56, RED)), box(50, 22, 8, 26, BROWN, 0.5, 8),
		box(67, 18, 26, 14, LEAF, 0.5, -22), plain(box(27, 47, 20, 9, rgb(0xFFA6AC), 0.5, -55)),
	},
	drop = { box(50, 38, 42, 42, BLUE, 0.12, 45), dot(50, 60, 62, BLUE), plain(box(50, 38, 42, 42, BLUE, 0.12, 45)), plain(box(35, 64, 9, 24, SKY, 0.5, -18)) },
	ball = {
		dot(50, 50, 82, rgb(0xC9E84B)), plain(box(34, 34, 7, 34, WHITE, 0.5, 45)), plain(box(66, 66, 7, 34, WHITE, 0.5, 45)), plain(box(50, 50, 7, 60, WHITE, 0.5, 45)),
	},
	sofa = {
		box(24, 82, 9, 14, BROWN, 0.2), box(76, 82, 9, 14, BROWN, 0.2), box(50, 42, 66, 46, TEAL, 0.3), box(50, 64, 74, 26, rgb(0x62CBD6), 0.2), box(16, 60, 20, 36, TEAL, 0.4), box(84, 60, 20, 36, TEAL, 0.4),
		plain(box(50, 64, 4, 22, TEAL, 0)),
	},
	books = {
		box(50, 76, 80, 20, BLUE, 0.2), box(47, 54, 72, 20, RED, 0.2), box(53, 32, 66, 20, GREEN, 0.2), plain(box(76, 76, 20, 10, WHITE, 0.2)), plain(box(70, 54, 20, 10, WHITE, 0.2)), plain(box(73, 32, 20, 10, WHITE, 0.2)),
	},
	shower = {
		box(50, 17, 12, 24, GREY, 0.2), box(50, 36, 72, 22, SILVER, 0.5), box(24, 62, 9, 17, BLUE, 0.5), box(50, 66, 9, 17, BLUE, 0.5), box(76, 62, 9, 17, BLUE, 0.5),
		box(37, 84, 9, 15, BLUE, 0.5), box(63, 84, 9, 15, BLUE, 0.5),
	},
	tree = { box(50, 76, 18, 34, BROWN, 0.2), dot(31, 47, 44, GREEN), dot(69, 47, 44, GREEN), dot(50, 32, 50, GREEN), plain(dot(50, 48, 40, GREEN)), plain(dot(40, 27, 14, LEAF)), plain(dot(27, 43, 11, LEAF)) },
	tent = { up(50, 54, 88, 44, GOLD_DARK), plain(up(50, 62, 56, 28, INK)), plain(up(50, 69, 28, 14, GOLD_LIGHT)), box(50, 81, 88, 10, LEAF, 0.5) },
	circus = {
		box(50, 12, 16, 10, GOLD, 0.2), up(50, 35, 78, 36, RED), plain(up(50, 35, 36, 18, WHITE)), box(50, 70, 66, 38, CREAM, 0.08), plain(box(26, 70, 12, 38, RED, 0)), plain(box(74, 70, 12, 38, RED, 0)),
		plain(box(50, 74, 22, 30, INK, 0.3)),
	},
	beach = {
		box(50, 58, 7, 54, BROWN, 0.5), up(50, 36, 84, 40, RED), plain(up(50, 39, 34, 34, WHITE)), box(50, 84, 84, 16, GOLD_LIGHT, 0.5),
	},
	slide = {
		box(24, 55, 9, 72, GREY, 0.4), box(39, 55, 9, 72, GREY, 0.4), plain(box(31, 52, 14, 7, GREY, 0)), plain(box(31, 70, 14, 7, GREY, 0)), box(61, 53, 70, 19, PINK, 0.4, 45),
		box(32, 24, 32, 13, GOLD, 0.4), plain(box(63, 51, 62, 6, rgb(0xFFC2DB), 0.5, 45)),
	},
	cart = {
		box(17, 23, 24, 9, GREY, 0.5), box(58, 45, 62, 38, TEAL, 0.18), box(56, 70, 58, 8, GREY, 0.5), dot(38, 84, 16, INK), dot(74, 84, 16, INK),
		plain(box(46, 45, 6, 26, WHITE, 0.5)), plain(box(60, 45, 6, 26, WHITE, 0.5)), plain(box(74, 45, 6, 26, WHITE, 0.5)),
	},
	key = { box(66, 50, 52, 14, GOLD, 0.3), box(74, 62, 11, 22, GOLD, 0.2), box(88, 60, 11, 18, GOLD, 0.2), plain(box(66, 50, 50, 14, GOLD, 0.3)), dot(28, 50, 44, GOLD), plain(dot(28, 50, 18, INK)) },
	search = { box(74, 74, 20, 42, CORAL, 0.45, -45), dot(42, 42, 66, SILVER), plain(dot(42, 42, 48, SKY)), plain(box(33, 33, 18, 8, WHITE, 0.5, -45)) },
	hand = {
		box(27, 36, 14, 44, CREAM, 0.5), box(42, 28, 14, 48, CREAM, 0.5), box(57, 28, 14, 48, CREAM, 0.5), box(72, 36, 14, 44, CREAM, 0.5), box(83, 65, 14, 34, CREAM, 0.5, 38), box(50, 66, 60, 46, CREAM, 0.4),
		plain(box(27, 44, 12, 36, CREAM, 0.4)), plain(box(42, 42, 12, 36, CREAM, 0.4)), plain(box(57, 42, 12, 36, CREAM, 0.4)), plain(box(72, 44, 12, 36, CREAM, 0.4)), plain(box(50, 70, 26, 18, PINK, 0.5)),
	},
	sparkle = { box(42, 56, 46, 46, GOLD, 0.2, 45), plain(box(42, 56, 24, 24, GOLD_LIGHT, 0.2, 45)), box(78, 24, 20, 20, GOLD, 0.2, 45), box(82, 80, 14, 14, GOLD, 0.2, 45) },
	lock = { box(50, 33, 46, 50, SILVER, 0.5), plain(box(50, 36, 24, 34, INK, 0.5)), box(50, 66, 70, 48, GOLD, 0.2), plain(dot(50, 61, 15, INK)), plain(box(50, 71, 7, 17, INK, 0.4)) },
	ticket = { box(50, 50, 88, 50, CORAL, 0.15), plain(dot(6, 50, 18, INK)), plain(dot(94, 50, 18, INK)), plain(box(68, 50, 4, 38, WHITE, 0.5)), plain(box(39, 50, 24, 24, GOLD, 0.2, 45)) },
	profile = { box(50, 80, 74, 34, TEAL, 0.5), dot(50, 36, 48, CREAM), plain(dot(41, 38, 7, INK)), plain(dot(59, 38, 7, INK)), plain(box(50, 49, 14, 5, INK, 0.5)) },
	pin = { dot(50, 39, 60, RED), box(50, 62, 34, 34, RED, 0.12, 45), plain(dot(50, 39, 60, RED)), plain(box(50, 60, 30, 30, RED, 0.12, 45)), plain(dot(50, 39, 25, WHITE)) },
	heart = {
		dot(33, 39, 44, PINK), dot(67, 39, 44, PINK), box(50, 53, 47, 47, PINK, 0.12, 45), plain(dot(33, 39, 44, PINK)), plain(dot(67, 39, 44, PINK)), plain(box(27, 33, 18, 8, WHITE, 0.5, -45)),
	},
}

local OUTLINE = 5
local BY_CODE: { [number]: string } = {}
for emoji, name in BY_EMOJI do
	assert(DRAWINGS[name], name)
	BY_CODE[utf8.codepoint(emoji)] = name
end

local function frame(parent: Instance, x: number, y: number, w: number, h: number): Frame
	local new = Instance.new("Frame")
	new.BorderSizePixel = 0
	new.AnchorPoint = Vector2.new(0.5, 0.5)
	new.Position = UDim2.fromScale(x / 100, y / 100)
	new.Size = UDim2.fromScale(w / 100, h / 100)
	new.Parent = parent
	return new
end

local function draw(parent: Instance, shape: Shape, color: Color3, grow: number): Frame
	if shape.Kind == "box" then
		local w, h = shape.W + 2 * grow, shape.H + 2 * grow
		local new = frame(parent, shape.X, shape.Y, w, h)
		new.BackgroundColor3 = color
		new.Rotation = shape.Rotation
		if shape.Radius > 0 or grow > 0 then
			local corner = Instance.new("UICorner")
			corner.CornerRadius = UDim.new(math.min(0.5, (shape.Radius * math.min(shape.W, shape.H) + grow) / math.min(w, h)), 0)
			corner.Parent = new
		end
		return new
	end
	-- a square turned by 45 degrees; the clipping frame shows only its upper or lower part
	local sign = if shape.Kind == "up" then -1 else 1
	local tip = if shape.H < shape.W / 2 - 1 then grow else grow * 1.414
	local w, h = shape.W + 4.83 * grow, shape.H + grow + tip
	local clip = frame(parent, shape.X, shape.Y + sign * (tip - grow) / 2, w, h)
	clip.BackgroundTransparency = 1
	clip.ClipsDescendants = true
	local square = frame(clip, 50, if shape.Kind == "up" then 100 else 0, 70.71, 70.71 * w / h)
	square.BackgroundColor3 = color
	square.Rotation = 45
	return square
end

-- Square symbol. tint: colour for the simple ones (close, check, menu, plus). props: any Frame property.
function Icons.Create(name: string, props: { [string]: any }, tint: Color3?): GuiObject
	local root: any
	local image = IMAGES[name]
	if image then
		root = Instance.new("ImageLabel")
		root.Image = image
		root.ScaleType = Enum.ScaleType.Fit
	else
		root = Instance.new("Frame")
		local shapes = assert(DRAWINGS[name], name)
		for _, shape in shapes do
			if not shape.Plain then
				draw(root, shape, INK, OUTLINE)
			end
		end
		for _, shape in shapes do
			local part = draw(root, shape, shape.Color or tint or INK, 0)
			if not shape.Color then
				part.Name = "Tinted"
			end
		end
	end
	root.Name = "Icon_" .. name
	root.BorderSizePixel = 0
	root.BackgroundTransparency = 1
	for key, value in props do
		if key ~= "Parent" then
			root[key] = value
		end
	end
	root.Parent = props.Parent
	return root
end

function Icons.Names(): { string }
	local out = {}
	for name in DRAWINGS do
		table.insert(out, name)
	end
	table.sort(out)
	return out
end

-- "💵 50 Cash" -> { { Icon = "coin" }, { Text = "50 Cash" } }; nil if there is nothing to draw.
function Icons.Split(text: string): { { Icon: string?, Text: string? } }?
	if not text:find("[\226-\244]") or not utf8.len(text) then
		return nil
	end
	local codes: { number } = {}
	for _, code in utf8.codes(text) do
		table.insert(codes, code)
	end
	local out: { { Icon: string?, Text: string? } } = {}
	local rest, found = "", false
	local function flush()
		local trimmed = rest:match("^%s*(.-)%s*$") :: string
		if trimmed ~= "" then
			table.insert(out, { Text = trimmed })
		end
		rest = ""
	end
	local i = 1
	while i <= #codes do
		local name = BY_CODE[codes[i]]
		local after = if codes[i + 1] == 0xFE0F then i + 2 else i + 1
		if name and codes[after] ~= 0x200D and codes[i - 1] ~= 0x200D then
			flush()
			table.insert(out, { Icon = name })
			found = true
			i = after
		else
			rest ..= utf8.char(codes[i])
			i += 1
		end
	end
	flush()
	return if found then out else nil
end

-- Shows the drawings instead of the emojis of a label or button, also after every change of its text. The label keeps
-- its own (invisible) text, so its size and everything that reads it stay the same.
function Icons.Attach(label: TextLabel | TextButton)
	local row: Frame? = nil
	local transparency, stroke = 0, 1
	local function paint()
		if row then
			for _, child in row:GetDescendants() do
				if child:IsA("TextLabel") then
					child.TextColor3 = label.TextColor3
				elseif child:IsA("Frame") and child.Name == "Tinted" then
					child.BackgroundColor3 = label.TextColor3
				end
			end
		end
	end
	local function render()
		if row then
			row:Destroy()
			row = nil
			label.TextTransparency = transparency
			label.TextStrokeTransparency = stroke
		end
		local parts = Icons.Split(label.Text)
		if not parts then
			return
		end
		-- texts with several lines or an ending "..." need the real text
		local height = label.Size.Y
		local oneLine = not label.TextWrapped or (height.Scale == 0 and height.Offset < label.TextSize * 2)
		if #parts > 1 and (not oneLine or label.TextTruncate ~= Enum.TextTruncate.None) then
			return
		end
		local size = label.TextSize
		local new = Instance.new("Frame")
		new.Name = "IconRow"
		new.BackgroundTransparency = 1
		new.Size = UDim2.fromScale(1, 1)
		local list = Instance.new("UIListLayout")
		list.FillDirection = Enum.FillDirection.Horizontal
		list.SortOrder = Enum.SortOrder.LayoutOrder
		list.Padding = UDim.new(0, math.floor(size * 0.3))
		list.HorizontalAlignment = (Enum.HorizontalAlignment :: any)[label.TextXAlignment.Name]
		list.VerticalAlignment = (Enum.VerticalAlignment :: any)[label.TextYAlignment.Name]
		list.Parent = new
		for i, part in parts do
			if part.Icon then
				local pixels = math.floor(size * 1.25 + 0.5)
				Icons.Create(part.Icon, { Size = UDim2.fromOffset(pixels, pixels), LayoutOrder = i, Parent = new }, label.TextColor3)
			else
				local text = Instance.new("TextLabel")
				text.BackgroundTransparency = 1
				text.BorderSizePixel = 0
				text.Text = part.Text or ""
				text.FontFace = label.FontFace
				text.TextSize = size
				text.TextColor3 = label.TextColor3
				text.TextStrokeColor3 = label.TextStrokeColor3
				text.TextStrokeTransparency = label.TextStrokeTransparency
				text.AutomaticSize = Enum.AutomaticSize.X
				text.Size = UDim2.fromOffset(0, math.floor(size * 1.25 + 0.5))
				text.LayoutOrder = i
				text.Parent = new
			end
		end
		transparency, stroke = label.TextTransparency, label.TextStrokeTransparency
		label.TextTransparency = 1
		label.TextStrokeTransparency = 1
		row = new
		new.Parent = label
	end
	render()
	label:GetPropertyChangedSignal("Text"):Connect(render)
	label:GetPropertyChangedSignal("TextColor3"):Connect(paint)
end

return Icons
