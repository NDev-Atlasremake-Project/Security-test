-- Aurelia Flag Detector v2.0 (Hardcore Server-Grade + Behavioral Forensics)
-- Chạy script NÀY TRƯỚC khi chạy Aurelia (hoặc bất kỳ script nào) để kiểm tra gắt nhất
-- từ lúc inject đến khi treo máy dài hạn.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local CoreGui = game:GetService("CoreGui")
local UserInputService = game:GetService("UserInputService")
local GuiService = game:GetService("GuiService")
local localPlayer = Players.LocalPlayer

local guiParent = (gethui and gethui()) or CoreGui
local old = guiParent:FindFirstChild("AureliaFlagDetector")
if old then old:Destroy() end

local startClock = os.clock()
local logs = {}
local counts = { CRITICAL = 0, WARN = 0, INFO = 0 }
local trustScore = 100
local connections = {}

-- Telemetry metrics for summary report
local metrics = {
	maxWalkSpeed = 0,
	maxRealSpeed3s = 0,
	resets = 0,
	cannonFlights = 0,
	gliderEvents = 0,
	wallClips = 0,
	cframeDesyncs = 0,
	illegalMovers = 0,
	remoteInteracts = 0,
	botCadenceWarns = 0,
	snapTurns = 0,
}

local initialGlobals = {}
for k in pairs(_G) do initialGlobals[k] = true end

-- Build compact Obsidian & Champagne Gold HUD
local sg = Instance.new("ScreenGui")
sg.Name = "AureliaFlagDetector"
sg.ResetOnSpawn = false
sg.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
sg.Parent = guiParent

local frame = Instance.new("Frame")
frame.Size = UDim2.fromOffset(386, 300)
frame.Position = UDim2.new(1, -402, 0, 56)
frame.BackgroundColor3 = Color3.fromRGB(10, 10, 12)
frame.BackgroundTransparency = 0.04
frame.BorderSizePixel = 0
frame.Active = true
frame.Draggable = true
frame.Parent = sg
Instance.new("UICorner", frame).CornerRadius = UDim.new(0, 12)
local stroke = Instance.new("UIStroke", frame)
stroke.Color = Color3.fromRGB(214, 178, 110)
stroke.Thickness = 1.1
stroke.Transparency = 0.58

local header = Instance.new("TextLabel")
header.BackgroundTransparency = 1
header.Position = UDim2.new(0, 12, 0, 6)
header.Size = UDim2.new(1, -140, 0, 22)
header.Font = Enum.Font.GothamSemibold
header.TextSize = 12
header.TextColor3 = Color3.fromRGB(232, 207, 160)
header.TextXAlignment = Enum.TextXAlignment.Left
header.Text = "AURELIA  •  FLAG DETECTOR v2.0"
header.Parent = frame

local statusLbl = Instance.new("TextLabel")
statusLbl.BackgroundTransparency = 1
statusLbl.Position = UDim2.new(0, 12, 0, 28)
statusLbl.Size = UDim2.new(1, -24, 0, 18)
statusLbl.Font = Enum.Font.Code
statusLbl.TextSize = 11
statusLbl.TextColor3 = Color3.fromRGB(52, 211, 153)
statusLbl.TextXAlignment = Enum.TextXAlignment.Left
statusLbl.Text = "TRUST 100/100 (S) | CRIT: 0 WARN: 0"
statusLbl.Parent = frame

local copyBtn = Instance.new("TextButton")
copyBtn.Size = UDim2.fromOffset(58, 20)
copyBtn.Position = UDim2.new(1, -118, 0, 8)
copyBtn.BackgroundColor3 = Color3.fromRGB(204, 166, 98)
copyBtn.TextColor3 = Color3.fromRGB(11, 11, 13)
copyBtn.Font = Enum.Font.GothamSemibold
copyBtn.TextSize = 10
copyBtn.Text = "Copy"
copyBtn.BorderSizePixel = 0
copyBtn.Parent = frame
Instance.new("UICorner", copyBtn).CornerRadius = UDim.new(1, 0)

