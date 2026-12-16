-- stage1low: side dash M1, consecutive block, shove M1 and the whitelist, with the KittyWare hub's Auto Block.

-- Check for table that is shared between executions.
if not shared then
	return warn("No shared, no script.")
end

-- Module table.
local Stage1Low = {}

-- A second execution replaces the first instead of running beside it.
if shared.Stage1Low then
	shared.Stage1Low.detach()
end

-- Constants.
local CONFIG_FOLDER = "stage1low"
local CONFIG_FILE = CONFIG_FOLDER .. "/config.json"
local BLOCK_KEY = Enum.KeyCode.F

-- Who counts as aiming at us: the angle between the way an enemy faces and the way to us, widened by how
-- big our body looks from where they stand, and never wider than AIM_MAX. Inside CLOSE_ANY any facing counts.
local AIM_ANGLE = math.rad(70)
local AIM_MAX = math.rad(115)
local HITBOX_HALF = 2.5
local CLOSE_ANY = 5

-- Animation events are the fast path; a slow poll of the enemies in reach is the safety net.
local POLL_INTERVAL = 0.05
local POLL_MARGIN = 10
local BEGAN_TOLERANCE = 0.1

-- The gap between two M1s, and how long a click is held.
local M1_GAP = 0.12
local M1_HOLD = 0.06

-- After an M1 let go of block, block waits this long before it comes back.
local M1_RESUME = 0.26

-- The two animations of a side dash. Only these start an M1: running, strafing and walking up never do.
local SIDE_IDS = {
	[10480793962] = true,
	[10480796021] = true,
}

-- A dash is answered while its animation is this young; one that began earlier was missed, not answered late.
local SIDE_START_WINDOW = 0.2

-- The same enemy is answered once per dash, however many ways the dash is seen: its marker, its animation and its
-- speed. Nothing more is sent for that enemy this long, so a dash that was missed is not chased with a second M1.
local SIDE_LOCKOUT = 1

-- A far side dash only counts when the enemy faces roughly toward us.
local SIDE_AIM_DOT = 0.2

-- A dash also shows in how the enemy moves, frame by frame: the speed across the ground leaps within a frame or two.
-- Sideways against the way the enemy faces is a side dash. It is seen as early as the animation and covers dashes
-- the animation ids miss.
local FLAT = Vector3.new(1, 0, 1)
local SIDE_BURST_SPEED = 34
local SIDE_BURST_JUMP = 22
local SIDE_SIDEWAYS = 0.7

-- A hit's knockback is speed too: nothing is read as a dash this long after the enemy lost health.
local SIDE_HURT_QUIET = 0.6

-- A dash already carrying the enemy away from us faster than this is not coming at us.
local SIDE_AWAY_SPEED = 8

-- An M1 the gap turned down is retried this long, and a delayed answer not due within SIDE_ANSWER_WINDOW is dropped.
local SIDE_RETRY_WINDOW = 0.25
local SIDE_ANSWER_WINDOW = 0.6

-- Shove M1 and Consecutive Block both look at enemies inside this tested range.
local MOVE_RANGE = 10

-- The animation of a shove, and of a set of consecutive punches.
local SHOVE_IDS = { [10471336737] = true }
local CONSEC_IDS = { [10466974800] = true }

-- The same enemy is answered once per shove, and a shove M1 that a click just sent blocks keeps trying this long.
local SHOVE_COOLDOWN = 0.6
local SHOVE_RETRY = 0.25

-- A consecutive block is renewed every frame with this deadline, so it ends the frame the punches do. An enemy
-- this far past the range has left.
local CONSEC_RENEW = 0.2
local CONSEC_LEAVE = 6

-- Auto Block: how long a barrage is held at the longest, how far past its range it lasts, and the moment after it
-- starts when its slow has to show; the reach of a barrage and of a predicted dash; and how long a dash is blocked.
local BARRAGE_RANGE = 18
local BARRAGE_LEAVE = 5
local BARRAGE_GRACE = 0.1
local BARRAGE_CAP = 4
local FAR_DASH_RANGE = 28
local DASH_HOLD = 0.35
local DASH_COOLDOWN = 0.3

-- The M1 after a block waits for the enemy's swing to end, but no longer than this, and is dropped after the window.
local FOLLOW_PATIENCE = 0.15
local FOLLOW_WINDOW = 0.45

-- One swing can add its marker more than once; marker adds closer together than this are one swing.
local SWING_DEDUPE = 0.12

-- A swing that began out of reach is watched this long: the moment we are in reach while it is still active, it is blocked.
local WATCH_WINDOW = 0.5

-- How long block is held for each kind of swing animation at the most. A hold lasts until the swing's animation ends:
-- the time left plus this margin, never below MIN_HOLD. It also ends when the enemy gets this far past the chase range.
local SWING_HOLD = 0.6
local SHORT_HOLD = 0.35
local LONG_HOLD = 1.1
local HOLD_MARGIN = 0.06
local MIN_HOLD = 0.1
local RELEASE_PAST = 8

-- A swing's marker says when the swing is over: block is kept up while it is on the enemy, and let go of a moment
-- after it goes, so the hold is the swing's own length and not a fixed guess. It is renewed in short steps and given up
-- after the cap, which keeps block from being held through a long string.
local SWING_MARKER_CAP = 0.7
local SWING_MARKER_STEP = 0.08

-- Half the round trip is added to a hold, so it lasts until the server has seen the swing end.
local PING_LEAD_MAX = 0.1

-- Moves Auto Block never answers by animation: Saitama's Normal Punch and Uppercut.
local IGNORE_IDS = {
	[10468665991] = true,
	[10503381238] = true,
	[13379003796] = true,
}

-- Animation ids of plain swings, of short moves, and of the heavier moves that are held for longer. The front dash is
-- a dash for Dash predict, not a move.
local SWING_IDS = {
	[10469493270] = true,
	[10469630950] = true,
	[10469639222] = true,
	[10469643643] = true,
	[13532562418] = true,
	[13532600125] = true,
	[13532604085] = true,
	[13294471966] = true,
	[13491635433] = true,
	[13296577783] = true,
	[13295919399] = true,
	[13295936866] = true,
	[13370310513] = true,
	[13390230973] = true,
	[13378751717] = true,
	[13378708199] = true,
	[14004222985] = true,
	[13997092940] = true,
	[14001963401] = true,
	[14136436157] = true,
	[15259161390] = true,
	[15240216931] = true,
	[15240176873] = true,
	[15162694192] = true,
	[16515503507] = true,
	[16515520431] = true,
	[16515448089] = true,
	[16552234590] = true,
	[17889458563] = true,
	[17889461810] = true,
	[17889471098] = true,
	[17889290569] = true,
	[123005629431309] = true,
	[100059874351664] = true,
	[104895379416342] = true,
}
local SHORT_IDS = {
	[13380255751] = true,
	[134775406437626] = true,
}
local LONG_IDS = {
	[10468665991] = true,
	[10466974800] = true,
	[10471336737] = true,
	[12510170988] = true,
	[12272894215] = true,
	[12296882427] = true,
	[12307656616] = true,
	[101588604872680] = true,
	[105442749844047] = true,
	[109617620932970] = true,
	[131820095363270] = true,
	[135289891173395] = true,
	[125955606488863] = true,
	[12534735382] = true,
	[12502664044] = true,
	[12509505723] = true,
	[12618271998] = true,
	[12684390285] = true,
	[13376869471] = true,
	[13294790250] = true,
	[13376962659] = true,
	[13501296372] = true,
	[13556985475] = true,
	[145162735010] = true,
	[14046756619] = true,
	[14299135500] = true,
	[14351441234] = true,
	[15290930205] = true,
	[15145462680] = true,
	[15295895753] = true,
	[15295336270] = true,
	[16139108718] = true,
	[16515850153] = true,
	[16431491215] = true,
	[16597322398] = true,
	[16597912086] = true,
	[17799224866] = true,
	[17838006839] = true,
	[17857788598] = true,
	[18179181663] = true,
	[113166426814229] = true,
	[116753755471636] = true,
	[116153572280464] = true,
	[114095570398448] = true,
	[77509627104305] = true,
}
local DASH_ANIMS = { [10479335397] = true }

-- Every animation id Auto Block reads.
local AUTO_IDS = {}
for _, list in ipairs({ SWING_IDS, SHORT_IDS, LONG_IDS, DASH_ANIMS }) do
	for id in pairs(list) do
		AUTO_IDS[id] = true
	end
end

for id in pairs(IGNORE_IDS) do
	AUTO_IDS[id] = nil
end

-- What the game puts into a fighter's character, by name, while the fighter does something. Auto Block reads these
-- the moment they appear, which is before any animation has reached us.
local function setOf(names)
	local set = {}
	for _, name in ipairs(names) do
		set[name] = true
	end

	return set
end

-- Moves an M1 interrupts.
local INTERRUPT_MOVES = setOf({
	"Shove", "Normal Punch", "Uppercut", "Flowing Water", "Lethal Whirlwind Stream", "Hunter's Grasp", "Doom Dive",
	"Crowd Buster", "Hammer Heel", "Binding Cloth", "Jet Dive", "Blitz Shot", "Ignition Burst", "Flash Strike",
	"Scatter", "Explosive Shuriken", "Homerun", "Beatdown", "Four Ball", "Quick Slice", "Atmos Cleave", "Pinpoint Cut",
	"Crushing Pull", "Windstorm Fury", "Stone Coffin", "Expulsive Push", "GoPush", "Vanishing Kick", "Whirlwind Drop",
	"Head First", "Weboom", "Plasma Cannon", "Trinity Tear", "Twin Burst", "TornadoBind",
})
local BARRAGE_MOVES = setOf({ "Consecutive Punches", "Machine Gun Blows", "Bullet Barrage" })
local DASH_FLAGS = setOf({ "dodgevelocity", "InDash", "SideDash" })

-- Nothing is answered while we are in one of these states, while the enemy is in one of those, and no M1 goes out
-- at an enemy in one of the last.
local IGNORE_LOCAL = setOf({ "Counter", "HunterCounter", "DoingEmote", "CancelEmote", "CancelEmote2", "BeingLaunched", "Ragdoll", "Freeze", "BarrageBind" })
local IGNORE_ENEMY = setOf({ "DoingEmote", "CancelEmote", "CancelEmote2", "BeingLaunched", "Freeze" })
local IGNORE_M1 = setOf({ "Counter", "AbsoluteImmortal", "AtomicCounter", "HunterCounter", "UpFrames", "Ragdoll", "ForceField", "CanBringUp" })

-- The kind of marker a name is.
local STATUS_KIND = { M1ing = "M1", NoBlock = "NOBLOCK" }
for name in pairs(INTERRUPT_MOVES) do
	STATUS_KIND[name] = "INTERRUPT"
end

for name in pairs(BARRAGE_MOVES) do
	STATUS_KIND[name] = "BARRAGE"
end

for name in pairs(DASH_FLAGS) do
	STATUS_KIND[name] = "DASH"
end

-- Services.
local playersService = game:GetService("Players")
local runService = game:GetService("RunService")
local userInputService = game:GetService("UserInputService")
local httpService = game:GetService("HttpService")
local tweenService = game:GetService("TweenService")
local statsService = game:GetService("Stats")

-- State.
local localPlayer = playersService.LocalPlayer
local connections = {}
local pending = {}
local M1 = { nextAt = 0 }

local Settings = {
	-- Auto Block: block range is where any M1 is blocked, chase range where one from an enemy coming at us is, hold is
	-- how long block stays up for a swing, in milliseconds.
	autoBlock = false,
	blockRange = 9,
	chaseRange = 15,
	blockHold = 250,
	barrageBlock = true,
	dashPredict = false,
	interruptM1 = true,
	faceAttacker = true,
	autoM1 = false,
	sideM1 = false,
	closeMode = true,
	closeRange = 15,
	closeDelay = 0,
	farMode = true,
	farRange = 40,
	farDelay = 0,
	forceEndlag = false,
	loopDash = false,
	loopUppercut = true,
	loopLethal = false,
	loopLethalDelay = 50,
	frontDashBlock = false,
	frontDashRange = 12,
	frontDashHold = 3000,
	frontDashM1 = false,
	m1Reach = false,
	flickDistance = 8,
	uppercutTech = 1,
	lethalTech = 1,
	lockOnPrecision = 100,
	supaHeartbeat = false,
	supaDelay = 30,
	loopPrecision = 100,
	loopFlick = 0,
	loopDelay = 70,
	loopJump = true,
	shoveM1 = false,
	shoveDelay = 100,
	consecBlock = false,
	consecChance = 100,
	-- Move coverage: learn an unknown move once it keeps hitting us, and the names learned so far (comma free, | apart).
	learnMoves = true,
	learnedMoves = "",
	-- Whitelist: ignore friends, and the players switched on by hand (user ids, comma separated).
	whitelistFriends = false,
	whitelist = "",
	accent = "Purple",
	menuKey = "RightShift",
}

-- What a reset goes back to.
local DEFAULTS = {}
for key, value in pairs(Settings) do
	DEFAULTS[key] = value
end

-- The activity of this session, newest answer first.
local Stats = { blocks = 0, interrupts = 0, afterM1 = 0, sideM1 = 0, shoveM1 = 0, consec = 0, endlag = 0, lastAt = nil, sideLag = nil, log = {} }

-- Config.

---Write the settings to disk.
local function saveConfig()
	if not (writefile and makefolder and isfolder) then
		return
	end

	pcall(function()
		if not isfolder(CONFIG_FOLDER) then
			makefolder(CONFIG_FOLDER)
		end

		writefile(CONFIG_FILE, httpService:JSONEncode(Settings))
	end)
end

---Read the settings from disk, keeping only values of the right type.
local function loadConfig()
	if not (readfile and isfile and isfile(CONFIG_FILE)) then
		return
	end

	local ok, data = pcall(function()
		return httpService:JSONDecode(readfile(CONFIG_FILE))
	end)
	if not ok or type(data) ~= "table" then
		return
	end

	for key, default in pairs(Settings) do
		if type(data[key]) == type(default) then
			Settings[key] = data[key]
		end
	end

	Settings.closeRange = math.clamp(Settings.closeRange, 3, 40)
	Settings.farRange = math.clamp(Settings.farRange, 10, 60)
	Settings.closeDelay = math.clamp(Settings.closeDelay, 0, 300)
	Settings.farDelay = math.clamp(Settings.farDelay, 0, 300)
	Settings.shoveDelay = math.clamp(Settings.shoveDelay, 50, 400)
	Settings.consecChance = math.clamp(Settings.consecChance, 0, 100)
	Settings.loopLethalDelay = math.clamp(Settings.loopLethalDelay, 0, 200)
	Settings.frontDashRange = math.clamp(Settings.frontDashRange, 3, 30)
	Settings.frontDashHold = math.clamp(Settings.frontDashHold, 500, 3000)
	Settings.flickDistance = math.clamp(Settings.flickDistance, 0, 30)
	Settings.uppercutTech = math.clamp(math.floor(Settings.uppercutTech), 1, 5)
	Settings.lethalTech = math.clamp(math.floor(Settings.lethalTech), 1, 2)
	Settings.lockOnPrecision = math.clamp(Settings.lockOnPrecision, 1, 100)
	Settings.supaDelay = math.clamp(Settings.supaDelay, 1, 30)
	Settings.loopPrecision = math.clamp(Settings.loopPrecision, 1, 100)
	Settings.loopFlick = math.clamp(Settings.loopFlick, 0, 360)
	Settings.loopDelay = math.clamp(Settings.loopDelay, 0, 100)
	Settings.blockRange = math.clamp(Settings.blockRange, 5, 20)
	Settings.chaseRange = math.clamp(Settings.chaseRange, 9, 30)
	Settings.chaseRange = math.max(Settings.chaseRange, Settings.blockRange)
	Settings.blockHold = math.clamp(Settings.blockHold, 100, 500)
	Settings.whitelist = (string.gsub(Settings.whitelist, "[^%d,]", ""))

	-- A key name that no longer exists falls back, so a hand-edited file cannot lock the menu.
	if not pcall(function()
		return Enum.KeyCode[Settings.menuKey]
	end) then
		Settings.menuKey = DEFAULTS.menuKey
	end
