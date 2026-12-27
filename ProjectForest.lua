--[[
    PROJECT FOREST v1.0
    Chop a Tree and Grow an Egg — Full Automation Suite

    Runtime: Roblox Luau (executor environment)
    Target: Chop a Tree and Grow an Egg (Place ID: 86473586185495)

    SYSTEMS:
      Core State Machine (14 states)
      Tree Recognition Engine
      Fruit Collection & Transport
      Base Detection & Auto Storage
      Egg Feeding & Auto Hatch
      Smart Zone Progression
      Auto Train / Auto Equip Best
      Anti-AFK
      ESP Overlay
      UI Panel (draggable, toggles, telemetry)

    NOTA: Nomes de RemoteEvents, tags e attributes são derivados
    de engenharia reversa e padrões comuns. Se o jogo usar nomes
    diferentes, ajustar na seção CONFIG.REMOTES.
--]]

---------------------------------------------------------------
-- SERVICES
---------------------------------------------------------------
local Players            = game:GetService("Players")
local RunService         = game:GetService("RunService")
local TweenService       = game:GetService("TweenService")
local CollectionService  = game:GetService("CollectionService")
local PathfindingService = game:GetService("PathfindingService")
local ReplicatedStorage  = game:GetService("ReplicatedStorage")
local UserInputService   = game:GetService("UserInputService")
local StarterGui         = game:GetService("StarterGui")
local CoreGui            = game:GetService("CoreGui")
local VirtualUser        = game:GetService("VirtualUser")
local Workspace          = game:GetService("Workspace")

local player    = Players.LocalPlayer
local camera    = Workspace.CurrentCamera

---------------------------------------------------------------
-- CONFIG — AJUSTAR CONFORME NECESSÁRIO
---------------------------------------------------------------
local CONFIG = {
    -- Nomes de RemoteEvents (descobrir com Remote Spy)
    REMOTES = {
        CHOP_TREE     = "ChopTree",
        COLLECT_FRUIT = "CollectFruit",
        FEED_EGG      = "FeedEgg",
        HATCH_EGG     = "HatchEgg",
        TRAIN         = "Train",
        BUY_AXE       = "BuyAxe",
        EQUIP_PET     = "EquipPet",
        SELL_PET      = "SellPet",
    },

    -- Nomes de pastas/containers no Workspace
    -- Ajustar conforme a hierarquia real do jogo
    WORKSPACE = {
        ZONES_FOLDER       = "Zones",        -- ou "Areas", "Worlds"
        PLAYER_BASES       = "PlayerBases",   -- ou "Bases", "Plots"
        FRUITS_FOLDER      = "Fruits",        -- frutas soltas no mundo
        TREES_SUBFOLDER    = "Trees",         -- subfolder dentro de cada zona
        TRAINING_AREA      = "TrainingArea",  -- área de treino
    },

    -- CollectionService tags (descobrir com tag explorer)
    TAGS = {
        TREE  = "Tree",
        FRUIT = "Fruit",
        EGG   = "Egg",
        PET   = "Pet",
        BASE  = "Base",
    },

    -- Attributes esperados em objetos
    ATTRIBUTES = {
        TREE_HEALTH  = "Health",
        ZONE_ID      = "ZoneId",
        FRUIT_TYPE   = "FruitType",
        FRUIT_XP     = "XP",
        EGG_LEVEL    = "Level",
        EGG_MAX      = "MaxLevel",
        PET_CASH     = "CashPerMin",
        PET_RARITY   = "Rarity",
        OWNER_ID     = "OwnerId",
        IS_MUTATED   = "IsMutated",
        MUTATION     = "Mutation",
    },

    -- Leaderstats
    STATS = {
        STRENGTH = "Strength",
        CASH     = "Cash",
    },

    -- Dados de zonas (da pesquisa Phase 1)
    -- strength_req: requisito de Strength para entrar
    -- fruit_xp: XP base da fruta da zona
    ZONES = {
        {name = "Apple Orchard",     strength_req = 3,       fruit_xp = 7800},
        {name = "Banana Beach",      strength_req = 900,     fruit_xp = 180000},
        {name = "Strawberry Garden", strength_req = 10000,   fruit_xp = 950000},
        {name = "Grape Vineyard",    strength_req = 40000,   fruit_xp = 2400000},
        {name = "Bramble Woods",     strength_req = 170000,  fruit_xp = 6700000},
        {name = "Zen Garden",        strength_req = 700000,  fruit_xp = 18000000},
        {name = "Mango Jungle",      strength_req = 2500000, fruit_xp = 42000000},
        {name = "Pepper Canyon",     strength_req = 700000000, fruit_xp = 170000000},
        {name = "Pineapple Island",  strength_req = 2100000000, fruit_xp = 2100000000},
        {name = "Watermelon Farm",   strength_req = 7000000000, fruit_xp = 0},
        {name = "Dragon Volcano",    strength_req = 20000000000, fruit_xp = 0},
        {name = "Golden Temple",     strength_req = 400000000000, fruit_xp = 0},
        {name = "Sky Kingdom",       strength_req = 110000000000000, fruit_xp = 0},
        {name = "Mystic Marsh",      strength_req = 0, fruit_xp = 0},
        {name = "Celestial Palace",  strength_req = 11000000000000000, fruit_xp = 0},
    },

    -- Timings (segundos)
    TIMINGS = {
        CHOP_COOLDOWN        = 0.35,   -- entre swings
        COLLECT_DELAY        = 0.15,   -- entre coletas
        FEED_DELAY           = 0.20,   -- entre feeds
        TRAIN_COOLDOWN       = 0.50,   -- entre treinos
        HATCH_CHECK_INTERVAL = 3.0,    -- checar ovos
        EQUIP_CHECK_INTERVAL = 5.0,    -- checar pets
        ANTI_AFK_INTERVAL    = 55,     -- input anti-afk
        TELEPORT_YIELD       = 0.30,   -- yield pós-teleport
        STATE_TICK           = 0.10,   -- tick da state machine
        ESP_REFRESH          = 2.0,    -- refresh do ESP
        STORAGE_WAIT         = 0.50,   -- espera pós-storage
        ZONE_RECHECK         = 15.0,   -- re-avaliar zona
    },

    -- Distâncias
    DISTANCES = {
        CHOP_RANGE       = 15,   -- range para cortar
        COLLECT_RANGE    = 20,   -- range para coletar fruta
        BASE_ENTER_RANGE = 10,   -- range para storage trigger
        TREE_SCAN_RADIUS = 200,  -- raio para scan de árvores
        PROMPT_RANGE     = 12,   -- range para ProximityPrompt
    },

    -- Navegação
    NAV = {
        MODE = "teleport",  -- "teleport" | "tween" | "pathfind"
        TWEEN_SPEED = 120,  -- studs/sec no modo tween
        TELEPORT_HEIGHT = 5, -- offset Y no teleport
    },

    -- UI
    UI = {
        PANEL_SIZE   = UDim2.new(0, 280, 0, 520),
        PANEL_POS    = UDim2.new(0, 20, 0.5, -260),
        ACCENT_COLOR = Color3.fromRGB(0, 200, 120),
        BG_COLOR     = Color3.fromRGB(15, 15, 20),
        TEXT_COLOR    = Color3.fromRGB(220, 220, 225),
        FONT         = Enum.Font.GothamBold,
        FONT_BODY    = Enum.Font.Gotham,
    },

    -- Capacidade de inventário de frutas (hipotético)
    MAX_FRUIT_CARRY = 10,

    -- Número máximo de pets equipados
    MAX_EQUIPPED_PETS = 10,
}

