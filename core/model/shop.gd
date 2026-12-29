class_name Shop
extends RefCounted
## Regras da loja, sem interface: o que está à venda e quanto custa.
## Comprar e vender mexem no ouro e no chão da run, então isso fica no Game
## (Game.buy, Game.sell, Game.buy_heal); aqui só ficam os preços e o estoque.

## Preço por tier de raridade: comum, incomum, raro, épico, lendário.
const PRICES := [40, 65, 100, 150, 220, 320]   # ... épico, lendário, exótico
const SELL_RATE := 0.4            # vender rende 40% do preço de compra
const HEAL_AMOUNT := 15           # curativo
const HEAL_PRICE := 25
## Aumentar a mochila: preço de cada expansão, em ordem. Uma por entrada; acabou a lista,
## acabaram as expansões (o tamanho máximo fica em Game.BACKPACK_MAX).
const EXPAND_PRICES := [50, 80, 110, 140]
const GEM_REMOVE_PRICE := 30      # tirar uma gema do socket (a gema é destruída)
## Raridade mínima de cada vaga do estoque (-1 = qualquer): 3 sorteadas, 1 incomum+, 1 rara+.
const STOCK_SLOTS := [-1, -1, -1, 1, 2]
const RELIC_SLOTS := 1            # relíquias à venda por loja
const RELIC_MARKUP := 60          # relíquia custa o preço da raridade + isso


## Tipos de loja: o que entra no estoque e a chance de cada tipo no mapa.
##   slots      raridade mínima de cada vaga (-1 = qualquer)
##   kind       filtro do random_loot: "" (tudo), "item" (equipamento) ou "gem"
##   relics     relíquias à venda
const TYPES := {
	"mixed": {"weight": 50, "slots": [-1, -1, -1, 1, 2], "kind": "", "relics": 1},
	"equipment": {"weight": 25, "slots": [-1, -1, -1, -1, 1, 2], "kind": "item", "relics": 0},
	"gems": {"weight": 15, "slots": [-1, -1, -1, 1], "kind": "gem", "relics": 0, "gem_remove_price": 15},
	"relics": {"weight": 10, "slots": [], "kind": "", "relics": 3},
}


static func random_type() -> String:
	return Rng.weighted_pick(TYPES.keys().map(func(k): return {"id": k}),
		func(e): return float(TYPES[e.id].weight)).id


## Tirar gema custa menos na loja de gemas.
static func gem_remove_price(shop_type: String) -> int:
	return int(TYPES.get(shop_type, {}).get("gem_remove_price", GEM_REMOVE_PRICE))


## Estoque novo: [{item, price, sold}]
static func make_stock(shop_type := "mixed", price_mult := 1.0) -> Array:
	var rule: Dictionary = TYPES.get(shop_type, TYPES.mixed)
	var stock := []
	for min_tier in rule.slots:
		var item := ItemFactory.random_loot(min_tier, rule.kind)
		if item:
			stock.append({"item": item, "price": roundi(price_of(item) * price_mult), "sold": false})
	for i in int(rule.relics):
		var relic := ItemFactory.random_relic(stock.map(func(e): return e.item.def.id))
		if relic:
			stock.append({"item": relic, "price": roundi(price_of(relic) * price_mult), "sold": false})
	return stock


static func price_of(item: Item) -> int:
	var tier := clampi(item.rarity_tier(), 0, PRICES.size() - 1)
	return PRICES[tier] + (RELIC_MARKUP if item.is_relic() else 0)


static func sell_price(item: Item) -> int:
	return roundi(price_of(item) * SELL_RATE)
