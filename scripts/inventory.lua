local C=require("scripts.constants")
local Categories=require("scripts.categories")
local Registry=require("scripts.registry")
local I = {}
function I.stock(depot)
 local stock=depot.stock or depot.entity
 if stock and stock.valid then return stock.get_inventory(defines.inventory.chest) end
end
function I.cargo(depot)
 if depot.wagon and depot.wagon.valid then return depot.wagon.get_inventory(defines.inventory.cargo_wagon) end
end
function I.spill(inventory, surface, position)
 if not inventory then return true end
 for i=1,#inventory do
  local stack=inventory[i]
  if stack.valid_for_read then
   local dropped=surface.spill_item_stack{position=position,stack=stack,allow_belts=false,enable_looted=false,use_start_position_on_failure=true}
   local count=0
   for _,entity in pairs(dropped) do if entity.valid then count=count+entity.stack.count end end
   if count>=stack.count then stack.clear()
   elseif count>0 then stack.count=stack.count-count end
  end
 end
 return inventory.is_empty()
end
function I.cost(ghost, inventory)
 local options=ghost.ghost_prototype.items_to_place_this
 if not options then return nil end
 local quality=ghost.quality.name
 for _,item in ipairs(options) do
  if inventory.get_item_count{name=item.name,quality=quality}>=item.count then
   return {name=item.name,quality=quality,count=item.count}
  end
 end
end
function I.revive(depot, ghost)
 local inventory=I.cargo(depot)
 if not inventory or not ghost.valid then return nil,"missing" end
 if not Categories.allowed(depot,ghost.ghost_name) then return nil,"excluded" end
 local cost=I.cost(ghost,inventory)
 if not cost then
  local options=ghost.ghost_prototype.items_to_place_this
  if options and options[1] then depot.missing={name=options[1].name,category=Categories.key(ghost.ghost_name),quality=ghost.quality.name,count=options[1].count} end
  return nil,"materials"
 end
 local taken=inventory.remove(cost)
 if taken~=cost.count then
  if taken>0 then inventory.insert{name=cost.name,quality=cost.quality,count=taken} end
  return nil,"materials"
 end
 local old_force=ghost.force
 ghost.force=game.forces[depot.force_index]
 -- Overflow is the source of truth; the first return value must not be credited again.
 local _,real=ghost.revive{overflow=depot.recovery,raise_revive=true}
 if not real or not real.valid then
  local restored=inventory.insert(cost)
  if restored<cost.count then depot.recovery.insert{name=cost.name,quality=cost.quality,count=cost.count-restored} end
  if ghost.valid then ghost.force=old_force end
  return nil,"obstacle"
 end
 depot.missing=nil
 depot.built=(depot.built or 0)+1
 return real
end
function I.transfer(source,target,name,quality,amount)
 local count=math.min(amount,source.get_item_count{name=name,quality=quality})
 if count<=0 then return 0 end
 local inserted=target.insert{name=name,quality=quality,count=count}
 if inserted>0 then assert(source.remove{name=name,quality=quality,count=inserted}==inserted) end
 return inserted
end
local function compatible(burner, prototype)
 if not burner or not prototype or prototype.fuel_value<=0 then return false end
 for _,category in pairs(prototype.fuel_categories or {}) do
  if burner.fuel_categories[category] then return true end
 end
 return false
end
function I.fuel_energy(locomotive)
 if not (locomotive and locomotive.valid and locomotive.burner) then return 0 end
 local burner=locomotive.burner
 local energy=burner.remaining_burning_fuel
 local inventory=locomotive.get_fuel_inventory()
 for i=1,#inventory do
  local stack=inventory[i]
  if stack.valid_for_read and compatible(burner,stack.prototype) then energy=energy+stack.count*stack.prototype.fuel_value end
 end
 return energy
end
-- Energy per tile at full throttle and top speed, from the real locomotive prototype.
local function energy_per_tile(locomotive)
 local prototype,quality=locomotive.prototype,locomotive.quality
 if not prototype then return 40000/1.2,40000 end
 local burner=prototype.burner_prototype
 local power=(prototype.get_max_energy_usage(quality) or 0)/((burner and burner.effectivity>0) and burner.effectivity or 1)
 local speed=prototype.get_max_speed(quality) or 0
 if power<=0 or speed<=0 then return 40000/1.2,40000 end
 return power/speed,power
