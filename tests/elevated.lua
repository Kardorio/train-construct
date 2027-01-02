-- Elevated plan: ground -> ramp -> elevated straights -> ramp -> ground, with the
-- supports the elevated rails need and one signal on the elevated track. With gap,
-- supports stand 20 tiles apart: the middle can only be built from the far one.
local C=require("scripts.constants")
local I=require("scripts.inventory")
local Obstacles=require("scripts.obstacles")
local Geometry=require("scripts.geometry")
local revive=I.revive
I.revive=function(d,ghost)
 local state=storage.ct_test
 local name=ghost.ghost_name
 if state and C.elevated_types[name] then
  assert(Obstacles.placeable(d,ghost),"Elevated rail attempted without support")
 end
 if state and C.accessory_types[name] then
  for _,node in ipairs(state.route) do assert(not node.ghost.valid,"Signal built before the rails, ramps and supports") end
 end
 if state and C.rail_types[name] then
  local joint=d.anchor.get_rail_end(d.direction).location.position
  assert(Geometry.rail_contact(d.head,joint) or Geometry.rail_contact(d.rear,joint),"Rail built without contact")
 end
 local entity,reason=revive(d,ghost)
 if state and entity and name==C.support then state.supports_built=(state.supports_built or 0)+1 end
 return entity,reason
end
local function extension(rail,name,heading)
 for _,direction in ipairs{0,1} do
  local ending=rail.get_rail_end(direction)
  if ending.location.direction==heading then
   for _,e in ipairs(ending.get_rail_extensions("rail")) do
    if e.name==name and e.direction%8==heading%8 then return e end
   end
  end
 end
 error("No "..name.." extension")
end
local function outward_end(rail,heading)
 for _,direction in ipairs{0,1} do
  if rail.get_rail_end(direction).location.direction==heading then return rail.get_rail_end(direction) end
 end
