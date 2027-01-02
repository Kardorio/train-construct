-- Legacy rails: the rails of Factorio 1.1, still common in blueprints.
-- The game builds their ghosts and joins them to new rails, but it never names
-- them as the next rail of a track (LuaRailEnd.get_rail_extensions only offers
-- new rails), so the train passed them by. Their geometry is
-- written down here, taken from 240 000 rail ends of a real base.
local Legacy={}
local S,V="legacy-straight-rail","legacy-curved-rail"
-- By direction of a rail end: each legacy rail that can follow it (name,
-- direction, its place relative to this end). On a diagonal two straight rails
-- are listed; only one of them fits the 2x2 rail grid, see below.
local NEXT={
 [0]={{S,0,0,-1},{V,0,-1,-4},{V,2,1,-4}},
 [2]={{S,6,0,-1},{S,14,1,0},{V,10,2,-3},{V,12,3,-2}},
 [4]={{S,4,1,0},{V,4,4,-1},{V,6,4,1}},
 [6]={{S,2,0,1},{S,10,1,0},{V,0,2,3},{V,14,3,2}},
 [8]={{S,0,0,1},{V,8,1,4},{V,10,-1,4}},
 [10]={{S,6,-1,0},{S,14,0,1},{V,2,-2,3},{V,4,-3,2}},
 [12]={{S,4,-1,0},{V,12,-4,1},{V,14,-4,-1}},
 [14]={{S,2,-1,0},{S,10,0,-1},{V,6,-3,-2},{V,8,-2,-3}},
}
-- The ends of a rail by name and direction, from the same table.
local ENDS={}
for direction,list in pairs(NEXT) do
 for _,n in ipairs(list) do
  local key=n[1]..":"..n[2]
  ENDS[key]=ENDS[key] or {}
  ENDS[key][#ENDS[key]+1]={x=-n[3],y=-n[4],direction=(direction+8)%16,from=direction}
 end
end
local present=prototypes and prototypes.entity[S]~=nil and prototypes.entity[V]~=nil
-- Straight legacy rails look the same turned by 180 degrees.
function Legacy.direction(name,direction)
 if name==S and (direction==8 or direction==12) then return direction-8 end
 return direction
end
-- The rails that can follow a rail end: what the game offers, then the legacy
-- rails in the same form (name, position, direction, goal).
function Legacy.extensions(ending)
 local out=ending.get_rail_extensions("rail")
 local at=ending.location
 local list=present and at.rail_layer==defines.rail_layer.ground and NEXT[at.direction]
 if not list then return out end
 for _,n in ipairs(list) do
  local x,y=at.position.x+n[3],at.position.y+n[4]
  -- Centres of straight rails lie on odd tiles, those of curves on even ones.
  if x%2==(n[1]==S and 1 or 0) and y%2==(n[1]==S and 1 or 0) then
   for _,e in ipairs(ENDS[n[1]..":"..n[2]]) do
    if e.from~=at.direction then
     out[#out+1]={name=n[1],position={x=x,y=y},direction=n[2],
      goal={position={x=x+e.x,y=y+e.y},direction=e.direction,rail_layer=at.rail_layer}}
    end
   end
  end
 end
 return out
end
return Legacy
