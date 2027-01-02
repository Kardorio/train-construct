-- Elevated rails over a gap between two supports.
-- A rail can only be placed within the reach of a support, counted along the
-- rails that are already built. In a gap wider than about 20 tiles the rails
-- laid from this side end in the middle: the support on the far side does not
-- count before the rails next to it exist. Before, the train gave up
-- there ("blocked by ?"). It now places the far half first, from the other
-- support back towards itself. A ramp at the far end counts as a support and
-- is built first when it is still a ghost.
local C=require("scripts.constants")
local R=require("scripts.registry")
local Spans={}
local S,H="elevated-straight-rail","elevated-half-diagonal-rail"
local A,B="elevated-curved-rail-a","elevated-curved-rail-b"
local RAMP="rail-ramp"
-- Ghosts cannot be asked for their neighbours, so the geometry of the elevated
-- rails is written down here. By direction of a rail end: each rail that can
-- follow it (name, direction, its place and its far end relative to this end,
-- direction of the far end).
local NEXT={
 [0]={{A,0,0,-2,-1,-5,15},{A,2,0,-2,1,-5,1},{S,0,0,-1,0,-2,0},{RAMP,8,0,-8}},
 [1]={{A,10,1,-3,1,-5,0},{B,2,1,-2,3,-4,2},{H,2,1,-2,2,-4,1}},
 [2]={{B,10,2,-2,3,-4,1},{B,12,2,-2,4,-3,3},{S,2,1,-1,2,-2,2}},
 [3]={{A,12,3,-1,5,-1,4},{B,4,2,-1,4,-3,2},{H,4,2,-1,4,-2,3}},
 [4]={{A,4,2,0,5,-1,3},{A,6,2,0,5,1,5},{S,4,1,0,2,0,4},{RAMP,12,8,0}},
 [5]={{A,14,3,1,5,1,4},{B,6,2,1,4,3,6},{H,6,2,1,4,2,5}},
 [6]={{B,0,2,2,3,4,7},{B,14,2,2,4,3,5},{S,6,1,1,2,2,6}},
 [7]={{A,0,1,3,1,5,8},{B,8,1,2,3,4,6},{H,0,1,2,2,4,7}},
 [8]={{A,8,0,2,1,5,7},{A,10,0,2,-1,5,9},{S,0,0,1,0,2,8},{RAMP,0,0,8}},
 [9]={{A,2,-1,3,-1,5,8},{B,10,-1,2,-3,4,10},{H,2,-1,2,-2,4,9}},
 [10]={{B,2,-2,2,-3,4,9},{B,4,-2,2,-4,3,11},{S,2,-1,1,-2,2,10}},
 [11]={{A,4,-3,1,-5,1,12},{B,12,-2,1,-4,3,10},{H,4,-2,1,-4,2,11}},
 [12]={{A,12,-2,0,-5,1,11},{A,14,-2,0,-5,-1,13},{S,4,-1,0,-2,0,12},{RAMP,4,-8,0}},
 [13]={{A,6,-3,-1,-5,-1,12},{B,14,-2,-1,-4,-3,14},{H,6,-2,-1,-4,-2,13}},
 [14]={{B,6,-2,-2,-4,-3,13},{B,8,-2,-2,-3,-4,15},{S,6,-1,-1,-2,-2,14}},
 [15]={{A,8,-1,-3,-1,-5,0},{B,0,-1,-2,-3,-4,14},{H,0,-1,-2,-2,-4,15}},
}
-- Both ends of a rail by name and direction, from the same table.
local ENDS={}
for _,list in pairs(NEXT) do
 for _,n in ipairs(list) do
  if n[1]~=RAMP then
   local key=n[1]..":"..n[2]
   ENDS[key]=ENDS[key] or {}
   ENDS[key][#ENDS[key]+1]={x=n[5]-n[3],y=n[6]-n[4],direction=n[7]}
  end
 end
end
local REACH=32
-- The nearest planned rail beyond the gap that can be placed now, following
-- the planned track from the blocked ghost; nil when there is none.
-- placeable: the game's own placement check.
function Spans.far_side(owner,ghost,placeable)
 local ends=ENDS[ghost.ghost_name..":"..ghost.direction]
 if not ends then return end
 local surface=ghost.surface.index
 local origin=ghost.position
 local seen={[ghost.unit_number]=true}
 local queue,cursor={},1
 for _,e in ipairs(ends) do queue[#queue+1]={x=origin.x+e.x,y=origin.y+e.y,direction=e.direction} end
 while queue[cursor] do
  local at=queue[cursor];cursor=cursor+1
  for _,n in ipairs(NEXT[at.direction] or {}) do
   local record=R.lookup(owner,surface,n[1],{x=at.x+n[3],y=at.y+n[4]},n[2])
   if record and not seen[record.id] then
    seen[record.id]=true
    if placeable(record.entity) then return record end
    -- The planned track goes down to the ground at a ramp: nothing beyond it.
    local x,y=at.x+(n[5] or 0),at.y+(n[6] or 0)
    if n[1]~=RAMP and math.abs(x-origin.x)<=REACH and math.abs(y-origin.y)<=REACH then queue[#queue+1]={x=x,y=y,direction=n[7]} end
   end
  end
 end
end
return Spans
