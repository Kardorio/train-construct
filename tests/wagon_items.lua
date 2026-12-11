local C=require("scripts.constants")
local I=require("scripts.inventory")
local function total(d,name)
 return I.cargo(d).get_item_count(name)+I.stock(d).get_item_count(name)
end
local function robots(d)
 return total(d,"construction-robot")+#d.wagon.surface.find_entities_filtered{name="construction-robot"}
end
script.on_init(function()
 Runtime.initialize();game.speed=10
 local s=game.surfaces[1]
 s.request_to_generate_chunks({0,0},4);s.force_generate_chunk_requests()
 for _,e in pairs(s.find_entities_filtered{area={{-120,-120},{120,120}}}) do e.destroy() end
 local tiles={};for x=-110,110 do for y=-110,110 do tiles[#tiles+1]={name="grass-1",position={x,y}} end end;s.set_tiles(tiles)
 for y=-70,60,2 do s.create_entity{name="straight-rail",position={0,y},direction=0,force="player"} end
 local d=assert(Runtime.on_built{entity=s.create_entity{name=C.depot,position={6,0},force="player"}})
 assert(#I.cargo(d)==20,"Wagon size setting not applied")
 assert(d.wagon.grid and d.wagon.grid.prototype.name=="ct-test-grid","Construction wagon did not take the grid a mod gave the vanilla wagon")
 for name,count in pairs{rail=200,coal=50,["small-electric-pole"]=120,wood=20} do I.stock(d).insert{name=name,count=count} end
 I.cargo(d).insert{name="stone",count=30}
 I.cargo(d).insert{name="construction-robot",count=10}
 storage.ct_items_test={id=d.id,phase="load"}
end)
script.on_event(defines.events.on_tick,function(event)
 local state=storage.ct_items_test
 if not state or state.done or event.tick<30 or event.tick%30~=0 then return end
 assert(event.tick<12000,"Wagon items scenario timed out")
 local d=assert(storage.ct.depots[state.id])
 local cargo=I.cargo(d)
 if state.phase=="load" then
  assert(I.load(d))
  assert(cargo.get_item_count("stone")==0 and I.stock(d).get_item_count("stone")==30,"Site products were not unloaded")
  assert(cargo.get_item_count("wood")==0,"A raw item was loaded with the player's items")
  assert(cargo.get_item_count("construction-robot")==10,"Robots left in the wagon were unloaded")
  assert(cargo.get_item_count("rail")==200,"Track materials no longer loaded")
  assert(cargo.get_item_count("small-electric-pole")==120 and I.stock(d).get_item_count("small-electric-pole")==0,"Player's items not loaded into the free room")
  assert(I.extras_empty(d),"Player's items block the departure")
  local before=#cargo.get_contents()
  assert(I.load(d))
  assert(#cargo.get_contents()==before and cargo.get_item_count("small-electric-pole")==120,"A second load moved the player's items")
  -- The wagon's own robots build from the poles it carries.
  d.wagon.grid.put{name="fission-reactor-equipment"}
  d.wagon.grid.put{name="personal-roboport-equipment"}
  local placed=0
  local p=d.wagon.position
  for dx=-8,8,4 do
   for _,dy in ipairs{-6,6} do
    local at={p.x+dx,p.y+dy}
    if placed<3 and d.wagon.surface.can_place_entity{name="small-electric-pole",position=at,force="player"} then
     d.wagon.surface.create_entity{name="entity-ghost",inner_name="small-electric-pole",position=at,force="player"};placed=placed+1
    end
   end
  end
  assert(placed==3,"No room for the pole ghosts")
  state.phase="robots";state.since=event.tick
 elseif state.phase=="robots" then
  local built=d.wagon.surface.count_entities_filtered{name="small-electric-pole",position=d.wagon.position,radius=12}
  if built<3 then assert(event.tick<state.since+3600,"Wagon robots did not build from the player's items");return end
  assert(total(d,"small-electric-pole")==117,"Poles were lost or duplicated")
  -- A wagon full of the player's items still makes room for the track materials.
  cargo.insert{name="small-lamp",count=2000}
  assert(cargo.count_empty_stacks()==0,"Fixture did not fill the wagon")
  I.stock(d).insert{name="rail",count=300}
  local lamps,count=total(d,"small-lamp"),robots(d)
  assert(I.load(d))
  assert(cargo.get_item_count("rail")==500,"Player's items starved the track materials")
  assert(total(d,"small-lamp")==lamps and total(d,"small-electric-pole")==117 and robots(d)==count,"Making room lost items")
  assert(cargo.count_empty_stacks()==0,"Free room not refilled with the player's items")
  cargo.remove{name="small-lamp",count=50};cargo.insert{name="wood",count=10}
  assert(I.load(d) and cargo.get_item_count("wood")==0,"Site products kept in a full wagon")
  state.phase="reload";state.checkpoint=event.tick;game.auto_save("ct-midmission")
  log("CT_TEST wagon items kept, loaded into the free room, used by the wagon robots, never starving the track")
 elseif state.phase=="reload" and event.tick>=state.checkpoint+60 then
  assert(#cargo==20 and cargo.get_item_count("rail")==500,"Wagon lost its size or load on reload")
  assert(I.load(d) and cargo.get_item_count("rail")==500)
  state.done=true
  helpers.write_file("ct-engine-result.txt","CT ENGINE OK\n",false)
  log("CT_TEST SUCCESS lifecycle wagon items")
 end
end)