end
local function home_position(depot)
 local anchor=(depot.stop and depot.stop.valid and depot.stop) or (depot.entity and depot.entity.valid and depot.entity)
 return anchor and anchor.position
end
local function distance(a,b) return math.sqrt((a.x-b.x)^2+(a.y-b.y)^2) end
local function fuel_goal(depot)
 return depot.fuel_target*prototypes.item.coal.fuel_value
end
local function insert_fuel(locomotive,source,goal)
 local fuel=locomotive.get_fuel_inventory()
 for i=1,#source do
  local deficit=goal and goal-I.fuel_energy(locomotive)
  if deficit and deficit<=0 then break end
  local stack=source[i]
  if stack.valid_for_read and compatible(locomotive.burner,stack.prototype) then
   local copy=game.create_inventory(1)
   copy[1].set_stack(stack)
   if deficit then copy[1].count=math.min(stack.count,math.ceil(deficit/stack.prototype.fuel_value)) end
   local inserted=fuel.insert(copy[1])
   copy.destroy()
   if inserted==stack.count then stack.clear()
   elseif inserted>0 then stack.count=stack.count-inserted end
  end
 end
end
local function usable(locomotive) return locomotive and locomotive.valid and locomotive.burner end
local function departure_goal(depot,locomotive)
 if depot.fuel_target<=0 then return 0 end
 local _,power=energy_per_tile(locomotive)
 return math.max(fuel_goal(depot),power*1200)
