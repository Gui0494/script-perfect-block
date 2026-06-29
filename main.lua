--//====================================================
--// PERFECT BLOCK SCRIPT PARA ROBLOX
--// Tipo: LocalScript
--// Coloque em: StarterPlayerScripts
--//
--// O script faz:
--// - UI com nome "PERFECT BLOCK"
--// - Tecla F no PC
--// - Botão mobile
--// - Detecta M1 inimigo
--// - Vira o personagem para defender ataques de lado/costas
--// - Faz Perfect Block
--// - Faz contra-ataque rápido
--//
--// Sem AnimationId:
--// Ele só marca:
--// character:SetAttribute("CombatAction", "Block")
--// character:SetAttribute("CombatAction", "PerfectBlock")
--// character:SetAttribute("CombatAction", "CounterAttack")
--//
--// Seu sistema de animação lê esses atributos e toca as animações já existentes.
--//====================================================

--// Serviços
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ContextActionService = game:GetService("ContextActionService")
local TweenService = game:GetService("TweenService")
local CollectionService = game:GetService("CollectionService")
local Debris = game:GetService("Debris")

--// Player
local player = Players.LocalPlayer

--//====================================================
--// CONFIG
--//====================================================

local CONFIG = {
	ActionName = "PerfectBlockAction",

	-- Input
	KeyCode = Enum.KeyCode.F,
	MobileButtonTitle = "Perfect\nBlock",

	-- Animações (OPCIONAL).
	-- Se você tiver IDs de animação, cole aqui (ex: "rbxassetid://123456").
	-- Se deixar "", o script funciona mesmo assim, só com efeito visual.
	BlockAnimId = "",
	PerfectBlockAnimId = "",
	CounterAttackAnimId = "",

	-- Se true, apertar F SEMPRE faz um Perfect Block visível
	-- (efeito + contra-ataque no inimigo mais próximo na frente),
	-- mesmo que o jogo não informe quando o inimigo está atacando.
	-- É isso que faz o script "fazer algo" em qualquer jogo.
	ManualAlwaysPerfect = true,

	-- Inimigos
	EnemyTag = "Enemy",
	EnemyFolders = { "Enemies", "NPCs", "Mobs" },

	-- Detecção
	DetectionRange = 14,
	ThreatExtraRange = 2,

	-- Ângulo
	EnemyMustFacePlayerDot = -0.2,
	PlayerFrontDot = 0.25,

	-- Perfect Block
	AutoPerfectBlock = true,
	AutoBlockOnlyWhenM1 = true,

	-- Tempo do M1 do seu jogo (do início do soco até acertar).
	-- Você disse ~0.18s a 0.23s, então 0.20s é um bom meio.
	M1Windup = 0.20,

	-- Quanto antes do soco acertar o script aciona o bloqueio.
	-- Bloqueia um pouco antes para o impacto cair DENTRO da PerfectWindow.
	AutoTriggerBeforeHit = 0.12,

	BlockHoldTime = 0.32,

	-- Janela em que o bloqueio conta como "perfeito".
	-- Cobre toda a faixa do seu M1 (0.18-0.23s) com folga.
	PerfectWindow = 0.22,

	BlockCooldown = 0.55,

	-- Contra-ataque
	CounterDelay = 0.06,
	CounterRange = 7,
	CounterDamage = 15,
	CounterStunTime = 0.35,

	-- Dano local apenas para teste.
	-- Em jogo final, o ideal é o servidor aplicar o dano.
	UseLocalDamageForTest = true,

	-- UI
	UIAlwaysVisible = true,
}

--//====================================================
--// ESTADO
--//====================================================

local character
local humanoid
local root

local state = {
	Blocking = false,
	PerfectActive = false,
	CooldownUntil = 0,
	LastThreat = nil,
	LastPerfectAt = 0,
	CurrentStatus = "READY",
}

--//====================================================
--// CHARACTER SETUP
--//====================================================

