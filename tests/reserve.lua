-- Rail reserve for the way back, on three planets at once: enough rails aboard to
-- finish, not enough with a way home, not enough in a one-way branch.
local C=require("scripts.constants")
local F=require("scripts.factory")
local I=require("scripts.inventory")
local R=require("scripts.registry")
local W=require("scripts.worker")
local LOAD,RESERVE=90,30
local function site(name,count,one_way)
 local s=game.create_surface("ct-reserve-"..name,{width=512,height=96,autoplace_controls={}})
 s.request_to_generate_chunks({0,0},8);s.force_generate_chunk_requests()
 for _,e in pairs(s.find_entities()) do e.destroy() end
 local tiles={};for x=-250,250 do for y=-40,40 do tiles[#tiles+1]={name="concrete",position={x,y}} end end;s.set_tiles(tiles)
 local d=assert(F.create(assert(s.create_entity{name=C.module,position={-200,0},direction=defines.direction.east,force="player"})))
 local anchor
 for x=16,40,2 do anchor=assert(s.create_entity{name="straight-rail",position={d.position.x+x,d.position.y},direction=defines.direction.east,force="player",raise_built=true}) end
 if one_way then
  local ending
  for _,v in ipairs{defines.rail_direction.front,defines.rail_direction.back} do
   if anchor.get_rail_end(v).location.direction==defines.direction.east then ending=anchor.get_rail_end(v) end
  end
  local p=ending.out_signal_location
  assert(s.create_entity{name="rail-signal",position=p.position,direction=p.direction,force="player"})
 end
 for name in pairs(d.targets) do d.targets[name]=0 end
 d.targets.rail=LOAD;d.fuel_target=0;d.return_reserve=RESERVE
 I.stock(d).insert{name="rail",count=500};I.cargo(d).insert{name="rail",count=LOAD}
 for _,loco in ipairs{d.head,d.rear} do loco.get_fuel_inventory().insert{name="coal",count=150} end
 local ghosts={}
 for i=1,count do
  ghosts[i]=assert(s.create_entity{name="entity-ghost",inner_name="straight-rail",position={anchor.position.x+2*i,anchor.position.y},direction=defines.direction.east,force="player"})
  R.register(ghosts[i])
 end
 R.from_rail(anchor);R.policy(d,true);W.start(d)
 return {id=d.id,ghosts=ghosts,lowest=LOAD}
end
script.on_init(function()
 Runtime.initialize();game.speed=10
 storage.ct_reserve={enough=site("enough",85),short=site("short",130),one_way=site("one-way",130,true)}
end)
script.on_event(defines.events.on_tick,function(event)
 if game.speed~=10 then game.speed=10 end
 local state=storage.ct_reserve
 if not state or state.done or event.tick%5~=0 then return end
 if event.tick==600 then game.auto_save("ct-midmission") end
 local left={}
 for _,name in ipairs{"enough","short","one_way"} do
  local test=state[name];local d=assert(storage.ct.depots[test.id])
  local count=0;for _,g in ipairs(test.ghosts) do if g.valid then count=count+1 end end
  left[name]=count
  if (d.refills or 0)==0 then test.lowest=math.min(test.lowest,I.cargo(d).get_item_count("rail")) end
  test.refills=d.refills or 0
 end
 assert(state.enough.refills==0 or left.enough==0,"Train went home with enough rails to finish")
 if left.enough==0 and left.short==0 and state.one_way.lowest==0 then
  assert(state.short.refills>=1 and state.short.lowest>RESERVE-25 and state.short.lowest<=RESERVE,"Train did not keep its reserve: "..state.short.lowest)
  assert(state.one_way.refills==0,"One-way branch did not spend the reserve")
  state.done=true
  log("CT_TEST SUCCESS lifecycle reserve "..helpers.table_to_json{tick=event.tick,short=state.short.lowest,refills=state.short.refills})
  helpers.write_file("ct-engine-result.txt","CT ENGINE OK\n",false)
 elseif event.tick%1200==0 then log("CT_TEST progress "..helpers.table_to_json{tick=event.tick,left=left,lowest={state.enough.lowest,state.short.lowest,state.one_way.lowest}}) end
end)