end

-- Input.

local PRESS = { Goal = "KeyPress", Key = BLOCK_KEY }
local RELEASE = { Goal = "KeyRelease", Key = BLOCK_KEY }

---The remote the game listens to, on our own character.
---@return RemoteEvent?
local function getCommunicate()
	local character = localPlayer.Character
	return character and character:FindFirstChild("Communicate")
end

---Fire the remote.
---@param payload table
---@return boolean
local function send(payload)
	local communicate = getCommunicate()
	if not communicate then
		return false
	end

	communicate:FireServer(payload)
	return true
end

---Where we stand, or nil while there is no character.
---@return Vector3?
local function getSelf()
	local character = localPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return root and root.Position
end

local DOWN_STATES = {
	[Enum.HumanoidStateType.Ragdoll] = true,
	[Enum.HumanoidStateType.FallingDown] = true,
	[Enum.HumanoidStateType.Physics] = true,
	[Enum.HumanoidStateType.Dead] = true,
}

---Whether we are knocked down or dead, and so cannot M1.
---@return boolean
local function selfDown()
	local character = localPlayer.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 then
		return true
	end

	local ok, state = pcall(humanoid.GetState, humanoid)
	return ok and DOWN_STATES[state] == true
end

---Keep an answer in the activity list, newest first.
---@param item table
local function pushLog(item)
	table.insert(Stats.log, 1, item)
	if #Stats.log > 8 then
		table.remove(Stats.log)
	end
end

-- Aim.

---Cosine of the angle between the way an enemy faces and the way to us, flat on the ground.
---@param enemyRoot BasePart
---@param myPos Vector3
---@return number
local function aimDot(enemyRoot, myPos)
	local toMe = myPos - enemyRoot.Position
	local flat = Vector3.new(toMe.X, 0, toMe.Z)
	local look = enemyRoot.CFrame.LookVector
	local lookFlat = Vector3.new(look.X, 0, look.Z)
	if flat.Magnitude < 0.01 or lookFlat.Magnitude < 0.01 then
		return 1
	end

	return math.clamp(lookFlat.Unit:Dot(flat.Unit), -1, 1)
end

---Whether an enemy at this distance is aimed at us: the cone widens with how much of the view our body fills.
---@param enemyRoot BasePart
---@param myPos Vector3
---@param distance number
---@return boolean
local function isAimedAt(enemyRoot, myPos, distance)
	if distance <= CLOSE_ANY then
		return true
	end

	local limit = math.min(AIM_ANGLE + math.atan(HITBOX_HALF / distance), AIM_MAX)
	return math.acos(aimDot(enemyRoot, myPos)) <= limit
end

-- State shared by the systems below.
local Enemies = { byModel = {}, liveConnections = {}, pollAt = 0, bindAt = 0, pollFinds = 0, eventFinds = 0 }

---@type fun(hold: number): boolean
local sendM1

-- Block: every owner holds on its own, and block stays down until the last owner is done. This is only the one
-- physical key shared by the systems that block; it has no policy of its own.
local Block = {
	holding = false,
	holds = {},
	floors = {},
	pausedUntil = 0,
}

---Hold block for this owner from now. The floor is the least time it stays up: a block let go of sooner than that
---blocks nothing, so a plain cut cannot end it before then.
---@param owner table
---@param seconds number
---@param now number
---@param floor number? Seconds from now.
function Block.hold(owner, seconds, now, floor)
	Block.holds[owner] = now + seconds
	Block.floors[owner] = floor and now + floor or nil
	Block.pausedUntil = 0
	Block.update(now)
end

---Renew a hold without ending the pause an M1 started, for a hold that is renewed every frame.
---@param owner table
---@param seconds number
---@param now number
function Block.keep(owner, seconds, now)
	Block.holds[owner] = now + seconds
	Block.update(now)
end

---Lengthen an owner's hold to at least this long from now. It never shortens one: the floor of a swing seen late
---and the length of its marker both stand.
---@param owner table
---@param seconds number
---@param now number
function Block.extend(owner, seconds, now)
	Block.holds[owner] = math.max(Block.holds[owner] or 0, now + seconds)
	Block.update(now)
end

---Drop one owner's hold. Inside its floor the hold is only shortened to the floor, so the block still goes up
---long enough to catch the hit; force ends it on the spot, for a move that cannot be blocked or an enemy that is gone.
---@param owner table
---@param now number
---@param force boolean?
function Block.cut(owner, now, force)
	if Block.holds[owner] == nil then
		return
	end

	local floor = Block.floors[owner]
	if not force and floor and now < floor then
		Block.holds[owner] = floor
	else
		Block.holds[owner] = nil
		Block.floors[owner] = nil
	end

	Block.update(now)
end

---Press or let go of block to match the holds.
---@param now number
function Block.update(now)
	local latest = 0
	for owner, deadline in pairs(Block.holds) do
		if deadline <= now then
			Block.holds[owner] = nil
		elseif deadline > latest then
			latest = deadline
		end
	end

	if latest > 0 then
		if not Block.holding and now >= Block.pausedUntil and send(PRESS) then
			Block.holding = true
		end

		return
	end

	if not Block.holding then
		return
	end

	Block.holding = false
	send(RELEASE)
end

---Let go of everything.
function Block.reset()
	table.clear(Block.holds)
	table.clear(Block.floors)
	Block.pausedUntil = 0
	if Block.holding then
		Block.holding = false
		send(RELEASE)
	end
end

---Click. Block, if down, is let go of in the same call and comes back after M1_RESUME when it is still wanted.
---Nothing is sent while we are knocked down or inside the gap of the last click.
---@param hold number
---@return boolean
sendM1 = function(hold)
	local now = os.clock()
	if now < M1.nextAt or not getCommunicate() or selfDown() then
		return false
	end

	M1.nextAt = now + math.max(M1_GAP, hold + 0.02)

	if Block.holding then
		Block.holding = false
		Block.pausedUntil = now + M1_RESUME
		send(RELEASE)
	end

	send({ Goal = "LeftClick", Mobile = true })
	task.delay(hold, function()
		send({ Goal = "LeftClickRelease", Mobile = true })
	end)

	return true
end

-- Detection.

---The animation id of a track, as a number.
---@param track AnimationTrack
---@return number?
local function trackId(track)
	local animation = track.Animation
	local text = animation and animation.AnimationId
	return text and tonumber(string.match(text, "%d+"))
end

---How far from us an enemy is still looked at.
---@return number
function Enemies.reach()
	local reach = 0
	if Settings.sideM1 then
		reach = math.max(Settings.closeMode and Settings.closeRange or 0, Settings.farMode and Settings.farRange or 0)
	end

	if Settings.shoveM1 or Settings.consecBlock then
		reach = math.max(reach, MOVE_RANGE + POLL_MARGIN)
	end

	if Settings.autoBlock then
		reach = math.max(reach, Settings.chaseRange + POLL_MARGIN)
	end

	return reach
end

-- Side dash M1.

---The delay and zone a distance falls in: close mode wins where both reach.
---@param distance number
---@return number?, string?
local function pickZone(distance)
	if Settings.closeMode and distance <= Settings.closeRange then
		return Settings.closeDelay / 1000, "close"
	end

	if Settings.farMode and distance <= Settings.farRange then
		return Settings.farDelay / 1000, "far"
	end

	return nil, nil
end

---Send the M1 for a side dash and note it, with how late it was: how far into its animation the dash was when it
---was seen, and how long the answer then waited.
---@param record table
---@param zone string
---@param seenAt number When the dash was seen.
---@param age number? How far into its animation the dash was then, nil when it was seen by its movement.
---@return boolean
local function answerSide(record, zone, seenAt, age)
	if not sendM1(M1_HOLD) then
		return false
	end

	local waited = math.floor((os.clock() - seenAt) * 1000 + 0.5)
	if age then
		Stats.sideLag = string.format("seen +%d ms in, sent +%d ms", math.floor(age * 1000 + 0.5), waited)
	else
		Stats.sideLag = string.format("seen by movement, sent +%d ms", waited)
	end

	Stats.sideM1 = Stats.sideM1 + 1
	Stats.lastAt = os.clock()
	pushLog({ at = os.time(), name = record.model.Name, kind = "SIDE", zone = zone })
	return true
end

---Whether a dash is already carrying the enemy away from us, so it is not coming at us.
---@param record table
---@param myPos Vector3
---@return boolean
local function movingAway(record, myPos)
	local velocity = record.root.AssemblyLinearVelocity
	if not velocity then
		return false
	end

	-- Walking speed before the dash says nothing; only dash speed counts.
	local flat = velocity * FLAT
	if flat.Magnitude < SIDE_BURST_SPEED - 4 then
		return false
	end

	local offset = (myPos - record.root.Position) * FLAT
	if offset.Magnitude < 0.1 then
		return false
	end

	return flat:Dot(offset.Unit) < -SIDE_AWAY_SPEED
end

---A side dash has just begun: answer it on this very frame, or when its delay is up.
---@param record table
---@param myPos Vector3
---@param now number
---@param age number? How far into its animation the dash was when seen.
local function startSide(record, myPos, now, age)
	if record.sideAt and now - record.sideAt < SIDE_LOCKOUT then
		return
	end

	local distance = (record.root.Position - myPos).Magnitude
	local delay, zone = pickZone(distance)
	if not zone then
		return
	end

	-- Far away, a dash that is not turned toward us is none of our business.
	if zone == "far" and aimDot(record.root, myPos) < SIDE_AIM_DOT then
		return
	end

	if movingAway(record, myPos) then
		return
	end

	record.sideAt = now
	if delay <= 0 then
		if not answerSide(record, zone, now, age) and M1.nextAt > now then
			-- The gap after an earlier M1 turned it down: try again every frame while the dash is young.
			table.insert(pending, { record = record, zone = zone, dueAt = now, seenAt = now, age = age, expiresAt = now + SIDE_RETRY_WINDOW })
		end

		return
	end

	table.insert(pending, { record = record, zone = zone, dueAt = now + delay, seenAt = now, age = age, expiresAt = now + SIDE_ANSWER_WINDOW })
end

---Send the answers whose delay is up, and drop the ones that took too long or no longer make sense.
---An answer the M1 gap turned down stays until its window ends and goes out the frame the gap clears.
---@param now number
local function processPending(now)
	for index = #pending, 1, -1 do
		local item = pending[index]
		if now > item.expiresAt then
			table.remove(pending, index)
		elseif now >= item.dueAt then
			local myPos = getSelf()
			local valid = myPos
				and item.record.alive
				and item.record.root.Parent
				and Settings.sideM1
				and pickZone((item.record.root.Position - myPos).Magnitude)

			if not valid or answerSide(item.record, item.zone, item.seenAt, item.age) or M1.nextAt <= now then
				table.remove(pending, index)
			end
		end
	end
end

---Watch every enemy in reach frame by frame for the jump in speed that starts a side dash. A planar velocity that
---leaps within a frame or two, pointing across the way the enemy faces, is a side dash. No animation is read, so this
---also finds the dashes whose ids the list does not know.
---@param now number
---@param myPos Vector3
local function scanMotion(now, myPos)
	local reach = 10 + math.max(Settings.closeMode and Settings.closeRange or 0, Settings.farMode and Settings.farRange or 0)

	for model, record in pairs(Enemies.byModel) do
		if record.ready and record.alive and model ~= localPlayer.Character then
			local root, humanoid = record.root, record.humanoid
			if root.Parent and humanoid.Health > 0 and (root.Position - myPos).Magnitude <= reach then
				-- A hit's knockback is speed too; it is not a dash.
				if record.lastHealth and humanoid.Health < record.lastHealth then
					record.hurtAt = now
				end

				record.lastHealth = humanoid.Health

				local velocity = root.AssemblyLinearVelocity * FLAT
				local previous = record.planar or velocity
				local older = record.planarOlder or previous
				record.planarOlder, record.planar = previous, velocity

				if velocity.Magnitude >= SIDE_BURST_SPEED and now - (record.hurtAt or 0) > SIDE_HURT_QUIET then
					local jump = math.max((velocity - previous).Magnitude, (velocity - older).Magnitude)
					if jump >= SIDE_BURST_JUMP then
						local look = root.CFrame.LookVector * FLAT
						local along = look.Magnitude >= 0.1 and look.Unit:Dot(velocity.Unit) or 0
						local state = humanoid:GetState()
						local down = state == Enum.HumanoidStateType.Ragdoll
							or state == Enum.HumanoidStateType.FallingDown
							or state == Enum.HumanoidStateType.PlatformStanding

						if not down and math.abs(along) < SIDE_SIDEWAYS then
							startSide(record, myPos, now, nil)
						end
					end
				end
			else
				record.planar, record.planarOlder = nil, nil
			end
		end
	end
end

-- Shove M1.

local Shove = { list = {} }

---Send the M1 for a shove and note it.
---@param record table
---@param delay number Milliseconds waited, for the activity list.
---@return boolean
local function answerShove(record, delay)
	if not sendM1(M1_HOLD) then
		return false
	end

	Stats.shoveM1 = Stats.shoveM1 + 1
	Stats.lastAt = os.clock()
	pushLog({ at = os.time(), name = record.model.Name, kind = "SHOVE", zone = string.format("%d ms", delay) })
	return true
end

---A shove has just begun inside the range and aimed at us: M1 when the delay is up. sendM1 lets go of block in
---the same call, so the click goes out even while we are blocking.
---@param record table
---@param track AnimationTrack
---@param myPos Vector3
---@param now number
local function startShove(record, track, myPos, now)
	if record.shoveAt and now - record.shoveAt < SHOVE_COOLDOWN then
		return
	end

	local distance = (record.root.Position - myPos).Magnitude
	if distance > MOVE_RANGE or not isAimedAt(record.root, myPos, distance) then
		return
	end

	record.shoveAt = now
	local delay = math.clamp(Settings.shoveDelay, 50, 400)
	local dueAt = now + delay / 1000
	table.insert(Shove.list, { record = record, track = track, delay = delay, dueAt = dueAt, expiresAt = dueAt + SHOVE_RETRY })
end

---Send the shove answers whose delay is up. One that a click just sent blocks tries again for a moment; one whose
---shove stopped playing, or whose enemy left, is dropped.
---@param now number
local function processShove(now)
	for index = #Shove.list, 1, -1 do
		local item = Shove.list[index]
		local record = item.record
		local gone = now > item.expiresAt or not record.alive or not record.root.Parent or record.humanoid.Health <= 0 or not item.track.IsPlaying
		if gone or not Settings.shoveM1 then
			table.remove(Shove.list, index)
		elseif now >= item.dueAt and answerShove(record, item.delay) then
			table.remove(Shove.list, index)
		end
	end
end

-- Consecutive Block.

local Consec = { list = {} }

---One set of consecutive punches: block goes up the frame the set is inside the range and aimed at us, stays up while
---the punches last and lets go the moment the animation stops, so the next M1 is free at once.
---@param entry table
---@param now number
---@param myPos Vector3
---@return boolean done
local function stepConsec(entry, now, myPos)
	local record, track = entry.record, entry.track
	if entry.over or not record.alive or not record.root.Parent or not Settings.consecBlock or record.humanoid.Health <= 0 then
		return true
	end

	-- The animation stopped or began again: the punches are over.
	local position = track.TimePosition
	if not track.IsPlaying or position + 0.03 < entry.lastPos then
		return true
	end

	entry.lastPos = position

	local distance = (record.root.Position - myPos).Magnitude
	if entry.holding then
		if distance > MOVE_RANGE + CONSEC_LEAVE then
			return true
		end

		Block.keep(entry, CONSEC_RENEW, now)
		return false
	end

	if distance > MOVE_RANGE or not isAimedAt(record.root, myPos, distance) then
		return false
	end

	entry.holding = true
	Block.hold(entry, CONSEC_RENEW, now)

	Stats.consec = Stats.consec + 1
	Stats.lastAt = now
	pushLog({ at = os.time(), name = record.model.Name, kind = "CONSEC", zone = "block" })
	return false
end

