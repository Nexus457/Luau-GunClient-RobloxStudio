--- Gun Client Script, made by Nexus
--- Discord: 1457163493630283796 or astros_56231

local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")

local Player = Players.LocalPlayer
local Character = Player.Character or Player.CharacterAdded:Wait()
local Mouse = Player:GetMouse()
local camera = workspace.CurrentCamera

--- For this gun system I am using secure-cast its a known module for reliable projectiles, such as bullets.

--- More info on this gun system is on the devforum and why i decided to use this, so the reader you can check the devforum "secure-cast"

local SecureCast = require(game.ReplicatedStorage["secure-cast"])
local FireEvent = game.ReplicatedStorage.Fire
local Assets = game.ReplicatedStorage.Assets

local currentVM = nil
local swaycf = CFrame.new()
local lastcameracf = camera.CFrame

local ammogui = nil
local ammolabel = nil
local reloadinglabel = nil

local recoiloffset = Vector3.new(0, 0, 0)
local recoiltarget = Vector3.new(0, 0, 0)
local recoilrot = Vector3.new(0, 0, 0)
local recoilrottarget = Vector3.new(0, 0, 0)
local recoilspeed = 18
local rotspeed = 22

-- weapon configuration
local WeaponClass = {}
WeaponClass.__index = WeaponClass

function WeaponClass.new(config)
	local self = setmetatable({}, WeaponClass)
	
	-- grab weapon stats from the config table as weapons have different damage, recoil, shootsound, etc.
	self.name = config.name
	self.damage = config.damage 
	self.firerate = config.firerate 
	self.magsize = config.magsize
	self.maxreserve = config.maxreserve
	self.reloadtime = config.reloadtime
	self.recoilpower = config.recoilpower
	self.shootsound = config.shootsound
	self.reloadsound = config.reloadsound

	self.currentammo = self.magsize
	self.reserveammo = self.maxreserve

	self.canfire = true
	self.isreloading = false
	self.lastfiretime = 0

	return self
end

function WeaponClass:CanShoot()
	if self.isreloading then return false end
	if self.currentammo <= 0 then return false end

	local currenttime = tick()
	if currenttime - self.lastfiretime < self.firerate then
		return false
	end

	return true
end

-- fire weapon and consume ammo
function WeaponClass:Shoot()
	if not self:CanShoot() then return false end
	
	-- subtract one bullet from mag
	self.currentammo = self.currentammo - 1
	-- record when we shot for fire rate limiting
	self.lastfiretime = tick()

	return true
end

function WeaponClass:StartReload(callback)
	-- dont reload if already reloading, mag full, or no reserve left
	if self.isreloading then return false end
	if self.currentammo >= self.magsize then return false end
	if self.reserveammo <= 0 then return false end

	self.isreloading = true

	task.spawn(function()
		task.wait(self.reloadtime)

		-- figure out how many bullets we can actually reload
		local ammoneeded = self.magsize - self.currentammo
		local ammotoreload = math.min(ammoneeded, self.reserveammo)

		-- move bullets from reserve into mag
		self.currentammo = self.currentammo + ammotoreload
		self.reserveammo = self.reserveammo - ammotoreload

		self.isreloading = false

		-- run callback if provided (updates UI)
		if callback then
			callback()
		end
	end)

	return true
end

-- format the ammo for display from the calculated reserve to mag
function WeaponClass:GetAmmoDisplay()
	return string.format("%d / %d", self.currentammo, self.reserveammo)
end

local weaponconfigs = {
	rifle = {
		name = "Rifle",  ---- Here are the stats of the weapon configs, such as reload time, the recoil power sound ids,
		damage = 35,
		firerate = 0.12,
		magsize = 30, -- Magsize is the amount of bullets you can shoot before reloading
		maxreserve = 120, -- Maxreserve is the total amount of ammo you have, including the mag and the reserve
		reloadtime = 2.3,
		recoilpower = 1.2,
		shootsound = 4502821590,
		reloadsound = 8302576808
	},
	smg = {
		name = "SMG",
		damage = 22,
		firerate = 0.08,
		magsize = 25,
		maxreserve = 150,
		reloadtime = 1.8,
		recoilpower = 0.8,
		shootsound = 4502821590,
		reloadsound = 8302576808
	}
}

