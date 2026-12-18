-- Aurelia Flag Detector (Local Behavioral & Injection Audit Monitor)
-- Chạy script NÀY TRƯỚC khi chạy Aurelia (NDev-Macscript.lua) để theo dõi toàn bộ
-- dấu hiệu flag/cảnh báo ngay từ lúc inject đến khi farm thực tế.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local CoreGui = game:GetService("CoreGui")
local localPlayer = Players.LocalPlayer

-- Clean up old instance if re-run
local guiParent = (gethui and gethui()) or CoreGui
local old = guiParent:FindFirstChild("AureliaFlagDetector")
if old then old:Destroy() end

local startClock = os.clock()
local logs = {}
local counts = { CRITICAL = 0, WARN = 0, INFO = 0 }
local connections = {}

-- Snapshot _G keys before script injection
local initialGlobals = {}
for k in pairs(_G) do
	initialGlobals[k] = true
end

-- Build compact Obsidian & Champagne Gold HUD
local sg = Instance.new("ScreenGui")
sg.Name = "AureliaFlagDetector"
sg.ResetOnSpawn = false
sg.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
sg.Parent = guiParent

local frame = Instance.new("Frame")
frame.Size = UDim2.fromOffset(360, 270)
frame.Position = UDim2.new(1, -376, 0, 56)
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
stroke.Transparency = 0.6

local header = Instance.new("TextLabel")
header.BackgroundTransparency = 1
header.Position = UDim2.new(0, 12, 0, 6)
header.Size = UDim2.new(1, -135, 0, 22)
header.Font = Enum.Font.GothamSemibold
header.TextSize = 12
header.TextColor3 = Color3.fromRGB(232, 207, 160)
header.TextXAlignment = Enum.TextXAlignment.Left
header.Text = "AURELIA  •  FLAG DETECTOR"
header.Parent = frame

local statusLbl = Instance.new("TextLabel")
statusLbl.BackgroundTransparency = 1
statusLbl.Position = UDim2.new(0, 12, 0, 28)
statusLbl.Size = UDim2.new(1, -24, 0, 18)
statusLbl.Font = Enum.Font.Code
statusLbl.TextSize = 11
statusLbl.TextColor3 = Color3.fromRGB(52, 211, 153)
statusLbl.TextXAlignment = Enum.TextXAlignment.Left
statusLbl.Text = "CLEAN  |  CRIT: 0  WARN: 0  INFO: 0"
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

local function updateStatus()
	local stateTxt = counts.CRITICAL > 0 and "FLAGGED" or (counts.WARN > 0 and "WARNING" or "CLEAN")
	statusLbl.Text = string.format("%s  |  CRIT: %d  WARN: %d  INFO: %d", stateTxt, counts.CRITICAL, counts.WARN, counts.INFO)
	if counts.CRITICAL > 0 then
		statusLbl.TextColor3 = Color3.fromRGB(248, 113, 113)
	elseif counts.WARN > 0 then
		statusLbl.TextColor3 = Color3.fromRGB(251, 191, 36)
	else
		statusLbl.TextColor3 = Color3.fromRGB(52, 211, 153)
	end
end

local lastFlagTime = {}
local function record(level, code, msg, cooldown)
	local now = os.clock()
	local key = code .. ":" .. msg
	if cooldown and lastFlagTime[key] and (now - lastFlagTime[key]) < cooldown then
		return
	end
	lastFlagTime[key] = now
	counts[level] = (counts[level] or 0) + 1
	local stamp = string.format("+%.1fs", now - startClock)
	local line = string.format("[%s] [%s] [%s] %s", stamp, level, code, msg)
	table.insert(logs, line)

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
		or (level == "WARN" and Color3.fromRGB(251, 191, 36) or Color3.fromRGB(190, 196, 206))
	lbl.Parent = logScroll
	updateStatus()
	task.defer(function()
		logScroll.CanvasPosition = Vector2.new(0, logScroll.AbsoluteCanvasSize.Y)
	end)
end

