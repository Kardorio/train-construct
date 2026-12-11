if mods.pycoalprocessing or mods.pyindustry then
 require("prototypes.pyanodon")
end
-- Grid mods usually patch the vanilla rolling stock after our copies were made:
-- their grid replaces ours, so their train equipment fits.
for kind,pair in pairs{locomotive={"locomotive","ct-construction-locomotive"},["cargo-wagon"]={"cargo-wagon","ct-construction-wagon"}} do
 local vanilla,own=data.raw[kind][pair[1]],data.raw[kind][pair[2]]
 if vanilla and own and vanilla.equipment_grid then own.equipment_grid=vanilla.equipment_grid end
end