local closeBtn = Instance.new("TextButton")
closeBtn.Size = UDim2.fromOffset(48, 20)
closeBtn.Position = UDim2.new(1, -54, 0, 8)
closeBtn.BackgroundColor3 = Color3.fromRGB(28, 28, 35)
closeBtn.TextColor3 = Color3.fromRGB(200, 195, 186)
closeBtn.Font = Enum.Font.GothamMedium
closeBtn.TextSize = 10
closeBtn.Text = "Stop"
closeBtn.BorderSizePixel = 0
closeBtn.Parent = frame
Instance.new("UICorner", closeBtn).CornerRadius = UDim.new(1, 0)

local logScroll = Instance.new("ScrollingFrame")
logScroll.Position = UDim2.new(0, 10, 0, 52)
logScroll.Size = UDim2.new(1, -20, 1, -60)
logScroll.BackgroundColor3 = Color3.fromRGB(15, 15, 19)
logScroll.BorderSizePixel = 0
logScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
logScroll.CanvasSize = UDim2.new()
logScroll.ScrollBarThickness = 4
logScroll.ScrollBarImageColor3 = Color3.fromRGB(214, 178, 110)
logScroll.Parent = frame
Instance.new("UICorner", logScroll).CornerRadius = UDim.new(0, 8)

local listLayout = Instance.new("UIListLayout", logScroll)
listLayout.SortOrder = Enum.SortOrder.LayoutOrder
listLayout.Padding = UDim.new(0, 3)
local pad = Instance.new("UIPadding", logScroll)
pad.PaddingLeft = UDim.new(0, 6)
pad.PaddingRight = UDim.new(0, 6)
pad.PaddingTop = UDim.new(0, 6)
pad.PaddingBottom = UDim.new(0, 6)

local function getGrade(score)
	if score >= 95 then return "S (CLEAN)" end
	if score >= 80 then return "A (SAFE)" end
	if score >= 60 then return "B (SUSPICIOUS)" end
	if score >= 35 then return "C (HIGH RISK)" end
	return "F (FLAGGED)"
end

local function updateStatus()
	statusLbl.Text = string.format("TRUST %d/100 %s | CRIT:%d WARN:%d", trustScore, getGrade(trustScore), counts.CRITICAL, counts.WARN)
	if trustScore < 60 or counts.CRITICAL > 0 then
		statusLbl.TextColor3 = Color3.fromRGB(248, 113, 113)
	elseif trustScore < 95 or counts.WARN > 0 then
		statusLbl.TextColor3 = Color3.fromRGB(251, 191, 36)
	else
		statusLbl.TextColor3 = Color3.fromRGB(52, 211, 153)
	end
end

local lastFlagTime = {}
local function record(level, code, msg, cooldown, penalty)
	local now = os.clock()
	local key = code .. ":" .. msg
	if cooldown and lastFlagTime[key] and (now - lastFlagTime[key]) < cooldown then
		return
	end
	lastFlagTime[key] = now
	counts[level] = (counts[level] or 0) + 1
	if penalty then
		trustScore = math.max(0, trustScore - penalty)
	elseif level == "CRITICAL" then
		trustScore = math.max(0, trustScore - 20)
	elseif level == "WARN" then
		trustScore = math.max(0, trustScore - 4)
	end

	local stamp = string.format("+%.1fs", now - startClock)
	local line = string.format("[%s] [%s] [%s] %s", stamp, level, code, msg)
	table.insert(logs, line)

	if #logs <= 180 then
		local lbl = Instance.new("TextLabel")
		lbl.BackgroundTransparency = 1
		lbl.Size = UDim2.new(1, 0, 0, 0)
		lbl.AutomaticSize = Enum.AutomaticSize.Y
		lbl.Font = Enum.Font.Code
		lbl.TextSize = 10.5
		lbl.TextWrapped = true
		lbl.TextXAlignment = Enum.TextXAlignment.Left
		lbl.Text = line
		lbl.TextColor3 = level == "CRITICAL" and Color3.fromRGB(248, 113, 113)
			or (level == "WARN" and Color3.fromRGB(251, 191, 36) or Color3.fromRGB(184, 190, 200))
		lbl.Parent = logScroll
		task.defer(function()
			logScroll.CanvasPosition = Vector2.new(0, logScroll.AbsoluteCanvasSize.Y)
		end)
	end
	updateStatus()