copyBtn.MouseButton1Click:Connect(function()
	local report = "=== AURELIA FLAG DETECTOR REPORT ===\n"
		.. statusLbl.Text .. "\n"
		.. table.concat(logs, "\n")
	if setclipboard then
		setclipboard(report)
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

record("INFO", "INIT", "Monitor active. Now inject/execute Aurelia.")

-- F1 & F2 & F3: Character movement, physics movers, teleport & air-stand monitor
local lastPos = nil
local lastRespawn = 0
local airStart = nil
local deathTimes = {}
local illegalMovers = {
	BodyVelocity = true,
	BodyGyro = true,
	BodyPosition = true,
	AlignPosition = true,
	AlignOrientation = true,
	LinearVelocity = true,
}

local function hookCharacter(char)
	if not char then return end
	lastRespawn = os.clock()
	lastPos = nil
	airStart = nil

	local hum = char:WaitForChild("Humanoid", 5)
	if hum then
		table.insert(connections, hum.Died:Connect(function()
			local now = os.clock()
			table.insert(deathTimes, now)
			while #deathTimes > 0 and now - deathTimes[1] > 60 do
				table.remove(deathTimes, 1)
			end
			if #deathTimes >= 3 then
				record("WARN", "F6-RESET", string.format("%d resets within 60s", #deathTimes), 10)
			else
				record("INFO", "F6-RESET", "Character died/reset")
			end
		end))
	end

	table.insert(connections, char.DescendantAdded:Connect(function(inst)
		if illegalMovers[inst.ClassName] then
			record("CRITICAL", "F2-PHYSICS", "Injected mover on character: " .. inst.ClassName .. " (" .. inst.Name .. ")", 3)
		end
	end))
end

if localPlayer.Character then hookCharacter(localPlayer.Character) end
table.insert(connections, localPlayer.CharacterAdded:Connect(hookCharacter))

-- F3: Invisible floating platform detector in Workspace
table.insert(connections, workspace.DescendantAdded:Connect(function(inst)
	if inst:IsA("BasePart") then
		task.defer(function()
			if inst.Parent and inst.Anchored and inst.CanCollide and inst.Transparency >= 0.9 then
				if inst.Size.X >= 4 and inst.Size.Z >= 4 then
					record("CRITICAL", "F3-SKYPLAT", string.format("Invisible collidable part added: %s (%.0fx%.0fx%.0f)", inst.Name, inst.Size.X, inst.Size.Y, inst.Size.Z), 5)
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
					record("CRITICAL", "F4-NOCLIP", "Gate CanCollide set to false: " .. d:GetFullName(), 5)
				end
			end))
			table.insert(connections, d:GetPropertyChangedSignal("CanTouch"):Connect(function()
				if not d.CanTouch then
					record("CRITICAL", "F4-NOCLIP", "Gate CanTouch set to false: " .. d:GetFullName(), 5)
				end
			end))
		end
	end
end

-- F5: Workspace top-level folder removal
local watchedFolders = { Decorations = true, Particles = true, Map = true, Gates = true, FlowerZones = true }
table.insert(connections, workspace.ChildRemoved:Connect(function(child)
	if watchedFolders[child.Name] then
		record("CRITICAL", "F5-DESTROY", "Workspace folder removed: " .. child.Name, 5)
	end
end))

-- F7: Injection footprint (new GUIs + new _G keys)
local function watchGuiRoot(root, label)
	if not root then return end
	table.insert(connections, root.ChildAdded:Connect(function(child)
		if child.Name ~= "AureliaFlagDetector" then
			record("INFO", "F7-INJECT", string.format("GUI added to %s: %s (%s)", label, child.Name, child.ClassName))
		end
	end))
end
pcall(function() watchGuiRoot(CoreGui, "CoreGui") end)
pcall(function() if gethui then watchGuiRoot(gethui(), "gethui") end end)
pcall(function() watchGuiRoot(localPlayer:FindFirstChildOfClass("PlayerGui"), "PlayerGui") end)

-- Heartbeat loop: F1 Teleport, F2 Speed, F3 Air-stand, F7 _G scan
local lastGlobalScan = os.clock()
table.insert(connections, RunService.Heartbeat:Connect(function(dt)
	local now = os.clock()
	local char = localPlayer.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	local hum = char and char:FindFirstChildOfClass("Humanoid")

	if root and hum and hum.Health > 0 then
		-- F2: WalkSpeed / JumpPower check
		if hum.WalkSpeed > 115 then
			record("CRITICAL", "F2-SPEED", string.format("WalkSpeed spike: %.1f", hum.WalkSpeed), 3)
		end
		if hum.JumpPower > 100 then
			record("CRITICAL", "F2-JUMP", string.format("JumpPower spike: %.1f", hum.JumpPower), 3)
		end

		-- F1: Teleport / CFrame jump check (ignore 2.5s after respawn)
		local pos = root.Position
		if lastPos and (now - lastRespawn) > 2.5 and dt > 0 then
			local flatDist = Vector3.new(pos.X - lastPos.X, 0, pos.Z - lastPos.Z).Magnitude
			local speedStuds = flatDist / math.max(dt, 0.016)
			if flatDist > 22 and speedStuds > 260 then
				record("WARN", "F1-TP", string.format("Sudden jump: %.1f studs in %.0fms (check cannon/portal vs TP)", flatDist, dt * 1000), 2)
			end
		end
		lastPos = pos

		-- F3: Prolonged mid-air standing check (no ground within 18 studs below)
		local rp = RaycastParams.new()
		rp.FilterType = Enum.RaycastFilterType.Exclude
		rp.FilterDescendantsInstances = { char }
		local hit = workspace:Raycast(pos, Vector3.new(0, -18, 0), rp)
		if not hit and math.abs(root.AssemblyLinearVelocity.Y) < 2 then
			airStart = airStart or now
			if now - airStart > 2.5 then
				record("CRITICAL", "F3-AIR", "Hovering / standing in mid-air >2.5s with no floor below", 5)
			end
		else
			airStart = nil
		end
	end

	-- F7: Check newly added _G globals every 2s
	if now - lastGlobalScan >= 2 then
		lastGlobalScan = now
		for k in pairs(_G) do
			if not initialGlobals[k] then
				initialGlobals[k] = true
				record("INFO", "F7-GLOBAL", "New _G key created after inject: _G." .. tostring(k))
			end
		end
	end
end))
