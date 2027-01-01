-- What the sky tends to do over each outdoor map, for WEATHER on AUTO
-- (see lib/Weather.lua).
--
-- A climate is the share of the time each kind of weather gets; whatever is
-- left over is clear. Connected maps share one roll of the dice, so the more
-- alike two climates are, the less often the weather turns at their border.
--
--   leaves  which leaves the wind carries: "green", "autumn" or "petal"
--
-- A map that is not listed gets `default`. Indoor maps and caves never ask.

local climates = {
  default  = { leaves = 0.20, fog = 0.08, rain = 0.17 },
  wood     = { leaves = 0.36, fog = 0.12, rain = 0.14 },
  coast    = { leaves = 0.05, fog = 0.14, rain = 0.21 },
  mountain = { leaves = 0.10, fog = 0.24, rain = 0.16 },
  -- the Lake of Rage, where it nearly always rains
  storm    = { leaves = 0.00, fog = 0.15, rain = 0.70 },
  -- a graveyard town
  grave    = { leaves = 0.05, fog = 0.45, rain = 0.15 },
}

local maps = {
  LAKE_OF_RAGE = "storm", LAVENDER_TOWN = "grave",
}
for climate, ids in pairs({
  wood = "ROUTE_29 ROUTE_30 ROUTE_31 ROUTE_34 ROUTE_35 ROUTE_36 ROUTE_37 "
    .. "ROUTE_38 ROUTE_39 ROUTE_43 ROUTE_1 ROUTE_2 ROUTE_25 AZALEA_TOWN "
    .. "ECRUTEAK_CITY CHERRYGROVE_CITY VIRIDIAN_CITY NATIONAL_PARK "
    .. "NATIONAL_PARK_BUG_CONTEST",
  coast = "ROUTE_40 ROUTE_41 ROUTE_19 ROUTE_20 ROUTE_21 ROUTE_12 ROUTE_13 "
    .. "ROUTE_26 ROUTE_27 OLIVINE_CITY OLIVINE_PORT CIANWOOD_CITY "
    .. "VERMILION_CITY VERMILION_PORT CINNABAR_ISLAND BATTLE_TOWER_OUTSIDE",
  mountain = "ROUTE_33 ROUTE_42 ROUTE_44 ROUTE_45 ROUTE_46 ROUTE_3 ROUTE_4 "
    .. "ROUTE_9 ROUTE_10_NORTH ROUTE_10_SOUTH ROUTE_22 ROUTE_23 ROUTE_28 "
    .. "BLACKTHORN_CITY MOUNT_MOON_SQUARE SILVER_CAVE_OUTSIDE "
    .. "RUINS_OF_ALPH_OUTSIDE TIN_TOWER_ROOF",
}) do
  for id in ids:gmatch("%S+") do maps[id] = climate end
end

return {
  climates = climates,
  maps = maps,
  leaves = {
    ECRUTEAK_CITY = "autumn", ROUTE_37 = "autumn", ROUTE_38 = "autumn",
    ROUTE_42 = "autumn", TIN_TOWER_ROOF = "autumn",
    CHERRYGROVE_CITY = "petal",
  },
}