end
-- Both locomotives reach the departure goal first; the rest of the stock then tops
-- them up in alternating steps, so neither tank is starved by the other.
local function load_fuel(depot,source)
 local locomotives={}
 for _,locomotive in ipairs{depot.head,depot.rear} do
  if usable(locomotive) then
   insert_fuel(locomotive,source,departure_goal(depot,locomotive))
   locomotives[#locomotives+1]=locomotive
  end
 end
 for _=1,64 do
  local moved=false
  for _,locomotive in ipairs(locomotives) do
   local before=I.fuel_energy(locomotive)
   insert_fuel(locomotive,source,before+math.max(departure_goal(depot,locomotive),fuel_goal(depot),prototypes.item.coal.fuel_value*10))
   if I.fuel_energy(locomotive)>before then moved=true end
  end
  if not moved then break end
 end
end
function I.burnt_empty(depot)
 for _,locomotive in ipairs{depot.head,depot.rear} do
  if locomotive and locomotive.valid then
   local residue=locomotive.get_burnt_result_inventory()
   if residue and not residue.is_empty() then return false end
  end
 end
 return true
end
-- The worker checks docking before calling this inventory transfer.
function I.unload_burnt(depot)
 local target=I.stock(depot)
 if not target then return I.burnt_empty(depot) end
 for _,locomotive in ipairs{depot.head,depot.rear} do
  if locomotive and locomotive.valid then
   local residue=locomotive.get_burnt_result_inventory()
   if residue then
    for i=1,#residue do
     local stack=residue[i]
     if stack.valid_for_read then
      local inserted=target.insert(stack)
      if inserted==stack.count then stack.clear()
      elseif inserted>0 then stack.count=stack.count-inserted end
     end
    end
   end
  end
 end
 return I.burnt_empty(depot)
end
function I.load(depot)
 if not (depot.entity and depot.entity.valid) then return false end
 local source=I.stock(depot)
 if not source then return false end
 local target=I.cargo(depot)
 if not target then return false end
 for name,count in pairs(depot.targets) do
  if Categories.allowed(depot,name) then I.transfer(source,target,name,"normal",math.max(0,count-target.get_item_count{name=name,quality="normal"})) end
 end
 if depot.missing and Categories.allowed(depot,depot.missing.category or depot.missing.name) then
  local m=depot.missing
  I.transfer(source,target,m.name,m.quality,math.max(0,m.count-target.get_item_count{name=m.name,quality=m.quality}))
 end
 load_fuel(depot,source)
 if Categories.allowed(depot,"rail") then I.transfer(depot.recovery,target,"rail","normal",depot.recovery.get_item_count("rail")) end
 I.unload_burnt(depot)
 return true
end
local function rail_work(depot)
 if depot.refill_mode=="rails" then return true end
 local ids=Registry.frontier_ids(depot.force_index,depot.surface_index)
 return ids and #ids>0
end
local function accessory_demand(depot)
 local demand={}
 for id in pairs(depot.pending or {}) do
  local record=storage.ct.ghosts[id]
  local ghost=record and record.entity
  if ghost and ghost.valid and (not ghost.quality or ghost.quality.name=="normal") then
   demand[ghost.ghost_name]=(demand[ghost.ghost_name] or 0)+1
  end
 end
 return demand
end
-- Ramps and supports are not registered like accessories: count the planned ghosts,
-- reserved ones included, at most every ten seconds.
local function track_demand(depot)
 local cache=depot.track_demand
 if cache and game.tick<cache.tick+600 then return cache.counts end
 local surface=game.surfaces[depot.surface_index]
 local forces={depot.force_index}
 local reserved=storage.ct.forces and storage.ct.forces[depot.force_index]
 if reserved and game.forces[reserved] then forces[2]=reserved end
 local counts={}
 for name in pairs(C.targets) do
  if name~="rail" and not C.accessory_types[name] then
   counts[name]=surface and surface.count_entities_filtered{ghost_name=name,force=forces} or 0
  end
 end
 depot.track_demand={tick=game.tick,counts=counts}
 return counts
end
function I.ready(depot)
 if not I.burnt_empty(depot) then return false,{"ct.burnt-full"} end
 local cargo=I.cargo(depot)
 if not cargo then return false,{"ct.cargo-missing"} end
 local m=depot.missing
 local key=m and (m.category or m.name)
 if m and Categories.allowed(depot,key) and (not C.accessory_types[key] or depot.refill_mode=="accessories") then
  local deficit=m.count-cargo.get_item_count{name=m.name,quality=m.quality}
  if deficit>0 then return false,{"ct.missing",prototypes.item[m.name].localised_name,m.quality,deficit} end
 end
 local rails=depot.refill_mode~="accessories" and rail_work(depot)
 local demand=not rails and accessory_demand(depot)
 local track=rails and track_demand(depot)
 for name,count in pairs(depot.targets) do
  -- With rails to build, the trip is sized by the rail target, ramps and supports
  -- by the planned ghosts, and accessories leave with whatever the stock holds.
  -- Without rails, accessories are awaited up to the smaller of their target and
  -- the known ghosts, so a trickle never sends the train.
  local needed
  if name=="rail" then needed=rails and count or 0
  elseif not C.accessory_types[name] then needed=track and math.min(count,track[name] or 0) or 0
  else needed=demand and math.min(count,demand[name] or 0) or 0 end
  local deficit=needed-cargo.get_item_count{name=name,quality="normal"}
  if Categories.allowed(depot,name) and deficit>0 then
   return false,{"ct.missing",prototypes.item[name].localised_name,"normal",deficit}
  end
 end
 for index,loco in ipairs{depot.head,depot.rear} do
  local deficit=usable(loco) and departure_goal(depot,loco)-I.fuel_energy(loco) or fuel_goal(depot)
  if deficit>0 then return false,{"ct.fuel-missing",index,math.ceil(deficit/1000000)} end
 end
 return true
end
-- Rail length is estimated as 1.5x the straight line, with a further 1.5x safety
-- factor, plus ten seconds of full power for acceleration and work at the site.
function I.fuel_reserve(depot,locomotive,length)
 local per_tile,power=energy_per_tile(locomotive)
 return per_tile*length*2.25+power*600
end
local function short(depot,length_of)
 for _,loco in ipairs{depot.head,depot.rear} do
  if usable(loco) and I.fuel_energy(loco)<I.fuel_reserve(depot,loco,length_of(loco)) then return true end
 end
 return false
end
function I.low_fuel(depot)
 local home=home_position(depot)
 if not home then return false end
 return short(depot,function(loco) return distance(loco.position,home) end)
end
-- Fuel needed to reach a target, work there and come back without refuelling.
function I.trip_short(depot,target)
 local home=home_position(depot)
 if not home then return false end
 return short(depot,function(loco) return distance(loco.position,target)+distance(target,home) end)
end
return I