-- These weaponconfigs tables are made to make things easier, for example lets say in the future you want to nerf a gun you can easily adjust these stats
-- Another reason is it is more organized and it keeps weapon data in one place easier to also add more.

local currentweapon = WeaponClass.new(weaponconfigs.rifle) --- Here you can change the weapon by changing the weaponconfig for e.g weaponconfigs.smg

-- setup viewmodel in workspace
local function setupViewModel()
	if currentVM then
		currentVM:Destroy()
		currentVM = nil
	end

	local vmtemplate = Assets:FindFirstChild("Viewmodel")
	if not vmtemplate or not vmtemplate:IsA("Model") then
		warn("no viewmodel found in assets")
		return
	end

	currentVM = vmtemplate:Clone()
	currentVM.Parent = camera

	local shootsnd = Instance.new("Sound")
	shootsnd.Name = "ShootSound"
	shootsnd.SoundId = "rbxassetid://" .. currentweapon.shootsound -- Shoot sound, we are getting the id from the current weapon info
	shootsnd.Volume = 0.7
	shootsnd.Parent = currentVM

	local reloadsnd = Instance.new("Sound")
	reloadsnd.Name = "ReloadSound"
	reloadsnd.SoundId = "rbxassetid://" .. currentweapon.reloadsound --- same thing as the shoot sound gathering info from the current weapon info
	reloadsnd.Volume = 0.6
	reloadsnd.Parent = currentVM

	-- position viewmodel at camera
	currentVM:PivotTo(camera.CFrame)
end

-- update ammo display text
local function updateAmmoDisplay()
	if ammolabel and currentweapon then
		ammolabel.Text = currentweapon:GetAmmoDisplay()

		if currentweapon.currentammo == 0 then
			ammolabel.TextColor3 = Color3.fromRGB(255, 50, 50) --- Colour tranistion between the ammo left.
		elseif currentweapon.currentammo <= 10 then
			ammolabel.TextColor3 = Color3.fromRGB(255, 200, 0) --- Red is low, yellow is medium and white is full/high amount of bullets left
		else
			ammolabel.TextColor3 = Color3.fromRGB(255, 255, 255)
		end
	end
end

local function showReloadIndicator()
	reloadinglabel = Instance.new("TextLabel")
	reloadinglabel.Name = "ReloadingLabel"
	reloadinglabel.Size = UDim2.new(0, 250, 0, 50)
	reloadinglabel.Position = UDim2.new(0.5, -125, 0.75, 0) --- Create the reloadindicator to show when its reloading.
	reloadinglabel.BackgroundTransparency = 1
	reloadinglabel.TextColor3 = Color3.fromRGB(255, 200, 0)
	reloadinglabel.TextSize = 28
	reloadinglabel.Font = Enum.Font.GothamBold
	reloadinglabel.Text = "RELOADING"
	reloadinglabel.Parent = ammogui
end

local function hideReloadIndicator(connection)
	if connection then
		connection:Disconnect()
	end
	if reloadinglabel then
		reloadinglabel:Destroy()
		reloadinglabel = nil
	end
end

local function performReload()
	if not currentweapon then return end

	local reloaded = currentweapon:StartReload(function()
		updateAmmoDisplay()
		hideReloadIndicator()
	end)
	--- perform the reload once the R button is clicked from UIS
	if reloaded then
		showReloadIndicator()

		if currentVM then
			local reloadsnd = currentVM:FindFirstChild("ReloadSound")
			if reloadsnd then
				reloadsnd:Play()
			end
		end
	end
end

-- here it calculates random kick values multiplied by the weapons recoil power
local function applyRecoil()
	if not currentweapon then return end

	local mult = currentweapon.recoilpower -- Here it gets the recoil power from the weaponconfigs
	-- pitchkick = vertical camera kick (upward recoil)
	local pitchkick = (0.7 + math.random() * 0.5) * mult
	-- yawkick = horizontal wobble (math.random() - 0.5 gives range from -0.5 to 0.5)
	local yawkick = (math.random() - 0.5) * 0.5 * mult
	-- backstep = how far gun pushes back towards camera
	local backstep = (0.3 + math.random() * 0.15) * mult
	-- set the target positions that recoil will lerp towards
	-- Z axis = backwards movement, negative X rotation = upward kick
	recoiltarget = Vector3.new(0, 0, backstep)
	recoilrottarget = Vector3.new(-math.rad(pitchkick), math.rad(yawkick), 0)
