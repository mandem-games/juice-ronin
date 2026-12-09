-- NIGHT SHIFT+ button left of STORE (not owned / owned / hover / with boosts). python -I -X utf8 tools/shot.py tools/shots/night_button.luau
ctx.data.money = 1610
ctx.go("Shop", {})
frames(20)
shot("night_notowned")
move(210, 18)
frames(5)
shot("night_hover")
if ctx.premium then
	ctx.premium.passes = ctx.premium.passes or {}
	ctx.premium.passes.nightshift = true
	ctx.premium.boosts = ctx.premium.boosts or {}
	local now = os.time() + 900
	ctx.premium.boosts.boost_coins, ctx.premium.boosts.boost_seeds, ctx.premium.boosts.boost_lucky = now, now, now
end
move(300, 150)
frames(5)
shot("night_owned_boosts")
click(210, 18)
frames(10)
shot("night_owned_click")
