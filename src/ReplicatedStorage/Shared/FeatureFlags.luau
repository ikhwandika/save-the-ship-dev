--!strict
-- FeatureFlags: Vertical Slice safety & isolation flags (GDI-L3-Q08, L5-Q05).

local FeatureFlags = {
	DataStoreEnabled = false,
	MonetizationEnabled = false,
	PostVSContentEnabled = false,
	StudioDevStartEnabled = true,
	MovingShipFallbackToAnchored = false,
}

return table.freeze(FeatureFlags)