---------------------------------------------------------------
-- STATE
---------------------------------------------------------------
local State = {
    -- Feature toggles
    autoFarm       = false,
    autoTrain      = false,
    autoHatch      = false,
    autoEquip      = false,
    antiAFK        = false,
    esp            = false,
    smartZone      = true,
    autoCollect    = true,  -- coletar frutas mutadas com prioridade
    prioritizeMutation = true,

    -- State machine
    currentState   = "IDLE",
    previousState  = "IDLE",

    -- Runtime data
    myBase         = nil,       -- referência à base do jogador
    bestZone       = 1,         -- index da melhor zona desbloqueada
    targetTree     = nil,       -- árvore alvo atual
    targetFruit    = nil,       -- fruta alvo atual
    fruitCount     = 0,         -- frutas carregando
    lastChopTime   = 0,
    lastTrainTime  = 0,
    lastZoneCheck  = 0,
    stateTimeout   = 0,
    stateRetries   = 0,

    -- Telemetria
    sessionStart   = tick(),
    fruitsCollected = 0,
    treesChopped   = 0,
    eggsHatched    = 0,
    xpGained       = 0,

    -- Connections para cleanup
    connections    = {},
    espObjects     = {},
    running        = true,
}

---------------------------------------------------------------
-- UTILITIES
---------------------------------------------------------------
local Util = {}

function Util.getCharacter()
    return player.Character or player.CharacterAdded:Wait()
end

function Util.getRoot()
    local char = Util.getCharacter()
    return char and char:FindFirstChild("HumanoidRootPart")
end

function Util.getHumanoid()
    local char = Util.getCharacter()
    return char and char:FindFirstChildOfClass("Humanoid")
end

function Util.distanceTo(position)
    local root = Util.getRoot()
    if not root then return math.huge end
    return (root.Position - position).Magnitude
end

function Util.getPosition(obj)
    if obj:IsA("Model") then
        local primary = obj.PrimaryPart or obj:FindFirstChild("HumanoidRootPart")
        if primary then return primary.Position end
        -- fallback: center of bounding box
        local cf, size = obj:GetBoundingBox()
        return cf.Position
    elseif obj:IsA("BasePart") then
        return obj.Position
    end
    return nil
end

function Util.getStat(statName)
    local leaderstats = player:FindFirstChild("leaderstats")
    if not leaderstats then return 0 end
    local stat = leaderstats:FindFirstChild(statName)
    if not stat then return 0 end
    return stat.Value or 0
end

function Util.fireRemote(remoteName, ...)
    -- Buscar o remote no ReplicatedStorage ou subpastas
    local remote = nil

    -- Tentar ReplicatedStorage direto
    remote = ReplicatedStorage:FindFirstChild(remoteName, true)

    -- Tentar em Remotes subfolder
    if not remote then
        local remotes = ReplicatedStorage:FindFirstChild("Remotes")
        if remotes then
            remote = remotes:FindFirstChild(remoteName)
        end
    end

    -- Tentar em Events subfolder
    if not remote then
        local events = ReplicatedStorage:FindFirstChild("Events")
        if events then
            remote = events:FindFirstChild(remoteName)
        end
    end

    if remote then
        if remote:IsA("RemoteEvent") then
            remote:FireServer(...)
            return true
        elseif remote:IsA("RemoteFunction") then
            return remote:InvokeServer(...)
        end
    end

    return false
end

function Util.teleportTo(position, offset)
    local root = Util.getRoot()
    if not root then return false end
    offset = offset or Vector3.new(0, CONFIG.NAV.TELEPORT_HEIGHT, 0)
    root.CFrame = CFrame.new(position + offset)
    task.wait(CONFIG.TIMINGS.TELEPORT_YIELD)
    return true
end

function Util.tweenTo(position)
    local root = Util.getRoot()
    if not root then return false end
    local dist = (root.Position - position).Magnitude
    local duration = dist / CONFIG.NAV.TWEEN_SPEED
    duration = math.clamp(duration, 0.1, 10)

    local tween = TweenService:Create(root, TweenInfo.new(
        duration,
        Enum.EasingStyle.Linear
    ), {
        CFrame = CFrame.new(position + Vector3.new(0, 3, 0))
    })
    tween:Play()
    tween.Completed:Wait()
    return true
end

function Util.navigateTo(position)
    if CONFIG.NAV.MODE == "tween" then
        return Util.tweenTo(position)
    elseif CONFIG.NAV.MODE == "pathfind" then
        return Util.pathfindTo(position)
    else
        return Util.teleportTo(position)
    end
end

function Util.pathfindTo(position)
    local root = Util.getRoot()
    local humanoid = Util.getHumanoid()
    if not root or not humanoid then return false end

    local path = PathfindingService:CreatePath({
        AgentRadius = 2,
        AgentHeight = 5,
        AgentCanJump = true,
    })

    local ok, err = pcall(function()
        path:ComputeAsync(root.Position, position)
    end)

    if not ok or path.Status ~= Enum.PathStatus.Success then
        -- Fallback para teleport
        return Util.teleportTo(position)
    end

    local waypoints = path:GetWaypoints()
    for _, wp in waypoints do
        if not State.running then return false end
        humanoid:MoveTo(wp.Position)
        local reached = humanoid.MoveToFinished:Wait()
        if not reached then
            return Util.teleportTo(position)
        end
    end
    return true
end

function Util.formatNumber(n)
    if n >= 1e15 then return string.format("%.1fQa", n / 1e15)
    elseif n >= 1e12 then return string.format("%.1fT", n / 1e12)
    elseif n >= 1e9 then return string.format("%.1fB", n / 1e9)
    elseif n >= 1e6 then return string.format("%.1fM", n / 1e6)
    elseif n >= 1e3 then return string.format("%.1fK", n / 1e3)
    else return tostring(math.floor(n))
    end
end

function Util.formatTime(seconds)
    local h = math.floor(seconds / 3600)
    local m = math.floor((seconds % 3600) / 60)
    local s = math.floor(seconds % 60)
    if h > 0 then
        return string.format("%dh %dm %ds", h, m, s)
    elseif m > 0 then
        return string.format("%dm %ds", m, s)
    else
        return string.format("%ds", s)
    end
end

---------------------------------------------------------------
-- REMOTE DISCOVERY
-- Busca automática de remotes se os nomes default não forem encontrados
---------------------------------------------------------------
local RemoteDiscovery = {}

function RemoteDiscovery.scanAll()
    local found = {}
    local function scan(parent, depth)
        if depth > 4 then return end
        for _, child in parent:GetChildren() do
            if child:IsA("RemoteEvent") or child:IsA("RemoteFunction") then
                found[child.Name:lower()] = child
            end
            scan(child, depth + 1)
        end
    end
    scan(ReplicatedStorage, 0)
    return found
end

function RemoteDiscovery.findBestMatch(keyword, remotes)
    -- Busca exata primeiro
    if remotes[keyword:lower()] then
        return remotes[keyword:lower()]
    end
    -- Busca parcial
    for name, remote in remotes do
        if name:find(keyword:lower()) then
            return remote
        end
    end
    return nil
end

function RemoteDiscovery.init()
    local all = RemoteDiscovery.scanAll()
    -- Tentar mapear cada remote do CONFIG
    for key, name in CONFIG.REMOTES do
        local remote = ReplicatedStorage:FindFirstChild(name, true)
        if not remote then
            remote = RemoteDiscovery.findBestMatch(name, all)
        end
        if remote then
            -- Substituir o nome no CONFIG pelo path real
            CONFIG.REMOTES[key] = remote.Name
        end
    end
end

---------------------------------------------------------------
-- BASE DETECTOR
---------------------------------------------------------------
local BaseDetector = {}

