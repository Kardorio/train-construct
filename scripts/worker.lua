local C=require("scripts.constants")
local G=require("scripts.geometry")
local I=require("scripts.inventory")
local R=require("scripts.registry")
local F=require("scripts.factory")
local Categories=require("scripts.categories")
local Tools=require("scripts.train-tools")
local Obstacles=require("scripts.obstacles")
local Legacy=require("scripts.legacy")
local W={}
local next_ghost,robot_stop,has_removals
local directions={defines.rail_direction.front,defines.rail_direction.back}
local connections={defines.rail_connection_direction.straight,defines.rail_connection_direction.left,defines.rail_connection_direction.right}
local function train(d) return d.head and d.head.valid and d.head.train end
local function guard(callback)
 storage.ct.mutating=true
 local ok,result=pcall(callback)
 storage.ct.mutating=false
 if not ok then error(result) end
 return result
end
function W.fleet_limit(d)
 if not F.conflict(d) then return false end
 W.pause(d)
 d.state="fleet-limit"
 for _,field in ipairs{"head","wagon","rear"} do
  local entity=d[field]
  local current=entity and entity.valid and entity.train
  if current and #current.passengers==0 then current.manual_mode=true;current.speed=0 end
 end
 return true
end
-- Work that fails is set aside for 30 seconds twice, then for ten minutes, while
-- the train does the rest. Start tries everything again at once.
local ATTEMPTS,SHORT_ASIDE,SET_ASIDE=3,1800,36000
local function aside(fails) return fails>=ATTEMPTS and SET_ASIDE or SHORT_ASIDE end
-- A rail ghost the train failed on: an obstacle it cannot remove, a support that
-- cannot be placed. Robots or the player may clear it meanwhile.
local function skipped(d,id)
 local entry=d.blocked_skip and d.blocked_skip[id]
 return entry~=nil and game.tick<entry.retry
end
local function skip_ghost(d,id)
 if not id or skipped(d,id) then return end
 d.blocked_skip=d.blocked_skip or {}
 for known in pairs(d.blocked_skip) do if not storage.ct.ghosts[known] then d.blocked_skip[known]=nil end end
 local entry=d.blocked_skip[id] or {fails=0}
 entry.fails=entry.fails+1;entry.retry=game.tick+aside(entry.fails)
 d.blocked_skip[id]=entry
end
-- station: target the depot stop by name instead of its rail, so the train
-- overview shows the station rather than coordinates. Only valid when the
-- train arrives in the stop's own direction.
local function drive(d,rail,direction,arrival,station)
 if W.fleet_limit(d) then return false end
 if not (rail and rail.valid and F.valid(d)) then F.damage(d);return false end
 if arrival=="build" then
  local option=next_ghost(d,rail,direction)
  if option and not Obstacles.can_place(d,option.record.entity) then skip_ghost(d,option.record.id);return W.obstructed(d) end
 end
 local t=train(d)
 guard(function()
  local record={temporary=false,wait_conditions={{type="time",compare_type="and",ticks=100000}}}
  if station and station.valid then record.station=station.backer_name
  else record.rail=rail;record.rail_direction=direction end
  t.schedule={current=1,records={record}}
  t.manual_mode=false
 end)
 d.auto_controlled=true;d.state="travelling";d.arrival=arrival;d.destination=rail;d.command_tick=game.tick
 return true