local function setupCharacter(newCharacter)
	character = newCharacter
	humanoid = character:WaitForChild("Humanoid")
	root = character:WaitForChild("HumanoidRootPart")

	state.Blocking = false
	state.PerfectActive = false
	state.CooldownUntil = 0
	state.LastThreat = nil

	character:SetAttribute("CombatAction", "None")
	character:SetAttribute("CombatActionTime", workspace:GetServerTimeNow())
	character:SetAttribute("IsBlocking", false)
	character:SetAttribute("IsPerfectBlocking", false)
end

if player.Character then
	setupCharacter(player.Character)
end

player.CharacterAdded:Connect(setupCharacter)

--//====================================================
--// UI
--//====================================================

local screenGui = Instance.new("ScreenGui")
screenGui.Name = "PerfectBlockUI"
screenGui.ResetOnSpawn = false
screenGui.Parent = player:WaitForChild("PlayerGui")

local mainFrame = Instance.new("Frame")
mainFrame.Name = "PerfectBlockFrame"
mainFrame.Size = UDim2.fromOffset(250, 70)
mainFrame.Position = UDim2.new(0.5, -125, 0.78, 0)
mainFrame.BackgroundColor3 = Color3.fromRGB(12, 12, 18)
mainFrame.BackgroundTransparency = 0.12
mainFrame.BorderSizePixel = 0
mainFrame.Visible = CONFIG.UIAlwaysVisible
mainFrame.Parent = screenGui

local mainCorner = Instance.new("UICorner")
mainCorner.CornerRadius = UDim.new(0, 14)
mainCorner.Parent = mainFrame

local stroke = Instance.new("UIStroke")
stroke.Thickness = 2
stroke.Color = Color3.fromRGB(230, 230, 255)
stroke.Transparency = 0.35
stroke.Parent = mainFrame

local title = Instance.new("TextLabel")
title.Name = "Title"
title.Size = UDim2.new(1, -12, 0.48, 0)
title.Position = UDim2.fromOffset(6, 2)
title.BackgroundTransparency = 1
title.Text = "PERFECT BLOCK"
title.TextScaled = true
title.Font = Enum.Font.GothamBlack
title.TextColor3 = Color3.fromRGB(255, 255, 255)
title.Parent = mainFrame

local statusLabel = Instance.new("TextLabel")
statusLabel.Name = "Status"
statusLabel.Size = UDim2.new(1, -12, 0.32, 0)
statusLabel.Position = UDim2.new(0, 6, 0.47, 0)
statusLabel.BackgroundTransparency = 1
statusLabel.Text = "READY"
statusLabel.TextScaled = true
statusLabel.Font = Enum.Font.GothamBold
statusLabel.TextColor3 = Color3.fromRGB(180, 190, 255)
statusLabel.Parent = mainFrame

local barBack = Instance.new("Frame")
barBack.Name = "BarBack"
barBack.Size = UDim2.new(1, -24, 0, 6)
barBack.Position = UDim2.new(0, 12, 1, -12)
barBack.BackgroundColor3 = Color3.fromRGB(45, 45, 60)
barBack.BorderSizePixel = 0
barBack.Parent = mainFrame

local barBackCorner = Instance.new("UICorner")
barBackCorner.CornerRadius = UDim.new(1, 0)
barBackCorner.Parent = barBack

local barFill = Instance.new("Frame")
barFill.Name = "BarFill"
barFill.Size = UDim2.fromScale(0, 1)
barFill.BackgroundColor3 = Color3.fromRGB(245, 245, 255)
barFill.BorderSizePixel = 0
barFill.Parent = barBack

local barFillCorner = Instance.new("UICorner")
barFillCorner.CornerRadius = UDim.new(1, 0)
barFillCorner.Parent = barFill

local function setStatus(text)
	state.CurrentStatus = text
	statusLabel.Text = text
end

local function pulseUI()
	local grow = TweenService:Create(
		mainFrame,
		TweenInfo.new(0.07, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ Size = UDim2.fromOffset(270, 78) }
	)

	local shrink = TweenService:Create(
		mainFrame,
		TweenInfo.new(0.13, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ Size = UDim2.fromOffset(250, 70) }
	)

	grow:Play()

	grow.Completed:Once(function()
		shrink:Play()
	end)
end