end
script.on_init(function()
 Runtime.initialize()
 assert(C.targets["rail-ramp"] and C.targets["rail-support"],"Elevated categories missing with elevated-rails enabled")
 game.speed=10
 local s=game.surfaces[1]
 s.request_to_generate_chunks({0,-60},8);s.force_generate_chunk_requests()
 for _,entity in pairs(s.find_entities_filtered{area={{-60,-220},{60,80}}}) do if entity.type~="character" then entity.destroy() end end
 local tiles={};for x=-60,60 do for y=-220,80 do tiles[#tiles+1]={name="concrete",position={x,y}} end end;s.set_tiles(tiles)
 local first
 for y=60,-70,-2 do
  local rail=s.create_entity{name="straight-rail",position={0,y},direction=defines.direction.north,force="player"}
  first=rail
 end
 local entity=s.create_entity{name=C.depot,position={6,0},force="player",raise_built=true}
 local d=assert(Runtime.on_built{entity=entity})
 assert(d.targets["rail-ramp"]==10 and d.targets["rail-support"]==40,"New depot lacks elevated targets")
 -- Lay the plan for real to learn native positions, then turn it into ghosts.
 local north=defines.direction.north
 local plan,supports={},{}
 local current=s.create_entity{name="rail-ramp",position=extension(first,"rail-ramp",north).position,direction=north,force="player"}
 plan[#plan+1]=current
 local signal
 for i=1,gap and 30 or 12 do
  local e=extension(current,"elevated-straight-rail",north)
  if gap then
   if i%10==4 then supports[#supports+1]=assert(s.create_entity{name=C.support,position=e.goal.position,direction=north,force="player"}) end
  elseif not s.can_place_entity{name=e.name,position=e.position,direction=e.direction,force="player"} then
   local support=s.create_entity{name=C.support,position=e.goal.position,direction=north,force="player"}
   assert(support,"Support placement failed")
   supports[#supports+1]=support
   assert(s.can_place_entity{name=e.name,position=e.position,direction=e.direction,force="player"},"Support does not carry the rail")
  end
  current=s.create_entity{name=e.name,position=e.position,direction=e.direction,force="player"}
  plan[#plan+1]=current
  if i==6 then local ending=outward_end(current,north);signal={ending.out_signal_location,ending.in_signal_location} end
 end
 assert(#supports>=2,"Plan needs at least two supports")
 local down
 for _,e in ipairs(outward_end(current,north).get_rail_extensions("rail")) do if e.name=="rail-ramp" then down=e end end
 current=s.create_entity{name="rail-ramp",position=down.position,direction=down.direction,force="player"}
 plan[#plan+1]=current
 for _=1,3 do
  local e=extension(current,"straight-rail",north)
  current=s.create_entity{name=e.name,position=e.position,direction=e.direction,force="player"}
  plan[#plan+1]=current
 end
 local route={}
 for _,support in ipairs(supports) do route[#route+1]={name=C.support,position=support.position,direction=support.direction} end
 for _,rail in ipairs(plan) do route[#route+1]={name=rail.name,position=rail.position,direction=rail.direction} end
 for i=#plan,1,-1 do plan[i].destroy() end
 for _,support in ipairs(supports) do support.destroy() end
 local ramps,elevated,ground=0,0,0
 for _,node in ipairs(route) do
  node.ghost=assert(s.create_entity{name="entity-ghost",inner_name=node.name,position=node.position,direction=node.direction,force="player"})
  Runtime.on_built{entity=node.ghost}
  if node.name=="rail-ramp" then ramps=ramps+1 elseif C.elevated_types[node.name] then elevated=elevated+1 elseif node.name=="straight-rail" then ground=ground+1 end
 end
 -- A two-way dead end needs both signals of the pair, or the train could not come back.
 local signals={}
 for _,spot in ipairs(signal) do
  local ghost=assert(s.create_entity{name="entity-ghost",inner_name="rail-signal",position=spot.position,direction=spot.direction,rail_layer=defines.rail_layer.elevated,force="player"})
  Runtime.on_built{entity=ghost};signals[#signals+1]={ghost=ghost,position=spot.position}
 end
 -- One support per trip forces a return for materials.
 d.targets={rail=40,["rail-ramp"]=2,["rail-support"]=1,["rail-signal"]=2,["rail-chain-signal"]=0,["train-stop"]=0}
 d.fuel_target=10
 local stock=entity.get_inventory(defines.inventory.chest)
 stock.insert{name="rail",count=100};stock.insert{name="coal",count=100}
 stock.insert{name="rail-ramp",count=2};stock.insert{name=C.support,count=#supports};stock.insert{name="rail-signal",count=2}
 storage.ct_test={id=d.id,route=route,signals=signals,supports=#supports,ramps=ramps,rails=elevated+ground}
 log("CT_TEST generated "..helpers.table_to_json{supports=#supports,ramps=ramps,elevated=elevated,ground=ground})
end)
script.on_event(defines.events.on_tick,function(event)
 if game.speed~=10 then game.speed=10 end
 if event.tick%30~=0 or not storage.ct_test then return end
 local state=storage.ct_test
 if state.done then return end
 local d=storage.ct.depots[state.id]
 assert(d,"Depot disappeared")
 if (d.refills or 0)>0 and not state.checkpoint then
  state.checkpoint=true
  game.auto_save("ct-midmission")
  log("CT_TEST checkpoint "..game.tick)
 end
 local remaining=0
 for _,node in ipairs(state.route) do if node.ghost.valid then remaining=remaining+1 end end
 local signals_left=0
 for _,signal in ipairs(state.signals) do if signal.ghost.valid then signals_left=signals_left+1 end end
 if remaining==0 and signals_left==0 and Runtime.factory.at_home(d) then
  local s=d.entity.surface
  for _,node in ipairs(state.route) do
   assert(s.find_entity(node.name,node.position),"Ghost vanished without its real entity: "..node.name)
  end
  for _,signal in ipairs(state.signals) do
   local real=s.find_entities_filtered{name="rail-signal",position=signal.position}[1]
   assert(real and real.rail_layer==defines.rail_layer.elevated,"Elevated signal missing or on the ground")
  end
  assert((d.refills or 0)>0,"Support shortage did not send the train home")
  assert(state.supports_built==state.supports,"Supports were not built by the train")
  local stock=d.entity.get_inventory(defines.inventory.chest);local cargo=I.cargo(d)
  local function total(name) return stock.get_item_count(name)+cargo.get_item_count(name)+d.recovery.get_item_count(name) end
  assert(total("rail")==100-state.rails,"Incorrect rail payment: "..total("rail"))
  assert(total("rail-ramp")==0 and total(C.support)==0 and total("rail-signal")==0,"Incorrect ramp, support or signal payment")
  assert(d.built==#state.route+2,"Wrong number of paid constructions: "..d.built)
  state.done=true
  log("CT_TEST SUCCESS lifecycle "..helpers.table_to_json{built=d.built,refills=d.refills,supports=state.supports_built})
  helpers.write_file("ct-engine-result.txt","CT ENGINE OK\n",false)
 elseif event.tick%1800==0 then
  log("CT_TEST progress "..helpers.table_to_json{tick=event.tick,state=d.state,arrival=d.arrival,message=d.message,remaining=remaining,signals=signals_left,missing=d.missing,head=d.head.position})
 end
end)