end

copyBtn.MouseButton1Click:Connect(function()
	local elapsed = os.clock() - startClock
	local summary = table.concat({
		"=== AURELIA FLAG DETECTOR v2.0 FORENSIC REPORT ===",
		string.format("Duration: %.1fs | %s", elapsed, statusLbl.Text),
		string.format("Metrics: MaxWS=%.1f | Max3sSpeed=%.1f | Movers=%d | WallClips=%d | CFrameDesync=%d | RemoteInteract=%d | Resets=%d | BotCadence=%d | SnapTurns=%d",
			metrics.maxWalkSpeed, metrics.maxRealSpeed3s, metrics.illegalMovers, metrics.wallClips, metrics.cframeDesyncs, metrics.remoteInteracts, metrics.resets, metrics.botCadenceWarns, metrics.snapTurns),
		string.format("BSS Game Events (Whitelisted): CannonFlights=%d | GliderSteering=%d", metrics.cannonFlights, metrics.gliderEvents),
		"--- EVENT LOG ---",
		table.concat(logs, "\n"),
	}, "\n")
	if setclipboard then
		setclipboard(summary)
		copyBtn.Text = "Copied!"
		task.delay(1.2, function()
			if copyBtn and copyBtn.Parent then copyBtn.Text = "Copy" end
		end)
	end
end)

closeBtn.MouseButton1Click:Connect(function()
	for _, c in ipairs(connections) do
		pcall(function() c:Disconnect() end)
	end
	sg:Destroy()
end)

record("INFO", "INIT", "Hardcore v2.0 active. Inject target script now.", nil, 0)

-- State tracking
local lastPos = nil
local lastLook = nil
local lastRespawn = 0
local airStart = nil
local defaultHipHeight = nil
local deathTimes = {}
local posWindow = {} -- { {t, pos} } for 3s average real speed

local illegalMovers = {
	BodyVelocity = true, BodyGyro = true, BodyPosition = true,
	AlignPosition = true, AlignOrientation = true, LinearVelocity = true,
	VectorForce = true, AngularVelocity = true, Torque = true,
}

local illegalStates = {
	[Enum.HumanoidStateType.PlatformStanding] = "PlatformStanding",
	[Enum.HumanoidStateType.StrafingNoPhysics] = "StrafingNoPhysics",
	[Enum.HumanoidStateType.Physics] = "Physics",
}