end

local function fireWeapon()
	if not currentVM or not currentweapon then return end

	if not currentweapon:Shoot() then return end

	local handle = currentVM:FindFirstChild("Handle")
	if not handle then return end

	local muzzle = handle:FindFirstChild("Muzzle")
	if not muzzle then return end

	local origin = muzzle.WorldPosition
	local targetpos = Mouse.Hit.Position
	local direction = (targetpos - origin).Unit

	-- cast the bullet using secure cast from the server
	SecureCast.Cast(Player, "Bullet", origin, direction, workspace:GetServerTimeNow(), nil, {Power = 1000})
	FireEvent:FireServer(origin, direction, workspace:GetServerTimeNow())

	local shootsnd = currentVM:FindFirstChild("ShootSound") -- Find the shootsound and then play it when shot
	if shootsnd then
		shootsnd:Play()
	end

	applyRecoil()
	updateAmmoDisplay()
end

UserInputService.InputBegan:Connect(function(input, processed) --- Here i set up the inputs such as when you click, it fires and R it reloads.
	if processed then return end

	if input.UserInputType == Enum.UserInputType.MouseButton1 then
		fireWeapon()
	end

	if input.KeyCode == Enum.KeyCode.R then
		performReload()
	end
end)

--- There is no mobile supported added onto this as its a PC Gun system therefore we only use the mouse and kbm.

FireEvent.OnClientEvent:Connect(function(caster, casttype, origin, direction, modifier)
	if caster ~= Player then
		SecureCast.Cast(Player, casttype, origin, direction, workspace:GetServerTimeNow(), nil, {Power = 1000})
	end
end)

RunService.RenderStepped:Connect(function(dt)
	if not Character or not currentVM then return end

	local rotation = camera.CFrame:ToObjectSpace(lastcameracf)
	local x, y, z = rotation:ToOrientation()
	swaycf = swaycf:Lerp(CFrame.Angles(math.sin(x) * 2.8, math.sin(y) * 2.8, 0), 0.05)
	lastcameracf = camera.CFrame

	local breathx = math.sin(os.clock() * 0.8) / 100 -- horizontal breathing sway
	local breathy = math.cos(os.clock() * 0.8 * 2) / 100 -- -- vertical breathing bob (2x speed)
	local breathcf = CFrame.new(breathx, breathy, 0)
	
	--- multiply by dt (delta time) so recoil speed is same for all players regardless of their FPS 
    --- or rather we can say making it equal for players so higher fps dont have a advantage
	recoiloffset = recoiloffset:Lerp(recoiltarget, dt * recoilspeed)
	recoilrot = recoilrot:Lerp(recoilrottarget, dt * rotspeed)

	recoiltarget = recoiltarget:Lerp(Vector3.new(0, 0, 0), dt * recoilspeed * 0.65)
	recoilrottarget = recoilrottarget:Lerp(Vector3.new(0, 0, 0), dt * rotspeed * 0.55)

	local basecf = camera.CFrame * swaycf * breathcf -- camera position + sway + breathing
	local recoilpositioncf = CFrame.new(recoiloffset.X, recoiloffset.Y, recoiloffset.Z) -- -- positional recoil (kickback)
	local recoilrotationcf = CFrame.Angles(recoilrot.X, recoilrot.Y, recoilrot.Z) ---  -- rotational recoil (camera shake)

	currentVM:PivotTo(basecf * recoilpositioncf * recoilrotationcf)
end)

Player.CharacterAdded:Connect(function(char)
	Character = char
	task.wait(0.5)

	ammogui = Player.PlayerGui:WaitForChild("AmmoGUI")
	ammolabel = ammogui:WaitForChild("AmmoLabel")

	setupViewModel()
	updateAmmoDisplay()
end)

SecureCast.Initialize()

ammogui = Player.PlayerGui:WaitForChild("AmmoGUI")
ammolabel = ammogui:WaitForChild("AmmoLabel")

setupViewModel()
updateAmmoDisplay()