local function flashStroke()
	stroke.Transparency = 0

	local tween = TweenService:Create(
		stroke,
		TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ Transparency = 0.35 }
	)

	tween:Play()
end

--//====================================================
--// ANIMAÇÕES (toca direto, sem precisar de sistema externo)
--//====================================================

local loadedTracks = {}
local currentTrack = nil

local function playAnimation(animId, fadeTime)
	if not animId or animId == "" then
		return nil
	end

	if not humanoid then
		return nil
	end

	local animator = humanoid:FindFirstChildOfClass("Animator")

	if not animator then
		animator = Instance.new("Animator")
		animator.Parent = humanoid
	end

	local track = loadedTracks[animId]

	if not track or track.Animator ~= animator then
		local anim = Instance.new("Animation")
		anim.AnimationId = animId

		local ok, loaded = pcall(function()
			return animator:LoadAnimation(anim)
		end)

		if not ok or not loaded then
			return nil
		end

		track = loaded
		loadedTracks[animId] = track
	end

	if currentTrack and currentTrack ~= track and currentTrack.IsPlaying then
		currentTrack:Stop(fadeTime or 0.1)
	end

	currentTrack = track
	track:Play(fadeTime or 0.08)

	return track
end

local function stopAnimations()
	if currentTrack and currentTrack.IsPlaying then
		currentTrack:Stop(0.12)
	end
	currentTrack = nil
end

--//====================================================
--// AÇÃO PARA SISTEMA DE ANIMAÇÃO EXISTENTE
--//====================================================

local function playCombatAction(actionName)
	if not character then
		return
	end

	character:SetAttribute("CombatAction", actionName)
	character:SetAttribute("CombatActionTime", workspace:GetServerTimeNow())

	-- Toca a animação correspondente, se você tiver configurado um ID.
	if actionName == "Block" then
		playAnimation(CONFIG.BlockAnimId)
	elseif actionName == "PerfectBlock" then
		playAnimation(CONFIG.PerfectBlockAnimId)
	elseif actionName == "CounterAttack" then
		playAnimation(CONFIG.CounterAttackAnimId)
	elseif actionName == "None" then
		stopAnimations()
	end

	if actionName == "Block" then
		character:SetAttribute("IsBlocking", true)
		character:SetAttribute("IsPerfectBlocking", false)

	elseif actionName == "PerfectBlock" then
		character:SetAttribute("IsBlocking", true)
		character:SetAttribute("IsPerfectBlocking", true)

	elseif actionName == "CounterAttack" then
		character:SetAttribute("IsBlocking", false)
		character:SetAttribute("IsPerfectBlocking", false)

	elseif actionName == "None" then
		character:SetAttribute("IsBlocking", false)
		character:SetAttribute("IsPerfectBlocking", false)
	end
end

--//====================================================
--// HELPERS
--//====================================================

local function getRoot(model)
	if not model then
		return nil
	end

	return model:FindFirstChild("HumanoidRootPart")
end

local function getHumanoid(model)
	if not model then
		return nil
	end

	return model:FindFirstChildOfClass("Humanoid")
end

local function flatVector(vector)
	return Vector3.new(vector.X, 0, vector.Z)
end

local function flatUnit(vector)
	local flat = flatVector(vector)

	if flat.Magnitude <= 0.05 then
		return nil
	end

	return flat.Unit
end

local function distanceBetween(a, b)
	if not a or not b then
		return math.huge
	end

	return (a.Position - b.Position).Magnitude
end

local function isAlive(model)
	local hum = getHumanoid(model)
	return hum and hum.Health > 0
end

local function isMyCharacter(model)
	return model == character
end

--//====================================================
--// ÂNGULO / DIREÇÃO
--//====================================================

local function enemyIsFacingPlayer(enemyModel)
	if not root then
		return false
	end

	local enemyRoot = getRoot(enemyModel)

	if not enemyRoot then
		return false
	end

	local enemyLook = flatUnit(enemyRoot.CFrame.LookVector)
	local enemyToPlayer = flatUnit(root.Position - enemyRoot.Position)

	if not enemyLook or not enemyToPlayer then
		return false
	end

	return enemyLook:Dot(enemyToPlayer) > CONFIG.EnemyMustFacePlayerDot
