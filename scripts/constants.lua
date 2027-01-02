local C={
 depot="ct-construction-depot", locomotive="ct-construction-locomotive",
 module="ct-construction-module", signals="ct-depot-signals", radar="ct-train-radar", stock="ct-depot-stock", rail="ct-depot-rail", connector="ct-depot-connector",
 wagon="ct-construction-wagon", stop="ct-depot-stop", interval=10,
 rail_types={["straight-rail"]=true,["half-diagonal-rail"]=true,["curved-rail-a"]=true,["curved-rail-b"]=true,["ct-depot-rail"]=true,["ct-depot-connector"]=true,
  ["rail-ramp"]=true,["elevated-straight-rail"]=true,["elevated-half-diagonal-rail"]=true,["elevated-curved-rail-a"]=true,["elevated-curved-rail-b"]=true},
 elevated_types={["elevated-straight-rail"]=true,["elevated-half-diagonal-rail"]=true,["elevated-curved-rail-a"]=true,["elevated-curved-rail-b"]=true},
 accessory_types={["rail-signal"]=true,["rail-chain-signal"]=true,["train-stop"]=true},
 support="rail-support", landfill="landfill", explosive="cliff-explosives",
 -- Loaded up to their target but never awaited at departure: a shortage at the
 -- site sends the train back for the exact missing item.
 optional={landfill=true,["cliff-explosives"]=true},
 targets={rail=500,["rail-signal"]=50,["rail-chain-signal"]=50,["train-stop"]=10},
 return_reserve=150, fuel_target=50, work_speed=0.12, epsilon=1/256,
 -- A personal roboport does not see every ghost in range at once: robots get two
 -- seconds to leave the stopped wagon, then up to a minute to come back.
 robot_launch=120, robot_wait=3600
}
C.track_types={"straight-rail","half-diagonal-rail","curved-rail-a","curved-rail-b","rail-ramp",
 "elevated-straight-rail","elevated-half-diagonal-rail","elevated-curved-rail-a","elevated-curved-rail-b"}
-- Track the train can start from. Rails kept from a save older than 2.0 (and
-- blueprints made with them) are built like new ones: their ghosts join new
-- rails, see legacy.lua, so they are rail_types too.
C.anchor_types={};C.straight_types={"straight-rail"};C.legacy_types={};C.legacy_rails={}
for _,kind in ipairs(C.track_types) do C.anchor_types[#C.anchor_types+1]=kind end
if prototypes and prototypes.entity then
 local present={["legacy-straight-rail"]=false,["legacy-curved-rail"]=false}
 for name,prototype in pairs(prototypes.entity) do
  if present[prototype.type]~=nil then present[prototype.type]=true;C.legacy_rails[name]=true;C.rail_types[name]=true end
 end
 for _,kind in ipairs{"legacy-straight-rail","legacy-curved-rail"} do
  if present[kind] then C.legacy_types[#C.legacy_types+1]=kind;C.anchor_types[#C.anchor_types+1]=kind end
 end
 if present["legacy-straight-rail"] then C.straight_types[2]="legacy-straight-rail" end
end
-- A search ends by itself once the reachable network is exhausted; a limit below
-- the size of the network makes far work look unreachable.
function C.path_steps() return settings.global["ct-path-steps"].value end
-- Ramps and supports only exist with the elevated-rails mod; the mod set is fixed for a save.
if prototypes and prototypes.item["rail-ramp"] and prototypes.item["rail-support"] then
 C.targets["rail-ramp"]=10;C.targets["rail-support"]=40
end
-- Trees and rocks need nothing; planned tiles and cliffs consume their item.
if prototypes and prototypes.item[C.landfill] then C.targets[C.landfill]=200 end
if prototypes and prototypes.item[C.explosive] then C.targets[C.explosive]=10 end
return C