---A set of consecutive punches has begun: roll the block percentage once for the whole set, and judge it on the
---spot so block is up on the frame it is seen. The end of the set is listened for, so block goes down on the very
---event that ends it and not on the next frame.
---@param record table
---@param track AnimationTrack
---@param myPos Vector3
---@param now number
local function startConsec(record, track, myPos, now)
	if math.random(100) > math.clamp(Settings.consecChance, 0, 100) then
		return
	end

	local entry = { record = record, track = track, lastPos = track.TimePosition, holding = false, over = false }
	if stepConsec(entry, now, myPos) then
		Block.cut(entry, now)
		return
	end

	table.insert(Consec.list, entry)

	pcall(function()
		track.Stopped:Once(function()
			entry.over = true
			Block.cut(entry, os.clock())
		end)
	end)
end

-- Auto Block.

local AutoBlock = { barrages = {}, afters = {} }

-- Move coverage. What the game puts into an enemy's character is listed, and each name is classified by what it does
-- to us: an unknown marker that keeps hitting us with no NoBlock on the enemy is a blockable ability and is added to
-- Auto Block. One that carried NoBlock is unblockable and is never learned. What is still unknown stays on the report.

local COVERAGE_WINDOW = 0.9
local COVERAGE_PROMOTE_HITS = 3
local COVERAGE_MAX_NAMES = 300
local COVERAGE_RECENT = 6

local Coverage = { names = {}, count = 0, countsAt = -1, cached = nil }

---Whether an instance in a character could be a move marker at all, and not a part, accessory or the like.
---@param instance Instance
---@return boolean
local function isMarker(instance)
	return not (
		instance:IsA("BasePart")
		or instance:IsA("Accessory")
		or instance:IsA("Humanoid")
		or instance:IsA("Clothing")
		or instance:IsA("ShirtGraphic")
		or instance:IsA("BodyColors")
		or instance:IsA("CharacterMesh")
		or instance:IsA("Highlight")
		or instance:IsA("Animator")
		or instance:IsA("Script")
		or instance:IsA("Sound")
	)
end

---The list entry of one marker name.
---@param name string
---@return table?
local function coverageEntry(name)
	local item = Coverage.names[name]
	if not item then
		if Coverage.count >= COVERAGE_MAX_NAMES then
			return nil
		end

		item = {
			name = name,
			seen = 0,
			near = 0,
			hits = 0,
			noBlock = 0,
			known = (STATUS_KIND[name] or IGNORE_LOCAL[name] or IGNORE_ENEMY[name] or IGNORE_M1[name]) ~= nil,
			learned = false,
		}
		Coverage.names[name] = item
		Coverage.count = Coverage.count + 1
	end

	return item
end

---Note a marker that appeared in an enemy's character.
---@param record table
---@param instance Instance
function Coverage.note(record, instance)
	if instance.Parent ~= record.model or not isMarker(instance) then
		return
	end

	local item = coverageEntry(instance.Name)
	if not item then
		return
	end

	item.seen = item.seen + 1

	-- Only an unknown name can be learned from, and only while its owner is near enough to matter.
	if item.known or item.learned or not Settings.learnMoves or not record.root then
		return
	end

	local myPos = getSelf()
	if not myPos or (record.root.Position - myPos).Magnitude > Settings.chaseRange + 4 then
		return
	end

	item.near = item.near + 1

	local list = record.recentMoves
	if not list then
		list = {}
		record.recentMoves = list
	end

	table.insert(list, { item = item, at = os.clock() })
	if #list > COVERAGE_RECENT then
		table.remove(list, 1)
	end
end

---Add a move to Auto Block as a blockable ability and keep it across sessions.
---@param item table
function Coverage.learn(item)
	item.learned = true
	STATUS_KIND[item.name] = "ABILITY"

	local names = {}
	for name in string.gmatch(Settings.learnedMoves, "[^|]+") do
		table.insert(names, name)
	end

	if not table.find(names, item.name) then
		table.insert(names, item.name)
	end

	Settings.learnedMoves = table.concat(names, "|")
	saveConfig()
end

---Put the moves learned in an earlier session back.
function Coverage.restore()
	for name in string.gmatch(Settings.learnedMoves, "[^|]+") do
		local item = coverageEntry(name)
		if item then
			item.learned = true
			STATUS_KIND[name] = STATUS_KIND[name] or "ABILITY"
		end
	end
end