local function hookCharacter(char)
	if not char then return end
	lastRespawn = os.clock()
	lastPos = nil
	lastLook = nil
	airStart = nil
	table.clear(posWindow)

	local hum = char:WaitForChild("Humanoid", 5)
	if hum then
		defaultHipHeight = hum.HipHeight
		table.insert(connections, hum.Died:Connect(function()
			local now = os.clock()
			metrics.resets += 1
			table.insert(deathTimes, now)
			while #deathTimes > 0 and now - deathTimes[1] > 60 do
				table.remove(deathTimes, 1)
			end
			if #deathTimes >= 3 then
				record("WARN", "F6-RESET", string.format("%d resets in 60s", #deathTimes), 10)
			else
				record("INFO", "F6-RESET", "Character reset/died", nil, 0)
			end
		end))

		-- F11: Illegal HumanoidStateType monitor
		table.insert(connections, hum.StateChanged:Connect(function(_, newState)
			local badName = illegalStates[newState]
			if badName then
				record("CRITICAL", "F11-HUMSTATE", "Illegal Humanoid state forced: " .. badName, 4)
			end
		end))
	end

	-- F2: Physics movers monitor (whitelisting BSS Glider SteeringVelocity)
	table.insert(connections, char.DescendantAdded:Connect(function(inst)
		if illegalMovers[inst.ClassName] then
			if inst.ClassName == "BodyVelocity" and inst.Name == "SteeringVelocity" then
				metrics.gliderEvents += 1
				return
			end
			metrics.illegalMovers += 1
			record("CRITICAL", "F2-PHYSICS", "Injected mover: " .. inst.ClassName .. " (" .. inst.Name .. ")", 2)
		end
	end))

	-- F10: Character Torso/HRP Noclip monitor
	for _, partName in ipairs({ "Torso", "UpperTorso", "LowerTorso" }) do
		local p = char:FindFirstChild(partName)
		if p and p:IsA("BasePart") then
			table.insert(connections, p:GetPropertyChangedSignal("CanCollide"):Connect(function()
				if not p.CanCollide and hum and hum.Health > 0 and (os.clock() - lastRespawn) > 2 then
					record("WARN", "F10-CHARNOCLIP", "Character part CanCollide=false: " .. partName, 5)
				end
			end))
		end
	end
end

if localPlayer.Character then hookCharacter(localPlayer.Character) end
table.insert(connections, localPlayer.CharacterAdded:Connect(hookCharacter))

-- F3: Invisible floating platform detector
table.insert(connections, workspace.DescendantAdded:Connect(function(inst)
	if inst:IsA("BasePart") then
		task.defer(function()
			if inst.Parent and inst.Anchored and inst.CanCollide and inst.Transparency >= 0.9 then
				if inst.Size.X >= 4 and inst.Size.Z >= 4 then
					record("CRITICAL", "F3-SKYPLAT", string.format("Invisible floor added: %s (%.0fx%.0fx%.0f)", inst.Name, inst.Size.X, inst.Size.Y, inst.Size.Z), 5)
				end
			end
		end)
	end
end))

-- F4: Gate CanCollide / CanTouch tamper detector
local gates = workspace:FindFirstChild("Gates")
if gates then
	for _, d in ipairs(gates:GetDescendants()) do
		if d:IsA("BasePart") then
			table.insert(connections, d:GetPropertyChangedSignal("CanCollide"):Connect(function()
				if not d.CanCollide then
					record("CRITICAL", "F4-GATE", "Gate CanCollide=false: " .. d.Name, 5)
				end
			end))
			table.insert(connections, d:GetPropertyChangedSignal("CanTouch"):Connect(function()
				if not d.CanTouch then
					record("CRITICAL", "F4-GATE", "Gate CanTouch=false: " .. d.Name, 5)
				end
			end))
		end
	end
end

-- F5: Workspace folder destruction
local watchedFolders = { Decorations = true, Particles = true, Map = true, Gates = true, FlowerZones = true }
table.insert(connections, workspace.ChildRemoved:Connect(function(child)
	if watchedFolders[child.Name] then
		record("CRITICAL", "F5-DESTROY", "Workspace folder destroyed: " .. child.Name, 5)
	end
end))

-- F7: Injection footprint
local function watchGuiRoot(root, label)
	if not root then return end
	table.insert(connections, root.ChildAdded:Connect(function(child)
		if child.Name ~= "AureliaFlagDetector" then
			record("INFO", "F7-INJECT", string.format("GUI added to %s: %s", label, child.Name), nil, 0)
		end
	end))
end
pcall(function() watchGuiRoot(CoreGui, "CoreGui") end)
pcall(function() if gethui then watchGuiRoot(gethui(), "gethui") end end)
pcall(function() watchGuiRoot(localPlayer:FindFirstChildOfClass("PlayerGui"), "PlayerGui") end)

-- F8: Kick / Error message monitor
table.insert(connections, GuiService.ErrorMessageChanged:Connect(function(msg)
	if msg and msg ~= "" then
		record("CRITICAL", "F8-KICK", "Game error/kick: " .. tostring(msg), 5)
	end
end))

-- F9: Remote NPC Dialog distance check
pcall(function()
	local pg = localPlayer:WaitForChild("PlayerGui", 5)
	local sgui = pg and pg:FindFirstChild("ScreenGui")
	local dialog = sgui and sgui:FindFirstChild("Dialog")
	if dialog then
		table.insert(connections, dialog:GetPropertyChangedSignal("Visible"):Connect(function()
			if dialog.Visible then
				local char = localPlayer.Character
				local root = char and char:FindFirstChild("HumanoidRootPart")
				local npcs = workspace:FindFirstChild("NPCs")
				if root and npcs then
					local minDist = math.huge
					for _, npc in ipairs(npcs:GetChildren()) do
						local plat = npc:FindFirstChild("Platform") or npc:FindFirstChildWhichIsA("BasePart")
						if plat then
							local d = (plat.Position - root.Position).Magnitude
							if d < minDist then minDist = d end
						end
					end
					if minDist > 28 then
						metrics.remoteInteracts += 1
						record("CRITICAL", "F9-REMOTE-NPC", string.format("NPC Dialog opened %.1f studs away from nearest NPC!", minDist), 5)
					end
				end
			end
		end))
	end
end)

-- F13: Robotic input cadence / entropy check (MouseButton1 & Key E)
local clickTimes = {}
table.insert(connections, UserInputService.InputBegan:Connect(function(inp)
	if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.KeyCode == Enum.KeyCode.E then
		local now = os.clock()
		table.insert(clickTimes, now)
		if #clickTimes > 24 then table.remove(clickTimes, 1) end
		if #clickTimes == 24 then
			local sum, diffs = 0, {}
			for i = 2, #clickTimes do
				local d = clickTimes[i] - clickTimes[i - 1]
				table.insert(diffs, d)
				sum += d
			end
			local mean = sum / #diffs
			local var = 0
			for _, d in ipairs(diffs) do var += (d - mean) ^ 2 end
			local stdDevMs = math.sqrt(var / #diffs) * 1000
			if mean < 0.08 then
				metrics.botCadenceWarns += 1
				record("WARN", "F13-SPAM", string.format("Superhuman click rate: %.1f/sec", 1 / math.max(mean, 0.001)), 12)
			elseif stdDevMs < 6 and mean < 0.5 then
				metrics.botCadenceWarns += 1
				record("WARN", "F13-CADENCE", string.format("Robotic input cadence: mean=%.0fms stdDev=%.1fms", mean * 1000, stdDevMs), 20)
			end
		end
	end
end))

-- Heartbeat forensics: F1 CFrame Desync, F2 Speed/HipHeight, F3 AirWalk, F4 WallClip Raycast, F12 3s Avg Speed, F14 Snap Turn
local lastGlobalScan = os.clock()
local snapCountWindow = {}
table.insert(connections, RunService.Heartbeat:Connect(function(dt)
	local now = os.clock()
	local char = localPlayer.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	local hum = char and char:FindFirstChildOfClass("Humanoid")

	if root and hum and hum.Health > 0 then
		if hum.WalkSpeed > metrics.maxWalkSpeed then metrics.maxWalkSpeed = hum.WalkSpeed end
		if hum.WalkSpeed > 115 then
			record("CRITICAL", "F2-SPEED", string.format("WalkSpeed spike: %.1f", hum.WalkSpeed), 3)
		end
		if hum.JumpPower > 100 then
			record("CRITICAL", "F2-JUMP", string.format("JumpPower spike: %.1f", hum.JumpPower), 3)
		end
		if defaultHipHeight and math.abs(hum.HipHeight - defaultHipHeight) > 1.5 then
			record("CRITICAL", "F11-HIPHEIGHT", string.format("HipHeight modified: %.2f (default %.2f)", hum.HipHeight, defaultHipHeight), 5)
		end

		local pos = root.Position
		local vel = root.AssemblyLinearVelocity
		local look = root.CFrame.LookVector

		if lastPos and (now - lastRespawn) > 2.5 and dt > 0 then
			local delta = pos - lastPos
			local actualDist = delta.Magnitude
			local expectedDist = vel.Magnitude * dt

			-- F1: True CFrame Desync (displacement >> velocity * dt)
			if actualDist > 14 and actualDist > (expectedDist + 12) then
				metrics.cframeDesyncs += 1
				record("CRITICAL", "F1-CF-DESYNC", string.format("CFrame TP/Tween desync! Moved %.1f studs vs vel-expected %.1f studs", actualDist, expectedDist), 3)
			elseif actualDist > 22 and vel.Magnitude > 110 then
				metrics.cannonFlights += 1
			end

			-- F4: Real Wall-Clip Raycast check (moved straight through a solid gate/wall)
			if actualDist > 1.5 and actualDist < 20 then
				local rp = RaycastParams.new()
				rp.FilterType = Enum.RaycastFilterType.Exclude
				local ig = { char }
				for _, fn in ipairs({ "Collectibles", "FlowerZones", "Particles", "Bees", "Monsters", "Balloons" }) do
					local obj = workspace:FindFirstChild(fn)
					if obj then table.insert(ig, obj) end
				end
				rp.FilterDescendantsInstances = ig
				local wallHit = workspace:Raycast(lastPos, delta, rp)
				if wallHit and wallHit.Instance and wallHit.Instance.CanCollide and wallHit.Instance.Size.Y >= 4 then
					local hitName = wallHit.Instance:GetFullName()
					if string.find(hitName, "Gates", 1, true) then
						metrics.wallClips += 1
						record("CRITICAL", "F4-WALLCLIP", "Clipped through solid gate: " .. wallHit.Instance.Name, 5)
					end
				end
			end
		end

		-- F14: Instantaneous >110 deg facing snap bursts
		if lastLook and (now - lastRespawn) > 2.5 then
			local dot = math.clamp(lastLook:Dot(look), -1, 1)
			local deg = math.deg(math.acos(dot))
			if deg > 110 then
				table.insert(snapCountWindow, now)
				while #snapCountWindow > 0 and now - snapCountWindow[1] > 5 do
					table.remove(snapCountWindow, 1)
				end
				if #snapCountWindow >= 8 then
					metrics.snapTurns += 1
					record("WARN", "F14-SNAP", string.format("%d instant >110° facing snaps in 5s", #snapCountWindow), 10)
				end
			end
		end

		-- F12: 3-second real horizontal speed vs WalkSpeed (catches micro-CFrame walk)
		table.insert(posWindow, { now, pos })
		while #posWindow > 1 and (now - posWindow[1][1]) > 3 do
			table.remove(posWindow, 1)
		end
		if #posWindow >= 10 and (now - lastRespawn) > 4 then
			local span = now - posWindow[1][1]
			if span >= 2.5 then
				local p0 = posWindow[1][2]
				local flat3s = Vector3.new(pos.X - p0.X, 0, pos.Z - p0.Z).Magnitude
				local avgSpeed = flat3s / span
				if avgSpeed > metrics.maxRealSpeed3s then metrics.maxRealSpeed3s = avgSpeed end
				if avgSpeed > math.max(hum.WalkSpeed * 1.45, 110) and vel.Magnitude < 100 then
					record("CRITICAL", "F12-MICROTP", string.format("3s real speed %.1f >> WalkSpeed %.1f (possible CFrame walk)", avgSpeed, hum.WalkSpeed), 5)
				end
			end
		end

		-- F3: Mid-air hovering / air-walking check
		local rpDown = RaycastParams.new()
		rpDown.FilterType = Enum.RaycastFilterType.Exclude
		rpDown.FilterDescendantsInstances = { char }
		local floorHit = workspace:Raycast(pos, Vector3.new(0, -16, 0), rpDown)
		if not floorHit and math.abs(vel.Y) < 2.2 then
			airStart = airStart or now
			if now - airStart > 2.0 then
				record("CRITICAL", "F3-AIR", "Hovering / air-walking >2s with no floor below", 5)
			end
		else
			airStart = nil
		end

		lastPos = pos
		lastLook = look
	end

	-- F7: New _G globals
	if now - lastGlobalScan >= 2 then
		lastGlobalScan = now
		for k in pairs(_G) do
			if not initialGlobals[k] then
				initialGlobals[k] = true
				record("INFO", "F7-GLOBAL", "New _G key: _G." .. tostring(k), nil, 0)
			end
		end
	end
end))