end

local function enemyIsInFrontOfPlayer(enemyModel)
	if not root then
		return false
	end

	local enemyRoot = getRoot(enemyModel)

	if not enemyRoot then
		return false
	end

	local myLook = flatUnit(root.CFrame.LookVector)
	local myToEnemy = flatUnit(enemyRoot.Position - root.Position)

	if not myLook or not myToEnemy then
		return false
	end

	return myLook:Dot(myToEnemy) > CONFIG.PlayerFrontDot
end

local function turnCharacterToEnemy(enemyModel)
	if not root or not humanoid then
		return
	end

	local enemyRoot = getRoot(enemyModel)

	if not enemyRoot then
		return
	end

	local oldAutoRotate = humanoid.AutoRotate
	humanoid.AutoRotate = false

	local targetPosition = Vector3.new(
		enemyRoot.Position.X,
		root.Position.Y,
		enemyRoot.Position.Z
	)

	root.CFrame = CFrame.lookAt(root.Position, targetPosition)

	task.delay(0.16, function()
		if humanoid then
			humanoid.AutoRotate = oldAutoRotate
		end
	end)
end

--//====================================================
--// PEGAR INIMIGOS
--//====================================================

local function addIfValidEnemy(list, model)
	if not model then
		return
	end

	if not model:IsA("Model") then
		return
	end

	if isMyCharacter(model) then
		return
	end

	if not getRoot(model) then
		return
	end

	if not getHumanoid(model) then
		return
	end

	if not isAlive(model) then
		return
	end

	table.insert(list, model)
end

local function getEnemies()
	local enemies = {}

	-- Inimigos com tag Enemy
	for _, enemy in ipairs(CollectionService:GetTagged(CONFIG.EnemyTag)) do
		addIfValidEnemy(enemies, enemy)
	end

	-- Inimigos dentro de pastas comuns no Workspace
	for _, folderName in ipairs(CONFIG.EnemyFolders) do
		local folder = workspace:FindFirstChild(folderName)

		if folder then
			for _, obj in ipairs(folder:GetChildren()) do
				addIfValidEnemy(enemies, obj)
			end
		end
	end

	-- Outros jogadores
	for _, otherPlayer in ipairs(Players:GetPlayers()) do
		if otherPlayer ~= player and otherPlayer.Character then
			addIfValidEnemy(enemies, otherPlayer.Character)
		end
	end

	return enemies
end

--//====================================================
--// DETECTAR M1
--//====================================================

local function enemyHasBoolAttackChild(enemyModel)
	local names = {
		"Attack",
		"Attacking",
		"IsAttacking",
		"M1",
		"IsM1Attacking",
	}

	for _, name in ipairs(names) do
		local obj = enemyModel:FindFirstChild(name)

		if obj and obj:IsA("BoolValue") and obj.Value == true then
			return true
		end
	end

	return false
end

local function enemyIsUsingM1(enemyModel)
	local attrM1 = enemyModel:GetAttribute("IsM1Attacking")
	local attrAttack = enemyModel:GetAttribute("IsAttacking")
	local attackType = enemyModel:GetAttribute("AttackType")

	if attrM1 == true then
		return true
	end

	if attrAttack == true and attackType == "M1" then
		return true
	end

	if enemyHasBoolAttackChild(enemyModel) then
		return true
	end

	return false
end

local function getEnemyAttackRange(enemyModel)
	local range = enemyModel:GetAttribute("AttackRange")

	if typeof(range) ~= "number" then
		range = CONFIG.CounterRange
	end

	return range
end

-- Guarda o instante em que vimos o M1 de cada inimigo COMEÇAR.
-- Chaves fracas: se o inimigo some, o registro é coletado sozinho.
local m1Tracker = setmetatable({}, { __mode = "k" })

-- Registra/atualiza o início do M1 e devolve o instante em que começou.
local function trackM1Start(enemyModel, isM1)
	if isM1 then
		if not m1Tracker[enemyModel] then
			m1Tracker[enemyModel] = workspace:GetServerTimeNow()
		end
	else
		m1Tracker[enemyModel] = nil
	end

	return m1Tracker[enemyModel]