---Our health dropped: when exactly one enemy near us put an unknown marker on a moment ago, that marker hit us.
---@param now number
function Coverage.hurt(now)
	if not Settings.learnMoves then
		return
	end

	local owner, newest = nil, nil
	for _, record in pairs(Enemies.byModel) do
		local list = record.recentMoves
		if list and record.alive and #list > 0 then
			local last = list[#list]
			if now - last.at <= COVERAGE_WINDOW and not last.hit then
				-- Two enemies at once: there is no telling whose it was.
				if owner then
					return
				end

				owner, newest = record, last
			end
		end
	end

	if not owner then
		return
	end

	newest.hit = true

	local item = newest.item
	item.hits = item.hits + 1
	if owner.model:FindFirstChild("NoBlock") then
		item.noBlock = item.noBlock + 1
	end

	if not item.learned and item.noBlock == 0 and item.hits >= COVERAGE_PROMOTE_HITS and item.hits * 2 >= item.near then
		Coverage.learn(item)
	end
end

---How the names seen so far divide up: learned, unsupported, unblockable and the known ones.
---@return table
function Coverage.counts()
	local now = os.clock()
	if Coverage.cached and now - Coverage.countsAt < 0.5 then
		return Coverage.cached
	end

	local counts = { learned = 0, unsupported = 0, unblockable = 0, known = 0 }
	for _, item in pairs(Coverage.names) do
		if item.learned then
			counts.learned = counts.learned + 1
		elseif item.known then
			counts.known = counts.known + 1
		elseif item.noBlock > 0 then
			counts.unblockable = counts.unblockable + 1
		else
			counts.unsupported = counts.unsupported + 1
		end
	end

	Coverage.cached, Coverage.countsAt = counts, now
	return counts
end

---The report: every name that is not known, with what we saw of it.
---@return string
function Coverage.report()
	local groups = { LEARNED = {}, UNBLOCKABLE = {}, UNSUPPORTED = {} }
	for name, item in pairs(Coverage.names) do
		local group = item.learned and "LEARNED" or (item.known and nil) or (item.noBlock > 0 and "UNBLOCKABLE") or "UNSUPPORTED"
		if group then
			table.insert(groups[group], string.format("%s  seen %d  near %d  hits %d  noblock %d", name, item.seen, item.near, item.hits, item.noBlock))
		end
	end

	local lines = {}
	for _, group in ipairs({ "UNSUPPORTED", "LEARNED", "UNBLOCKABLE" }) do
		table.sort(groups[group])
		table.insert(lines, string.format("-- %s (%d)", group, #groups[group]))
		for _, line in ipairs(groups[group]) do
			table.insert(lines, line)
		end
	end

	return table.concat(lines, "\n")
end

---Copy the report and print it.
function Coverage.copy()
	local report = Coverage.report()
	if setclipboard then
		pcall(setclipboard, report)
	end

	print(report)
end

-- When our health last dropped. A block that held costs none, so a drop means a hit got through.
local Self = { health = nil, hurtAt = -1 }

---Note when our health drops. Called once a frame.
---@param now number
local function watchHealth(now)
	local character = localPlayer.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local health = humanoid and humanoid.Health
	if health and Self.health and health < Self.health - 0.01 then
		Self.hurtAt = now
		Coverage.hurt(now)
	end

	Self.health = health
end

Stage1Low.ping = { at = -1, value = 0 }

---Half the round trip, so a hold lasts until the server has seen the swing end.
---@param now number
---@return number
local function pingLead(now)
	if now - Stage1Low.ping.at >= 0.5 then
		Stage1Low.ping.at = now
		local ok, value = pcall(function()
			return statsService.Network.ServerStatsItem["Data Ping"]:GetValue()
		end)
		Stage1Low.ping.value = ok and type(value) == "number" and math.clamp(value / 2000, 0, PING_LEAD_MAX) or 0
	end

	return Stage1Low.ping.value
end

---Whether a model has a child whose name is in the set.
---@param model Instance
---@param set table
---@return boolean
local function hasChild(model, set)
	for _, child in ipairs(model:GetChildren()) do
		if set[child.Name] then
			return true
		end
	end

	return false
end

---Whether an enemy is coming at us: moving toward us, or looking our way.
---@param root BasePart
---@param myPos Vector3
---@return boolean
local function movingToward(root, myPos)
	local toMe = myPos - root.Position
	if toMe.Magnitude < 0.01 then
		return true
	end

	local direction = toMe.Unit
	local velocity = root.AssemblyLinearVelocity
	if velocity.Magnitude >= 0.5 and velocity.Unit:Dot(direction) > 0.1 then
		return true
	end

	return root.CFrame.LookVector:Dot(direction) > 0.15
end

---Whether an enemy at this distance is close enough to be blocked: inside the block range, or inside the chase range
---and coming at us.
---@param root BasePart
---@param myPos Vector3
---@param distance number
---@return boolean
local function inBlockReach(root, myPos, distance)
	return distance <= Settings.blockRange or (distance <= Settings.chaseRange and movingToward(root, myPos))
end

---Whether we can answer this enemy at all right now: neither of us is in a state that makes it pointless.
---@param record table
---@return boolean
local function answerable(record)
	local character = localPlayer.Character
	if Block.techBusy or not character or selfDown() or hasChild(character, IGNORE_LOCAL) then
		return false
	end

	return record.root.Parent ~= nil and record.humanoid.Health > 0 and not hasChild(record.model, IGNORE_ENEMY)
end

---Whether an M1 can land on this enemy.
---@param record table
---@return boolean
local function canM1(record)
	local character = localPlayer.Character
	if character and character:FindFirstChild("CanBringUp") then
		return false
	end

	return not hasChild(record.model, IGNORE_M1)
end

---Note one answer in the counts and the activity list.
---@param record table
---@param kind string
---@param zone string
local function noteAnswer(record, kind, zone)
	if kind == "INTERRUPT" then
		Stats.interrupts = Stats.interrupts + 1
	elseif kind == "AFTER" then
		Stats.afterM1 = Stats.afterM1 + 1
	else
		Stats.blocks = Stats.blocks + 1
	end

	Stats.lastAt = os.clock()
	pushLog({ at = os.time(), name = record.model.Name, kind = kind, zone = zone })
end

-- Auto Block, as the KittyWare hub does it. The game puts a marker into a fighter's character while it does something:
-- M1ing for a swing, the name of the move for the rest. Each marker is answered the moment it appears.

-- Turning to face the enemy while block is up, since block only covers the front.
local Face = { target = nil, untilAt = 0, restore = false }

---@return Humanoid?
local function selfHumanoid()
	local character = localPlayer.Character
	return character and character:FindFirstChildOfClass("Humanoid")
end

---Face an enemy for this long. The character stops turning by itself meanwhile.
---@param root BasePart?
---@param seconds number
---@param now number
function Face.start(root, seconds, now)
	if not Settings.faceAttacker or not root then
		return
	end

	Face.target = root
	Face.untilAt = math.max(Face.untilAt, now + seconds)
	if not Face.restore then
		local humanoid = selfHumanoid()
		if humanoid then
			Face.restore = true
			humanoid.AutoRotate = false
		end
	end
end

---Stop facing and let the character turn by itself again.
function Face.stop()
	Face.target = nil
	Face.untilAt = 0
	if Face.restore then
		Face.restore = false
		local humanoid = selfHumanoid()
		if humanoid and humanoid.Health > 0 then
			humanoid.AutoRotate = true
		end
	end
end

---Turn toward the enemy this frame.
---@param now number
function Face.step(now)
	local target = Face.target
	if not target then
		return
	end

	local character = localPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if now >= Face.untilAt or not root or not target.Parent then
		Face.stop()
		return
	end

	local aim = Vector3.new(target.Position.X, root.Position.Y, target.Position.Z)
	if (aim - root.Position).Magnitude > 0.1 then
		root.CFrame = CFrame.new(root.Position, aim)
	end
end

-- Front Dash Block.

-- The animation of a front dash, and how it is blocked: block goes up once the dash is inside the range and aimed at us,
-- stays up until the dash ends (or the hold set runs out), and is let go of when the dash leaves.
-- The M1 that ends a front dash block goes out LEAD before the dash ends, plus your ping, since sending it only when
-- the dash is over would arrive late. At INF on the hold slider there is no limit and block lasts until the dash ends.
Stage1Low.Front = { list = {}, ID = 10479335397, RENEW = 0.2, LEAVE = 6, COOLDOWN = 0.3, LEAD = 0.05, INF = 3000 }

---One front dash of an enemy. Block comes up the frame the dash is inside the range and aimed at us, and is kept up
---until the dash animation ends or the hold set is used up. With M1 on end, one M1 goes out just before the dash ends,
---which lets go of block in the same call.
---@param entry table
---@param now number
---@param myPos Vector3
---@return boolean done
function Stage1Low.Front.step(entry, now, myPos)
	local record, track = entry.record, entry.track
	if not record.alive or not record.root.Parent or not Settings.frontDashBlock or record.humanoid.Health <= 0 then
		return true
	end

	-- The animation stopped or began again: the dash is over.
	local position = track.TimePosition
	if not track.IsPlaying or position + 0.03 < entry.lastPos then
		return true
	end

	entry.lastPos = position

	local distance = (record.root.Position - myPos).Magnitude
	if not entry.holding then
		if distance > Settings.frontDashRange or not isAimedAt(record.root, myPos, distance) or not answerable(record) then
			return false
		end

		entry.holding = true
		entry.heldAt = now
		Block.hold(entry, Stage1Low.Front.RENEW, now, 0.1)
		Face.start(record.root, Stage1Low.Front.RENEW, now)
		noteAnswer(record, "BLOCK", "front dash")
		return false
	end

	if distance > Settings.frontDashRange + Stage1Low.Front.LEAVE then
		return true
	end

	local limit = Settings.frontDashHold
	if limit < Stage1Low.Front.INF and now - entry.heldAt >= limit / 1000 then
		return true
	end

	if Settings.frontDashM1 then
		local speed = track.Speed > 0 and track.Speed or 1
		local remaining = math.max(track.Length - position, 0) / speed
		if remaining <= Stage1Low.Front.LEAD + pingLead(now) and canM1(record) and sendM1(M1_HOLD) then
			noteAnswer(record, "AFTER", "front dash")
			return true
		end
	end

	Block.keep(entry, Stage1Low.Front.RENEW, now)
	Face.start(record.root, Stage1Low.Front.RENEW, now)
	return false
end

---A front dash has begun: judge it on the spot, and keep watching it until it qualifies or ends.
---@param record table
---@param track AnimationTrack
---@param myPos Vector3
---@param now number
function Stage1Low.Front.start(record, track, myPos, now)
	if record.frontAt and now - record.frontAt < Stage1Low.Front.COOLDOWN then
		return
	end

	record.frontAt = now

	local entry = { record = record, track = track, lastPos = track.TimePosition, holding = false, heldAt = 0 }
	if Stage1Low.Front.step(entry, now, myPos) then
		Block.cut(entry, now)
		return
	end

	table.insert(Stage1Low.Front.list, entry)
end

---Whether an enemy is playing one of the two side dash animations.
---@param record table
---@return boolean
local function playingSideDash(record)
	for _, track in ipairs(record.humanoid:GetPlayingAnimationTracks()) do
		local id = trackId(track)
		if id and SIDE_IDS[id] then
			return true
		end
	end

	return false
end

-- The release of a block moves by up to this much either way, so it does not end on exactly the same frame every time.
local HOLD_JITTER = 0.01

---How long a block pulse lasts: the time asked for, plus half the round trip so it covers the swing on the server's
---side, plus a few milliseconds of jitter. The ping is read again every half second.
---@param seconds number
---@param now number
---@return number
local function pulseLength(seconds, now)
	return seconds + pingLead(now) + (math.random() - 0.5) * 2 * HOLD_JITTER
end

---Block for a set time, facing the enemy.
---@param record table
---@param seconds number
---@param now number
---@return number length The time block is held for.
local function pulse(record, seconds, now)
	local length = pulseLength(seconds, now)
	record.pulseOwner = record.pulseOwner or {}
	Block.hold(record.pulseOwner, length, now, length)
	Face.start(record.root, length, now)
	return length
end

---An M1 swing: block it for the hold time, then answer it with an M1 when that is switched on and the enemy is in
---reach, or whenever the swing came with a predicted dash.
---@param record table
---@param distance number
---@param moving boolean
---@param dash boolean
---@param now number
local function answerM1(record, distance, moving, dash, now)
	local hold = pulse(record, Settings.blockHold / 1000, now)
	noteAnswer(record, "BLOCK", dash and "dash" or "m1")

	-- A predicted dash is followed by an M1 as well.
	local wanted = Settings.autoM1 and (distance <= Settings.blockRange or moving)
	local afterDash = dash
	if wanted or afterDash then
		AutoBlock.afters[record] = { at = now + hold, expiresAt = now + hold + FOLLOW_WINDOW, dash = afterDash and not wanted }
	end
end

---Send the M1s that follow a block, once their block has been let go of.
---@param now number
local function stepAfters(now)
	for record, item in pairs(AutoBlock.afters) do
		if not record.alive or now >= item.expiresAt or not Settings.autoBlock then
			AutoBlock.afters[record] = nil
		elseif now >= item.at then
			if not canM1(record) then
				AutoBlock.afters[record] = nil
			else
				Face.start(record.root, 0.15, now)
				if sendM1(M1_HOLD) then
					noteAnswer(record, "AFTER", "m1")
					AutoBlock.afters[record] = nil
				end
			end
		end
	end
end

---A barrage: block is held through it.
---@param record table
---@param now number
local function startBarrage(record, now)
	if AutoBlock.barrages[record] then
		return
	end

	local entry = { startedAt = now, owner = {} }
	AutoBlock.barrages[record] = entry
	Block.hold(entry.owner, CONSEC_RENEW, now)
	Face.start(record.root, CONSEC_RENEW, now)
	noteAnswer(record, "BLOCK", "barrage")
end

---Let go of a barrage, and answer it with an M1 when asked.
---@param record table
---@param entry table
---@param now number
---@param answer boolean
local function endBarrage(record, entry, now, answer)
	Block.cut(entry.owner, now, true)
	AutoBlock.barrages[record] = nil

	if answer and record.alive and canM1(record) then
		Face.start(record.root, 0.15, now)
		if sendM1(M1_HOLD) then
			noteAnswer(record, "AFTER", "barrage")
		end
	end
end

---Keep block up through each barrage. It ends when the enemy's move cannot be blocked, when they are far, or once
---their slow is gone.
---@param now number
---@param myPos Vector3?
local function stepBarrages(now, myPos)
	for record, entry in pairs(AutoBlock.barrages) do
		local distance = myPos and record.alive and (record.root.Position - myPos).Magnitude or math.huge
		local over = not Settings.autoBlock
			or not Settings.barrageBlock
			or not record.alive
			or record.model:FindFirstChild("NoBlock") ~= nil
			or distance >= BARRAGE_RANGE + BARRAGE_LEAVE
			or now - entry.startedAt > BARRAGE_CAP

		if over then
			endBarrage(record, entry, now, Settings.autoBlock and Settings.autoM1 and distance <= Settings.blockRange)
		elseif now - entry.startedAt >= BARRAGE_GRACE and not record.model:FindFirstChild("Slowed") then
			endBarrage(record, entry, now, false)
		else
			Block.keep(entry.owner, CONSEC_RENEW, now)
			Face.start(record.root, CONSEC_RENEW, now)
		end
	end
end

---Everything Auto Block does in one frame.
---@param now number
---@param myPos Vector3?
function AutoBlock.step(now, myPos)
	if next(AutoBlock.afters) ~= nil then
		stepAfters(now)
	end

	if next(AutoBlock.barrages) ~= nil then
		stepBarrages(now, myPos)
	end

	Face.step(now)
end

---Let go of everything Auto Block holds.
function AutoBlock.reset()
	local now = os.clock()
	for _, entry in pairs(AutoBlock.barrages) do
		Block.cut(entry.owner, now, true)
	end

	table.clear(AutoBlock.barrages)
	table.clear(AutoBlock.afters)
	Face.stop()
end

---Let go of what is held for one enemy, which has gone.
---@param record table
---@param now number
function AutoBlock.release(record, now)
	if record.pulseOwner then
		Block.cut(record.pulseOwner, now, true)
	end

	AutoBlock.afters[record] = nil
	local entry = AutoBlock.barrages[record]
	if entry then
		Block.cut(entry.owner, now, true)
		AutoBlock.barrages[record] = nil
	end
end

---A marker appeared in an enemy's character: answer it.
---@param record table
---@param instance Instance
local function onStatus(record, instance)
	if not record.ready or not record.alive then
		return
	end

	if not Settings.autoBlock then
		return
	end

	-- Nothing is answered while Roblox is not the window in front.
	if isrbxactive and not isrbxactive() then
		return
	end

	local myPos = getSelf()
	if not myPos or not answerable(record) then
		return
	end

	local now = os.clock()
	local root = record.root
	local distance = (root.Position - myPos).Magnitude
	local kind = STATUS_KIND[instance.Name]
	local dashRange = Settings.dashPredict and distance <= FAR_DASH_RANGE

	if kind ~= "M1" and kind ~= "INTERRUPT" and kind ~= "BARRAGE" and kind ~= "ABILITY" and not dashRange then
		return
	end

	local near = distance <= Settings.blockRange
	local moving = distance <= Settings.chaseRange and movingToward(root, myPos)
	local dash = dashRange and (kind == "DASH" or playingSideDash(record))

	if kind == "M1" then
		if near or moving or dash then
			answerM1(record, distance, moving, dash, now)
		end
	elseif kind == "INTERRUPT" then
		if Settings.interruptM1 and distance <= Settings.chaseRange and canM1(record) then
			Face.start(root, 0.15, now)
			if sendM1(M1_HOLD) then
				noteAnswer(record, "INTERRUPT", instance.Name)
			end
		end
	elseif kind == "BARRAGE" then
		if Settings.barrageBlock and distance <= BARRAGE_RANGE then
			startBarrage(record, now)
		end
	elseif kind == "ABILITY" then
		-- A learned blockable ability: blocked like a swing, unless the game marks this one as unblockable.
		if (near or moving) and not record.model:FindFirstChild("NoBlock") then
			pulse(record, Settings.blockHold / 1000, now)
			noteAnswer(record, "BLOCK", "ability")
		end
	elseif dash then
		pulse(record, DASH_HOLD, now)
		noteAnswer(record, "BLOCK", "dash")
	end
end

-- Events and polling.

---An enemy's animation: the one entry point of both the event and the poll. A play is told apart by when it
---began, not by the track object, because the game plays the same track again for every move.
---@param record table
---@param track AnimationTrack
---@param polled boolean
---@param now number?
local function onTrack(record, track, polled, now)
	if not record.ready or not record.alive or record.ignored[track] then
		return
	end

	local id = trackId(track)
	if not id then
		return
	end

	now = now or os.clock()

	local isSide = Settings.sideM1 and SIDE_IDS[id] == true
	local isShove = Settings.shoveM1 and SHOVE_IDS[id] == true
	local isConsec = Settings.consecBlock and CONSEC_IDS[id] == true
	local isFront = Settings.frontDashBlock and id == Stage1Low.Front.ID

	if not isSide and not isShove and not isConsec and not isFront then
		-- A track none of the features ever reads is never looked at again.
		if not SIDE_IDS[id] and not SHOVE_IDS[id] and not CONSEC_IDS[id] and id ~= Stage1Low.Front.ID then
			record.ignored[track] = true
		end

		return
	end

	local speed = track.Speed > 0 and track.Speed or 1
	local began = now - track.TimePosition / speed

	local last = record.seen[track]
	if last and math.abs(last - began) < BEGAN_TOLERANCE then
		return
	end

	if not track.IsPlaying then
		return
	end

	record.seen[track] = began
	if polled then
		Enemies.pollFinds = Enemies.pollFinds + 1
	else
		Enemies.eventFinds = Enemies.eventFinds + 1
	end

	local myPos = getSelf()
	if not myPos then
		return
	end

	if isSide then
		-- One that began earlier was missed, not answered late.
		local age = now - began
		if age <= SIDE_START_WINDOW then
			startSide(record, myPos, now, age)
		end

		return
	end

	if isFront then
		Stage1Low.Front.start(record, track, myPos, now)
		return
	end

	if isShove then
		startShove(record, track, myPos, now)
	end

	if isConsec then
		startConsec(record, track, myPos, now)

		-- Consecutive Block owns this move: a timed hold for it would keep block up past the last punch.
		return
	end

end

-- Whitelist.

-- Players the features ignore. The manual choices are kept in the settings as a list of user ids; friends are ignored
-- on top of that while the friend check is on. An ignored player is simply not listened to, so no feature reacts to
-- them, and listening starts again the moment they are taken off.
local Whitelist = { friends = {}, asked = {}, redraw = nil }

---The player behind a fighter model, when there is one.
---@param model Instance
---@return Player?
function Whitelist.playerOf(model)
	local player = playersService:GetPlayerFromCharacter(model)
	if player then
		return player
	end

	local named = playersService:FindFirstChild(model.Name)
	return named and named:IsA("Player") and named or nil
end

---Whether this player is on the manual list.
---@param player Player
---@return boolean
function Whitelist.manual(player)
	return string.find("," .. Settings.whitelist .. ",", "," .. player.UserId .. ",", 1, true) ~= nil
end

---Whether the features ignore this player.
---@param player Player
---@return boolean
function Whitelist.has(player)
	return Whitelist.manual(player) or (Settings.whitelistFriends and Whitelist.friends[player.UserId] == true)
end

---Whether the features ignore the player behind this model.
---@param model Instance
---@return boolean
function Whitelist.hasModel(model)
	local player = Whitelist.playerOf(model)
	return player ~= nil and player ~= localPlayer and Whitelist.has(player)
end

---Put a player on or off the manual list.
---@param player Player
---@param on boolean
function Whitelist.set(player, on)
	local ids = {}
	for id in string.gmatch(Settings.whitelist, "%d+") do
		ids[tonumber(id)] = true
	end

	ids[player.UserId] = on or nil

	local list = {}
	for id in pairs(ids) do
		table.insert(list, string.format("%d", id))
	end

	table.sort(list)
	Settings.whitelist = table.concat(list, ",")
end

---Listen to the fighters who are not ignored and stop listening to the ones who are, then redraw the list.
function Whitelist.apply()
	local live = Enemies.live
	if live then
		for _, child in ipairs(live:GetChildren()) do
			if child:IsA("Model") then
				if Whitelist.hasModel(child) then
					Enemies.remove(child)
				else
					Enemies.add(child)
				end
			end
		end
	end

	if Whitelist.redraw then
		Whitelist.redraw()
	end
end

---Ask once whether a player is a friend, without holding anything up. The answer is applied when it is in.
---@param player Player
function Whitelist.checkFriend(player)
	local id = player.UserId
	if player == localPlayer or Whitelist.asked[id] then
		return
	end

	Whitelist.asked[id] = true
	task.spawn(function()
		local ok, friend = pcall(function()
			return localPlayer:IsFriendsWith(id)
		end)

		if not ok then
			Whitelist.asked[id] = nil
		elseif friend then
			Whitelist.friends[id] = true
			Whitelist.apply()
		end
	end)
end

---Start following who is in the server.
function Whitelist.start()
	for _, player in ipairs(playersService:GetPlayers()) do
		Whitelist.checkFriend(player)
	end

	table.insert(connections, playersService.PlayerAdded:Connect(function(player)
		Whitelist.checkFriend(player)
		if Whitelist.redraw then
			Whitelist.redraw()
		end
	end))

	-- The player is still counted while this fires, so the list is drawn a moment later.
	table.insert(connections, playersService.PlayerRemoving:Connect(function()
		task.defer(function()
			if Whitelist.redraw then
				Whitelist.redraw()
			end
		end)
	end))
end

-- Enemies.

---A fresh record for an enemy model.
---@param model Model
---@return table
function Enemies.newRecord(model)
	return {
		model = model,
		alive = true,
		ready = false,
		seen = setmetatable({}, { __mode = "k" }),
		ignored = setmetatable({}, { __mode = "k" }),
		connections = {},
	}
end

---Start listening to an enemy. Its parts may arrive a moment after the model does.
---@param model Instance
function Enemies.add(model)
	if not model:IsA("Model") or model == localPlayer.Character or Enemies.byModel[model] or Whitelist.hasModel(model) then
		return
	end

	local record = Enemies.newRecord(model)
	Enemies.byModel[model] = record

	task.spawn(function()
		local humanoid = model:FindFirstChildOfClass("Humanoid") or model:WaitForChild("Humanoid", 5)
		local root = model:FindFirstChild("HumanoidRootPart") or model:WaitForChild("HumanoidRootPart", 5)
		if not (record.alive and humanoid and root) then
			Enemies.remove(model)
			return
		end

		record.humanoid = humanoid
		record.root = root

		local function connect(source)
			table.insert(record.connections, source.AnimationPlayed:Connect(function(track)
				onTrack(record, track, false)
			end))
		end

		local animator = humanoid:FindFirstChildOfClass("Animator")
		record.source = animator or humanoid
		connect(record.source)

		if not animator then
			table.insert(record.connections, humanoid.ChildAdded:Connect(function(child)
				if child:IsA("Animator") then
					record.source = child
					connect(child)
				end
			end))
		end

		record.ready = true

		-- What the game puts into the fighter's character says what it is doing, before its animation shows.
		table.insert(record.connections, model.DescendantAdded:Connect(function(instance)
			Coverage.note(record, instance)
			onStatus(record, instance)
		end))
	end)
end

---Stop listening to an enemy.
---@param model Instance
function Enemies.remove(model)
	local record = Enemies.byModel[model]
	if not record then
		return
	end

	record.alive = false
	AutoBlock.release(record, os.clock())
	for _, connection in ipairs(record.connections) do
		connection:Disconnect()
	end

	Enemies.byModel[model] = nil
end

---Hook the folder the fighters live in.
---@return boolean
function Enemies.bind()
	local live = workspace:FindFirstChild("Live")
	if not live then
		return false
	end

	Enemies.live = live
	table.insert(Enemies.liveConnections, live.ChildAdded:Connect(Enemies.add))
	table.insert(Enemies.liveConnections, live.ChildRemoved:Connect(Enemies.remove))
	for _, child in ipairs(live:GetChildren()) do
		Enemies.add(child)
	end

	return true
end

---Drop every enemy and the folder hooks.
function Enemies.unbind()
	for _, connection in ipairs(Enemies.liveConnections) do
		connection:Disconnect()
	end

	table.clear(Enemies.liveConnections)
	Enemies.live = nil
	for model in pairs(Enemies.byModel) do
		Enemies.remove(model)
	end
end

---The safety net under the events: look at the animations of enemies in reach. Without events (some
---clients never fire them for other fighters) it runs every frame.
---@param now number
function Enemies.poll(now)
	Enemies.pollAt = now

	local myPos = getSelf()
	local reach = Enemies.reach()
	if not myPos or reach <= 0 then
		return
	end

	for model, record in pairs(Enemies.byModel) do
		if record.ready and record.alive and record.root.Parent and record.humanoid.Health > 0 and model ~= localPlayer.Character then
			if (record.root.Position - myPos).Magnitude <= reach then
				for _, track in ipairs(record.source:GetPlayingAnimationTracks()) do
					onTrack(record, track, true, now)
				end
			end
		end
	end
end

-- Force Endlag.

-- The dash animations (both side dashes and the back dash) whose endlag is cut.
local ENDLAG_IDS = {
	[10480796021] = true,
	[10480793962] = true,
	[10491993682] = true,
}

-- The cut only happens while the dash key is held.
local ENDLAG_KEY = Enum.KeyCode.Q

-- Tracks of a dash that wait for the next input, and the connections that find them.
local Endlag = { waiting = {}, hook = nil, input = nil, added = nil, off = true }

---Cut the endlag of every waiting dash: stop its animation and remove the marks that lock the next move.
local function endlagRelease()
	local waiting = Endlag.waiting
	Endlag.waiting = {}

	if not Settings.forceEndlag or not userInputService:IsKeyDown(ENDLAG_KEY) then
		return
	end

	for _, item in ipairs(waiting) do
		local character = item.character

		if item.track.IsPlaying and character.Parent and localPlayer.Character == character then
			item.track:Stop()
			Stats.endlag = Stats.endlag + 1

			for _, child in ipairs(character:GetChildren()) do
				if child.Name == "UsedDash" or child.Name == "Freeze" then
					child:Destroy()
				end
			end
		end
	end
end

---A track started on our character: a dash waits for the next input.
---@param track AnimationTrack
local function onEndlagTrack(track)
	if not Settings.forceEndlag then
		return
	end

	local id = trackId(track)
	local character = localPlayer.Character

	if not (id and ENDLAG_IDS[id] and character) then
		return
	end

	if #Endlag.waiting >= 8 then
		table.remove(Endlag.waiting, 1)
	end

	table.insert(Endlag.waiting, { track = track, character = character })
end

---Listen to the animations of a character.
---@param character Model
local function endlagHook(character)
	if Endlag.hook then
		Endlag.hook:Disconnect()
		Endlag.hook = nil
	end

	table.clear(Endlag.waiting)

	local humanoid = character:WaitForChild("Humanoid", 10)
	if not humanoid or Endlag.off or localPlayer.Character ~= character then
		return
	end

	local animator = humanoid:FindFirstChildOfClass("Animator") or humanoid:WaitForChild("Animator", 5) or humanoid
	if Endlag.off then
		return
	end

	Endlag.hook = animator.AnimationPlayed:Connect(onEndlagTrack)
end

---Start listening: the character we have now and every one after it.
function Endlag.start()
	Endlag.off = false

	Endlag.input = userInputService.InputBegan:Connect(function()
		if #Endlag.waiting > 0 then
			endlagRelease()
		end
	end)

	Endlag.added = localPlayer.CharacterAdded:Connect(function(character)
		task.spawn(endlagHook, character)
	end)

	if localPlayer.Character then
		task.spawn(endlagHook, localPlayer.Character)
	end
end

---Stop listening.
function Endlag.reset()
	Endlag.off = true

	for _, key in ipairs({ "hook", "input", "added" }) do
		if Endlag[key] then
			Endlag[key]:Disconnect()
			Endlag[key] = nil
		end
	end

	table.clear(Endlag.waiting)
end

-- Loop Dash.

-- The uppercut animations that start it, and the ones that must still be playing for it to carry on.
local LOOP_START_IDS = {
	[10503381238] = true,
	[13379003796] = true,
}
-- The Lethal Whirlwind Stream animation: its own trigger, and how long a ForceField may last before the dash is dropped.
local LOOP_LETHAL_ID = 12296113986
local LOOP_LETHAL_WAIT = 2.5

-- The wait before the ForceField check, less your ping, and the short beat after it ends.
local LOOP_LETHAL_LEAD = 0.1
local LOOP_LETHAL_SETTLE = 0.02

local LOOP_KEEP_IDS = {
	[10479335397] = true,
	[13380255751] = true,
}

-- Only an enemy this close at the uppercut is followed.
local LOOP_RANGE = 20

-- The dash comes this long after the uppercut, less your ping.
local LOOP_LEAD = 0.42

-- A short wait before the jump, and how long the enemy is tracked afterwards.
local LOOP_JUMP_WAIT = 0.05
local LOOP_TRACK = 0.4

-- How hard the jump pushes you up.
local LOOP_JUMP_SPEED = 50

-- The dash key press is not repeated inside this time, unless the game has no dash cooldown.
local LOOP_COOLDOWN = 5

-- The press that dashes.
local LOOP_DASH = { Dash = Enum.KeyCode.W, Key = Enum.KeyCode.Q, Goal = "KeyPress" }

local LoopDash = {
	character = nil,
	humanoid = nil,
	root = nil,
	animator = nil,
	hook = nil,
	added = nil,
	beat = nil,
	busy = false,
	active = false,
	cooldownUntil = 0,
	off = true,
}

-- The techs each trigger can run, in the order the menu cycles them.
LoopDash.UPPERCUT_TECHS = { "Loop Dash v2", "Kiba", "Lock On Dash", "Supa", "Supa v2" }
LoopDash.LETHAL_TECHS = { "Loop Dash v2", "Kiba" }

---Mark a tech as running or not. While one runs it owns your block and movement, so Auto Block stays quiet.
---@param busy boolean
function LoopDash.setBusy(busy)
	LoopDash.busy = busy
	Block.techBusy = busy
end

---Your ping in seconds.
---@return number
function LoopDash.ping()
	local ok, value = pcall(function()
		return statsService.Network.ServerStatsItem["Data Ping"]:GetValue() / 1000
	end)

	return ok and value or 0.05
end

---Whether one of the given animations is playing on your character.
---@param ids table
---@return boolean
function LoopDash.playing(ids)
	if not LoopDash.animator then
		return false
	end

	for _, track in ipairs(LoopDash.animator:GetPlayingAnimationTracks()) do
		local id = trackId(track)
		if id and ids[id] then
			return true
		end
	end

	return false
end

---Press the dash key, once per cooldown.
function LoopDash.dash()
	local now = os.clock()
	if now < LoopDash.cooldownUntil then
		return
	end

	local communicate = LoopDash.character and LoopDash.character:FindFirstChild("Communicate")
	if not communicate then
		return
	end

	communicate:FireServer(LOOP_DASH)

	if not workspace:GetAttribute("NoDashCooldown") then
		LoopDash.cooldownUntil = now + LOOP_COOLDOWN
	end
end

---Turn your root part, keeping its place: toward a point, or by an angle from where it faces now. Precision is how much
---of the turn is taken, from none to all of it.
---@param degrees number?
---@param position Vector3?
---@param precision number?
function LoopDash.aim(degrees, position, precision)
	local root = LoopDash.root
	local look = root.CFrame.LookVector
	local current = math.atan2(-look.X, -look.Z)
	local target = current + math.rad(degrees or 0)

	if position then
		local offset = position - root.Position
		if offset.Magnitude < 1e-3 then
			return
		end

		local direction = offset.Unit
		target = math.atan2(-direction.X, -direction.Z)
	end

	local yaw = current + math.atan2(math.sin(target - current), math.cos(target - current)) * (precision or 1)

	LoopDash.humanoid.AutoRotate = false
	root.CFrame = CFrame.new(root.Position) * CFrame.Angles(0, yaw, 0)
end

---The enemy keeps being followed while it is in the air, alive, and your uppercut still plays.
---@param enemy Model
---@param targetHumanoid Humanoid
---@return boolean
function LoopDash.holds(enemy, targetHumanoid)
	return enemy.Parent ~= nil
		and enemy:FindFirstChild("BeingLaunched") == nil
		and enemy:FindFirstChild("Ragdoll") ~= nil
		and targetHumanoid.Health > 0
		and LoopDash.humanoid.Health > 0
		and LoopDash.playing(LOOP_KEEP_IDS)
end

---Jump, flick, dash, then keep turning toward the enemy.
---@param enemy Model
---@param targetRoot BasePart
---@param targetHumanoid Humanoid
---@param preDelay number? Seconds before the jump; the jump wait by default.
function LoopDash.run(enemy, targetRoot, targetHumanoid, preDelay)
	local humanoid = LoopDash.humanoid

	LoopDash.setBusy(true)

	local lock = nil
	local ok, err = pcall(function()
		task.wait(preDelay or LOOP_JUMP_WAIT)

		local root = LoopDash.root
		if Settings.loopJump then
			root.AssemblyLinearVelocity = Vector3.new(root.AssemblyLinearVelocity.X, LOOP_JUMP_SPEED, root.AssemblyLinearVelocity.Z)
		end

		-- The game turns the character back on its own; hold rotation off until the dash is over.
		LoopDash.active = true
		lock = humanoid:GetPropertyChangedSignal("AutoRotate"):Connect(function()
			task.defer(function()
				humanoid.AutoRotate = false
			end)
		end)

		LoopDash.aim(Settings.loopFlick)

		LoopDash.dash()
		task.wait(LoopDash.ping() + 0.05 + Settings.loopDelay / 1000)

		local startAt = os.clock()
		local connection = runService.Heartbeat:Connect(function()
			if not LoopDash.holds(enemy, targetHumanoid) then
				startAt = -math.huge
				return
			end

			LoopDash.aim(nil, targetRoot.Position, Settings.loopPrecision / 100)
		end)

		repeat
			task.wait()
		until os.clock() - startAt >= LOOP_TRACK or LoopDash.off

		connection:Disconnect()
	end)

	if lock then
		lock:Disconnect()
	end

	LoopDash.active = false
	LoopDash.setBusy(false)

	if humanoid.Parent then
		humanoid.AutoRotate = true
	end

	if not ok then
		warn("Loop Dash failed: " .. tostring(err))
	end
end

---Run a tech's body with the game's auto-rotate held off, and put everything back afterwards.
---@param body function
function LoopDash.wrap(body)
	local humanoid = LoopDash.humanoid

	LoopDash.setBusy(true)
	LoopDash.active = true

	local lock = humanoid:GetPropertyChangedSignal("AutoRotate"):Connect(function()
		task.defer(function()
			humanoid.AutoRotate = false
		end)
	end)

	local ok, err = pcall(body)

	lock:Disconnect()
	LoopDash.active = false
	LoopDash.setBusy(false)

	if humanoid.Parent then
		humanoid.AutoRotate = true
	end

	if not ok then
		warn("Tech failed: " .. tostring(err))
	end
end

---Press dash and wait for it to start: your ping, a beat, and the extra.
---@param extra number?
function LoopDash.begin(extra)
	LoopDash.dash()
	task.wait(LoopDash.ping() + 0.05 + (extra or 0))
end

---Run a step on a frame event for a set time, until the enemy no longer qualifies.
---@param event string "Heartbeat" or "RenderStepped".
---@param duration number
---@param enemy Model
---@param targetHumanoid Humanoid
---@param step function
function LoopDash.follow(event, duration, enemy, targetHumanoid, step)
	local startAt = os.clock()
	local stopped = false

	local connection = runService[event]:Connect(function()
		if not LoopDash.holds(enemy, targetHumanoid) then
			stopped = true
			return
		end

		step()
	end)

	repeat
		task.wait()
	until stopped or LoopDash.off or os.clock() - startAt >= duration

	connection:Disconnect()
end

---Ask the server to drop your dash's velocity.
function LoopDash.releaseDash()
	local character = LoopDash.character
	local communicate = character and character:FindFirstChild("Communicate")
	local mover = character and character:FindFirstChild("moveme", true)

	if not mover and getnilinstances then
		for _, instance in ipairs(getnilinstances()) do
			if instance.ClassName == "BodyVelocity" and instance.Name == "moveme" then
				mover = instance
				break
			end
		end
	end

	if communicate and mover then
		pcall(function()
			communicate:FireServer({ Goal = "delete bv", BV = mover })
		end)
	end
end

---Kiba: dash, then sit under and behind the enemy for 0.4 s.
---@param enemy Model
---@param targetRoot BasePart
---@param targetHumanoid Humanoid
function LoopDash.kiba(enemy, targetRoot, targetHumanoid)
	LoopDash.wrap(function()
		LoopDash.begin()
		LoopDash.follow("Heartbeat", 0.4, enemy, targetHumanoid, function()
			local position = targetRoot.Position
			LoopDash.character:PivotTo(CFrame.new(position - Vector3.new(0, 3, 2), position))
		end)
	end)
end

---Lock On Dash: dash, then keep turning toward the enemy for 0.7 s.
---@param enemy Model
---@param targetRoot BasePart
---@param targetHumanoid Humanoid
function LoopDash.lockOn(enemy, targetRoot, targetHumanoid)
	LoopDash.wrap(function()
		LoopDash.begin()
		LoopDash.follow("Heartbeat", 0.7, enemy, targetHumanoid, function()
			LoopDash.aim(nil, targetRoot.Position, Settings.lockOnPrecision / 1000)
		end)
	end)
end

---Supa: dash, release the dash early, and stay at the same spot relative to the enemy while it is launched.
---@param enemy Model
---@param targetRoot BasePart
---@param targetHumanoid Humanoid
function LoopDash.supa(enemy, targetRoot, targetHumanoid)
	LoopDash.wrap(function()
		local delay = Settings.supaDelay / 100
		LoopDash.begin()

		task.spawn(function()
			task.wait(math.max(0, delay - 0.2))
			LoopDash.releaseDash()
		end)

		local offset = targetRoot.CFrame:PointToObjectSpace(LoopDash.root.Position)
		LoopDash.follow(Settings.supaHeartbeat and "Heartbeat" or "RenderStepped", delay, enemy, targetHumanoid, function()
			local position = targetRoot.Position
			local place = targetRoot.CFrame:PointToWorldSpace(offset)
			LoopDash.character:PivotTo(CFrame.lookAt(place, Vector3.new(position.X, place.Y + 1.5, position.Z), Vector3.new(0, 1, 0)))
		end)
	end)
end

---Supa v2: freeze in place, dash and release it, launch yourself up beside the enemy, and snap back to it for 0.2 s.
---@param enemy Model
---@param targetRoot BasePart
function LoopDash.supaV2(enemy, targetRoot)
	local character, humanoid, root = LoopDash.character, LoopDash.humanoid, LoopDash.root
	local communicate = character:FindFirstChild("Communicate")

	LoopDash.setBusy(true)

	local saved = {
		walkSpeed = humanoid.WalkSpeed,
		jumpPower = humanoid.JumpPower,
		platformStand = humanoid.PlatformStand,
		autoRotate = humanoid.AutoRotate,
	}
	local pulse = nil

	local ok, err = pcall(function()
		humanoid.WalkSpeed = 0
		humanoid.JumpPower = 0
		humanoid.PlatformStand = true
		humanoid.AutoRotate = false
		root.AssemblyLinearVelocity = Vector3.zero
		root.AssemblyAngularVelocity = Vector3.zero

		for _, object in ipairs(character:GetDescendants()) do
			if object:IsA("BodyVelocity") or object:IsA("BodyPosition") or object:IsA("BodyGyro") or object:IsA("VectorForce")
				or object:IsA("AlignPosition") or object:IsA("AlignOrientation") or object:IsA("LinearVelocity") or object:IsA("AngularVelocity") then
				pcall(object.Destroy, object)
			end
		end

		if communicate then
			communicate:FireServer({ Dash = Enum.KeyCode.W, Key = Enum.KeyCode.Q, Goal = "KeyPress" })
		end

		LoopDash.releaseDash()
		task.wait(0.2)

		pulse = runService.Heartbeat:Connect(function()
			local before = root.AssemblyLinearVelocity
			root.AssemblyLinearVelocity = Vector3.new(0, 150, 0)
			humanoid.WalkSpeed = 0
			runService.RenderStepped:Wait()
			root.AssemblyLinearVelocity = before
		end)

		humanoid:ChangeState(Enum.HumanoidStateType.Physics)

		local tilt = math.rad(60)
		root.CFrame = root.CFrame * CFrame.Angles(tilt, 0, 0)

		local startedAt = os.clock()
		local lifted = false
		local baseY = targetRoot.Position.Y
		local follow = nil

		follow = runService.Heartbeat:Connect(function()
			if targetRoot.Position.Y - baseY > 14 then
				lifted = true
			end

			if lifted or os.clock() - startedAt >= 0.2 then
				follow:Disconnect()
				return
			end

			pcall(function()
				root.CFrame = CFrame.new(targetRoot.Position - targetRoot.CFrame.LookVector * 0.3 + Vector3.new(0, 2.2, 0)) * CFrame.Angles(tilt, 0, 0)
			end)
		end)

		repeat
			task.wait()
		until lifted or LoopDash.off or os.clock() - startedAt >= 0.2

		follow:Disconnect()
		root.CFrame = root.CFrame * CFrame.Angles(math.rad(5), math.rad(-25), math.rad(-15))
		humanoid:ChangeState(Enum.HumanoidStateType.GettingUp)
	end)

	if pulse then
		pulse:Disconnect()
	end

	pcall(function()
		humanoid.WalkSpeed = saved.walkSpeed
		humanoid.JumpPower = saved.jumpPower
		humanoid.PlatformStand = saved.platformStand
		humanoid.AutoRotate = saved.autoRotate
		root.AssemblyLinearVelocity = Vector3.zero
		root.AssemblyAngularVelocity = Vector3.zero
	end)

	LoopDash.setBusy(false)

	if not ok then
		warn("Supa v2 failed: " .. tostring(err))
	end
end

---Run a tech by name.
---@param name string
---@param enemy Model
---@param targetRoot BasePart
---@param targetHumanoid Humanoid
function LoopDash.runTech(name, enemy, targetRoot, targetHumanoid)
	if name == "Kiba" then
		LoopDash.kiba(enemy, targetRoot, targetHumanoid)
	elseif name == "Lock On Dash" then
		LoopDash.lockOn(enemy, targetRoot, targetHumanoid)
	elseif name == "Supa" then
		LoopDash.supa(enemy, targetRoot, targetHumanoid)
	elseif name == "Supa v2" then
		LoopDash.supaV2(enemy, targetRoot)
	else
		LoopDash.run(enemy, targetRoot, targetHumanoid)
	end
end

---The enemy to follow: the one you last hit if it is in the air, else the nearest fighter.
---@return Model?, BasePart?, Humanoid?
function LoopDash.target()
	local live = workspace:FindFirstChild("Live")
	if not (live and LoopDash.root) then
		return nil
	end

	local enemy = nil
	local last = LoopDash.character:GetAttribute("LastM1Hitted")
	local name = type(last) == "string" and string.match(last, "^(.-);;") or nil
	local candidate = name and live:FindFirstChild(name)

	if candidate and candidate ~= LoopDash.character and candidate:FindFirstChild("Ragdoll") then
		enemy = candidate
	else
		local nearest = math.huge

		for _, model in ipairs(live:GetChildren()) do
			local root = model:IsA("Model") and model ~= LoopDash.character and model:FindFirstChild("HumanoidRootPart")
			if root then
				local distance = (LoopDash.root.Position - root.Position).Magnitude
				if distance < nearest then
					nearest = distance
					enemy = model
				end
			end
		end
	end

	if not enemy or Whitelist.hasModel(enemy) then
		return nil
	end

	local root = enemy:FindFirstChild("HumanoidRootPart")
	local humanoid = enemy:FindFirstChild("Humanoid")
	if not (root and humanoid) then
		return nil
	end

	return enemy, root, humanoid
end

---Whether the dash may still go ahead after a wait.
---@param character Model
---@param enemy Model
---@return boolean
function LoopDash.stillValid(character, enemy)
	return Settings.loopDash
		and not LoopDash.busy
		and not LoopDash.off
		and LoopDash.character == character
		and os.clock() >= LoopDash.cooldownUntil
		and enemy.Parent ~= nil
end

---One of your animations started: an uppercut or Lethal Whirlwind Stream starts the dash, each when its own trigger is
---on. The uppercut dashes a fixed time after it began; Lethal dashes once its ForceField is gone, plus the delay set.
---@param track AnimationTrack
function LoopDash.onTrack(track)
	local id = trackId(track)
	if not id or not Settings.loopDash or LoopDash.busy then
		return
	end

	local uppercut = LOOP_START_IDS[id] == true and Settings.loopUppercut
	local lethal = id == LOOP_LETHAL_ID and Settings.loopLethal
	if not uppercut and not lethal then
		return
	end

	local character = LoopDash.character
	local enemy, targetRoot, targetHumanoid = LoopDash.target()
	if not enemy then
		return
	end

	local distance = (LoopDash.root.Position - targetRoot.Position).Magnitude
	if distance > LOOP_RANGE then
		return
	end

	if uppercut then
		task.wait(math.max(0, LOOP_LEAD - LoopDash.ping()))
		if not LoopDash.stillValid(character, enemy) then
			return
		end

		-- An uppercut that connects leaves the enemy ragdolled; one that missed or was dodged does not.
		if not enemy:FindFirstChild("Ragdoll") or targetHumanoid.Health <= 0 then
			return
		end

		LoopDash.runTech(LoopDash.UPPERCUT_TECHS[Settings.uppercutTech], enemy, targetRoot, targetHumanoid)
		return
	end

	-- Lethal: a short lead, then the dash waits for the ForceField it gives you to end, and goes ahead once that
	-- wait is over, ended or timed out.
	task.wait(math.max(0, LOOP_LETHAL_LEAD - LoopDash.ping()))
	if not LoopDash.stillValid(character, enemy) then
		return
	end

	local startedAt = os.clock()
	repeat
		runService.Heartbeat:Wait()
	until not character:FindFirstChildOfClass("ForceField") or os.clock() - startedAt >= LOOP_LETHAL_WAIT

	-- Kiba waits a beat longer than Loop Dash v2 before it starts.
	local tech = LoopDash.LETHAL_TECHS[Settings.lethalTech]
	task.wait(LOOP_LETHAL_SETTLE + Settings.loopLethalDelay / 1000 + (tech == "Kiba" and 0.05 or 0))
	if not LoopDash.stillValid(character, enemy) then
		return
	end

	LoopDash.runTech(tech, enemy, targetRoot, targetHumanoid)
end

---Pick up a character's parts and listen to its animations.
---@param character Model
function LoopDash.setup(character)
	if LoopDash.hook then
		LoopDash.hook:Disconnect()
		LoopDash.hook = nil
	end

	LoopDash.character = nil

	local humanoid = character:WaitForChild("Humanoid", 10)
	local root = character:WaitForChild("HumanoidRootPart", 10)
	local animator = humanoid and (humanoid:FindFirstChildOfClass("Animator") or humanoid:WaitForChild("Animator", 10))

	if not (humanoid and root and animator) or LoopDash.off or localPlayer.Character ~= character then
		return
	end

	LoopDash.character = character
	LoopDash.humanoid = humanoid
	LoopDash.root = root
	LoopDash.animator = animator
	LoopDash.setBusy(false)
	LoopDash.hook = animator.AnimationPlayed:Connect(LoopDash.onTrack)
end

---Start listening.
function LoopDash.start()
	LoopDash.off = false

	LoopDash.added = localPlayer.CharacterAdded:Connect(function(character)
		task.spawn(LoopDash.setup, character)
	end)

	-- While a dash runs, rotation stays off every frame.
	LoopDash.beat = runService.Heartbeat:Connect(function()
		if LoopDash.active and LoopDash.humanoid and LoopDash.humanoid.Parent then
			LoopDash.humanoid.AutoRotate = false
		end
	end)

	if localPlayer.Character then
		task.spawn(LoopDash.setup, localPlayer.Character)
	end
end

---Stop listening and let go of rotation.
function LoopDash.reset()
	LoopDash.off = true

	for _, key in ipairs({ "hook", "added", "beat" }) do
		if LoopDash[key] then
			LoopDash[key]:Disconnect()
			LoopDash[key] = nil
		end
	end

	if LoopDash.active and LoopDash.humanoid and LoopDash.humanoid.Parent then
		LoopDash.humanoid.AutoRotate = true
	end

	LoopDash.active = false
	LoopDash.setBusy(false)
end

-- Frame.

-- A step that errors is reported at most this often, so one broken feature does not flood the console.
local FAULT_REPORT = 5

---Run one step of the frame on its own, so an error in it cannot stop the steps after it.
---@param name string
---@param step function
---@param ... any
function Stage1Low.guard(name, step, ...)
	local ok, err = pcall(step, ...)
	if ok then
		return
	end

	Stage1Low.faults = Stage1Low.faults or {}
	local now = os.clock()
	if now - (Stage1Low.faults[name] or -FAULT_REPORT) >= FAULT_REPORT then
		Stage1Low.faults[name] = now
		warn("Stage1Low: " .. name .. " failed: " .. tostring(err))
	end
end

---Everything that happens in one frame, in order: movement, delayed answers, punches, then block itself. Each step
---runs on its own, and block is always settled last.
---@param now number
local function tick(now)
	local guard = Stage1Low.guard

	guard("health", watchHealth, now)

	local myPos = getSelf()

	if myPos and Settings.sideM1 then
		guard("side dash scan", scanMotion, now, myPos)
	end

	if Settings.sideM1 then
		guard("side dash M1", processPending, now)
	elseif #pending > 0 then
		table.clear(pending)
	end

	guard("consecutive block", function()
		local punches = Consec.list
		for index = #punches, 1, -1 do
			local entry = punches[index]
			if not myPos or stepConsec(entry, now, myPos) then
				table.remove(punches, index)
				Block.cut(entry, now)
			end
		end
	end)

	guard("front dash block", function()
		local dashes = Stage1Low.Front.list
		for index = #dashes, 1, -1 do
			local entry = dashes[index]
			if not Settings.frontDashBlock or not myPos or Stage1Low.Front.step(entry, now, myPos) then
				table.remove(dashes, index)
				Block.cut(entry, now)
			end
		end
	end)

	if Settings.shoveM1 then
		guard("shove M1", processShove, now)
	elseif #Shove.list > 0 then
		table.clear(Shove.list)
	end

	guard("auto block", AutoBlock.step, now, myPos)

	guard("block", Block.update, now)
end

---Poll, then everything that happens in the frame.
---@param now number
function Stage1Low.runFrame(now)
	local eventsSilent = Enemies.eventFinds == 0 and Enemies.pollFinds > 2
	if now - Enemies.pollAt >= (eventsSilent and 0 or POLL_INTERVAL) then
		Stage1Low.guard("enemy poll", Enemies.poll, now)
	end

	tick(now)
end

-- M1 Reach.

-- TSB resolves a melee hit against character hitboxes, and a box that is turned (about 45 degrees, say) overlaps
-- another box differently without being any bigger. The only hitbox information the client can read is the
-- HumanoidRootPart of each character: its Size and its CFrame (position and orientation). That box, ours and theirs,
-- is what is measured here. Nothing about the server's own hitbox is assumed beyond that.
--
-- On the player's M1 input: find the opponent whose box is nearest to ours, and when the gap between the two boxes is
-- inside Flick Distance, flick the screen to that box. The distance only decides whether the flick happens; how it
-- moves (brief, once, straight to the box) is fixed.
Stage1Low.Reach = { name = "Stage1LowM1Reach", running = false, startedAt = 0, FLICK_TIME = 0.07 }

---The point of a part's box closest to a point.
---@param part BasePart
---@param point Vector3
---@return Vector3
function Stage1Low.Reach.closest(part, point)
	local inside = part.CFrame:PointToObjectSpace(point)
	local half = part.Size * 0.5
	return part.CFrame:PointToWorldSpace(Vector3.new(
		math.clamp(inside.X, -half.X, half.X),
		math.clamp(inside.Y, -half.Y, half.Y),
		math.clamp(inside.Z, -half.Z, half.Z)
	))
end

---The gap between two boxes, and the point on the second one that is nearest to the first. Each box's nearest point
---to the other's is found a few times over, so turned boxes are measured corner to face, not middle to middle.
---@param ours BasePart
---@param theirs BasePart
---@return number, Vector3
function Stage1Low.Reach.gap(ours, theirs)
	local point = theirs.Position
	local near = point
	for _ = 1, 3 do
		local mine = Stage1Low.Reach.closest(ours, point)
		near = Stage1Low.Reach.closest(theirs, mine)
		point = near
	end

	return (near - Stage1Low.Reach.closest(ours, near)).Magnitude, near
end

---The opponent whose hitbox is nearest, if its gap is inside Flick Distance. The local player is never an enemy
---record, so it is never chosen. Ties go to the nearer box, and everyone is measured at the moment of the click.
---@return table?, Vector3?
function Stage1Low.Reach.target()
	local character = localPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not root then
		return nil
	end

	local best, bestPoint, bestGap = nil, nil, Settings.flickDistance
	for _, record in pairs(Enemies.byModel) do
		local box = record.root
		if record.ready and record.alive and box and box.Parent and record.humanoid.Health > 0 then
			local gap, point = Stage1Low.Reach.gap(root, box)
			if gap <= bestGap then
				best, bestPoint, bestGap = record, point, gap
			end
		end
	end

	return best, bestPoint
end

---Flick the screen to the opponent's hitbox. The box is read again every frame, so a moving opponent is followed
---for the few frames the flick lasts.
---@param record table
function Stage1Low.Reach.flick(record)
	local state = Stage1Low.Reach
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end

	local start = camera.CFrame.LookVector
	local startedAt = os.clock()
	state.running = true
	state.startedAt = startedAt
	pcall(runService.UnbindFromRenderStep, runService, state.name)

	runService:BindToRenderStep(state.name, Enum.RenderPriority.Camera.Value + 1, function()
		local current = workspace.CurrentCamera
		local character = localPlayer.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local box = record.root
		local progress = math.clamp((os.clock() - startedAt) / state.FLICK_TIME, 0, 1)

		if current and root and record.alive and box and box.Parent then
			local _, point = state.gap(root, box)
			local wanted = point - current.CFrame.Position
			local axis = start:Cross(wanted)
			if wanted.Magnitude > 0.01 and axis.Magnitude > 1e-4 then
				wanted = wanted.Unit
				local full = math.acos(math.clamp(start:Dot(wanted), -1, 1))
				local eased = 1 - (1 - progress) ^ 3
				local direction = CFrame.fromAxisAngle(axis.Unit, full * eased):VectorToWorldSpace(start)
				current.CFrame = CFrame.lookAt(current.CFrame.Position, current.CFrame.Position + direction)
			end
		else
			progress = 1
		end

		if progress >= 1 then
			state.running = false
			runService:UnbindFromRenderStep(state.name)
		end
	end)
end

---One M1 input, one check. An M1 that comes while a flick is still running is the same moment, and is skipped.
---The game binds its own M1 to the mouse button, which marks the click as taken, so that flag is not used; clicks
---are ignored only while the menu is open (they are for the menu then) or a text box has the keyboard.
function Stage1Low.Reach.bind()
	table.insert(connections, userInputService.InputBegan:Connect(function(input)
		local state = Stage1Low.Reach
		if not Settings.m1Reach or input.UserInputType ~= Enum.UserInputType.MouseButton1 then
			return
		end

		if state.running and os.clock() - state.startedAt < 0.3 then
			return
		end

		if (Stage1Low.window and Stage1Low.window.Visible) or userInputService:GetFocusedTextBox() then
			return
		end

		local record = Stage1Low.Reach.target()
		if record then
			Stage1Low.Reach.flick(record)
		end
	end))
end

---Let go of the camera, for unloading.
function Stage1Low.Reach.shutdown()
	if Stage1Low.Reach.running then
		Stage1Low.Reach.running = false
		pcall(runService.UnbindFromRenderStep, runService, Stage1Low.Reach.name)
	end
end

-- GUI.

local BACKGROUND = Color3.fromRGB(10, 8, 18)
local CARD = Color3.fromRGB(12, 10, 22)
local BORDER = Color3.fromRGB(70, 56, 104)
local TRACK = Color3.fromRGB(48, 44, 66)
local SELECTED = Color3.fromRGB(34, 30, 48)
local TEXT = Color3.fromRGB(240, 240, 246)
local DIM = Color3.fromRGB(150, 146, 168)
local PURPLE = Color3.fromRGB(168, 85, 247)
local GREEN = Color3.fromRGB(52, 211, 153)
local AMBER = Color3.fromRGB(245, 158, 11)

local THEMES = {
	{ name = "Purple", color = PURPLE },
	{ name = "Mint", color = GREEN },
	{ name = "Amber", color = AMBER },
	{ name = "Rose", color = Color3.fromRGB(244, 114, 182) },
	{ name = "Snow", color = TEXT },
}

-- Shared by every control: the accent, the controls to redraw, the readouts, and the open state.
local Ui = { accent = PURPLE, refreshers = {}, live = {}, gates = {}, orders = setmetatable({}, { __mode = "k" }), opened = true }

---Create an instance with properties, under a parent.
---@param class string
---@param properties table
---@param parent Instance?
---@return Instance
local function create(class, properties, parent)
	local instance = Instance.new(class)
	for key, value in pairs(properties) do
		instance[key] = value
	end

	instance.Parent = parent
	return instance
end

---Round the corners of a frame.
---@param instance GuiObject
---@param radius number
local function corner(instance, radius)
	create("UICorner", { CornerRadius = UDim.new(0, radius) }, instance)
end

---A thin outline.
---@param instance GuiObject
---@param color Color3
---@return UIStroke
local function outline(instance, color)
	return create("UIStroke", { Color = color, Thickness = 1, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, instance)
end

---Text with the menu's look.
---@param parent Instance
---@param properties table
---@return TextLabel
local function label(parent, properties)
	local defaults = {
		BackgroundTransparency = 1,
		TextColor3 = TEXT,
		Font = Enum.Font.GothamMedium,
		TextSize = 13,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
		TextStrokeColor3 = Color3.new(0, 0, 0),
		TextStrokeTransparency = 0.78,
	}

	for key, value in pairs(properties) do
		defaults[key] = value
	end

	return create("TextLabel", defaults, parent)
end

---Move a property to a value, smoothly.
---@param instance Instance
---@param properties table
---@param seconds number?
local function tween(instance, properties, seconds)
	tweenService:Create(instance, TweenInfo.new(seconds or 0.15, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), properties):Play()
end

---Next layout order inside a container.
---@param parent Instance
---@return number
local function nextOrder(parent)
	local order = (Ui.orders[parent] or 0) + 1
	Ui.orders[parent] = order
	return order
end

---Register a function that redraws a control, and draw it once.
---@param refresh function
local function bind(refresh)
	table.insert(Ui.refreshers, refresh)
	refresh()
end

---Redraw every control from the settings.
local function refreshAll()
	for _, refresh in ipairs(Ui.refreshers) do
		refresh()
	end
end

---Switch the accent color by theme name.
---@param name string
local function setAccent(name)
	local chosen = THEMES[1]
	for _, theme in ipairs(THEMES) do
		if theme.name == name then
			chosen = theme
			break
		end
	end

	Ui.accent = chosen.color
	Settings.accent = chosen.name
	refreshAll()
end

---Whether a control sits inside a group whose switch is off. Such a control ignores clicks.
---@param instance Instance
---@return boolean
local function locked(instance)
	local current = instance.Parent
	for _ = 1, 12 do
		if not current then
			return false
		end

		local check = Ui.gates[current]
		if check and not check() then
			return true
		end

		current = current.Parent
	end

	return false
end

---Flip a switch setting.
---@param key string
local function flip(key)
	Settings[key] = not Settings[key]
	refreshAll()
	saveConfig()
end

---A titled card inside a column: a small caption over a transparent panel that grows with its rows.
---@param page table
---@param column number
---@param title string
---@return Frame body
local function section(page, column, title)
	local parent = page.columns[column]
	local frame = create("Frame", {
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		LayoutOrder = nextOrder(parent),
	}, parent)
	create("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 6) }, frame)
	label(frame, { Size = UDim2.new(1, 0, 0, 16), Position = UDim2.fromOffset(4, 0), Text = title, TextColor3 = DIM, TextSize = 11, LayoutOrder = 1 })

	local body = create("Frame", {
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundColor3 = CARD,
		BackgroundTransparency = 0.45,
		BorderSizePixel = 0,
		LayoutOrder = 2,
	}, frame)
	corner(body, 8)
	outline(body, BORDER).Transparency = 0.55
	create("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder }, body)
	return body
end

---The rows that belong to a switch: dimmed and locked while the switch is off, so a module reads as one block.
---@param body Frame
---@param check function Whether the group is on.
---@return Frame
local function group(body, check)
	local inner = create("CanvasGroup", {
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		LayoutOrder = nextOrder(body),
	}, body)
	create("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder }, inner)
	create("Frame", {
		Size = UDim2.new(1, -24, 0, 1),
		Position = UDim2.fromOffset(12, 0),
		BackgroundColor3 = BORDER,
		BackgroundTransparency = 0.4,
		BorderSizePixel = 0,
		LayoutOrder = 0,
	}, inner)
	Ui.orders[inner] = 0
	Ui.gates[inner] = check

	bind(function()
		tween(inner, { GroupTransparency = check() and 0 or 0.6 })
	end)

	return inner
end

---A row with a title and a small line under it. The control goes on the right; reserve is the room it needs.
---@param body Frame
---@param title string
---@param subtitle string?
---@param reserve number?
---@return Frame
local function row(body, title, subtitle, reserve)
	local order = nextOrder(body)
	local frame = create("Frame", {
		Size = UDim2.new(1, 0, 0, subtitle and 46 or 38),
		BackgroundTransparency = 1,
		LayoutOrder = order,
	}, body)

	if order > 1 then
		create("Frame", {
			Position = UDim2.fromOffset(12, 0),
			Size = UDim2.new(1, -24, 0, 1),
			BackgroundColor3 = BORDER,
			BackgroundTransparency = 0.4,
			BorderSizePixel = 0,
		}, frame)
	end

	local room = 14 + (reserve or 66)
	label(frame, {
		Position = UDim2.fromOffset(14, subtitle and 6 or 0),
		Size = UDim2.new(1, -room, 0, subtitle and 18 or 38),
		Text = title,
	})

	if subtitle then
		label(frame, {
			Position = UDim2.fromOffset(14, 24),
			Size = UDim2.new(1, -room, 0, 14),
			Text = subtitle,
			TextColor3 = DIM,
			Font = Enum.Font.Gotham,
			TextSize = 11,
		})
	end

	return frame
end

---The switch graphics: a track with a knob, on the right of a row.
---@param frame Frame
---@return TextButton track
---@return Frame knob
local function switchOn(frame)
	local track = create("TextButton", {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -14, 0.5, 0),
		Size = UDim2.fromOffset(38, 20),
		BackgroundColor3 = TRACK,
		Text = "",
		AutoButtonColor = false,
	}, frame)
	corner(track, 10)
	local knob = create("Frame", {
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 3, 0.5, 0),
		Size = UDim2.fromOffset(14, 14),
		BackgroundColor3 = DIM,
		BorderSizePixel = 0,
	}, track)
	corner(knob, 7)
	return track, knob
end

---Draw a switch on or off.
---@param track TextButton
---@param knob Frame
---@param on boolean
local function paintSwitch(track, knob, on)
	tween(track, { BackgroundColor3 = on and Ui.accent or TRACK })
	tween(knob, { Position = on and UDim2.new(1, -17, 0.5, 0) or UDim2.new(0, 3, 0.5, 0), BackgroundColor3 = on and BACKGROUND or DIM })
end

---A switch bound to a setting.
---@param body Frame
---@param title string
---@param subtitle string?
---@param key string
local function toggle(body, title, subtitle, key)
	local frame = row(body, title, subtitle, 66)
	local track, knob = switchOn(frame)

	bind(function()
		paintSwitch(track, knob, Settings[key] == true)
	end)

	table.insert(connections, track.Activated:Connect(function()
		if not locked(track) then
			flip(key)
		end
	end))
end

---A bar that is set by pressing or dragging along it, with its value beside it.
---@param body Frame
---@param title string
---@param subtitle string?
---@param key string
---@param minimum number
---@param maximum number
---@param step number
---@param format function Turns the value into the text shown.
local function slider(body, title, subtitle, key, minimum, maximum, step, format)
	local frame = row(body, title, subtitle, 156)
	local control = create("Frame", {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -14, 0.5, 0),
		Size = UDim2.fromOffset(142, 26),
		BackgroundTransparency = 1,
	}, frame)
	local value = label(control, {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.fromScale(1, 0.5),
		Size = UDim2.fromOffset(52, 16),
		TextXAlignment = Enum.TextXAlignment.Right,
		TextSize = 12,
	})
	local hit = create("TextButton", {
		Size = UDim2.fromOffset(84, 26),
		BackgroundTransparency = 1,
		Text = "",
		AutoButtonColor = false,
	}, control)
	local bar = create("Frame", {
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 0, 0.5, 0),
		Size = UDim2.new(1, 0, 0, 4),
		BackgroundColor3 = TRACK,
		BorderSizePixel = 0,
	}, hit)
	corner(bar, 2)
	local fill = create("Frame", { Size = UDim2.fromScale(0, 1), BorderSizePixel = 0 }, bar)
	corner(fill, 2)
	local knob = create("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0, 0.5),
		Size = UDim2.fromOffset(12, 12),
		BackgroundColor3 = TEXT,
		BorderSizePixel = 0,
	}, bar)
	corner(knob, 6)

	bind(function()
		local alpha = (Settings[key] - minimum) / (maximum - minimum)
		fill.Size = UDim2.fromScale(alpha, 1)
		fill.BackgroundColor3 = Ui.accent
		knob.Position = UDim2.fromScale(alpha, 0.5)
		value.Text = format(Settings[key])
	end)

	local function set(position)
		local alpha = math.clamp((position.X - bar.AbsolutePosition.X) / math.max(bar.AbsoluteSize.X, 1), 0, 1)
		local number = minimum + alpha * (maximum - minimum)
		Settings[key] = math.clamp(math.floor(number / step + 0.5) * step, minimum, maximum)
		refreshAll()
	end

	table.insert(connections, hit.InputBegan:Connect(function(input)
		if (input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch) and not locked(hit) then
			Ui.drag = set
			set(input.Position)
		end
	end))
end

---A row with a button that steps through a list; the setting holds the position.
---@param body Frame
---@param title string
---@param subtitle string?
---@param key string
---@param names string[]
function Ui.cycle(body, title, subtitle, key, names)
	local frame = row(body, title, subtitle, 156)
	local button = create("TextButton", {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -14, 0.5, 0),
		Size = UDim2.fromOffset(130, 26),
		BackgroundColor3 = TRACK,
		Text = "",
		TextColor3 = TEXT,
		Font = Enum.Font.GothamBold,
		TextSize = 12,
		AutoButtonColor = true,
	}, frame)
	corner(button, 6)

	bind(function()
		button.Text = names[Settings[key]] or names[1]
	end)

	table.insert(connections, button.Activated:Connect(function()
		if locked(button) then
			return
		end

		Settings[key] = Settings[key] % #names + 1
		refreshAll()
		saveConfig()
	end))
end

---A row with a value on the right that follows a function; the function may also return a color.
---@param body Frame
---@param title string
---@param subtitle string?
---@param read function
local function readout(body, title, subtitle, read)
	local frame = row(body, title, subtitle, 96)
	local value = label(frame, {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -14, 0.5, 0),
		Size = UDim2.fromOffset(80, 20),
		TextXAlignment = Enum.TextXAlignment.Right,
		Font = Enum.Font.GothamBold,
	})
	table.insert(Ui.live, function()
		local text, color = read()
		value.Text = text
		value.TextColor3 = color or TEXT
	end)
