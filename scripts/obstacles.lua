local C=require("scripts.constants")
local Categories=require("scripts.categories")
local Obstacles={}
function Obstacles.placeable(depot,ghost)
 return ghost.surface.can_place_entity{name=ghost.ghost_name,position=ghost.position,direction=ghost.direction,
  force=game.forces[depot.force_index],build_check_type=defines.build_check_type.ghost_revive}
end
-- Planned supports around an elevated rail ghost, nearest first. A support ghost
-- does not carry the rail: the train must build a real one before the rail.
function Obstacles.supports(depot,ghost)
 if not C.elevated_types[ghost.ghost_name] then return {} end
 local p=ghost.position
 local found=ghost.surface.find_entities_filtered{ghost_name=C.support,area={{p.x-16,p.y-16},{p.x+16,p.y+16}},force=game.forces[depot.force_index]}
 table.sort(found,function(a,b)
  local da=(a.position.x-p.x)^2+(a.position.y-p.y)^2
  local db=(b.position.x-p.x)^2+(b.position.y-p.y)^2
  if da~=db then return da<db end
  return a.unit_number<b.unit_number
 end)
 return found
end
function Obstacles.can_place(depot,ghost)
 if not (ghost and ghost.valid and ghost.type=="entity-ghost") then return false end
 if Obstacles.placeable(depot,ghost) then return true end
 return Categories.allowed(depot,C.support) and #Obstacles.supports(depot,ghost)>0
end
return Obstacles