end

-- Quanto falta (em segundos) para o soco acertar.
-- 1) Se o jogo já informa AttackHitAt, usa direto.
-- 2) Senão, usa o início do M1 + o windup do seu jogo (M1Windup).
local function getSecondsUntilHit(enemyModel, m1StartTime)
	local now = workspace:GetServerTimeNow()

	local hitAt = enemyModel:GetAttribute("AttackHitAt")

	if typeof(hitAt) == "number" then
		return hitAt - now
	end

	if m1StartTime then
		return (m1StartTime + CONFIG.M1Windup) - now
	end

	return nil
end

local function getThreatScore(enemyModel)
	if not root then
		return nil
	end

	local enemyRoot = getRoot(enemyModel)

	if not enemyRoot then
		return nil
	end

	local attackRange = getEnemyAttackRange(enemyModel)
	local distance = distanceBetween(root, enemyRoot)

	if distance > CONFIG.DetectionRange then
		return nil
	end

	local isM1 = enemyIsUsingM1(enemyModel)
	local m1StartTime = trackM1Start(enemyModel, isM1)

	if CONFIG.AutoBlockOnlyWhenM1 and not isM1 then
		return nil
	end

	local facingMe = enemyIsFacingPlayer(enemyModel)

	if not facingMe then
		return nil
	end

	local secondsUntilHit = getSecondsUntilHit(enemyModel, m1StartTime)
	local inFront = enemyIsInFrontOfPlayer(enemyModel)

	local rangeScore = math.clamp(1 - distance / CONFIG.DetectionRange, 0, 1)
	local frontScore = inFront and 0.25 or 0.1
	local attackScore = isM1 and 1 or 0.2
	local timingScore = 0

	if secondsUntilHit then
		if secondsUntilHit >= -0.05 and secondsUntilHit <= 0.45 then
			timingScore = 1 - math.clamp(math.abs(secondsUntilHit - CONFIG.AutoTriggerBeforeHit), 0, 0.45)
		end
	else
		timingScore = 0.45
	end

	local score = rangeScore + frontScore + attackScore + timingScore

	return {
		Model = enemyModel,
		Distance = distance,
		Range = attackRange,
		IsM1 = isM1,
		InFront = inFront,
		FacingMe = facingMe,
		SecondsUntilHit = secondsUntilHit,
		Score = score,
	}
end

local function detectarAtaque()
	local bestThreat = nil

	for _, enemy in ipairs(getEnemies()) do
		local threat = getThreatScore(enemy)

		if threat then
			if not bestThreat or threat.Score > bestThreat.Score then
				bestThreat = threat
			end
		end
	end

	if bestThreat then
		return true, bestThreat
	end

	return false, nil
end

-- Inimigo mais próximo na frente do player (usado no bloqueio manual,
-- que funciona mesmo sem o jogo informar quando o inimigo ataca).
local function getNearestEnemyInFront()
	if not root then
		return nil
	end

	local best = nil
	local bestDistance = math.huge

	for _, enemy in ipairs(getEnemies()) do
		local enemyRoot = getRoot(enemy)

		if enemyRoot then
			local distance = distanceBetween(root, enemyRoot)

			if distance <= CONFIG.DetectionRange and enemyIsInFrontOfPlayer(enemy) then
				if distance < bestDistance then
					best = enemy
					bestDistance = distance
				end
			end
		end
	end

	return best
end

--//====================================================
--// EFEITO VISUAL
--//====================================================

local function createPerfectEffect()
	if not root then
		return
	end

	local part = Instance.new("Part")
	part.Name = "PerfectBlockEffect"
	part.Shape = Enum.PartType.Ball
	part.Size = Vector3.new(1, 1, 1)
	part.CFrame = root.CFrame
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.Material = Enum.Material.Neon
	part.Transparency = 0.35
	part.Color = Color3.fromRGB(255, 255, 255)
	part.Parent = workspace

	local tween = TweenService:Create(
		part,
		TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{
			Size = Vector3.new(8, 8, 8),
			Transparency = 1,
		}
	)

	tween:Play()
	Debris:AddItem(part, 0.3)