end

---A row of color dots that pick the accent.
---@param body Frame
local function swatches(body)
	local frame = row(body, "Accent", "Color of switches and bars", 150)
	local holder = create("Frame", {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -14, 0.5, 0),
		Size = UDim2.fromOffset(130, 22),
		BackgroundTransparency = 1,
	}, frame)
	create("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		HorizontalAlignment = Enum.HorizontalAlignment.Right,
		VerticalAlignment = Enum.VerticalAlignment.Center,
		Padding = UDim.new(0, 6),
	}, holder)

	for _, theme in ipairs(THEMES) do
		local dot = create("TextButton", { Size = UDim2.fromOffset(18, 18), BackgroundColor3 = theme.color, Text = "", AutoButtonColor = false }, holder)
		corner(dot, 9)
		local ring = outline(dot, TEXT)
		bind(function()
			ring.Transparency = Settings.accent == theme.name and 0 or 1
		end)

		table.insert(connections, dot.Activated:Connect(function()
			setAccent(theme.name)
			saveConfig()
		end))
	end
end

---Open or close the window. The small button shows while it is closed.
---@param open boolean
function Ui.setOpen(open)
	Ui.opened = open
	if Stage1Low.window then
		Stage1Low.window.Visible = open
	end

	if Ui.launcher then
		Ui.launcher.Visible = not open
	end
