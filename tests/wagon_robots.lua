local C=require("scripts.constants")
local I=require("scripts.inventory")
local Fixture=require("test-fixtures.rail_loop")
local F=Runtime.factory
script.on_init(function()
 Runtime.initialize();game.speed=10
 local s=game.surfaces[1]
 s.request_to_generate_chunks({0,0},8);s.force_generate_chunk_requests()
 for _,e in pairs(s.find_entities_filtered{area={{-245,-245},{245,245}}}) do e.destroy() end
 local tiles={};for x=-230,230 do for y=-230,230 do tiles[#tiles+1]={name="grass-1",position={x,y}} end end;s.set_tiles(tiles)
 local last
 for y=-70,60,2 do last=s.create_entity{name="straight-rail",position={0,y},direction=0,force="player"} end
 local d=assert(Runtime.on_built{entity=s.create_entity{name=C.depot,position={6,0},force="player"}})
 assert(d.wagon.grid and d.wagon.grid.prototype.name=="medium-equipment-grid","Construction wagon has no native grid")
 assert(d.wagon.prototype.allow_robot_dispatch_in_automatic_mode,"Wagon robots cannot leave an automatic train")
 d.wagon.grid.put{name="fission-reactor-equipment"};d.wagon.grid.put{name="personal-roboport-equipment"};d.wagon.grid.put{name="personal-roboport-equipment"}
 d.targets={rail=400,["rail-signal"]=0,["rail-chain-signal"]=0,["train-stop"]=0};d.fuel_target=10
 for name,count in pairs{rail=500,coal=100,["small-electric-pole"]=100,["construction-robot"]=20} do I.stock(d).insert{name=name,count=count} end
 local route=Fixture.loop(s,last,Fixture.outward(last,defines.direction.south),1)
 local poles={}
 for i,node in ipairs(route) do
  if i%8==4 then
   for _,offset in ipairs{{4,0},{-4,0},{0,4},{0,-4}} do
    local at={node.position.x+offset[1],node.position.y+offset[2]}
    if s.can_place_entity{name="small-electric-pole",position=at,force="player",build_check_type=defines.build_check_type.ghost_place}
     and s.count_entities_filtered{position=at,radius=3,type={"entity-ghost","straight-rail","curved-rail-a","curved-rail-b","half-diagonal-rail"}}==0 then
     poles[#poles+1]=assert(s.create_entity{name="entity-ghost",inner_name="small-electric-pole",position=at,force="player"});break
    end
   end
  end
 end
 assert(#poles>=4,"Too few pole ghosts beside the route")
 for _,node in ipairs(route) do Runtime.on_built{entity=node.ghost} end
 settings.global["ct-robot-stop-rails"]={value=3}
 storage.ct_robots_test={id=d.id,poles=poles,total=#route,stops=0}
end)
script.on_event(defines.events.on_tick,function(event)
 local state=storage.ct_robots_test
 if not state or state.done then return end
 local d=assert(storage.ct.depots[state.id])
 if d.state=="robots" then
  assert(d.head.train.speed==0,"Train moved while waiting for its robots")
  if not state.waiting then state.waiting=true;state.stops=state.stops+1 end
 else state.waiting=false end
 if event.tick%30~=0 then return end
 assert(event.tick<30000,"Robot stops did not finish the route")
 if not state.checkpoint and d.built>=12 then state.checkpoint=true;game.auto_save("ct-midmission") end
 if d.built==state.total and F.at_home(d) and not state.waiting then
  assert(state.stops>=3,"Train never stopped for its robots")
  local left=0
  for _,ghost in ipairs(state.poles) do if ghost.valid then left=left+1;log("CT_TEST pole left at "..helpers.table_to_json(ghost.position)) end end
  assert(left==0,"Wagon robots left "..left.." of "..#state.poles.." poles unbuilt")
  assert(I.cargo(d).get_item_count("small-electric-pole")+I.stock(d).get_item_count("small-electric-pole")==100-#state.poles,"Poles lost or duplicated")
  state.done=true
  helpers.write_file("ct-engine-result.txt","CT ENGINE OK\n",false)
  log("CT_TEST SUCCESS lifecycle wagon robots: "..state.stops.." robot stops, "..#state.poles.." poles built")
 end
 if event.tick%1800==0 then log("CT_TEST robots-progress "..helpers.table_to_json{tick=event.tick,built=d.built,state=d.state,stops=state.stops}) end
end)