function BaseDetector.findMyBase()
    -- Método 1: CollectionService tag
    local tagged = CollectionService:GetTagged(CONFIG.TAGS.BASE)
    for _, base in tagged do
        if BaseDetector.isMyBase(base) then
            return base
        end
    end

    -- Método 2: Workspace folder
    local basesFolder = Workspace:FindFirstChild(CONFIG.WORKSPACE.PLAYER_BASES)
    if basesFolder then
        for _, base in basesFolder:GetChildren() do
            if BaseDetector.isMyBase(base) then
                return base
            end
        end
    end

    -- Método 3: busca genérica por "Base" ou "Plot" no Workspace
    for _, child in Workspace:GetChildren() do
        if (child.Name:lower():find("base") or child.Name:lower():find("plot"))
            and child:IsA("Model") then
            if BaseDetector.isMyBase(child) then
                return child
            end
        end
    end

    -- Método 4: busca por proximidade ao spawn point
    -- (primeira base encontrada próxima ao jogador no join)
    return nil
end

function BaseDetector.isMyBase(base)
    if not base then return false end

    -- Checar Attribute OwnerId
    local ownerId = base:GetAttribute(CONFIG.ATTRIBUTES.OWNER_ID)
    if ownerId then
        return ownerId == player.UserId
    end

    -- Checar ObjectValue Owner
    local ownerVal = base:FindFirstChild("Owner")
    if ownerVal and ownerVal:IsA("ObjectValue") then
        return ownerVal.Value == player
    end

    -- Checar StringValue
    if ownerVal and ownerVal:IsA("StringValue") then
        return ownerVal.Value == player.Name or ownerVal.Value == tostring(player.UserId)
    end

    -- Checar nome da base
    if base.Name:find(player.Name) or base.Name:find(tostring(player.UserId)) then
        return true
    end

    return false
end

function BaseDetector.getBasePosition()
    if not State.myBase then return nil end
    return Util.getPosition(State.myBase)
end

---------------------------------------------------------------
-- ZONE MANAGER
---------------------------------------------------------------
local ZoneManager = {}

function ZoneManager.getBestZone()
    local strength = Util.getStat(CONFIG.STATS.STRENGTH)
    local best = 1
    for i, zone in CONFIG.ZONES do
        if zone.strength_req > 0 and strength >= zone.strength_req then
            best = i
        end
    end
    return best
end

