-- Signals and stops after the rails: promptness, missing items, track laid by a
-- player, legacy track and tight bends, on real trains and real entities.
local C=require("scripts.constants")
local I=require("scripts.inventory")
local G=require("scripts.geometry")
local Fixture=require("test-fixtures.rail_loop")
local F=Runtime.factory
local north,south=defines.direction.north,defines.direction.south
local topological=0
-- Stopped train, axis window refused: every rail goes through the engine's train ends.
if fallback_only then Runtime.worker.motion=function() end;G.rail_contact=function() return nil end end
local contact=G.train_contact
G.train_contact=function(head,rear,anchor,direction,joint)
 local result=contact(head,rear,anchor,direction,joint)
 if result and not (G.rail_contact(head,joint) or G.rail_contact(rear,joint)) then topological=topological+1 end
 return result
end
local function ghost(s,name,position,direction)
 local entity=assert(s.create_entity{name="entity-ghost",inner_name=name,position=position,direction=direction,force="player"})
 Runtime.on_built{entity=entity}
 return entity
end
script.on_init(function()
 Runtime.initialize();game.speed=10
 local s=game.surfaces[1]
 s.request_to_generate_chunks({0,0},8);s.force_generate_chunk_requests()
 for _,e in pairs(s.find_entities_filtered{area={{-245,-245},{245,245}}}) do e.destroy() end
 local tiles={};for x=-230,230 do for y=-230,230 do tiles[#tiles+1]={name="grass-1",position={x,y}} end end;s.set_tiles(tiles)
 local first,last
 for y=-70,60,2 do local rail=s.create_entity{name="straight-rail",position={0,y},direction=0,force="player"};first=first or rail;last=rail end
 local d=assert(Runtime.on_built{entity=s.create_entity{name=C.depot,position={6,0},force="player"}})
 d.targets={rail=400,["rail-signal"]=5,["rail-chain-signal"]=5,["train-stop"]=5};d.fuel_target=50
 -- No chain signal at all in the stock.
 for name,count in pairs{rail=800,coal=400,["rail-signal"]=5,["train-stop"]=5} do I.stock(d).insert{name=name,count=count} end
 -- A long career: thousands of rails already travelled.
 for x=140,218,2 do for y=-80,78,2 do
  local rail=s.create_entity{name="straight-rail",position={x,y},direction=0,force="player"}
  d.visited[rail.unit_number]=rail
 end end
 local route,accessories=Fixture.loop(s,last,Fixture.outward(last,south),1)
 for _,node in ipairs(route) do Runtime.on_built{entity=node.ghost} end
 local by={}
 for _,node in ipairs(accessories) do Runtime.on_built{entity=node.ghost};by[node.name]=node.ghost end
 storage.ct_accessories={id=d.id,phase="rails",route=route,signal=by["rail-signal"],chain=by["rail-chain-signal"],first=first}
end)
local function next_phase(state,name) state.phase=name;state.since=game.tick;log("CT_TEST accessories-phase "..name.." "..game.tick) end
script.on_event(defines.events.on_tick,function(event)
 local state=storage.ct_accessories
 if not state or state.done or event.tick%10~=0 then return end
 local d=assert(storage.ct.depots[state.id]);local s=game.surfaces[1]
 assert(event.tick<30000,"Accessory scenario stuck in "..state.phase.." "..d.state.." "..tostring(d.message))
 if event.tick%1800==0 then log("CT_TEST accessories-progress "..helpers.table_to_json{tick=event.tick,phase=state.phase,state=d.state,message=d.message,arrival=d.arrival,built=d.built,head=d.head.position,topological=topological}) end
 if state.phase=="rails" then
  for _,node in ipairs(state.route) do if node.ghost.valid then return end end
  next_phase(state,"signal")
 elseif state.phase=="signal" then
  if not state.left and (not state.signal.valid or (d.state=="travelling" and d.arrival=="accessory")) then
   state.left=true;log("CT_TEST accessories-delay "..event.tick-state.since)
   assert(event.tick-state.since<=180,"Train idled after the last rail: "..event.tick-state.since)
  end
  if state.signal.valid or not F.at_home(d) or d.state~="idle" then return end
  assert(state.chain.valid and state.chain.force~=game.forces.player,"Missing chain signal lost its reservation")
  assert(d.missing and d.missing.name=="rail-chain-signal","Missing chain signal not reported")
  next_phase(state,"missing")
 elseif state.phase=="missing" then
  assert(F.at_home(d) and d.head.train.speed==0,"Train left without the missing signal")
  if event.tick-state.since<1200 then return end
  game.auto_save("ct-midmission")
  I.stock(d).insert{name="rail-chain-signal",count=1}
  next_phase(state,"delivered")
 elseif state.phase=="delivered" then
  if state.chain.valid or not F.at_home(d) then return end
  -- Planned long after the track was built and travelled.
  state.late=ghost(s,"train-stop",{3,31},north)
  next_phase(state,"late")
 elseif state.phase=="late" then
  if state.late.valid or not F.at_home(d) then return end
  assert(event.tick-state.since<3600,"Accessory planned along old track found too late")
  local p=state.first.position
  state.hand={x=p.x,y=p.y-2}
  state.stub=ghost(s,"train-stop",{p.x+2,p.y-2},north)
  next_phase(state,"hand")
 elseif state.phase=="hand" then
  if event.tick-state.since<900 then return end
  if state.stub.valid and not state.hand_rail then
   assert(not next(d.pending),"Accessory without a rail was scheduled")
   state.hand_rail=assert(s.create_entity{name="straight-rail",position=state.hand,direction=0,force="player"})
   Runtime.on_built{entity=state.hand_rail}
   assert(next(d.pending),"Rail laid by a player hid its planned stop")
  end
  if state.stub.valid or not F.at_home(d) then return end
  local gone=s.find_entity("straight-rail",{141,1});local id=gone.unit_number
  assert(d.visited[id]);gone.destroy{raise_destroy=true}
  assert(not d.visited[id],"Removed rail still remembered")
  -- Legacy track extended by planned rails that weave through short bends.
  local legacy=assert(s.create_entity{name="legacy-straight-rail",position={state.hand.x,state.hand.y-2},direction=0,force="player"})
  local current,ending=legacy,Fixture.outward(legacy,north)
  local plan={}
  for _,turn in ipairs{1,1,-1,-1,-1,-1,1,1,1,-1,1,-1,1} do
   local options=current.get_rail_end(ending).get_rail_extensions("rail")
   table.sort(options,function(a,b) return a.name<b.name end)
   local chosen
   for _,o in ipairs(options) do
    local delta=(o.goal.direction-current.get_rail_end(ending).location.direction+8)%16-8
    if delta*turn>0 and not chosen then chosen=o end
   end
   assert(chosen,"No extension from "..current.name)
   local rail=assert(s.create_entity{name=chosen.name,position=chosen.position,direction=chosen.direction,force="player"})
   plan[#plan+1]={name=rail.name,position=rail.position,direction=rail.direction,real=rail}
   ending=assert(G.find_end(rail,chosen.goal));current=rail
  end
  for _,node in ipairs(plan) do node.real.destroy();node.real=nil end
  for _,node in ipairs(plan) do node.ghost=ghost(s,node.name,node.position,node.direction) end
  state.bends=plan;next_phase(state,"bends")
 elseif state.phase=="bends" then
  for _,node in ipairs(state.bends) do if node.ghost.valid then return end end
  if not F.at_home(d) then return end
  assert(not fallback_only or topological>0,"Train ends were never used")
  state.done=true
  log("CT_TEST accessories-contacts topological="..topological)
  log("CT_TEST SUCCESS lifecycle accessories: prompt, missing item, late and hand-laid track, legacy bends")
  helpers.write_file("ct-engine-result.txt","CT ACCESSORIES OK\n",false)
 end
end)