end

--//====================================================
--// BLOQUEIO / CONTRA-ATAQUE
--//====================================================

local function canBlock()
	return workspace:GetServerTimeNow() >= state.CooldownUntil
end

local function stopBlock()
	state.Blocking = false
	state.PerfectActive = false
	state.CooldownUntil = workspace:GetServerTimeNow() + CONFIG.BlockCooldown

	playCombatAction("None")
	setStatus("COOLDOWN")

	task.delay(CONFIG.BlockCooldown, function()
		if workspace:GetServerTimeNow() >= state.CooldownUntil then
			setStatus("READY")
		end
	end)
end

local function applyCounterDamage(enemyModel)
	if not CONFIG.UseLocalDamageForTest then
		return
	end

	local enemyHumanoid = getHumanoid(enemyModel)

	if not enemyHumanoid or enemyHumanoid.Health <= 0 then
		return
	end

	local enemyRoot = getRoot(enemyModel)

	if not root or not enemyRoot then
		return
	end

	local distance = distanceBetween(root, enemyRoot)

	if distance <= CONFIG.CounterRange then
		enemyHumanoid:TakeDamage(CONFIG.CounterDamage)

		enemyModel:SetAttribute("Stunned", true)

		task.delay(CONFIG.CounterStunTime, function()
			if enemyModel and enemyModel.Parent then
				enemyModel:SetAttribute("Stunned", false)
			end
		end)
	end
end

local function atacarRapidamente(enemyModel)
	if not enemyModel or not enemyModel.Parent then
		return
	end

	setStatus("COUNTER ATTACK")
	playCombatAction("CounterAttack")
	pulseUI()

	task.delay(CONFIG.CounterDelay, function()
		applyCounterDamage(enemyModel)
	end)
end

local function performPerfectBlock(threat)
	if not threat or not threat.Model then
		return
	end

	local enemyModel = threat.Model

	state.LastPerfectAt = workspace:GetServerTimeNow()

	setStatus("PERFECT BLOCK")
	playCombatAction("PerfectBlock")

	createPerfectEffect()
	pulseUI()
	flashStroke()

	task.delay(CONFIG.CounterDelay, function()
		atacarRapidamente(enemyModel)
	end)
end

local function realizarBloqueioPerfeito(threat)
	if not canBlock() then
		return
	end

	if not threat or not threat.Model then
		local found, foundThreat = detectarAtaque()

		if not found then
			setStatus("NO THREAT")
			return
		end

		threat = foundThreat
	end

	local enemyModel = threat.Model

	if not enemyModel or not enemyModel.Parent then
		return
	end

	-- Vira para o inimigo antes de bloquear.
	turnCharacterToEnemy(enemyModel)

	state.Blocking = true
	state.PerfectActive = true
	state.LastThreat = threat

	setStatus("BLOCKING")
	playCombatAction("Block")
	pulseUI()

	task.delay(CONFIG.PerfectWindow, function()
		state.PerfectActive = false
	end)

	task.delay(0.03, function()
		if not state.Blocking then
			return
		end

		if not enemyModel or not enemyModel.Parent then
			stopBlock()
			return
		end

		local stillM1 = enemyIsUsingM1(enemyModel)
		local enemyRoot = getRoot(enemyModel)

		if not enemyRoot or not root then
			stopBlock()
			return
		end

		local distance = distanceBetween(root, enemyRoot)
		local range = getEnemyAttackRange(enemyModel)
		local facingMe = enemyIsFacingPlayer(enemyModel)

		if stillM1 and facingMe and distance <= range + CONFIG.ThreatExtraRange then
			performPerfectBlock(threat)
		end
	end)

	task.delay(CONFIG.BlockHoldTime, function()
		if state.Blocking then
			stopBlock()
		end
	end)
end