end
function W.home(d,reason)
 if W.fleet_limit(d) then return false end
 local goals=F.home_goals(d)
 if #goals==0 then F.damage(d);return false end
 d.return_reason=reason or "home"
 local result=game.train_manager.request_train_path{train=train(d),goals=goals,steps_limit=C.path_steps()}
 if not result.found_path then
  if (d.return_attempts or 0)>=4 then W.block(d,"no-path","return");return false end
  -- Ask the engine for the straight rails around the train and keep those it
  -- already travelled: reading every visited rail (thousands on a big base)
  -- froze the game each time the train looked for a place to reverse.
  local head=d.head.position
  local force=game.forces[d.force_index]
  local rails
  -- Elevated straight rails are places to reverse too.
  local types={"elevated-straight-rail"}
  for _,t in ipairs(C.straight_types) do types[#types+1]=t end
  for _,radius in ipairs{512} do
   rails={}
   for _,rail in pairs(d.head.surface.find_entities_filtered{position=head,radius=radius,type=types,force=force}) do
    local number=rail.unit_number
    if d.visited[number] then
     local p=rail.position
     rails[#rails+1]={rail=rail,distance=(p.x-head.x)^2+(p.y-head.y)^2,number=number}
    end
   end
   if #rails>=8 then break end
  end
  table.sort(rails,function(a,b)
   if a.distance~=b.distance then return a.distance<b.distance end
   return a.number<b.number
  end)
  -- One rail per segment: all rails between two switches or signals give the
  -- same answer, and the 24 nearest rails were often all on the one stretch
  -- the train stands on, where no reversal leads home.
  local candidates,seen,taken={},{},0
  for i=1,#rails do
   local rail=rails[i].rail
   local a=rail.get_rail_segment_end(defines.rail_direction.front).unit_number
   local b=rail.get_rail_segment_end(defines.rail_direction.back).unit_number
   local key=math.min(a,b)..":"..math.max(a,b)
   if not seen[key] then
    seen[key]=true;taken=taken+1
    for _,direction in ipairs(directions) do candidates[#candidates+1]={rail=rail,direction=direction} end
    if taken>=48 then break end
   end
  end
  d.return_search={candidates=candidates,cursor=1};d.state="return-search"
  train(d).manual_mode=true;d.auto_controlled=false
  return false
 end
 d.return_attempts=nil;d.blocked_return=nil;d.return_search=nil
 local goal=goals[result.goal_index]
 -- The first goal is the stop's own rail and direction; the mirrored one is not.
 return drive(d,goal.rail,goal.direction,d.return_reason,result.goal_index==1 and d.stop or nil)
end
function W.search_return(d)
 if train(d).speed~=0 or storage.ct.path_budget<=0 then return end
 local search=d.return_search
 local candidate=search and search.candidates[search.cursor]
 if not candidate then d.return_search=nil;W.block(d,"no-path","return");return end
 search.cursor=search.cursor+1
 if not candidate.rail.valid then return end
 local goals=F.home_goals(d)
 if #goals==0 then F.damage(d);return end
 storage.ct.path_budget=storage.ct.path_budget-1
 local reverse=game.train_manager.request_train_path{starts={{rail=candidate.rail,direction=1-candidate.direction}},goals=goals,steps_limit=C.path_steps()}
 if not reverse.found_path then return end
 local first=game.train_manager.request_train_path{train=train(d),goals={candidate},return_path=true,steps_limit=C.path_steps()}
 if not first.found_path or first.total_length<30 then return end
 d.return_attempts=(d.return_attempts or 0)+1;d.return_search=nil
 drive(d,candidate.rail,candidate.direction,"retreat")
end
function W.pause(d)
 Tools.clear(d)
 d.filters_pending=nil
 d.enabled=false;d.auto_controlled=false;d.return_search=nil;d.return_attempts=nil;d.blocked_return=nil
 local t=train(d)
 if t then t.manual_mode=true end
 F.release_claims(d)
 d.task=nil;d.resume_anchor=nil;d.state="paused"
end
local blocked_states={contact=true,obstacle=true,["no-path"]=true,placement=true}
function W.block(d,state,message)
 d.blocked_return=message=="return" and d.return_reason or nil
 d.state=state;d.message=message;d.retry_at=game.tick+300
 F.release_claims(d)
 local t=train(d)
 if t and t.speed==0 then t.manual_mode=true;d.auto_controlled=false end
end
local function halt(t)
 guard(function()
  t.manual_mode=true
  if t.valid then t.speed=0 end
 end)
end
function W.obstructed(d)
 local t=train(d)
 if t and (#t.passengers>0 or (t.manual_mode and t.speed~=0)) then W.pause(d);return false end
 if t then halt(t) end
 if not F.valid(d) then F.damage(d);return false end
 d.auto_controlled=false
 Tools.clear(d)
 W.block(d,"obstacle","obstacle")
 return false
end
function W.start(d)
 if W.fleet_limit(d) then return end
 if not F.valid(d) then F.damage(d);return end
 d.enabled=true;d.auto_controlled=false;d.retry_at=nil;d.message=nil;d.return_search=nil;d.return_attempts=nil;d.blocked_return=nil;d.frontier_checked=0;d.frontier_anchor=1
 d.blocked_skip=nil
 d.state=F.at_home(d) and "loading" or "idle"
 d.frontier_obstructed=nil
 -- A player who presses start wants everything tried again now.
 for _,job in pairs(d.pending or {}) do job.retry=nil;job.fails=nil;job.no_path=nil end
 if not Categories.any(d) then d.state="no-categories" end
end
function W.set_category(d,name,enabled)
 if C.targets[name]==nil or type(enabled)~="boolean" then return end
 Categories.initialize(d)
 if d.categories[name]==enabled then return end
 local running=d.enabled
 if running then W.pause(d) else F.release_claims(d);d.task=nil;d.resume_anchor=nil end
 d.categories[name]=enabled
 d.missing=nil;d.refill_mode=nil;d.arrival=nil;d.destination=nil;d.accessory=nil;d.removal=nil
 d.path_retry=nil;d.next_dispatch=game.tick;d.discovery=nil;d.discovery_revision=nil
 d.frontier_checked=0;d.frontier_anchor=1;d.frontier_revision=nil
 for id in pairs(d.pending) do
  local record=storage.ct.ghosts[id]
  if not (record and record.entity.valid and Categories.allowed(d,record.entity.ghost_name)) then d.pending[id]=nil end
 end
 storage.ct.policy_cursor=1
 d.filters_pending=running
 if running then d.enabled=true;d.state="filter-change" end
end
local function add_pending(d,record,rail,permit)
 if record and Categories.allowed(d,record.entity.ghost_name) and not d.pending[record.id] then
  d.pending[record.id]={id=record.id,rail=rail,permit=permit};d.accessory_wait=nil
 end
end
function W.visit(d,rail,discover_only)
 if not (rail and rail.valid) then return end
 if not discover_only then
  d.visited[rail.unit_number]=rail
  -- The network walk relies on the registry, already fed by events and scans.
  local p=rail.position
  for _,ghost in pairs(rail.surface.find_entities_filtered{area={{p.x-12,p.y-12},{p.x+12,p.y+12}},type="entity-ghost"}) do
   R.register(ghost)
  end
 end
 for _,direction in ipairs(directions) do
  local ending=rail.get_rail_end(direction)
  local locations={
   {ending.out_signal_location,direction},
   {ending.in_signal_location,1-direction},
   {ending.alternative_out_signal_location,direction},
   {ending.alternative_in_signal_location,1-direction}
  }
  for _,pair in ipairs(locations) do
   local p=pair[1]
   if p then
    for _,name in ipairs{"rail-signal","rail-chain-signal"} do
     add_pending(d,R.lookup(d.force_index,d.surface_index,name,p.position,p.direction),rail,pair[2])
    end
   end
  end
 end
 if rail.type=="straight-rail" or rail.type=="legacy-straight-rail" then
  local p=rail.position
  local slots
  if rail.direction==defines.direction.north or rail.direction==defines.direction.south then
   slots={{x=p.x+2,y=p.y,direction=defines.direction.north},{x=p.x-2,y=p.y,direction=defines.direction.south}}
  elseif rail.direction==defines.direction.east or rail.direction==defines.direction.west then
   slots={{x=p.x,y=p.y+2,direction=defines.direction.east},{x=p.x,y=p.y-2,direction=defines.direction.west}}
  end
  for _,slot in ipairs(slots or {}) do
   add_pending(d,R.lookup(d.force_index,d.surface_index,"train-stop",slot,slot.direction),rail,nil)
  end
 end
end
local function discover_accessories(d)
 local wanted=false
 for name in pairs(C.accessory_types) do if Categories.allowed(d,name) then wanted=true end end
 if not wanted then return end
 -- Starts from the accessory ghosts the registry already knows, never from a
 -- walk of the whole network: the cost follows the number of planned signals
 -- and stops, not the size of the railway. The rails the train lays find their
 -- own accessories at once; this pass is for those planned along older track.
 -- Restarted only for new accessory ghosts, at most every ten seconds, plus a
 -- safety pass every five minutes. Newest first, so what a player just planned is found right away.
 local revision=storage.ct.accessory_revision or 0
 local since=d.discovery_tick and game.tick-d.discovery_tick or 600
 if d.discovery and not d.discovery.ids then d.discovery=nil end
 if not d.discovery and since>=600 and (d.discovery_revision~=revision or since>=18000) then
  local ids={}
  for id,record in pairs(storage.ct.ghosts) do
   if not record.rail and record.owner==d.force_index and record.surface==d.surface_index and not d.pending[id] then ids[#ids+1]=id end
  end
  table.sort(ids,function(a,b) return a>b end)
  d.discovery={ids=ids,cursor=1,revision=revision,seen={}}
 end
 local scan=d.discovery
 if not scan then return end
 for _=1,4 do
  local id=scan.ids[scan.cursor]
  if not id then
   d.discovery_revision=scan.revision;d.discovery_tick=game.tick;d.discovery=nil;d.next_dispatch=game.tick
   return
  end
  scan.cursor=scan.cursor+1
  local record=storage.ct.ghosts[id]
  local ghost=record and record.entity
  if ghost and ghost.valid and not d.pending[id] and Categories.allowed(d,ghost.ghost_name) then
   -- Signals sit beside a rail end and stops two tiles from their rail; six
   -- tiles also covers the centre of long curves.
   local p=ghost.position
   for _,rail in pairs(ghost.surface.find_entities_filtered{area={{p.x-6,p.y-6},{p.x+6,p.y+6}},type=C.anchor_types,force=game.forces[d.force_index]}) do
    if not scan.seen[rail.unit_number] then scan.seen[rail.unit_number]=true;W.visit(d,rail,true) end
   end
  end
 end
end
local function claim(d,id)
 local owner=storage.ct.claims[id]
 if owner and owner~=d.id and storage.ct.depots[owner] then return false end
 storage.ct.claims[id]=d.id;return true
end
next_ghost=function(d,rail,direction)
 if not Categories.allowed(d,"rail") then return end
 local options={}
 for _,ext in ipairs(Legacy.extensions(rail.get_rail_end(direction))) do
  if C.rail_types[ext.name] and Categories.allowed(d,ext.name) then
   local record=R.lookup(d.force_index,d.surface_index,ext.name,ext.position,ext.direction)
   if record and (not storage.ct.claims[record.id] or storage.ct.claims[record.id]==d.id) then
    options[#options+1]={record=record,extension=ext}
   end
  end
 end
 table.sort(options,function(a,b)
  if (a.record.id==d.task)~=(b.record.id==d.task) then return a.record.id==d.task end
  return a.record.key<b.record.key
 end)
 return options[1]
end
-- At home the tank is already as full as the stock allows, so the trip is attempted anyway.
local function refuel_first(d,target)
 if F.at_home(d) or not I.trip_short(d,target) then return false end
 W.home(d,"refill")
 return true
end
local function forget_accessory_shortage(d)
 local m=d.missing
 if m and C.accessory_types[m.category or m.name] then d.missing=nil end
end
local function settle(d)
 for _,job in pairs(d.pending) do if job.early then job.early=nil;job.retry=nil end end
 if next(d.pending) or has_removals(d) then d.state="accessories"
 elseif not F.at_home(d) then forget_accessory_shortage(d);W.home(d,"home")
 else forget_accessory_shortage(d);d.next_dispatch=game.tick+300 end
end
-- Frontier ids sorted by straight distance from the nearer end of the train,
-- ties by id, so every machine sorts them the same way.
local function nearest_first(d,ids)
 local hp=d.head and d.head.valid and d.head.position
 if not hp then return ids end
 local rp=(d.rear and d.rear.valid) and d.rear.position or hp
 local distance={}
 for _,id in ipairs(ids) do
  local record=storage.ct.ghosts[id]
  local p=record and record.entity.valid and record.entity.position
  if p then
   distance[id]=math.min((p.x-hp.x)^2+(p.y-hp.y)^2,(p.x-rp.x)^2+(p.y-rp.y)^2)
  else distance[id]=math.huge end
 end
 local order={}
 for i,id in ipairs(ids) do order[i]=id end
 table.sort(order,function(a,b)
  if distance[a]~=distance[b] then return distance[a]<distance[b] end
  return a<b
 end)
 return order
end
local function dispatch(d)
 if not Categories.allowed(d,"rail") then return false end
 if game.tick<(d.path_retry or 0) then return false end
 if storage.ct.path_budget<=0 then return nil end
 local ids,revision=R.frontier_ids(d.force_index,d.surface_index)
 if #ids==0 then return false end
 if d.frontier_revision~=revision then
  d.frontier_revision=revision;d.frontier_checked=0;d.frontier_anchor=1;d.frontier_obstructed=nil
 end
 if d.frontier_total~=#ids then d.frontier_total=#ids;d.frontier_checked=0;d.frontier_anchor=1 end
 -- Each pass goes through the frontier nearest first, so the train finishes
 -- the work around it before crossing the map (in the order the ghosts were
 -- placed it jumped between far corners after every run).
 if (d.frontier_checked or 0)==0 and (d.frontier_anchor or 1)==1 then
  d.frontier_order=nearest_first(d,ids);d.frontier_cursor=1
 end
 local order=d.frontier_order or ids
 local candidates,goals={},{}
 local processed=0
 while processed<32 and (d.frontier_checked or 0)<#order and #goals<16 do
  if d.frontier_cursor>#order then d.frontier_cursor=1 end
  local id=order[d.frontier_cursor]
  local record=storage.ct.ghosts[id];local frontier=storage.ct.frontiers[id]
  local eligible=record and record.entity.valid and record.owner==d.force_index and record.surface==d.surface_index and frontier and
   (not storage.ct.claims[id] or storage.ct.claims[id]==d.id)
  if eligible and not Categories.allowed(d,record.entity.ghost_name) then eligible=false end
  if eligible and skipped(d,id) then eligible=false end
  if eligible and not Obstacles.can_place(d,record.entity) then
   -- Saves from older versions hold true here.
   if type(d.frontier_obstructed)~="table" then d.frontier_obstructed={} end
   d.frontier_obstructed[#d.frontier_obstructed+1]=id;eligible=false
  end
  local index=d.frontier_anchor or 1
  if eligible then
   while index<=#frontier.anchors and #goals<16 do
    local a=frontier.anchors[index];index=index+1
    if a.rail.valid then
     goals[#goals+1]={rail=a.rail,direction=a.direction}
     candidates[#candidates+1]={id=id,rail=a.rail,direction=a.direction}
    end
   end
  end
  if not eligible or index>#frontier.anchors then
   d.frontier_cursor=d.frontier_cursor+1;d.frontier_anchor=1
   d.frontier_checked=(d.frontier_checked or 0)+1;processed=processed+1
  else d.frontier_anchor=index;break end
 end
 local complete=d.frontier_checked>=#order
 local obstructed=d.frontier_obstructed
 if complete then d.frontier_checked=0;d.frontier_anchor=1 end
 if #goals==0 then
  if complete then
   d.frontier_obstructed=nil
   if obstructed then
    if type(obstructed)=="table" then for _,id in ipairs(obstructed) do skip_ghost(d,id) end end
    W.obstructed(d);return nil
   end
   return false
  end
  return nil
 end
 storage.ct.path_budget=storage.ct.path_budget-1
 local result=game.train_manager.request_train_path{train=train(d),goals=goals,return_path=false,steps_limit=C.path_steps()}
 if not result.found_path then
  if complete then d.path_retry=game.tick+300;return false end
  return nil
 end
 d.frontier_checked=0;d.frontier_anchor=1;d.path_retry=nil
 d.frontier_obstructed=nil
 local chosen=candidates[result.goal_index]
 if refuel_first(d,chosen.rail.position) then return nil end
 if not claim(d,chosen.id) then return nil end
 d.anchor=chosen.rail;d.direction=chosen.direction;d.task=chosen.id
 W.visit(d,d.anchor)
 return drive(d,d.anchor,d.direction,"build")
end
local function native_exit(d,full)
 return game.train_manager.request_train_path{train=train(d),goals=F.home_goals(d),return_path=full,steps_limit=C.path_steps()}
end
local function signal_safe(d,job)
 if not job.permit then return true end
 local record=storage.ct.ghosts[job.id or d.accessory]
 local paired=record and record.entity.valid and G.paired_signal(job.rail,record.entity,game.forces[d.force_index])
 if (d.state=="build" or (d.state=="travelling" and d.arrival=="build")) and #R.frontier_ids(d.force_index,d.surface_index)>0 then
  -- An unpaired signal can make its whole unfinished segment one-way.
  if not paired then return false end
 end
 local function allows(result)
 if not result.found_path then return false end
 for index,rail in ipairs(result.path or {}) do
  if rail==job.rail then
   local next_rail=result.path[index+1]
   if not next_rail then return true end
   local needed
   for _,direction in ipairs(directions) do
    for _,connection in ipairs(connections) do
     if rail.get_connected_rail{rail_direction=direction,rail_connection_direction=connection}==next_rail then needed=direction end
    end
   end
   if needed==nil or needed==job.permit then return true end
   return paired or false
  end
 end
 return true
 end
 if not allows(native_exit(d,true)) then return false end
 if (d.state=="build" or (d.state=="travelling" and d.arrival=="build")) and d.anchor and d.anchor.valid then
  local starts={}
  for _,goal in ipairs(F.home_goals(d)) do
   for _,direction in ipairs(directions) do starts[#starts+1]={rail=goal.rail,direction=direction} end
  end
  if #starts==0 then return false end
  local approach=game.train_manager.request_train_path{starts=starts,goals={{rail=d.anchor,direction=d.direction}},return_path=true,steps_limit=C.path_steps()}
  if not allows(approach) then return false end
 end
 return true
end
local finish_accessory
-- The item that would place this ghost, when the inventory holds it.
local function material(record,inventory,cache)
 if not inventory then return nil end
 if not cache then return I.cost(record.entity,inventory) end
 local key=record.entity.ghost_name..":"..record.entity.quality.name
 if cache[key]==nil then cache[key]=I.cost(record.entity,inventory) or false end
 return cache[key] or nil
end
-- Three failures in a row put an accessory aside for ten minutes. It stays
-- reserved for the train, which does the rest of its work meanwhile.
local function attempt_failed(job)
 job.fails=(job.fails or 0)+1
 job.retry=game.tick+aside(job.fails)
end
local function postponed(job)
 if not job.retry or game.tick>=job.retry then return false end
 -- New track may open the missing route: do not sleep through it.
 if job.no_path and job.no_path~=(storage.ct.rail_revision or 0) and game.tick>=(job.no_path_tick or 0)+300 then return false end
 return true
end
-- Standing on the rail an accessory belongs to is contact enough: a signal sits
-- at the rail joint, right on the edge of the lateral reach of the locomotive.
local function on_rail(d,rail)
 local t=train(d)
 if t.speed~=0 then return false end
 if d.arrival=="accessory" and d.destination==rail then return true end
 for _,under in ipairs(t.get_rails()) do if under==rail then return true end end
 return false
end
-- Signals marked for deconstruction on the train's force and surface. The train
-- mines them into the wagon like obstacles; robots may still take them first.
-- The game detaches a signal from its rail as soon as it is marked, so
-- get_connected_rails gives nothing: the rail is found by the place of the signal.
local signal_fields={"out_signal_location","in_signal_location","alternative_out_signal_location","alternative_in_signal_location"}
local function removal_rail(rec)
 if rec.rail and rec.rail.valid then return rec.rail end
 rec.rail=nil
 if rec.rail_check and game.tick<rec.rail_check then return end
 rec.rail_check=game.tick+600
 local e=rec.entity
 local p,layer=e.position,e.rail_layer
 local best,distance
 for _,rail in pairs(e.surface.find_entities_filtered{position=p,radius=6,type=C.track_types,force=e.force}) do
  for _,direction in ipairs(directions) do
   local ending=rail.get_rail_end(direction)
   for _,field in ipairs(signal_fields) do
    local place=ending[field]
    if place and place.rail_layer==layer then
     local value=G.distance(place.position,p)
     if value<0.35 and (not distance or value<distance or (value==distance and rail.unit_number<best.unit_number)) then best,distance=rail,value end
    end
   end
  end
 end
 rec.rail=best
 return best
end
local function removals(d)
 local out={}
 local list=storage.ct.removals
 if not list then return out end
 for id,rec in pairs(list) do
  local e=rec.entity
  if not (e and e.valid and e.to_be_deconstructed()) then list[id]=nil
  elseif e.force.index==d.force_index and e.surface.index==d.surface_index and Categories.allowed(d,e.name) and
   not (rec.retry and game.tick<rec.retry) then
   local rail=removal_rail(rec)
   if rail and rail.valid then out[#out+1]={id=id,rec=rec,entity=e,rail=rail} end
  end
 end
 return out
end
has_removals=function(d) return #removals(d)>0 end
-- Three failures in a row put a signal aside for ten minutes, like an accessory.
local function removal_failed(rec)
 rec.fails=(rec.fails or 0)+1
 rec.retry=game.tick+aside(rec.fails)
end
-- Returns true when the signal is gone, false to retry later.
local function remove_now(d,id)
 local list=storage.ct.removals
 local rec=list and list[id]
 if not rec then return true end
 local e=rec.entity
 if not (e and e.valid and e.to_be_deconstructed()) then list[id]=nil;return true end
 local cargo=I.cargo(d)
 if not cargo then rec.retry=game.tick+300;return false end
 if e.mine{inventory=cargo,force=false,raise_destroyed=true} then
  list[id]=nil;d.removed=(d.removed or 0)+1;return true
 end
 -- Wagon full: try again after the next visit home.
 rec.retry=game.tick+1800;return false
end
-- Returns true when a job started, nil to wait on the spot, false when nothing
-- can be done now, or "refill" when the depot stock holds the missing item.
local function accessory(d)
 local cargo,stock=I.cargo(d),I.stock(d)
 local lacking,available
 local aboard,stored={},{}
 local candidates={}
 local earliest
 for id,job in pairs(d.pending) do
  local record=storage.ct.ghosts[id]
  if not (record and record.entity.valid and job.rail.valid and Categories.allowed(d,record.entity.ghost_name)) then d.pending[id]=nil
  elseif postponed(job) then earliest=math.min(earliest or job.retry,job.retry)
  elseif not material(record,cargo,aboard) then
   -- Never drive to an accessory with nothing to place there.
   local cost=material(record,stock,stored)
   if not available and (cost or not lacking) then lacking=record;available=cost end
  elseif not storage.ct.claims[id] or storage.ct.claims[id]==d.id or not storage.ct.depots[storage.ct.claims[id]] then
   local position=record.entity.position
   candidates[#candidates+1]={id=id,job=job,distance=math.min(G.distance(position,d.head.position),G.distance(position,d.rear.position)),contact=G.side_contact(d.head,position) or G.side_contact(d.rear,position)}
  end
 end
 for _,r in ipairs(removals(d)) do
  local position=r.entity.position
  candidates[#candidates+1]={id=r.id,removal=true,job={rail=r.rail},distance=math.min(G.distance(position,d.head.position),G.distance(position,d.rear.position)),contact=G.side_contact(d.head,position) or G.side_contact(d.rear,position)}
 end
 table.sort(candidates,function(a,b)
  if a.contact~=b.contact then return a.contact end
  if a.distance~=b.distance then return a.distance<b.distance end
  if a.removal~=b.removal then return not a.removal end
  return a.id<b.id
 end)
 if #candidates==0 and lacking then
  local option=available or lacking.entity.ghost_prototype.items_to_place_this[1]
  d.missing={name=option.name,category=Categories.key(lacking.entity.ghost_name),quality=lacking.entity.quality.name,count=option.count}
  if available then return "refill" end
  return false
 end
 forget_accessory_shortage(d)
 if #candidates==0 then
  if earliest then d.accessory_wait=earliest;return nil end
  return false
 end
 d.accessory_wait=nil
 local first=candidates[1]
 if first.removal and first.contact and train(d).speed==0 then
  remove_now(d,first.id);return true
 end
 if first.contact and not first.removal and train(d).speed==0 and claim(d,first.id) then
  d.accessory=first.id;d.state="accessory";finish_accessory(d)
  return true
 end
 if storage.ct.path_budget<=0 then return nil end
 local goals,choices={},{}
 for i=1,math.min(8,#candidates) do
  local candidate=candidates[i]
  for _,direction in ipairs(directions) do
   goals[#goals+1]={rail=candidate.job.rail,direction=direction}
   choices[#choices+1]=candidate
  end
 end
 storage.ct.path_budget=storage.ct.path_budget-1
 local path=game.train_manager.request_train_path{train=train(d),goals=goals,shortest_path=true,steps_limit=C.path_steps()}
 if not path.found_path then
  for i=1,math.min(8,#candidates) do
   local c=candidates[i]
   if c.removal then
    local rec=storage.ct.removals[c.id]
    if rec then removal_failed(rec) end
   else
    local job=c.job
    attempt_failed(job);job.no_path=storage.ct.rail_revision or 0;job.no_path_tick=game.tick
   end
  end
  return nil
 end
 local chosen=choices[path.goal_index]
 if refuel_first(d,chosen.job.rail.position) then return nil end
 if chosen.removal then
  d.removal=chosen.id
  local goal=goals[path.goal_index]
  return drive(d,goal.rail,goal.direction,"removal")
 end
 if not claim(d,chosen.id) then return nil end
 d.accessory=chosen.id
 local goal=goals[path.goal_index]
 return drive(d,goal.rail,goal.direction,"accessory")
end
local function refill_rails(d)
 d.resume_anchor=d.anchor;d.resume_direction=d.direction;d.refill_mode="rails"
 W.home(d,"refill")
end
-- Removing obstacles or filling a tile is paid work like a rail: one step, then retry.
local function clear_step(d,ghost,contact)
 local done,why=Obstacles.clear(d,ghost)
 if done then d.cleared=(d.cleared or 0)+1;Tools.pulse(d,contact);return end
 if why=="materials" or why=="full" then refill_rails(d) else skip_ghost(d,d.task);W.obstructed(d) end
end
local function wagon_robots(d)
 local network=d.wagon and d.wagon.valid and d.wagon.logistic_network
 return network and network.all_construction_robots>0 and network
end
-- The wagon's robots only leave a stopped train: every N rails built, the train
-- stops and waits for them. N comes from a map setting, 0 never stops.
robot_stop=function(d)
 local every=settings.global["ct-robot-stop-rails"].value
 if every==0 then return false end
 d.robot_rails=(d.robot_rails or 0)+1
 if d.robot_rails<every or not wagon_robots(d) then return false end
 d.robot_rails=0
 halt(train(d))
 d.auto_controlled=false;d.state="robots";d.robot_since=game.tick
 return true
end
local function wait_robots(d)
 if game.tick<d.robot_since+C.robot_launch then return end
 local network=wagon_robots(d)
 if network and network.available_construction_robots<network.all_construction_robots and game.tick<d.robot_since+C.robot_wait then return end
 d.robot_since=nil
 if d.anchor and d.anchor.valid then drive(d,d.anchor,d.direction,"build") else d.state="idle" end
end
-- Return reserve: while the wagon holds no more rails than this and not enough to
-- lay all the planned track, the train checks every 20 rails whether it still has
-- a way home. With a way home it goes to load now, while the way is open; without
-- one it is in a fresh one-way branch and spends the reserve to close it. Capped
-- at half the rail target, so that it never goes home right after loading.
local RESERVE_STEP=20
local function return_reserve(d)
 local target=(d.targets and d.targets.rail) or 0
 return math.min(d.return_reserve or C.return_reserve,math.floor(target/2))
end
local function early_refill(d)
 local reserve=return_reserve(d)
 if reserve<=0 then return false end
 local cargo=I.cargo(d)
 if not cargo then return false end
 local rails=cargo.get_item_count("rail")
 if rails>reserve then d.reserve_checked=nil;return false end
 if rails==0 then return false end
 if d.reserve_checked and d.reserve_checked-rails<RESERVE_STEP then return false end
 if storage.ct.path_budget<=0 then return false end
 d.reserve_checked=rails
 if I.rails_planned(d)<=rails then return false end
 storage.ct.path_budget=storage.ct.path_budget-1
 if not native_exit(d,false).found_path then return false end
 d.reserve_checked=nil
 refill_rails(d)
 return true
end
local function build(d)
 if I.low_fuel(d) then refill_rails(d);return end
 if not (d.anchor and d.anchor.valid) then d.task=nil;d.state="idle";return end
 local option=next_ghost(d,d.anchor,d.direction)
 if not option then
  if d.task then storage.ct.claims[d.task]=nil end
  d.task=nil;d.state="idle";d.next_dispatch=game.tick+30
  return
 end
 if skipped(d,option.record.id) then
  if d.task then storage.ct.claims[d.task]=nil end
  d.task=nil;d.state="idle";d.next_dispatch=game.tick+30
  return
 end
 if not Obstacles.can_place(d,option.record.entity) then skip_ghost(d,option.record.id);W.obstructed(d);return end
 local ending=d.anchor.get_rail_end(d.direction)
 local contact=G.train_contact(d.head,d.rear,d.anchor,d.direction,ending.location.position)
 if not contact then
  W.block(d,"contact","rail");return
 end
 if early_refill(d) then return end
 if not claim(d,option.record.id) then d.state="idle";return end
 d.task=option.record.id
 local ghost=option.record.entity
 if C.elevated_types[ghost.ghost_name] and not Obstacles.placeable(d,ghost) then
  -- Planned supports nearby come first. With none left, this is a wide gap between
  -- two supports: the far half first, one rail per step, from the other support
  -- back towards the train.
  local near=Categories.allowed(d,C.support) and Obstacles.supports(d,ghost)[1]
  local far=not near and Obstacles.far_side(d,ghost)
  if far then
   if not Obstacles.placeable(d,far.entity) then clear_step(d,far.entity,contact);return end
   local built,why=I.revive(d,far.entity)
   if built then
    Tools.pulse(d,contact)
    R.unregister(far.id)
    if built.valid then W.visit(d,built);R.from_rail(built) end
    return
   end
   if why=="materials" then refill_rails(d);return end
  end
  -- One support per step; the rail is retried on the next worker tick.
  local support=Obstacles.supports(d,ghost)[1]
  if not (support and Categories.allowed(d,C.support)) then skip_ghost(d,d.task);W.obstructed(d);return end
  if not Obstacles.placeable(d,support) then clear_step(d,support,contact);return end
  local built,why=I.revive(d,support)
  if built then Tools.pulse(d,contact);return end
  if why=="materials" then refill_rails(d) else skip_ghost(d,d.task);W.obstructed(d) end
  return
 end
 if not Obstacles.placeable(d,ghost) then clear_step(d,ghost,contact);return end
 local real,reason=I.revive(d,ghost)
 if not real then
  if reason=="materials" then refill_rails(d)
  else skip_ghost(d,option.record.id);W.block(d,"obstacle","obstacle") end
  return
 end
 Tools.pulse(d,contact)
 R.unregister(option.record.id)
 -- A rail replaced by its mod while it was revived: the run goes on from
 -- whatever the mod built, found again by the next dispatch.
 if not real.valid then d.task=nil;d.state="idle";d.next_dispatch=game.tick+30;return end
 local direction=G.find_end(real,option.extension.goal)
 if not direction then W.block(d,"contact","rail");return end
 W.visit(d,real);R.from_rail(real)
 d.anchor=real;d.direction=direction;d.task=nil
 if robot_stop(d) then return end
 drive(d,real,direction,"build")
end
finish_accessory=function(d,moving)
 if I.low_fuel(d) then
  if not moving then d.refill_mode="accessories";W.home(d,"refill") end
  return
 end
 local id=d.accessory;local record=storage.ct.ghosts[id];local job=d.pending[id]
 if not (record and record.entity.valid and job and job.rail.valid and Categories.allowed(d,record.entity.ghost_name)) then d.pending[id]=nil;storage.ct.claims[id]=nil;d.state="accessories";return end
 if not (G.side_contact(d.head,record.entity.position) or G.side_contact(d.rear,record.entity.position) or on_rail(d,job.rail)) then
  attempt_failed(job);storage.ct.claims[id]=nil;d.state="accessories";d.message="accessory-contact";return
 end
 if not signal_safe(d,job) then
  -- While rails are being laid, an unpaired signal is only early, not failing:
  -- settle releases it as soon as the last rail is down.
  if not moving then attempt_failed(job)
  elseif d.arrival=="build" then job.retry=game.tick+1800;job.early=true
  else job.retry=game.tick+300 end
  storage.ct.claims[id]=nil;d.state="accessories";d.message="return";return
 end
 -- Signals and stops planned over water or a tree are cleared like rails, one
 -- step per call; the accessory is retried on the next one.
 if not Obstacles.placeable(d,record.entity) and Obstacles.clearance(d,record.entity) then
  local done,why=Obstacles.clear(d,record.entity)
  if done then d.cleared=(d.cleared or 0)+1;return end
  if why=="materials" or why=="full" then
   if moving then job.retry=game.tick+300 else d.refill_mode="accessories";W.home(d,"refill") end
  else attempt_failed(job);d.state="accessories" end
  return
 end
 local real,reason=I.revive(d,record.entity)
 if not real then
  if reason=="materials" then
   if moving then job.retry=game.tick+300 else d.refill_mode="accessories";W.home(d,"refill") end
  else attempt_failed(job);d.state="accessories" end
  return
 end
 if not real.valid then
  -- Replaced by its mod while it was revived: built, nothing left to check.
 elseif real.type=="train-stop" then
  if real.connected_rail~=job.rail then W.block(d,"contact","stop-binding");return end
 else
  -- At a switch the ends of several rails share the place of the signal, and
  -- the game may name another one than the rail the train came along.
  local correct=#real.get_connected_rails()>0
  if not correct then W.block(d,"contact","signal-binding");return end
 end
 R.unregister(id);d.pending[id]=nil;d.accessory=nil;d.state="accessories"
 local exit=native_exit(d,false)
 if not exit.found_path then W.block(d,"no-path","return") end
end
local function finish_removal(d)
 local id=d.removal;d.removal=nil;d.state="accessories"
 local rec=id and storage.ct.removals and storage.ct.removals[id]
 if not (rec and rec.entity and rec.entity.valid) then return end
 local p=rec.entity.position
 local rail=removal_rail(rec)
 local on=false
 if rail and rail.valid and train(d).speed==0 then
  for _,under in ipairs(train(d).get_rails()) do if under==rail then on=true;break end end
 end
 if not (on or G.side_contact(d.head,p) or G.side_contact(d.rear,p)) then removal_failed(rec);return end
 remove_now(d,id)
end
-- Marked signals beside the moving train are removed on the way.
local function pass_removals(d)
 for _,r in ipairs(removals(d)) do
  local p=r.entity.position
  if G.side_contact(d.head,p) or G.side_contact(d.rear,p) then remove_now(d,r.id);return end
 end
end
local function pass_accessory(d)
 local chosen
 for id,job in pairs(d.pending) do
  local record=storage.ct.ghosts[id]
  if record and record.entity.valid and Categories.allowed(d,record.entity.ghost_name) and job.rail.valid and not postponed(job) and
   (not storage.ct.claims[id] or storage.ct.claims[id]==d.id) and
   (G.side_contact(d.head,record.entity.position) or G.side_contact(d.rear,record.entity.position)) and (not chosen or id<chosen) and
   material(record,I.cargo(d)) then chosen=id end
 end
 if not chosen then return end
 local state,accessory=d.state,d.accessory
 claim(d,chosen);d.accessory=chosen
 local missing=d.missing
 finish_accessory(d,true)
 if d.state==state or d.state=="accessories" then d.state=state;d.accessory=accessory;d.missing=missing end
end
function W.motion(d)
 if not (d.enabled and d.auto_controlled and d.state=="travelling" and
  (d.arrival=="build" or d.arrival=="accessory") and F.valid(d)) then return end
 local t=train(d)
 if t.manual_mode or #t.passengers>0 then W.pause(d);return end
 if W.fleet_limit(d) then return end
 if d.arrival=="build" and d.anchor and d.anchor.valid then
  local option=next_ghost(d,d.anchor,d.direction)
  if option and not Obstacles.can_place(d,option.record.entity) then skip_ghost(d,option.record.id);W.obstructed(d);return end
  local joint=d.anchor.get_rail_end(d.direction).location.position
  if math.min(G.distance(d.head.position,joint),G.distance(d.rear.position,joint))<144 then
   if math.abs(t.speed)>C.work_speed then t.speed=t.speed<0 and -C.work_speed or C.work_speed end
   if t.speed~=0 and (G.rail_contact(d.head,joint) or G.rail_contact(d.rear,joint)) and next_ghost(d,d.anchor,d.direction) then build(d) end
  end
 end
end
function W.tick(d)
 if d.pending_removal then F.withdraw(d,d.refund);return end
 if W.fleet_limit(d) then return end
 if not F.valid(d) then F.damage(d);return end
 local t=train(d);d.train_id=t.id
 if #t.passengers>0 then if d.enabled then W.pause(d) end;return end
 if F.at_home(d) then
  local empty=I.unload_burnt(d)
  if not empty and d.enabled and d.state=="idle" then d.state="loading" end
 end
 if not d.enabled then return end
 if d.filters_pending then
  if t.speed~=0 then return end
  d.filters_pending=nil;W.start(d)
 end
 if not Categories.any(d) then d.state="no-categories";return end
 discover_accessories(d)
 if d.auto_controlled==nil then d.auto_controlled=d.state=="travelling" or d.state=="build" or d.state=="accessory" or d.state=="accessories" end
 if d.auto_controlled and t.manual_mode then W.pause(d);return end
 if d.auto_controlled and t.speed~=0 and (d.state=="build" or (d.state=="travelling" and (d.arrival=="build" or d.arrival=="accessory" or d.arrival=="removal"))) then
  pass_accessory(d)
  if d.state~="travelling" and d.state~="build" then return end
  pass_removals(d)
 end
 if blocked_states[d.state] then
  if not d.retry_at then W.block(d,d.state,d.message) end
  if game.tick>=d.retry_at then
   d.retry_at=nil;d.task=nil;d.path_retry=nil;d.next_dispatch=game.tick
   -- Only heading home for lack of work: look for work again first. Track that
   -- was extended meanwhile may be the way out of an unfinished branch.
   if d.blocked_return=="home" then d.blocked_return=nil;d.state="idle"
   elseif d.blocked_return then
    local reason=d.blocked_return;d.blocked_return=nil;W.home(d,reason)
   else d.state="idle" end
  end
  return
 end
 if d.state=="travelling" then
  if game.tick-d.command_tick<20 or t.speed~=0 then return end
  if t.state==defines.train_state.no_path or t.state==defines.train_state.path_lost then
   W.block(d,"no-path",(d.arrival=="home" or d.arrival=="refill" or d.arrival=="retreat") and "return" or "route");return
  end
  if t.state~=defines.train_state.wait_station then return end
  if d.arrival=="build" then d.state="build"
  elseif d.arrival=="accessory" then d.state="accessory"
  elseif d.arrival=="removal" then finish_removal(d)
  elseif d.arrival=="retreat" then W.home(d,d.return_reason)
  elseif d.arrival=="refill" then
   if not F.at_home(d) then W.block(d,"placement","home");return end
   d.refills=(d.refills or 0)+1;d.state="loading"
  else d.state="loading";d.home_idle=true end
 elseif d.state=="return-search" then W.search_return(d)
 elseif d.state=="loading" then
  if not F.at_home(d) then W.home(d,"home");return end
  I.load(d)
  if I.ready(d) then
   if d.refill_mode=="rails" and d.resume_anchor and d.resume_anchor.valid then
    d.refill_mode=nil;drive(d,d.resume_anchor,d.resume_direction,"build");d.resume_anchor=nil
   elseif d.refill_mode=="accessories" then d.refill_mode=nil;d.state="accessories"
   else d.state="idle";d.next_dispatch=game.tick end
  end
 elseif d.state=="build" then build(d)
 elseif d.state=="robots" then wait_robots(d)
 elseif d.state=="accessory" then finish_accessory(d)
 elseif d.state=="accessories" then
  local rails=dispatch(d)
  if rails==nil or rails then return end
  local result=accessory(d)
  if result=="refill" then
   d.refill_mode="accessories"
   if F.at_home(d) then d.state="loading" else W.home(d,"refill") end
  elseif result==false or (result==nil and d.accessory_wait and d.accessory_wait-game.tick>600) then
   -- Nothing to do before a while: wait at the depot, not on the main line.
   if F.at_home(d) then d.state="idle" else W.home(d,"home") end
   d.next_dispatch=game.tick+300
  end
 elseif d.state=="idle" then
  if game.tick<(d.next_dispatch or 0) or game.tick<(d.path_retry or 0) then return end
  local dispatched=dispatch(d)
  if dispatched==nil then return end
  if not dispatched then
   -- Accessories already known start at once; only going home waits for the
   -- registry to finish looking for rails to extend.
   if not next(d.pending) and not has_removals(d) and storage.ct.dirty[storage.ct.dirty_head] then d.next_dispatch=game.tick+60;return end
   settle(d)
  end
 end
end
-- Diagnostic timings of the internal steps, see scripts/profile.lua.
local P=require("scripts.profile")
drive=P.wrap("drive",drive);discover_accessories=P.wrap("discover_accessories",discover_accessories)
next_ghost=P.wrap("next_ghost",next_ghost)
dispatch=P.wrap("dispatch",dispatch);native_exit=P.wrap("native_exit",native_exit)
signal_safe=P.wrap("signal_safe",signal_safe);accessory=P.wrap("accessory",accessory)
build=P.wrap("build",build);finish_accessory=P.wrap("finish_accessory",finish_accessory)
pass_accessory=P.wrap("pass_accessory",pass_accessory)
return W
