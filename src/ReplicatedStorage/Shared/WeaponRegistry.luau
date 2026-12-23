--!strict
-- WeaponRegistry (VS-06): Tiered data-driven weapon definitions for Slot [2].
-- Built ready for Post-VS Economy (Gold Shop) & Monetization (Gamepass) weapon tiers.

export type WeaponDef = {
	Id: string,
	DisplayName: string,
	Tier: number,
	Damage: number,
	MagSize: number,
	ReloadSec: number,
	FireCooldownSec: number,
	RangeStuds: number,
	AimAssistDeg: number,
	Knockback: number,
	TrailColor: Color3,
	FireSfx: string,
	ReloadSfx: string,
	HitSfx: string,
	UnlockSource: "Starter" | "ShopGold" | "Gamepass",
}

local WeaponRegistry = {}

WeaponRegistry.DefaultWeaponId = "FlintlockPistol"

WeaponRegistry.Weapons = {
	FlintlockPistol = {
		Id = "FlintlockPistol",
		DisplayName = "FLINTLOCK",
		Tier = 1,
		Damage = 1,
		MagSize = 6,
		ReloadSec = 1.5,
		FireCooldownSec = 0.48,
		RangeStuds = 135,
		AimAssistDeg = 12,
		Knockback = 42,
		TrailColor = Color3.fromRGB(255, 232, 160),
		FireSfx = "pistol_fire",
		ReloadSfx = "pistol_reload",
		HitSfx = "pistol_hit",
		UnlockSource = "Starter",
	},
	-- Future Post-VS Economy / Monetization Tiers (data-ready!)
	FlarePistol = {
		Id = "FlarePistol",
		DisplayName = "FLARE GUN",
		Tier = 2,
		Damage = 1.25,
		MagSize = 6,
		ReloadSec = 1.3,
		FireCooldownSec = 0.44,
		RangeStuds = 155,
		AimAssistDeg = 13,
		Knockback = 50,
		TrailColor = Color3.fromRGB(255, 118, 42),
		FireSfx = "pistol_fire",
		ReloadSfx = "pistol_reload",
		HitSfx = "pistol_hit",
		UnlockSource = "ShopGold",
	},
	HarpoonLauncher = {
		Id = "HarpoonLauncher",
		DisplayName = "HARPOON",
		Tier = 3,
		Damage = 1.85,
		MagSize = 3,
		ReloadSec = 2.0,
		FireCooldownSec = 0.78,
		RangeStuds = 180,
		AimAssistDeg = 14,
		Knockback = 92,
		TrailColor = Color3.fromRGB(110, 224, 255),
		FireSfx = "pistol_fire",
		ReloadSfx = "pistol_reload",
		HitSfx = "pistol_hit",
		UnlockSource = "ShopGold",
	},
	TeslaHarpoon = {
		Id = "TeslaHarpoon",
		DisplayName = "TESLA CANNON",
		Tier = 4,
		Damage = 3.5,
		MagSize = 10,
		ReloadSec = 1.0,
		FireCooldownSec = 0.50,
		RangeStuds = 180,
		AimAssistDeg = 15,
		Knockback = 78,
		TrailColor = Color3.fromRGB(185, 115, 255),
		FireSfx = "pistol_fire",
		ReloadSfx = "pistol_reload",
		HitSfx = "pistol_hit",
		UnlockSource = "Gamepass",
	},
} :: { [string]: WeaponDef }

function WeaponRegistry.Get(weaponId: string?): WeaponDef
	if type(weaponId) == "string" and WeaponRegistry.Weapons[weaponId] then
		return WeaponRegistry.Weapons[weaponId]
	end
	return WeaponRegistry.Weapons[WeaponRegistry.DefaultWeaponId]
end

return table.freeze(WeaponRegistry)