local function realizarBloqueioManual()
	if not canBlock() then
		return
	end

	state.Blocking = true
	state.PerfectActive = true

	playCombatAction("Block")
	pulseUI()

	-- Se ManualAlwaysPerfect estiver ligado, apertar F sempre vira um
	-- Perfect Block visível (efeito + contra-ataque no inimigo da frente).
	-- É isso que faz o script "fazer algo" em qualquer jogo, mesmo sem
	-- o jogo informar quando o inimigo está atacando.
	if CONFIG.ManualAlwaysPerfect then
		local target = getNearestEnemyInFront()

		state.LastPerfectAt = workspace:GetServerTimeNow()

		setStatus("PERFECT BLOCK")
		playCombatAction("PerfectBlock")
		createPerfectEffect()
		flashStroke()

		if target then
			turnCharacterToEnemy(target)
			task.delay(CONFIG.CounterDelay, function()
				atacarRapidamente(target)
			end)
		end
	else
		setStatus("MANUAL BLOCK")
	end

	task.delay(CONFIG.PerfectWindow, function()
		state.PerfectActive = false
	end)

	task.delay(CONFIG.BlockHoldTime, function()
		if state.Blocking then
			stopBlock()
		end
	end)
end

--//====================================================
--// INPUT PC + MOBILE
--//====================================================

local function onPerfectBlockAction(actionName, inputState, inputObject)
	if inputState ~= Enum.UserInputState.Begin then
		return Enum.ContextActionResult.Sink
	end

	local ataque, threat = detectarAtaque()

	if ataque then
		realizarBloqueioPerfeito(threat)
	else
		realizarBloqueioManual()
	end

	return Enum.ContextActionResult.Sink
end

ContextActionService:BindAction(
	CONFIG.ActionName,
	onPerfectBlockAction,
	true,
	CONFIG.KeyCode
)

ContextActionService:SetTitle(CONFIG.ActionName, CONFIG.MobileButtonTitle)
ContextActionService:SetPosition(CONFIG.ActionName, UDim2.new(0.78, 0, 0.58, 0))

--//====================================================
--// AUTO PERFECT BLOCK
--//====================================================

local autoLock = false

local function tryAutoPerfectBlock(threat)
	if not CONFIG.AutoPerfectBlock then
		return
	end

	if autoLock then
		return
	end

	if not threat or not threat.Model then
		return
	end

	if not canBlock() then
		return
	end

	local secondsUntilHit = threat.SecondsUntilHit

	autoLock = true

	if secondsUntilHit then
		local delayTime = math.max(secondsUntilHit - CONFIG.AutoTriggerBeforeHit, 0)

		task.delay(delayTime, function()
			if threat.Model and threat.Model.Parent then
				local stillThreat = getThreatScore(threat.Model)

				if stillThreat then
					realizarBloqueioPerfeito(stillThreat)
				end
			end

			task.delay(0.12, function()
				autoLock = false
			end)
		end)
	else
		realizarBloqueioPerfeito(threat)

		task.delay(0.2, function()
			autoLock = false
		end)
	end
end

--//====================================================
--// LOOP PRINCIPAL
--//====================================================

RunService.RenderStepped:Connect(function()
	if not character or not humanoid or humanoid.Health <= 0 then
		return
	end

	local ataque, threat = detectarAtaque()

	if ataque and threat then
		state.LastThreat = threat

		mainFrame.Visible = true

		if not state.Blocking and canBlock() then
			setStatus("THREAT: M1")
		end

		if threat.SecondsUntilHit then
			local progress = 1 - math.clamp(threat.SecondsUntilHit / 0.45, 0, 1)
			barFill.Size = UDim2.fromScale(progress, 1)
		else
			barFill.Size = UDim2.fromScale(0.5, 1)
		end

		tryAutoPerfectBlock(threat)
	else
		if CONFIG.UIAlwaysVisible then
			mainFrame.Visible = true
		else
			mainFrame.Visible = false
		end

		if not state.Blocking and workspace:GetServerTimeNow() >= state.CooldownUntil then
			if state.CurrentStatus ~= "READY" then
				setStatus("READY")
			end
		end

		barFill.Size = UDim2.fromScale(0, 1)
	end
end)

print("[PerfectBlock] Script carregado. Aperte F (ou o botão no mobile) para bloquear.")