end

---The window: a top bar, the tabs on the left and a page for each.
---@return ScreenGui
local function buildMenu()
	setAccent(Settings.accent)

	local viewport = workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize or Vector2.new(1280, 720)
	local width = math.clamp(viewport.X - 30, 400, 600)
	local height = math.clamp(viewport.Y - 60, 270, 380)
	-- A narrow window stacks the two columns into one.
	local narrow = width < 520
	local sideWidth = narrow and 100 or 116
	local contentX = sideWidth + 22

	local screen = create("ScreenGui", {
		Name = "Stage1Low",
		ResetOnSpawn = false,
		IgnoreGuiInset = true,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	}, localPlayer:WaitForChild("PlayerGui"))

	local window = create("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(width, height),
		BackgroundColor3 = BACKGROUND,
		BackgroundTransparency = 0.12,
		BorderSizePixel = 0,
	}, screen)
	corner(window, 8)
	local ring = outline(window, BORDER)
	ring.Thickness = 1.5
	bind(function()
		ring.Color = Ui.accent
	end)

	-- Top bar: the name with its accent underline, a close button, and the drag handle.
	local drag = create("TextButton", {
		Size = UDim2.new(1, 0, 0, 52),
		BackgroundTransparency = 1,
		Text = "",
		AutoButtonColor = false,
	}, window)
	label(drag, {
		Position = UDim2.fromOffset(22, 12),
		Size = UDim2.fromOffset(160, 22),
		Text = "stage1low",
		Font = Enum.Font.GothamBold,
		TextSize = 17,
	})
	local underline = create("Frame", { Position = UDim2.fromOffset(22, 35), Size = UDim2.fromOffset(16, 2), BorderSizePixel = 0 }, drag)
	corner(underline, 1)
	bind(function()
		underline.BackgroundColor3 = Ui.accent
	end)

	local close = create("TextButton", {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -14, 0, 14),
		Size = UDim2.fromOffset(24, 24),
		BackgroundTransparency = 1,
		Text = "x",
		TextColor3 = DIM,
		Font = Enum.Font.GothamMedium,
		TextSize = 15,
		AutoButtonColor = false,
	}, window)
	table.insert(connections, close.Activated:Connect(function()
		Ui.setOpen(false)
	end))

	create("Frame", {
		Position = UDim2.fromOffset(0, 52),
		Size = UDim2.new(1, 0, 0, 1),
		BackgroundColor3 = BORDER,
		BackgroundTransparency = 0.5,
		BorderSizePixel = 0,
	}, window)

	local dragging, dragStart, startPosition = false, nil, nil
	table.insert(connections, drag.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging, dragStart, startPosition = true, input.Position, window.Position
			Ui.drag = function(position)
				local delta = position - dragStart
				window.Position = UDim2.new(startPosition.X.Scale, startPosition.X.Offset + delta.X, startPosition.Y.Scale, startPosition.Y.Offset + delta.Y)
			end
		end
	end))

	-- Tabs on the left.
	local sidebar = create("Frame", {
		Position = UDim2.fromOffset(10, 64),
		Size = UDim2.new(0, sideWidth, 1, -76),
		BackgroundTransparency = 1,
	}, window)
	create("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 4) }, sidebar)

	local tabs, pages = {}, {}

	---Show one page and light its tab.
	---@param name string
	local function showPage(name)
		for key, page in pairs(pages) do
			page.frame.Visible = key == name
		end

		for key, tab in pairs(tabs) do
			tab.selected = key == name
			tween(tab.button, { BackgroundTransparency = tab.selected and 0.3 or 1 }, 0.1)
			tab.text.TextColor3 = tab.selected and TEXT or DIM
			tab.bar.Size = UDim2.fromOffset(3, tab.selected and 16 or 0)
		end
	end

	---Add a tab and its page of two columns.
	---@param name string
	---@return table
	local function addPage(name)
		local tabButton = create("TextButton", {
			Size = UDim2.new(1, 0, 0, 32),
			BackgroundColor3 = SELECTED,
			BackgroundTransparency = 1,
			Text = "",
			AutoButtonColor = false,
			LayoutOrder = nextOrder(sidebar),
		}, sidebar)
		corner(tabButton, 7)
		local bar = create("Frame", {
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.new(0, 0, 0.5, 0),
			Size = UDim2.fromOffset(3, 0),
			BorderSizePixel = 0,
		}, tabButton)
		corner(bar, 2)
		local text = label(tabButton, { Position = UDim2.fromOffset(14, 0), Size = UDim2.new(1, -18, 1, 0), Text = name, TextColor3 = DIM })
		tabs[name] = { button = tabButton, bar = bar, text = text }
		bind(function()
			bar.BackgroundColor3 = Ui.accent
		end)

		table.insert(connections, tabButton.Activated:Connect(function()
			showPage(name)
		end))

		local frame = create("ScrollingFrame", {
			Position = UDim2.fromOffset(contentX, 64),
			Size = UDim2.new(1, -(contentX + 12), 1, -76),
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			ScrollBarThickness = 3,
			ScrollBarImageColor3 = DIM,
			AutomaticCanvasSize = Enum.AutomaticSize.Y,
			CanvasSize = UDim2.new(),
			ScrollingDirection = Enum.ScrollingDirection.Y,
			Visible = false,
		}, window)
		create("UIPadding", { PaddingRight = UDim.new(0, 8), PaddingBottom = UDim.new(0, 4) }, frame)

		local grid = create("Frame", { Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1 }, frame)
		create("UIListLayout", {
			FillDirection = narrow and Enum.FillDirection.Vertical or Enum.FillDirection.Horizontal,
			SortOrder = Enum.SortOrder.LayoutOrder,
			Padding = UDim.new(0, 12),
		}, grid)

		local columns = {}
		for index = 1, 2 do
			columns[index] = create("Frame", {
				Size = narrow and UDim2.new(1, 0, 0, 0) or UDim2.new(0.5, -6, 0, 0),
				AutomaticSize = Enum.AutomaticSize.Y,
				BackgroundTransparency = 1,
				LayoutOrder = index,
			}, grid)
			create("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 12) }, columns[index])
		end

		local page = { frame = frame, columns = columns }
		pages[name] = page
		return page
	end

	local function studs(value)
		return value .. " studs"
	end

	local function milliseconds(value)
		return value == 0 and "Instant" or value .. " ms"
	end

	local function degrees(value)
		return value .. "°"
	end

	local function percent(value)
		return value .. "%"
	end

	-- Combat: each module is one card. Its switch comes first, and everything that belongs to it sits below, dimmed
	-- and locked while the switch is off.
	local combat = addPage("Combat")

	local autoBody = section(combat, 1, "Auto Block")
	toggle(autoBody, "Auto Block", "Block an enemy's M1 the moment it starts", "autoBlock")
	local autoGroup = group(autoBody, function()
		return Settings.autoBlock
	end)
	slider(autoGroup, "Block range", "Any M1 inside it is blocked", "blockRange", 5, 20, 1, studs)
	slider(autoGroup, "Chase range", "M1s from enemies coming at you", "chaseRange", 9, 30, 1, studs)
	slider(autoGroup, "Hold", "How long block stays up for an M1", "blockHold", 100, 500, 10, milliseconds)
	toggle(autoGroup, "Barrage block", "Hold block through a barrage", "barrageBlock")
	toggle(autoGroup, "Dash predict", "Block dashes coming at you", "dashPredict")
	toggle(autoGroup, "Interrupt M1", "M1 an enemy's interruptible move", "interruptM1")
	toggle(autoGroup, "M1 after block", "Answer a block once the swing ends", "autoM1")
	toggle(autoGroup, "Face attacker", "Turn toward the enemy while blocking", "faceAttacker")

	local sideBody = section(combat, 2, "Side Dash M1")
	toggle(sideBody, "Side Dash M1", "M1 the moment an enemy side dashes", "sideM1")
	local sideGroup = group(sideBody, function()
		return Settings.sideM1
	end)
	toggle(sideGroup, "Close mode", "Answer dashes near you", "closeMode")
	slider(sideGroup, "Close range", nil, "closeRange", 3, 40, 1, studs)
	slider(sideGroup, "Close delay", nil, "closeDelay", 0, 300, 5, milliseconds)
	toggle(sideGroup, "Far mode", "Answer dashes further out, when facing you", "farMode")
	slider(sideGroup, "Far range", nil, "farRange", 10, 60, 1, studs)
	slider(sideGroup, "Far delay", nil, "farDelay", 0, 300, 5, milliseconds)

	local shoveBody = section(combat, 1, "Shove M1")
	toggle(shoveBody, "Shove M1", "M1 right after an enemy shoves you", "shoveM1")
	local shoveGroup = group(shoveBody, function()
		return Settings.shoveM1
	end)
	slider(shoveGroup, "Delay", nil, "shoveDelay", 50, 400, 5, milliseconds)

	local frontBody = section(combat, 1, "Front Dash Block")
	toggle(frontBody, "Front Dash Block", "Block a front dash that is coming at you", "frontDashBlock")
	local frontGroup = group(frontBody, function()
		return Settings.frontDashBlock
	end)
	slider(frontGroup, "Range", "How close the dash must be to be blocked", "frontDashRange", 3, 30, 1, studs)
	slider(frontGroup, "Max hold", "Inf holds until the dash ends", "frontDashHold", 500, 3000, 100, function(value)
		return value >= 3000 and "Inf" or milliseconds(value)
	end)
	toggle(frontGroup, "M1 on end", "M1 just before the dash ends, which lets go of block", "frontDashM1")

	local reachBody = section(combat, 2, "M1 Reach")
	toggle(reachBody, "M1 Reach", "M1-triggered hitbox-orientation assistance", "m1Reach")
	local reachGroup = group(reachBody, function()
		return Settings.m1Reach
	end)
	slider(reachGroup, "Flick Distance", "How far the opponent's hitbox can be", "flickDistance", 0, 30, 1, studs)

	local consecBody = section(combat, 2, "Consecutive Block")
	toggle(consecBody, "Consecutive Block", "Block a set of punches until its last one", "consecBlock")
	local consecGroup = group(consecBody, function()
		return Settings.consecBlock
	end)
	slider(consecGroup, "Chance", "How often a set is blocked", "consecChance", 0, 100, 5, percent)

	-- Movement: help for moving.
	local movement = addPage("Movement")

	local endlagBody = section(movement, 1, "Force Endlag")
	toggle(endlagBody, "Force Endlag", "Cancel dash endlag on your next input while Q is held", "forceEndlag")

	-- Macros: moves the script performs for you.
	local macros = addPage("Macros")

	local loopBody = section(macros, 1, "Loop Dash")
	toggle(loopBody, "Loop Dash", "After your uppercut, jump, dash and turn to the launched enemy", "loopDash")
	local loopGroup = group(loopBody, function()
		return Settings.loopDash
	end)
	toggle(loopGroup, "Uppercut trigger", "Run the tech after your uppercut", "loopUppercut")
	Ui.cycle(loopGroup, "Uppercut tech", "What the uppercut trigger runs", "uppercutTech", LoopDash.UPPERCUT_TECHS)
	toggle(loopGroup, "Lethal trigger", "Run the tech after Lethal Whirlwind Stream, once its ForceField ends", "loopLethal")
	Ui.cycle(loopGroup, "Lethal tech", "What the Lethal trigger runs", "lethalTech", LoopDash.LETHAL_TECHS)
	slider(loopGroup, "Lethal pre-delay", "Extra wait after the ForceField ends", "loopLethalDelay", 0, 200, 10, milliseconds)
	slider(loopGroup, "Precision", "How much of each turn toward the enemy is taken", "loopPrecision", 1, 100, 1, percent)
	slider(loopGroup, "First flick angle", "Turn before the dash", "loopFlick", 0, 360, 1, degrees)
	slider(loopGroup, "Second flick delay", "Extra wait before the turn tracking", "loopDelay", 0, 100, 10, milliseconds)
	toggle(loopGroup, "Jump", "Jump just before the dash", "loopJump")

	local techBody = section(macros, 2, "Tech settings")
	local techGroup = group(techBody, function()
		return Settings.loopDash
	end)
	slider(techGroup, "Lock On precision", "How tightly Lock On Dash turns to the enemy", "lockOnPrecision", 1, 100, 1, function(value)
		return tostring(value)
	end)
	toggle(techGroup, "Supa heartbeat", "Follow on Heartbeat instead of RenderStepped", "supaHeartbeat")
	slider(techGroup, "Supa hit delay", "How long Supa follows the enemy", "supaDelay", 1, 30, 1, function(value)
		return string.format("%.2f s", value / 100)
	end)

	-- Whitelist: players the features ignore.
	local whitelist = addPage("Whitelist")

	local friendBody = section(whitelist, 1, "Friends")
	toggle(friendBody, "Friend check", "Ignore everyone on your friends list", "whitelistFriends")

	local listBody = section(whitelist, 2, "Players in server")
	local emptyNote = label(listBody, {
		Size = UDim2.new(1, 0, 0, 38),
		Text = "No other players",
		TextColor3 = DIM,
		TextXAlignment = Enum.TextXAlignment.Center,
		LayoutOrder = 0,
	})

	local playerRows = {}
	local shownSignature = nil

	---Draw every switch from the whitelist: on when the player is ignored.
	local function paintRows()
		for _, entry in ipairs(playerRows) do
			paintSwitch(entry.track, entry.knob, Whitelist.has(entry.player))
		end
	end

	---One row per other player: the display name, the username under it, and a switch beside it.
	local function rebuildPlayers()
		for _, child in ipairs(listBody:GetChildren()) do
			if child:IsA("Frame") then
				child:Destroy()
			end
		end

		table.clear(playerRows)
		Ui.orders[listBody] = 0

		local players = {}
		for _, player in ipairs(playersService:GetPlayers()) do
			if player ~= localPlayer then
				table.insert(players, player)
			end
		end

		table.sort(players, function(a, b)
			return string.lower(a.DisplayName) < string.lower(b.DisplayName)
		end)

		emptyNote.Visible = #players == 0
		for _, player in ipairs(players) do
			local friend = Whitelist.friends[player.UserId] == true
			local frame = row(listBody, player.DisplayName, "@" .. player.Name .. (friend and "  -  friend" or ""), 66)
			local track, knob = switchOn(frame)

			table.insert(connections, track.Activated:Connect(function()
				Whitelist.set(player, not Whitelist.manual(player))
				Whitelist.apply()
				saveConfig()
			end))

			table.insert(playerRows, { player = player, track = track, knob = knob })
		end

		paintRows()
	end

	---Rebuild the list when someone joins, leaves or turns out to be a friend; otherwise only repaint the switches.
	function Whitelist.redraw()
		local parts = {}
		for _, player in ipairs(playersService:GetPlayers()) do
			if player ~= localPlayer then
				table.insert(parts, player.UserId .. (Whitelist.friends[player.UserId] and "f" or ""))
			end
		end

		table.sort(parts)
		local signature = table.concat(parts, ",")
		if signature ~= shownSignature then
			shownSignature = signature
			rebuildPlayers()
		else
			paintRows()
		end
	end

	-- The friend check is a plain switch; what it changes is applied here, once, when it flips.
	local appliedFriends = nil
	bind(function()
		paintRows()
		if appliedFriends ~= Settings.whitelistFriends then
			appliedFriends = Settings.whitelistFriends
			Whitelist.apply()
		end
	end)

	-- Settings.
	local settings = addPage("Settings")

	local interface = section(settings, 1, "Interface")
	swatches(interface)
	local menuRow = row(interface, "Menu key", "Press it to show or hide the window", 110)
	local menuLabel = label(menuRow, {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -14, 0.5, 0),
		Size = UDim2.fromOffset(96, 20),
		TextXAlignment = Enum.TextXAlignment.Right,
		Font = Enum.Font.GothamBold,
	})
	bind(function()
		menuLabel.Text = Settings.menuKey
	end)

	local coverage = section(settings, 1, "Move coverage")
	toggle(coverage, "Learn from hits", "Adds an unknown move once it keeps hitting you", "learnMoves")
	local reportRow = row(coverage, "Move report", "Copies the moves still unsupported", 96)
	local reportButton = create("TextButton", {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -14, 0.5, 0),
		Size = UDim2.fromOffset(80, 26),
		BackgroundColor3 = TRACK,
		Text = "Copy",
		TextColor3 = TEXT,
		Font = Enum.Font.GothamBold,
		TextSize = 12,
		AutoButtonColor = true,
	}, reportRow)
	create("UICorner", { CornerRadius = UDim.new(0, 6) }, reportButton)
	table.insert(connections, reportButton.Activated:Connect(Coverage.copy))

	-- The small button that brings the window back.
	local launcher = create("TextButton", {
		Position = UDim2.fromOffset(12, 64),
		Size = UDim2.fromOffset(38, 38),
		BackgroundColor3 = BACKGROUND,
		BackgroundTransparency = 0.15,
		Text = "S",
		TextColor3 = TEXT,
		Font = Enum.Font.GothamBold,
		TextSize = 16,
		AutoButtonColor = false,
		Visible = false,
	}, screen)
	corner(launcher, 19)
	local launcherRing = outline(launcher, BORDER)
	launcherRing.Thickness = 1.5
	bind(function()
		launcherRing.Color = Ui.accent
	end)
	Ui.launcher = launcher
	table.insert(connections, launcher.Activated:Connect(function()
		Ui.setOpen(true)
	end))

	-- One set of input listeners serves the window drag and every slider.
	table.insert(connections, userInputService.InputChanged:Connect(function(input)
		if Ui.drag and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
			Ui.drag(input.Position)
		end
	end))
	table.insert(connections, userInputService.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = false
			if Ui.drag then
				Ui.drag = nil
				saveConfig()
			end
		end
	end))
	table.insert(connections, userInputService.InputBegan:Connect(function(input, processed)
		if processed or userInputService:GetFocusedTextBox() then
			return
		end

		if input.KeyCode == Enum.KeyCode[Settings.menuKey] then
			Ui.setOpen(not Ui.opened)
		end
	end))

	Stage1Low.window = window
	showPage("Combat")
	return screen
