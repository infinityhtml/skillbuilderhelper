-- Script para carregar parts no Roblox Studio
-- Coloque este script no ServerScriptService

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- Configurações
local NORMAL_WALKSPEED = 16
local CARRYING_WALKSPEED = 14
local PROXIMITY_DISTANCE = 10

-- Tabela para rastrear jogadores carregando parts
local playersCarrying = {}

-- Função para verificar se uma part está no chão
local function isPartOnGround(part)
    if not part or not part.Parent then return false end
    
    -- Faz um raycast para baixo da part
    local rayOrigin = part.Position
    local rayDirection = Vector3.new(0, -part.Size.Y/2 - 0.1, 0)
    
    local raycastParams = RaycastParams.new()
    raycastParams.FilterType = Enum.RaycastFilterType.Blacklist
    raycastParams.FilterDescendantsInstances = {part}
    
    local raycastResult = workspace:Raycast(rayOrigin, rayDirection, raycastParams)
    
    return raycastResult ~= nil
end

-- Função para criar ProximityPrompt
local function createProximityPrompt(part)
    -- Remove ProximityPrompt existente se houver
    local existingPrompt = part:FindFirstChild("CarryPrompt")
    if existingPrompt then
        existingPrompt:Destroy()
    end
    
    local proximityPrompt = Instance.new("ProximityPrompt")
    proximityPrompt.Name = "CarryPrompt"
    proximityPrompt.ActionText = "Carregar"
    proximityPrompt.ObjectText = part.Name
    proximityPrompt.MaxActivationDistance = PROXIMITY_DISTANCE
    proximityPrompt.HoldDuration = 0.5
    proximityPrompt.Parent = part
    
    return proximityPrompt
end

-- Função para carregar uma part
local function carryPart(player, part)
    local character = player.Character
    if not character then return end
    
    local humanoid = character:FindFirstChild("Humanoid")
    local rootPart = character:FindFirstChild("HumanoidRootPart")
    
    if not humanoid or not rootPart then return end
    
    -- Se já está carregando algo, não carregar mais
    if playersCarrying[player] then return end
    
    -- Criar conexão para manter a part grudada no jogador
    local bodyPosition = Instance.new("BodyPosition")
    bodyPosition.MaxForce = Vector3.new(4000, 4000, 4000)
    bodyPosition.Position = rootPart.Position + rootPart.CFrame.LookVector * 3
    bodyPosition.Parent = part
    
    local bodyAngularVelocity = Instance.new("BodyAngularVelocity")
    bodyAngularVelocity.MaxTorque = Vector3.new(4000, 4000, 4000)
    bodyAngularVelocity.AngularVelocity = Vector3.new(0, 0, 0)
    bodyAngularVelocity.Parent = part
    
    -- Diminuir velocidade do jogador
    humanoid.WalkSpeed = CARRYING_WALKSPEED
    
    -- Registrar que o jogador está carregando
    playersCarrying[player] = {
        part = part,
        bodyPosition = bodyPosition,
        bodyAngularVelocity = bodyAngularVelocity,
        connection = nil
    }
    
    -- Conexão para atualizar posição da part
    local connection = RunService.Heartbeat:Connect(function()
        if playersCarrying[player] and playersCarrying[player].part == part then
            local newPosition = rootPart.Position + rootPart.CFrame.LookVector * 3 + Vector3.new(0, 1, 0)
            bodyPosition.Position = newPosition
        end
    end)
    
    playersCarrying[player].connection = connection
    
    -- Remover ProximityPrompt enquanto carrega
    local prompt = part:FindFirstChild("CarryPrompt")
    if prompt then
        prompt.Enabled = false
    end
    
    print(player.Name .. " começou a carregar " .. part.Name)
end

-- Função para soltar uma part
local function dropPart(player)
    local carryData = playersCarrying[player]
    if not carryData then return end
    
    local character = player.Character
    if not character then return end
    
    local humanoid = character:FindFirstChild("Humanoid")
    if not humanoid then return end
    
    -- Limpar conexões e BodyMovers
    if carryData.connection then
        carryData.connection:Disconnect()
    end
    
    if carryData.bodyPosition then
        carryData.bodyPosition:Destroy()
    end
    
    if carryData.bodyAngularVelocity then
        carryData.bodyAngularVelocity:Destroy()
    end
    
    -- Restaurar velocidade normal
    humanoid.WalkSpeed = NORMAL_WALKSPEED
    
    -- Reativar ProximityPrompt
    local prompt = carryData.part:FindFirstChild("CarryPrompt")
    if prompt then
        prompt.Enabled = true
    end
    
    print(player.Name .. " soltou " .. carryData.part.Name)
    
    -- Remover da tabela
    playersCarrying[player] = nil
end

-- Função para configurar uma part
local function setupPart(part)
    -- Verificar se é uma part válida e está no chão
    if part:IsA("BasePart") and part.Name ~= "Baseplate" and isPartOnGround(part) then
        local proximityPrompt = createProximityPrompt(part)
        
        -- Conectar evento de ativação
        proximityPrompt.Triggered:Connect(function(player)
            carryPart(player, part)
        end)
    end
end

-- Função para detectar pulo e soltar part
local function onJumping(player)
    local character = player.Character
    if not character then return end
    
    local humanoid = character:FindFirstChild("Humanoid")
    if not humanoid then return end
    
    -- Conectar evento de pulo
    humanoid.Jumping:Connect(function()
        if playersCarrying[player] then
            dropPart(player)
        end
    end)
end

-- Configurar parts existentes
for _, part in pairs(workspace:GetDescendants()) do
    setupPart(part)
end

-- Configurar novas parts que forem adicionadas
workspace.DescendantAdded:Connect(function(descendant)
    wait(0.1) -- Pequena espera para garantir que a part esteja posicionada
    setupPart(descendant)
end)

-- Configurar novos jogadores
Players.PlayerAdded:Connect(function(player)
    player.CharacterAdded:Connect(function(character)
        wait(1) -- Esperar o character carregar completamente
        onJumping(player)
    end)
end)

-- Configurar jogadores já conectados
for _, player in pairs(Players:GetPlayers()) do
    if player.Character then
        onJumping(player)
    end
    player.CharacterAdded:Connect(function(character)
        wait(1)
        onJumping(player)
    end)
end

-- Limpeza quando jogador sair
Players.PlayerRemoving:Connect(function(player)
    if playersCarrying[player] then
        dropPart(player)
    end
end)

print("Script de carregar parts carregado com sucesso!")