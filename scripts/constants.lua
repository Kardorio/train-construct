local C={
 depot="ct-construction-depot", locomotive="ct-construction-locomotive",
 module="ct-construction-module", stock="ct-depot-stock", rail="ct-depot-rail", connector="ct-depot-connector",
 wagon="ct-construction-wagon", stop="ct-depot-stop", interval=10,
 rail_types={["straight-rail"]=true,["half-diagonal-rail"]=true,["curved-rail-a"]=true,["curved-rail-b"]=true,["ct-depot-rail"]=true,["ct-depot-connector"]=true,
  ["rail-ramp"]=true,["elevated-straight-rail"]=true,["elevated-half-diagonal-rail"]=true,["elevated-curved-rail-a"]=true,["elevated-curved-rail-b"]=true},
 elevated_types={["elevated-straight-rail"]=true,["elevated-half-diagonal-rail"]=true,["elevated-curved-rail-a"]=true,["elevated-curved-rail-b"]=true},
 accessory_types={["rail-signal"]=true,["rail-chain-signal"]=true,["train-stop"]=true},
 support="rail-support",
 targets={rail=400,["rail-signal"]=50,["rail-chain-signal"]=50,["train-stop"]=10},
 fuel_target=50, work_speed=0.12, epsilon=1/256
}
C.track_types={"straight-rail","half-diagonal-rail","curved-rail-a","curved-rail-b","rail-ramp",
 "elevated-straight-rail","elevated-half-diagonal-rail","elevated-curved-rail-a","elevated-curved-rail-b"}
-- Ramps and supports only exist with the elevated-rails mod; the mod set is fixed for a save.
if prototypes and prototypes.item["rail-ramp"] and prototypes.item["rail-support"] then
 C.targets["rail-ramp"]=10;C.targets["rail-support"]=40
end
return C
