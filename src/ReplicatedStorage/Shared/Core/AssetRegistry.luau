--!strict
-- AssetRegistry (AR-9): Single cached cross-place lookup for ReplicatedStorage.Assets, Animations, and VFX.
-- Decouples gameplay scripts from subfolder moves while staying 100% compatible with Vanta authored folders.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

export type AssetRootName = "Assets" | "Animations" | "VFX"

local AssetRegistry = {}

local _assetCache: { [string]: Instance } = {}
local _animCache: { [string]: Animation } = {}
local _vfxCache: { [string]: Instance } = {}
local _folderCache: { [string]: Folder } = {}

local function getRoot(rootName: AssetRootName): Instance?
	return ReplicatedStorage:FindFirstChild(rootName)
end

local function makeKey(name: string, category: string?): string
	return if category and category ~= "" then (category .. "/" .. name) else name
end

function AssetRegistry.GetFolder(rootName: AssetRootName, category: string): Folder?
	local key = rootName .. "/" .. category
	local cached = _folderCache[key]
	if cached and cached.Parent ~= nil then
		return cached
	end

	local root = getRoot(rootName)
	if not root then
		return nil
	end

	local direct = root:FindFirstChild(category)
	if direct and direct:IsA("Folder") then
		_folderCache[key] = direct
		return direct
	end

	local deep = root:FindFirstChild(category, true)
	if deep and deep:IsA("Folder") then
		_folderCache[key] = deep
		return deep
	end

	return nil
end

function AssetRegistry.GetAsset(name: string, category: string?): Instance?
	local key = makeKey(name, category)
	local cached = _assetCache[key]
	if cached and cached.Parent ~= nil then
		return cached
	end

	local root = getRoot("Assets")
	if not root then
		return nil
	end

	if category and category ~= "" then
		local catFolder = AssetRegistry.GetFolder("Assets", category)
		if catFolder then
			local found = catFolder:FindFirstChild(name) or catFolder:FindFirstChild(name, true)
			if found then
				_assetCache[key] = found
				return found
			end
		end
	end

	local fallback = root:FindFirstChild(name) or root:FindFirstChild(name, true)
	if fallback then
		_assetCache[key] = fallback
		return fallback
	end

	return nil
end

function AssetRegistry.GetAnimation(name: string, category: string?): Animation?
	local key = makeKey(name, category)
	local cached = _animCache[key]
	if cached and cached.Parent ~= nil then
		return cached
	end

	local root = getRoot("Animations")
	if not root then
		return nil
	end

	if category and category ~= "" then
		local catFolder = AssetRegistry.GetFolder("Animations", category)
		if catFolder then
			local found = catFolder:FindFirstChild(name) or catFolder:FindFirstChild(name, true)
			if found and found:IsA("Animation") then
				_animCache[key] = found
				return found
			end
		end
	end

	local fallback = root:FindFirstChild(name) or root:FindFirstChild(name, true)
	if fallback and fallback:IsA("Animation") then
		_animCache[key] = fallback
		return fallback
	end

	return nil
end

function AssetRegistry.GetVFX(name: string, category: string?): Instance?
	local key = makeKey(name, category)
	local cached = _vfxCache[key]
	if cached and cached.Parent ~= nil then
		return cached
	end

	local root = getRoot("VFX")
	if not root then
		return nil
	end

	if category and category ~= "" then
		local catFolder = AssetRegistry.GetFolder("VFX", category)
		if catFolder then
			local found = catFolder:FindFirstChild(name) or catFolder:FindFirstChild(name, true)
			if found then
				_vfxCache[key] = found
				return found
			end
		end
	end

	local fallback = root:FindFirstChild(name) or root:FindFirstChild(name, true)
	if fallback then
		_vfxCache[key] = fallback
		return fallback
	end

	return nil
end

function AssetRegistry.ClearCache()
	table.clear(_assetCache)
	table.clear(_animCache)
	table.clear(_vfxCache)
	table.clear(_folderCache)
end

return AssetRegistry