function ZoneManager.getZoneFolder(zoneIndex)
    local zonesParent = Workspace:FindFirstChild(CONFIG.WORKSPACE.ZONES_FOLDER)
    if not zonesParent then
        -- Tentar encontrar por nome de zona
        for _, child in Workspace:GetChildren() do
            if child:IsA("Folder") or child:IsA("Model") then
                local zoneName = CONFIG.ZONES[zoneIndex] and CONFIG.ZONES[zoneIndex].name
                if zoneName and child.Name:lower():find(zoneName:lower():sub(1, 6)) then
                    return child
                end
            end
        end
        return nil
    end

    -- Tentar por index
    local children = zonesParent:GetChildren()
    if children[zoneIndex] then return children[zoneIndex] end

    -- Tentar por nome
    local zoneName = CONFIG.ZONES[zoneIndex] and CONFIG.ZONES[zoneIndex].name
    if zoneName then
        for _, child in children do
            if child.Name:lower():find(zoneName:lower():sub(1, 6)) then
                return child
            end
        end
    end

    return children[#children] -- última zona disponível
end

function ZoneManager.getZonePosition(zoneIndex)
    local folder = ZoneManager.getZoneFolder(zoneIndex)
    if folder then
        return Util.getPosition(folder)
    end
    return nil
end

function ZoneManager.updateBestZone()
    local now = tick()
    if now - State.lastZoneCheck < CONFIG.TIMINGS.ZONE_RECHECK then return end
    State.lastZoneCheck = now

    local newBest = ZoneManager.getBestZone()
    if newBest ~= State.bestZone then
        State.bestZone = newBest
    end
end

---------------------------------------------------------------
-- TREE ENGINE
---------------------------------------------------------------
local TreeEngine = {}

function TreeEngine.findTrees(zoneIndex)
    local trees = {}

    -- Método 1: CollectionService
    local tagged = CollectionService:GetTagged(CONFIG.TAGS.TREE)
    if #tagged > 0 then
        for _, tree in tagged do
            if TreeEngine.isHarvestable(tree) then
                local treeZone = TreeEngine.getTreeZone(tree)
                if treeZone == zoneIndex or treeZone == 0 then
                    table.insert(trees, tree)
                end
            end
        end
        if #trees > 0 then return TreeEngine.sortByDistance(trees) end
    end

    -- Método 2: Busca na pasta da zona
    local zoneFolder = ZoneManager.getZoneFolder(zoneIndex)
    if zoneFolder then
        local treesFolder = zoneFolder:FindFirstChild(CONFIG.WORKSPACE.TREES_SUBFOLDER)
        local searchIn = treesFolder or zoneFolder

        for _, obj in searchIn:GetDescendants() do
            if TreeEngine.looksLikeTree(obj) and TreeEngine.isHarvestable(obj) then
                table.insert(trees, obj)
            end
        end
    end

    -- Método 3: Scan genérico por ProximityPrompt + interação
    if #trees == 0 then
        local root = Util.getRoot()
        if root then
            for _, obj in Workspace:GetDescendants() do
                if TreeEngine.looksLikeTree(obj) then
                    local pos = Util.getPosition(obj)
                    if pos and (pos - root.Position).Magnitude < CONFIG.DISTANCES.TREE_SCAN_RADIUS then
                        if TreeEngine.isHarvestable(obj) then
                            table.insert(trees, obj)
                        end
                    end
                end
            end
        end
    end

    return TreeEngine.sortByDistance(trees)
end

function TreeEngine.looksLikeTree(obj)
    if not (obj:IsA("Model") or obj:IsA("BasePart")) then return false end

    -- Tem tag Tree
    if CollectionService:HasTag(obj, CONFIG.TAGS.TREE) then return true end

    -- Nome contém "tree", "trunk", "arvore"
    local name = obj.Name:lower()
    if name:find("tree") or name:find("trunk") then return true end

    -- Tem ProximityPrompt ou ClickDetector filho
    if obj:FindFirstChildOfClass("ProximityPrompt") then return true end
    if obj:FindFirstChildOfClass("ClickDetector") then return true end

    -- Tem Attribute de saúde
    if obj:GetAttribute(CONFIG.ATTRIBUTES.TREE_HEALTH) then return true end

    return false
end

function TreeEngine.isHarvestable(tree)
    if not tree or not tree.Parent then return false end

    -- Checar HP
    local health = tree:GetAttribute(CONFIG.ATTRIBUTES.TREE_HEALTH)
    if health and health <= 0 then return false end

    -- Checar se tem health value
    local healthVal = tree:FindFirstChild("Health") or tree:FindFirstChild("HP")
    if healthVal and healthVal:IsA("NumberValue") and healthVal.Value <= 0 then
        return false
    end

    -- Checar transparência (árvore destruída pode ficar transparente)
    if tree:IsA("BasePart") and tree.Transparency >= 0.9 then return false end
    if tree:IsA("Model") then
        local primary = tree.PrimaryPart or tree:FindFirstChildWhichIsA("BasePart")
        if primary and primary.Transparency >= 0.9 then return false end
    end

    return true
end

function TreeEngine.getTreeZone(tree)
    -- Attribute
    local zone = tree:GetAttribute(CONFIG.ATTRIBUTES.ZONE_ID)
    if zone then return zone end

    -- Parent hierarchy
    local current = tree.Parent
    while current and current ~= Workspace do
        for i, zoneData in CONFIG.ZONES do
            if current.Name:lower():find(zoneData.name:lower():sub(1, 5)) then
                return i
            end
        end
        -- Checar se parent é numerado (Zone1, Zone2, etc.)
        local num = current.Name:match("%d+")
        if num then return tonumber(num) end
        current = current.Parent
    end
    return 0
end

function TreeEngine.sortByDistance(trees)
    local root = Util.getRoot()
    if not root then return trees end

    table.sort(trees, function(a, b)
        local posA = Util.getPosition(a)
        local posB = Util.getPosition(b)
        if not posA then return false end
        if not posB then return true end
        return (posA - root.Position).Magnitude < (posB - root.Position).Magnitude
    end)
    return trees
end

function TreeEngine.chopTree(tree)
    if not tree or not tree.Parent then return false end

    local now = tick()
    if now - State.lastChopTime < CONFIG.TIMINGS.CHOP_COOLDOWN then
        task.wait(CONFIG.TIMINGS.CHOP_COOLDOWN - (now - State.lastChopTime))
    end

    -- Navegar até a árvore
    local treePos = Util.getPosition(tree)
    if not treePos then return false end

    if Util.distanceTo(treePos) > CONFIG.DISTANCES.CHOP_RANGE then
        Util.navigateTo(treePos)
    end

    -- Verificar distância pós-nav
    if Util.distanceTo(treePos) > CONFIG.DISTANCES.CHOP_RANGE + 5 then
        return false
    end

    -- Tentar cortar via ProximityPrompt
    local prompt = tree:FindFirstChildOfClass("ProximityPrompt")
    if prompt then
        -- fireproximityprompt se disponível no executor
        if fireproximityprompt then
            fireproximityprompt(prompt)
        else
            -- Fallback: simular via remote
            Util.fireRemote(CONFIG.REMOTES.CHOP_TREE, tree)
        end
    else
        -- Fire remote direto
        Util.fireRemote(CONFIG.REMOTES.CHOP_TREE, tree)
    end

    State.lastChopTime = tick()
    State.treesChopped += 1
    return true
end

---------------------------------------------------------------
-- FRUIT COLLECTOR
---------------------------------------------------------------
local FruitCollector = {}

function FruitCollector.findFruits(maxDist)
    maxDist = maxDist or CONFIG.DISTANCES.COLLECT_RANGE
    local fruits = {}
    local root = Util.getRoot()
    if not root then return fruits end

    -- Método 1: CollectionService
    local tagged = CollectionService:GetTagged(CONFIG.TAGS.FRUIT)
    if #tagged > 0 then
        for _, fruit in tagged do
            if fruit.Parent then
                local pos = Util.getPosition(fruit)
                if pos and (pos - root.Position).Magnitude <= maxDist then
                    table.insert(fruits, fruit)
                end
            end
        end
        if #fruits > 0 then return FruitCollector.sortFruits(fruits) end
    end

    -- Método 2: Pasta de frutas
    local fruitsFolder = Workspace:FindFirstChild(CONFIG.WORKSPACE.FRUITS_FOLDER)
    if fruitsFolder then
        for _, fruit in fruitsFolder:GetChildren() do
            if fruit.Parent then
                local pos = Util.getPosition(fruit)
                if pos and (pos - root.Position).Magnitude <= maxDist then
                    table.insert(fruits, fruit)
                end
            end
        end
    end

    -- Método 3: Scan por ProximityPrompt em objetos próximos (que não sejam árvores)
    if #fruits == 0 then
        for _, obj in Workspace:GetDescendants() do
            if (obj:IsA("BasePart") or obj:IsA("Model"))
                and not TreeEngine.looksLikeTree(obj)
                and obj:FindFirstChildOfClass("ProximityPrompt")
            then
                local pos = Util.getPosition(obj)
                if pos and (pos - root.Position).Magnitude <= maxDist then
                    -- Heurística: objetos pequenos com prompt perto de árvores são frutas
                    if obj:IsA("BasePart") and obj.Size.Magnitude < 10 then
                        table.insert(fruits, obj)
                    elseif obj:IsA("Model") then
                        table.insert(fruits, obj)
                    end
                end
            end
        end
    end

    return FruitCollector.sortFruits(fruits)
end

function FruitCollector.sortFruits(fruits)
    if State.prioritizeMutation then
        -- Mutadas primeiro, depois por distância
        local root = Util.getRoot()
        table.sort(fruits, function(a, b)
            local aMut = FruitCollector.isMutated(a)
            local bMut = FruitCollector.isMutated(b)
            if aMut ~= bMut then return aMut end
            if not root then return false end
            local posA = Util.getPosition(a)
            local posB = Util.getPosition(b)
            if not posA then return false end
            if not posB then return true end
            return (posA - root.Position).Magnitude < (posB - root.Position).Magnitude
        end)
    end
    return fruits
end

function FruitCollector.isMutated(fruit)
    if fruit:GetAttribute(CONFIG.ATTRIBUTES.IS_MUTATED) then return true end
    if fruit:GetAttribute(CONFIG.ATTRIBUTES.MUTATION) then return true end

    -- Checar pelo nome (frutas mutadas geralmente têm prefixo)
    local name = fruit.Name:lower()
    local mutations = {"shiny","wet","electric","chocolate","gold","toxic",
        "diamond","rainbow","volcanic","dark","frozen","void","astral","divine","glitched","giant"}
    for _, mut in mutations do
        if name:find(mut) then return true end
    end

    -- Checar cor brilhante ou particulas
    if fruit:FindFirstChildOfClass("ParticleEmitter") then return true end
    if fruit:FindFirstChildOfClass("PointLight") then return true end

    return false
end

function FruitCollector.collectFruit(fruit)
    if not fruit or not fruit.Parent then return false end

    local fruitPos = Util.getPosition(fruit)
    if not fruitPos then return false end

    -- Navegar se longe
    if Util.distanceTo(fruitPos) > CONFIG.DISTANCES.PROMPT_RANGE then
        Util.navigateTo(fruitPos)
    end

    -- Coletar via ProximityPrompt
    local prompt = fruit:FindFirstChildOfClass("ProximityPrompt")
    if prompt then
        if fireproximityprompt then
            fireproximityprompt(prompt)
        else
            Util.fireRemote(CONFIG.REMOTES.COLLECT_FRUIT, fruit)
        end
    else
        -- Tentar touch-based: ficar em cima
        Util.teleportTo(fruitPos, Vector3.new(0, 0, 0))
        task.wait(0.2)

        -- Tentar remote
        Util.fireRemote(CONFIG.REMOTES.COLLECT_FRUIT, fruit)
    end

    task.wait(CONFIG.TIMINGS.COLLECT_DELAY)
    State.fruitsCollected += 1
    State.fruitCount += 1
    return true
end

function FruitCollector.collectNearby()
    local fruits = FruitCollector.findFruits(CONFIG.DISTANCES.COLLECT_RANGE * 2)
    local collected = 0
    for _, fruit in fruits do
        if not State.running or not State.autoFarm then break end
        if State.fruitCount >= CONFIG.MAX_FRUIT_CARRY then break end
        if FruitCollector.collectFruit(fruit) then
            collected += 1
        end
    end
    return collected
end

---------------------------------------------------------------
-- EGG MANAGER
---------------------------------------------------------------
local EggManager = {}

function EggManager.findEggs()
    local eggs = {}

    -- CollectionService
    local tagged = CollectionService:GetTagged(CONFIG.TAGS.EGG)
    for _, egg in tagged do
        if egg.Parent and EggManager.isMyEgg(egg) then
            table.insert(eggs, egg)
        end
    end

    -- Busca na base do jogador
    if #eggs == 0 and State.myBase then
        for _, desc in State.myBase:GetDescendants() do
            if desc.Name:lower():find("egg") and (desc:IsA("Model") or desc:IsA("BasePart")) then
                table.insert(eggs, desc)
            end
        end
    end

    return eggs
end

function EggManager.isMyEgg(egg)
    local ownerId = egg:GetAttribute(CONFIG.ATTRIBUTES.OWNER_ID)
    if ownerId then return ownerId == player.UserId end

    -- Se está dentro da base do jogador, é dele
    if State.myBase and egg:IsDescendantOf(State.myBase) then
        return true
    end
    return true -- sem informação, assumir que é do jogador
end

function EggManager.isMaxLevel(egg)
    local level = egg:GetAttribute(CONFIG.ATTRIBUTES.EGG_LEVEL) or 0
    local maxLevel = egg:GetAttribute(CONFIG.ATTRIBUTES.EGG_MAX) or 0

    if maxLevel > 0 then
        return level >= maxLevel
    end

    -- Fallback: checar value objects
    local lvl = egg:FindFirstChild("Level")
    local maxLvl = egg:FindFirstChild("MaxLevel")
    if lvl and maxLvl then
        return lvl.Value >= maxLvl.Value
    end

    return false
end

function EggManager.feedEgg(egg)
    if not egg then return false end
    return Util.fireRemote(CONFIG.REMOTES.FEED_EGG, egg)
end

function EggManager.hatchEgg(egg)
    if not egg then return false end
    if not EggManager.isMaxLevel(egg) then return false end

    local result = Util.fireRemote(CONFIG.REMOTES.HATCH_EGG, egg)
    if result then
        State.eggsHatched += 1
    end
    return result
end

function EggManager.feedAllEggs()
    local eggs = EggManager.findEggs()
    for _, egg in eggs do
        if not EggManager.isMaxLevel(egg) then
            EggManager.feedEgg(egg)
            task.wait(CONFIG.TIMINGS.FEED_DELAY)
        end
    end
end

function EggManager.hatchReady()
    local eggs = EggManager.findEggs()
    for _, egg in eggs do
        if EggManager.isMaxLevel(egg) then
            EggManager.hatchEgg(egg)
            task.wait(0.5)
        end
    end
end

---------------------------------------------------------------
-- PET MANAGER
---------------------------------------------------------------
local PetManager = {}

function PetManager.getAllPets()
    local pets = {}

    -- CollectionService
    local tagged = CollectionService:GetTagged(CONFIG.TAGS.PET)
    for _, pet in tagged do
        local ownerId = pet:GetAttribute(CONFIG.ATTRIBUTES.OWNER_ID)
        if ownerId == player.UserId or not ownerId then
            local cash = pet:GetAttribute(CONFIG.ATTRIBUTES.PET_CASH) or 0
            local rarity = pet:GetAttribute(CONFIG.ATTRIBUTES.PET_RARITY) or "Common"
            table.insert(pets, {
                instance = pet,
                cash = cash,
                rarity = rarity,
                name = pet.Name,
            })
        end
    end

    -- Busca em inventário do jogador (se existir como pasta)
    local petFolder = player:FindFirstChild("Pets") or player:FindFirstChild("PetInventory")
    if petFolder then
        for _, pet in petFolder:GetChildren() do
            local cash = pet:GetAttribute(CONFIG.ATTRIBUTES.PET_CASH)
                or (pet:FindFirstChild("CashPerMin") and pet:FindFirstChild("CashPerMin").Value)
                or 0
            table.insert(pets, {
                instance = pet,
                cash = cash,
                rarity = pet:GetAttribute(CONFIG.ATTRIBUTES.PET_RARITY) or "Unknown",
                name = pet.Name,
            })
        end
    end

    return pets
end

function PetManager.equipBest()
    local pets = PetManager.getAllPets()
    if #pets == 0 then return end

    -- Ordenar por cash/min (maior primeiro)
    table.sort(pets, function(a, b) return a.cash > b.cash end)

    -- Equipar os top N
    local maxEquip = CONFIG.MAX_EQUIPPED_PETS
    for i = 1, math.min(maxEquip, #pets) do
        Util.fireRemote(CONFIG.REMOTES.EQUIP_PET, pets[i].instance)
        task.wait(0.1)
    end
end

---------------------------------------------------------------
-- TRAINER
---------------------------------------------------------------
local Trainer = {}

function Trainer.train()
    local now = tick()
    if now - State.lastTrainTime < CONFIG.TIMINGS.TRAIN_COOLDOWN then return end

    Util.fireRemote(CONFIG.REMOTES.TRAIN)
    State.lastTrainTime = now
end

---------------------------------------------------------------
-- STATE MACHINE
---------------------------------------------------------------
local StateMachine = {}

StateMachine.handlers = {}

function StateMachine.transition(newState)
    State.previousState = State.currentState
    State.currentState = newState
    State.stateTimeout = tick()
    State.stateRetries = 0
end

function StateMachine.tick()
    if not State.autoFarm then
        if State.currentState ~= "IDLE" then
            StateMachine.transition("IDLE")
        end
        return
    end

    local handler = StateMachine.handlers[State.currentState]
    if handler then
        handler()
    else
        StateMachine.transition("RECONNAISSANCE")
    end
end

-- IDLE: aguardando ativação
StateMachine.handlers["IDLE"] = function()
    if State.autoFarm then
        StateMachine.transition("RECONNAISSANCE")
    end
end

-- RECONNAISSANCE: cargar serviços, verificar ambiente
StateMachine.handlers["RECONNAISSANCE"] = function()
    -- Verificar se o character existe
    local char = Util.getCharacter()
    local root = Util.getRoot()
    if not char or not root then
        task.wait(1)
        return
    end
    StateMachine.transition("PLAYER_ID")
end

-- PLAYER_ID: obter dados do jogador
StateMachine.handlers["PLAYER_ID"] = function()
    local strength = Util.getStat(CONFIG.STATS.STRENGTH)
    -- Mesmo que seja 0 no começo, prosseguir
    StateMachine.transition("BASE_ID")
end

-- BASE_ID: encontrar a base do jogador
StateMachine.handlers["BASE_ID"] = function()
    if not State.myBase or not State.myBase.Parent then
        State.myBase = BaseDetector.findMyBase()
    end

    if State.myBase then
        StateMachine.transition("AREA_ANALYSIS")
    else
        State.stateRetries += 1
        if State.stateRetries > 5 then
            -- Continuar sem base (vai tentar novamente depois)
            StateMachine.transition("AREA_ANALYSIS")
        end
        task.wait(1)
    end
end

-- AREA_ANALYSIS: determinar melhor zona
StateMachine.handlers["AREA_ANALYSIS"] = function()
    if State.smartZone then
        ZoneManager.updateBestZone()
        State.bestZone = ZoneManager.getBestZone()
    end
    StateMachine.transition("TREE_DISCOVERY")
end

-- TREE_DISCOVERY: encontrar árvores na zona
StateMachine.handlers["TREE_DISCOVERY"] = function()
    local trees = TreeEngine.findTrees(State.bestZone)
    if #trees > 0 then
        State.targetTree = trees[1]
        StateMachine.transition("TARGET_SELECT")
    else
        -- Nenhuma árvore — talvez todas em respawn, esperar
        State.stateRetries += 1
        if State.stateRetries > 3 then
            -- Tentar zona anterior
            if State.bestZone > 1 then
                State.bestZone -= 1
                State.stateRetries = 0
            else
                task.wait(2)
            end
        end
        task.wait(1)
    end
end

-- TARGET_SELECT: validar alvo
StateMachine.handlers["TARGET_SELECT"] = function()
    if State.targetTree and State.targetTree.Parent and TreeEngine.isHarvestable(State.targetTree) then
        StateMachine.transition("NAVIGATE")
    else
        -- Alvo inválido, re-scan
        StateMachine.transition("TREE_DISCOVERY")
    end
end

-- NAVIGATE: ir até a árvore
StateMachine.handlers["NAVIGATE"] = function()
    if not State.targetTree or not State.targetTree.Parent then
        StateMachine.transition("TREE_DISCOVERY")
        return
    end

    local treePos = Util.getPosition(State.targetTree)
    if not treePos then
        StateMachine.transition("TREE_DISCOVERY")
        return
    end

    Util.navigateTo(treePos)
    StateMachine.transition("HARVEST")
end

-- HARVEST: cortar a árvore
StateMachine.handlers["HARVEST"] = function()
    if not State.targetTree or not State.targetTree.Parent then
        StateMachine.transition("TREE_DISCOVERY")
        return
    end

    -- Loop de corte até a árvore morrer ou sumir
    local startTime = tick()
    while State.running and State.autoFarm
        and State.targetTree and State.targetTree.Parent
        and TreeEngine.isHarvestable(State.targetTree) do

        TreeEngine.chopTree(State.targetTree)
        task.wait(CONFIG.TIMINGS.CHOP_COOLDOWN)

        -- Timeout: 30s max cortando a mesma árvore
        if tick() - startTime > 30 then break end
    end

    StateMachine.transition("COLLECT")
end

-- COLLECT: coletar frutas que caíram
StateMachine.handlers["COLLECT"] = function()
    task.wait(0.3) -- pequeno delay para frutas spawnarem

    local collected = FruitCollector.collectNearby()

    if State.fruitCount >= CONFIG.MAX_FRUIT_CARRY then
        StateMachine.transition("RETURN")
    else
        -- Pode chocar mais ou voltar por segurança
        StateMachine.transition("RETURN")
    end
end

-- RETURN: voltar para a base
StateMachine.handlers["RETURN"] = function()
    local basePos = BaseDetector.getBasePosition()
    if not basePos then
        -- Sem base, tentar alimentar direto via remote
        EggManager.feedAllEggs()
        State.fruitCount = 0
        StateMachine.transition("VERIFY")
        return
    end

    Util.navigateTo(basePos)
    StateMachine.transition("STORAGE")
end

-- STORAGE: armazenar frutas (automático ao entrar na base)
StateMachine.handlers["STORAGE"] = function()
    -- O jogo faz auto-storage ao entrar na base
    -- Aguardar o trigger
    task.wait(CONFIG.TIMINGS.STORAGE_WAIT)

    -- Alimentar ovos com as frutas armazenadas
    EggManager.feedAllEggs()
    State.fruitCount = 0

    StateMachine.transition("VERIFY")
end

-- VERIFY: confirmar que tudo foi processado
StateMachine.handlers["VERIFY"] = function()
    -- Verificar se tem ovos prontos para chocar
    if State.autoHatch then
        EggManager.hatchReady()
    end

    StateMachine.transition("PROGRESSION")
end

-- PROGRESSION: re-avaliar e recomeçar
StateMachine.handlers["PROGRESSION"] = function()
    -- Re-equipar melhores pets se necessário
    if State.autoEquip then
        PetManager.equipBest()
    end

    -- Voltar para análise de área
    StateMachine.transition("AREA_ANALYSIS")
end

---------------------------------------------------------------
-- ANTI-AFK
---------------------------------------------------------------
local AntiAFK = {}

function AntiAFK.start()
    task.spawn(function()
        while State.running do
            if State.antiAFK then
                pcall(function()
                    VirtualUser:CaptureController()
                    VirtualUser:ClickButton2(Vector2.new(0, 0))
                end)
            end
            task.wait(CONFIG.TIMINGS.ANTI_AFK_INTERVAL)
        end
    end)
end

---------------------------------------------------------------
-- AUTO TRAIN LOOP
---------------------------------------------------------------
local AutoTrain = {}

function AutoTrain.start()
    task.spawn(function()
        while State.running do
            if State.autoTrain then
                Trainer.train()
            end
            task.wait(CONFIG.TIMINGS.TRAIN_COOLDOWN)
        end
    end)
end

---------------------------------------------------------------
-- AUTO HATCH LOOP
---------------------------------------------------------------
local AutoHatchLoop = {}

function AutoHatchLoop.start()
    task.spawn(function()
        while State.running do
            if State.autoHatch then
                EggManager.hatchReady()
            end
            task.wait(CONFIG.TIMINGS.HATCH_CHECK_INTERVAL)
        end
    end)
end

---------------------------------------------------------------
-- AUTO EQUIP LOOP
---------------------------------------------------------------
local AutoEquipLoop = {}

function AutoEquipLoop.start()
    task.spawn(function()
        while State.running do
            if State.autoEquip then
                PetManager.equipBest()
            end
            task.wait(CONFIG.TIMINGS.EQUIP_CHECK_INTERVAL)
        end
    end)
end

---------------------------------------------------------------
-- ESP SYSTEM
---------------------------------------------------------------
local ESP = {}

function ESP.createHighlight(obj, color, label)
    -- BillboardGui com label
    local billboard = Instance.new("BillboardGui")
    billboard.Name = "PF_ESP"
    billboard.Adornee = obj:IsA("Model") and (obj.PrimaryPart or obj:FindFirstChildWhichIsA("BasePart")) or obj
    billboard.Size = UDim2.new(0, 120, 0, 30)
    billboard.StudsOffset = Vector3.new(0, 4, 0)
    billboard.AlwaysOnTop = true
    billboard.Parent = CoreGui

    local frame = Instance.new("Frame")
    frame.Size = UDim2.new(1, 0, 1, 0)
    frame.BackgroundColor3 = color
    frame.BackgroundTransparency = 0.5
    frame.BorderSizePixel = 0
    frame.Parent = billboard

    local corner = Instance.new("UICorner")
    corner.CornerRadius = UDim.new(0, 6)
    corner.Parent = frame

    local text = Instance.new("TextLabel")
    text.Size = UDim2.new(1, 0, 1, 0)
    text.BackgroundTransparency = 1
    text.Text = label
    text.TextColor3 = Color3.new(1, 1, 1)
    text.TextScaled = true
    text.Font = CONFIG.UI.FONT_BODY
    text.Parent = frame

    -- Highlight visual
    if obj:IsA("Model") or obj:IsA("BasePart") then
        local highlight = Instance.new("Highlight")
        highlight.Name = "PF_ESP_HL"
        highlight.FillColor = color
        highlight.FillTransparency = 0.7
        highlight.OutlineColor = color
        highlight.OutlineTransparency = 0.3
        highlight.Parent = obj

        table.insert(State.espObjects, highlight)
    end

    table.insert(State.espObjects, billboard)
    return billboard
end

function ESP.refresh()
    -- Limpar ESP antigos
    ESP.clear()

    if not State.esp then return end

    -- ESP de árvores
    local trees = TreeEngine.findTrees(State.bestZone)
    for i, tree in trees do
        if i > 20 then break end -- limitar para performance
        local dist = Util.distanceTo(Util.getPosition(tree) or Vector3.new())
        ESP.createHighlight(tree, Color3.fromRGB(0, 180, 60),
            string.format("🌳 %dm", math.floor(dist)))
    end

    -- ESP de frutas
    local fruits = FruitCollector.findFruits(500)
    for i, fruit in fruits do
        if i > 15 then break end
        local dist = Util.distanceTo(Util.getPosition(fruit) or Vector3.new())
        local color = FruitCollector.isMutated(fruit)
            and Color3.fromRGB(255, 180, 0) -- dourado para mutadas
            or Color3.fromRGB(255, 80, 80) -- vermelho para normais
        local label = FruitCollector.isMutated(fruit)
            and string.format("⭐ %dm", math.floor(dist))
            or string.format("🍎 %dm", math.floor(dist))
        ESP.createHighlight(fruit, color, label)
    end

    -- ESP de ovos
    local eggs = EggManager.findEggs()
    for _, egg in eggs do
        local maxLvl = EggManager.isMaxLevel(egg)
        local color = maxLvl
            and Color3.fromRGB(0, 200, 255)  -- azul brilhante = pronto
            or Color3.fromRGB(180, 100, 255)  -- roxo = crescendo
        local label = maxLvl and "🥚 READY" or "🥚"
        ESP.createHighlight(egg, color, label)
    end
end

function ESP.clear()
    for _, obj in State.espObjects do
        if obj and obj.Parent then
            obj:Destroy()
        end
    end
    State.espObjects = {}
end

function ESP.startLoop()
    task.spawn(function()
        while State.running do
            if State.esp then
                ESP.refresh()
            else
                ESP.clear()
            end
            task.wait(CONFIG.TIMINGS.ESP_REFRESH)
        end
    end)
end

---------------------------------------------------------------
-- UI PANEL
---------------------------------------------------------------
local UI = {}

function UI.create()
    -- Destruir UI anterior se existir
    local existing = CoreGui:FindFirstChild("ProjectForest")
    if existing then existing:Destroy() end

    local gui = Instance.new("ScreenGui")
    gui.Name = "ProjectForest"
    gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
    gui.ResetOnSpawn = false
    gui.Parent = CoreGui

    -- Container principal
    local main = Instance.new("Frame")
    main.Name = "Main"
    main.Size = CONFIG.UI.PANEL_SIZE
    main.Position = CONFIG.UI.PANEL_POS
    main.BackgroundColor3 = CONFIG.UI.BG_COLOR
    main.BorderSizePixel = 0
    main.Active = true
    main.Draggable = true
    main.Parent = gui

    local mainCorner = Instance.new("UICorner")
    mainCorner.CornerRadius = UDim.new(0, 12)
    mainCorner.Parent = main

    local stroke = Instance.new("UIStroke")
    stroke.Color = CONFIG.UI.ACCENT_COLOR
    stroke.Thickness = 1.5
    stroke.Transparency = 0.5
    stroke.Parent = main

    -- Header
    local header = Instance.new("Frame")
    header.Name = "Header"
    header.Size = UDim2.new(1, 0, 0, 44)
    header.BackgroundColor3 = Color3.fromRGB(10, 10, 14)
    header.BorderSizePixel = 0
    header.Parent = main

    local headerCorner = Instance.new("UICorner")
    headerCorner.CornerRadius = UDim.new(0, 12)
    headerCorner.Parent = header

    -- Fix bottom corners
    local headerFix = Instance.new("Frame")
    headerFix.Size = UDim2.new(1, 0, 0, 12)
    headerFix.Position = UDim2.new(0, 0, 1, -12)
    headerFix.BackgroundColor3 = Color3.fromRGB(10, 10, 14)
    headerFix.BorderSizePixel = 0
    headerFix.Parent = header

    local title = Instance.new("TextLabel")
    title.Size = UDim2.new(1, -50, 1, 0)
    title.Position = UDim2.new(0, 14, 0, 0)
    title.BackgroundTransparency = 1
    title.Text = "PROJECT FOREST"
    title.TextColor3 = CONFIG.UI.ACCENT_COLOR
    title.TextXAlignment = Enum.TextXAlignment.Left
    title.Font = CONFIG.UI.FONT
    title.TextSize = 16
    title.Parent = header

    -- Botão minimizar
    local minimizeBtn = Instance.new("TextButton")
    minimizeBtn.Size = UDim2.new(0, 30, 0, 30)
    minimizeBtn.Position = UDim2.new(1, -38, 0, 7)
    minimizeBtn.BackgroundColor3 = Color3.fromRGB(40, 40, 50)
    minimizeBtn.Text = "—"
    minimizeBtn.TextColor3 = CONFIG.UI.TEXT_COLOR
    minimizeBtn.Font = CONFIG.UI.FONT
    minimizeBtn.TextSize = 14
    minimizeBtn.BorderSizePixel = 0
    minimizeBtn.Parent = header

    local minCorner = Instance.new("UICorner")
    minCorner.CornerRadius = UDim.new(0, 6)
    minCorner.Parent = minimizeBtn

    -- Content scroll
    local scroll = Instance.new("ScrollingFrame")
    scroll.Name = "Content"
    scroll.Size = UDim2.new(1, -16, 1, -52)
    scroll.Position = UDim2.new(0, 8, 0, 48)
    scroll.BackgroundTransparency = 1
    scroll.ScrollBarThickness = 3
    scroll.ScrollBarImageColor3 = CONFIG.UI.ACCENT_COLOR
    scroll.CanvasSize = UDim2.new(0, 0, 0, 0)
    scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
    scroll.Parent = main

    local layout = Instance.new("UIListLayout")
    layout.SortOrder = Enum.SortOrder.LayoutOrder
    layout.Padding = UDim.new(0, 6)
    layout.Parent = scroll

    -- Toggle helper
    local order = 0
    local function addToggle(name, label, default, callback)
        order += 1
        local container = Instance.new("Frame")
        container.Name = name
        container.Size = UDim2.new(1, -8, 0, 36)
        container.BackgroundColor3 = Color3.fromRGB(22, 22, 30)
        container.BorderSizePixel = 0
        container.LayoutOrder = order
        container.Parent = scroll

        local cCorner = Instance.new("UICorner")
        cCorner.CornerRadius = UDim.new(0, 8)
        cCorner.Parent = container

        local lbl = Instance.new("TextLabel")
        lbl.Size = UDim2.new(1, -60, 1, 0)
        lbl.Position = UDim2.new(0, 12, 0, 0)
        lbl.BackgroundTransparency = 1
        lbl.Text = label
        lbl.TextColor3 = CONFIG.UI.TEXT_COLOR
        lbl.TextXAlignment = Enum.TextXAlignment.Left
        lbl.Font = CONFIG.UI.FONT_BODY
        lbl.TextSize = 13
        lbl.Parent = container

        local toggle = Instance.new("TextButton")
        toggle.Name = "Toggle"
        toggle.Size = UDim2.new(0, 44, 0, 22)
        toggle.Position = UDim2.new(1, -54, 0.5, -11)
        toggle.BorderSizePixel = 0
        toggle.Text = ""
        toggle.Parent = container

        local tCorner = Instance.new("UICorner")
        tCorner.CornerRadius = UDim.new(1, 0)
        tCorner.Parent = toggle

        local indicator = Instance.new("Frame")
        indicator.Name = "Indicator"
        indicator.Size = UDim2.new(0, 16, 0, 16)
        indicator.BorderSizePixel = 0
        indicator.Parent = toggle

        local iCorner = Instance.new("UICorner")
        iCorner.CornerRadius = UDim.new(1, 0)
        iCorner.Parent = indicator

        local isOn = default

        local function updateVisual()
            if isOn then
                toggle.BackgroundColor3 = CONFIG.UI.ACCENT_COLOR
                indicator.BackgroundColor3 = Color3.new(1, 1, 1)
                indicator.Position = UDim2.new(1, -19, 0.5, -8)
            else
                toggle.BackgroundColor3 = Color3.fromRGB(50, 50, 60)
                indicator.BackgroundColor3 = Color3.fromRGB(120, 120, 130)
                indicator.Position = UDim2.new(0, 3, 0.5, -8)
            end
        end

        updateVisual()

        toggle.MouseButton1Click:Connect(function()
            isOn = not isOn
            updateVisual()
            callback(isOn)
        end)

        return container
    end

    -- Separator helper
    local function addSeparator(text)
        order += 1
        local sep = Instance.new("TextLabel")
        sep.Name = "Sep_" .. text
        sep.Size = UDim2.new(1, -8, 0, 24)
        sep.BackgroundTransparency = 1
        sep.Text = "  " .. text:upper()
        sep.TextColor3 = Color3.fromRGB(100, 100, 110)
        sep.TextXAlignment = Enum.TextXAlignment.Left
        sep.Font = CONFIG.UI.FONT
        sep.TextSize = 10
        sep.LayoutOrder = order
        sep.Parent = scroll
    end

    -- Info label helper
    local function addInfoLabel(name, text)
        order += 1
        local lbl = Instance.new("TextLabel")
        lbl.Name = name
        lbl.Size = UDim2.new(1, -8, 0, 20)
        lbl.BackgroundTransparency = 1
        lbl.Text = "  " .. text
        lbl.TextColor3 = Color3.fromRGB(160, 160, 170)
        lbl.TextXAlignment = Enum.TextXAlignment.Left
        lbl.Font = CONFIG.UI.FONT_BODY
        lbl.TextSize = 12
        lbl.LayoutOrder = order
        lbl.Parent = scroll
        return lbl
    end

    -- NAV MODE selector
    local function addNavSelector()
        order += 1
        local container = Instance.new("Frame")
        container.Name = "NavMode"
        container.Size = UDim2.new(1, -8, 0, 36)
        container.BackgroundColor3 = Color3.fromRGB(22, 22, 30)
        container.BorderSizePixel = 0
        container.LayoutOrder = order
        container.Parent = scroll

        local cCorner = Instance.new("UICorner")
        cCorner.CornerRadius = UDim.new(0, 8)
        cCorner.Parent = container

        local lbl = Instance.new("TextLabel")
        lbl.Size = UDim2.new(0, 80, 1, 0)
        lbl.Position = UDim2.new(0, 12, 0, 0)
        lbl.BackgroundTransparency = 1
        lbl.Text = "Nav Mode"
        lbl.TextColor3 = CONFIG.UI.TEXT_COLOR
        lbl.TextXAlignment = Enum.TextXAlignment.Left
        lbl.Font = CONFIG.UI.FONT_BODY
        lbl.TextSize = 13
        lbl.Parent = container

        local modes = {"teleport", "tween", "pathfind"}
        local currentIdx = 1
        for i, m in modes do
            if m == CONFIG.NAV.MODE then currentIdx = i end
        end

        local btn = Instance.new("TextButton")
        btn.Size = UDim2.new(0, 90, 0, 24)
        btn.Position = UDim2.new(1, -100, 0.5, -12)
        btn.BackgroundColor3 = Color3.fromRGB(40, 40, 55)
        btn.Text = CONFIG.NAV.MODE:upper()
        btn.TextColor3 = CONFIG.UI.ACCENT_COLOR
        btn.Font = CONFIG.UI.FONT
        btn.TextSize = 11
        btn.BorderSizePixel = 0
        btn.Parent = container

        local bCorner = Instance.new("UICorner")
        bCorner.CornerRadius = UDim.new(0, 6)
        bCorner.Parent = btn

        btn.MouseButton1Click:Connect(function()
            currentIdx = (currentIdx % #modes) + 1
            CONFIG.NAV.MODE = modes[currentIdx]
            btn.Text = CONFIG.NAV.MODE:upper()
        end)
    end

    -------------------------------------------------------
    -- BUILD UI ELEMENTS
    -------------------------------------------------------

    addSeparator("Core")

    addToggle("autoFarm", "Auto Farm", State.autoFarm, function(v)
        State.autoFarm = v
        if v and State.currentState == "IDLE" then
            StateMachine.transition("RECONNAISSANCE")
        end
    end)

    addToggle("autoTrain", "Auto Train", State.autoTrain, function(v)
        State.autoTrain = v
    end)

    addToggle("autoHatch", "Auto Hatch", State.autoHatch, function(v)
        State.autoHatch = v
    end)

    addToggle("autoEquip", "Auto Equip Best", State.autoEquip, function(v)
        State.autoEquip = v
    end)

    addSeparator("Utility")

    addToggle("antiAFK", "Anti-AFK", State.antiAFK, function(v)
        State.antiAFK = v
    end)

    addToggle("esp", "ESP", State.esp, function(v)
        State.esp = v
        if not v then ESP.clear() end
    end)

    addToggle("smartZone", "Smart Zone", State.smartZone, function(v)
        State.smartZone = v
    end)

    addToggle("priorityMut", "Mutated Priority", State.prioritizeMutation, function(v)
        State.prioritizeMutation = v
    end)

    addSeparator("Navigation")
    addNavSelector()

    addSeparator("Telemetry")

    local telemetryLabels = {}
    telemetryLabels.state   = addInfoLabel("InfoState",   "State: IDLE")
    telemetryLabels.zone    = addInfoLabel("InfoZone",    "Zone: 1")
    telemetryLabels.trees   = addInfoLabel("InfoTrees",   "Trees: 0")
    telemetryLabels.fruits  = addInfoLabel("InfoFruits",  "Fruits: 0")
    telemetryLabels.eggs    = addInfoLabel("InfoEggs",    "Eggs: 0")
    telemetryLabels.time    = addInfoLabel("InfoTime",    "Session: 0s")
    telemetryLabels.str     = addInfoLabel("InfoStr",     "Strength: 0")

    -- Minimizar toggle
    local contentVisible = true
    minimizeBtn.MouseButton1Click:Connect(function()
        contentVisible = not contentVisible
        scroll.Visible = contentVisible
        if contentVisible then
            main.Size = CONFIG.UI.PANEL_SIZE
            minimizeBtn.Text = "—"
        else
            main.Size = UDim2.new(0, 280, 0, 44)
            minimizeBtn.Text = "+"
        end
    end)

    -- Telemetry update loop
    task.spawn(function()
        while State.running do
            pcall(function()
                telemetryLabels.state.Text = "  State: " .. State.currentState
                telemetryLabels.zone.Text  = "  Zone: " .. State.bestZone
                    .. " (" .. (CONFIG.ZONES[State.bestZone] and CONFIG.ZONES[State.bestZone].name or "?") .. ")"
                telemetryLabels.trees.Text  = "  Trees chopped: " .. State.treesChopped
                telemetryLabels.fruits.Text = "  Fruits collected: " .. State.fruitsCollected
                telemetryLabels.eggs.Text   = "  Eggs hatched: " .. State.eggsHatched
                telemetryLabels.time.Text   = "  Session: " .. Util.formatTime(tick() - State.sessionStart)
                telemetryLabels.str.Text    = "  Strength: " .. Util.formatNumber(Util.getStat(CONFIG.STATS.STRENGTH))
            end)
            task.wait(0.5)
        end
    end)

    -- Keybind: F5 para toggle painel
    UserInputService.InputBegan:Connect(function(input, processed)
        if processed then return end
        if input.KeyCode == Enum.KeyCode.F5 then
            main.Visible = not main.Visible
        end
    end)

    return gui
end

---------------------------------------------------------------
-- MAIN LOOP
---------------------------------------------------------------
local function mainLoop()
    task.spawn(function()
        while State.running do
            pcall(StateMachine.tick)
            task.wait(CONFIG.TIMINGS.STATE_TICK)
        end
    end)
end

---------------------------------------------------------------
-- CHARACTER RESPAWN HANDLER
---------------------------------------------------------------
local function setupRespawnHandler()
    player.CharacterAdded:Connect(function(char)
        task.wait(2)
        -- Re-encontrar base após respawn
        State.myBase = BaseDetector.findMyBase()
        -- Resetar state machine
        if State.autoFarm then
            StateMachine.transition("RECONNAISSANCE")
        end
    end)
end

---------------------------------------------------------------
-- CLEANUP
---------------------------------------------------------------
local function cleanup()
    State.running = false
    ESP.clear()

    for _, conn in State.connections do
        if conn then conn:Disconnect() end
    end

    local gui = CoreGui:FindFirstChild("ProjectForest")
    if gui then gui:Destroy() end
end

-- Registrar cleanup
game:GetService("Players").PlayerRemoving:Connect(function(p)
    if p == player then cleanup() end
end)

---------------------------------------------------------------
-- INIT
---------------------------------------------------------------
local function init()
    -- Descobrir remotes
    RemoteDiscovery.init()

    -- Encontrar base
    State.myBase = BaseDetector.findMyBase()

    -- Calcular melhor zona
    State.bestZone = ZoneManager.getBestZone()

    -- Criar UI
    UI.create()

    -- Iniciar subsistemas
    AntiAFK.start()
    AutoTrain.start()
    AutoHatchLoop.start()
    AutoEquipLoop.start()
    ESP.startLoop()

    -- Handler de respawn
    setupRespawnHandler()

    -- State machine principal
    mainLoop()
end

-- Boot
init()