end

-- Lifecycle.

---Redraw the readouts. Only called while the window is showing.
function Stage1Low.refresh()
	for _, update in ipairs(Ui.live) do
		update()
	end
end

---Stop everything, let go of block and remove the menu.
function Stage1Low.detach()
	for _, connection in ipairs(connections) do
		connection:Disconnect()
	end

	table.clear(connections)
	AutoBlock.reset()
	Block.reset()
	Enemies.unbind()
	table.clear(pending)
	table.clear(Consec.list)
	table.clear(Stage1Low.Front.list)
	Stage1Low.Reach.shutdown()
	table.clear(Shove.list)
	Endlag.reset()
	LoopDash.reset()

	if Stage1Low.screen then
		Stage1Low.screen:Destroy()
		Stage1Low.screen = nil
	end

	saveConfig()
	shared.Stage1Low = nil
end

---Once a heartbeat: find the fighters' folder, run the frame if the early pass did not, and redraw the readouts.
local function onHeartbeat()
	local now = os.clock()

	if not Enemies.live then
		if now - Enemies.bindAt >= 0.5 then
			Enemies.bindAt = now
			Enemies.bind()
		end
	elseif not Enemies.live.Parent then
		Enemies.unbind()
	end

	-- The early pass already ran this frame, unless it is not running at all.
	if now - (Stage1Low.earlyAt or 0) > 0.05 then
		Stage1Low.runFrame(now)
	end

	if Stage1Low.window and Stage1Low.window.Visible and now - (Stage1Low.refreshedAt or 0) >= 0.25 then
		Stage1Low.refreshedAt = now
		Stage1Low.refresh()
	end
end

---Start the script.
local function initialize()
	loadConfig()
	Coverage.restore()
	Stage1Low.screen = buildMenu()
	Whitelist.start()
	Endlag.start()
	LoopDash.start()
	Stage1Low.Reach.bind()
	table.insert(connections, runService.Heartbeat:Connect(onHeartbeat))

	-- Reading the enemies at the start of the frame answers a dash up to a frame sooner.
	table.insert(connections, runService.PreSimulation:Connect(function()
		local now = os.clock()
		Stage1Low.earlyAt = now
		Stage1Low.runFrame(now)
	end))
	Enemies.bind()
end

---@param err string
local function onInitializeError(err)
	warn("Failed to initialize.")
	warn(err)
	warn(debug.traceback())
	Stage1Low.detach()
end

shared.Stage1Low = Stage1Low
xpcall(initialize, onInitializeError)
