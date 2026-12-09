-- THREE BLADES skin slash arcs (zoomed check): python -I -X utf8 tools/shot.py tools/shots/hunt_late_triple.luau
math.randomseed(3)
ctx.data.tree = { root = 1, dmg = 3 }
ctx.premium.owned["skin_samurai_triple"] = true
ctx.data.cosmetics = { samurai = "triple" }
ctx.go("Hunt", { map = 1 })
local sc = ctx._scene
frames(45)
for _, e in sc.ents do e.dead = true end
sc.nFruits = 0
sc.spawnT = -100
frames(2)
local f = sc:spawnFruit(Config.FruitIndex.melon, 330, 150)
f.age, f.hp, f.maxHp = 1, 1e6, 1e6
sc.p.x, sc.p.y = 290, 160
move(330, 150)
sc.atkT = 0.02
for _ = 1, 10 do
	frames(1)
	if #sc.fx.arcs >= 3 then break end
end
frames(2)
shot("late_triple_arc")
ctx.data.cosmetics = {}
sc.atkT = 0
frames(4)
shot("late_default_arc")
