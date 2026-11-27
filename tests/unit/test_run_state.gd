extends GutTest
## Transições do estado da Descida (GDD §4, §9, §12 e §15; ADR-0011). Os testes forçam o
## tipo de uma das opções para chegar direto ao caso.

var _data: GameData


func before_all() -> void:
	_data = DataLoader.load_all()


func _run(run_seed: int = 1) -> RunState:
	return RunState.new(_data, run_seed)


func _force_option(run: RunState, kind: MapNode.Kind, enemy_id: String = "giant_rat", level: int = 1) -> MapNode:
	var node: MapNode = run.options()[0]
	node.kind = kind
	node.enemy_id = enemy_id if node.is_fight() else ""
	node.level = level
	return node


## Ganha a luta em andamento: o inimigo fica com 1 de vida.
func _win(run: RunState) -> void:
	run.combat.enemy.hp = 1
	var guard: int = 0
	while run.combat.outcome == Combat.Outcome.ONGOING and guard < 100:
		guard += 1
		run.combat.act(Combat.Action.ATTACK)


func test_run_starts_on_the_map() -> void:
	var run: RunState = _run()
	assert_eq(run.phase, RunState.Phase.CHOOSING)
	assert_almost_eq(run.power, 1.0, 0.0001)
	assert_eq(run.gold, 0)
	assert_eq(run.hp, 130, "Guerreiro com HP cheio (GDD §8)")
	assert_eq(run.mp, 20)
	assert_eq(run.consumable_count("murky_potion"), 2)
	assert_eq(run.options().size(), 3, "três destinos (GDD §5)")
	assert_eq(run.map.layer_count, 4, "cenário 1 com 4 camadas (ADR-0049)")
	assert_eq(run.map.boss_node().enemy_id, "gravedigger")
	assert_eq(run.map.boss_node().level, 6)
	for node: MapNode in run.map.nodes:
		if node.is_fight():
			assert_ne(node.enemy_id, "", "nó %d com inimigo" % node.id)
			assert_between(node.level, 1, 7)


func test_invalid_actions_are_rejected_without_change() -> void:
	var run: RunState = _run()
	var events: int = run.history.size()
	assert_false(run.finish_fight())
	assert_false(run.choose_node(run.map.boss_id), "o chefe não está entre as opções")
	assert_false(run.rest())
	assert_false(run.use_campfire_skill("sharpen_blade"))
	assert_false(run.buy("murky_potion"))
	assert_false(run.reroll_shop())
	assert_false(run.leave_shop())
	assert_false(run.leave_campfire())
	assert_eq(run.phase, RunState.Phase.CHOOSING)
	assert_eq(run.current_node_id, run.map.start_id)
	assert_eq(run.history.size(), events)


## GDD §9 e §15: vitória dá Poder e ouro e abre a loja.
func test_victory_gives_power_gold_and_opens_shop() -> void:
	var run: RunState = _run()
	var node: MapNode = _force_option(run, MapNode.Kind.BATTLE, "giant_rat", 3)
	assert_true(run.choose_node(node.id))
	assert_eq(run.phase, RunState.Phase.FIGHT)
	assert_false(run.choose_node(node.id), "em luta não se escolhe nó")
	assert_false(run.finish_fight(), "a luta ainda não acabou")
	_win(run)
	var hp_after_fight: int = run.combat.player.hp
	var old_max: int = run.player_stats().max_hp
	assert_true(run.finish_fight())
	assert_almost_eq(run.power, 1.0 + 0.4 * 3, 0.0001)
	assert_between(run.gold, 38, 58, "16 × 3 × U(0,8; 1,2)")
	var new_max: int = run.player_stats().max_hp
	assert_eq(run.hp, hp_after_fight + new_max - old_max, "o crescimento não cura nem fere (ADR-0011)")
	assert_eq(run.phase, RunState.Phase.SHOP)
	assert_eq(run.shop_offer.size(), 4, "2 equipamentos e 2 consumíveis")
	assert_true(run.leave_shop())
	assert_eq(run.phase, RunState.Phase.CHOOSING)
	assert_eq(run.options()[0].layer, 2, "segue para a próxima camada")


## ADR-0070: loja sem o que vender ao jogador (ouro menor que tudo, sem drop) é pulada pela tela.
func test_shop_is_useless_only_when_nothing_is_affordable() -> void:
	var run: RunState = _run()
	var node: MapNode = _force_option(run, MapNode.Kind.BATTLE, "giant_rat", 1)
	run.choose_node(node.id)
	_win(run)
	run.finish_fight()
	assert_eq(run.phase, RunState.Phase.SHOP)
	run.pending_drop = ""
	run.gold = 5
	assert_true(run.shop_is_useless(), "5 de ouro não compra nada")
	run.gold = 400
	assert_false(run.shop_is_useless(), "com 400 de ouro há o que comprar")
	run.gold = 5
	run.pending_drop = "worn_longsword"
	assert_false(run.shop_is_useless(), "drop pendente: decisão de equipar ou vender")


func test_hp_and_mp_persist_between_fights() -> void:
	var run: RunState = _run()
	_force_option(run, MapNode.Kind.BATTLE)
	run.choose_node(run.options()[0].id)
	run.combat.player.hp = 70
	run.combat.player.mp = 4
	_win(run)
	var hp_end: int = run.combat.player.hp
	run.finish_fight()
	run.leave_shop()
	var growth: int = run.player_stats().max_hp - 130
	assert_eq(run.hp, hp_end + growth, "a mesma vida da luta anterior, mais o crescimento do HP máximo pelo Poder")
	var carried_hp: int = run.hp
	var carried_mp: int = run.mp
	var next: MapNode = _force_option(run, MapNode.Kind.BATTLE)
	run.choose_node(next.id)
	# O inimigo pode agir antes do primeiro turno da Bibiana: desconta pelos eventos.
	var expected: int = carried_hp
	for event: CombatEvent in run.combat.history:
		if event.type == CombatEvent.Type.DAMAGE and event.side == Combatant.PLAYER:
			expected -= event.value
	assert_eq(run.combat.player.hp, expected, "a luta começa com a vida que sobrou")
	assert_lt(carried_hp, run.combat.player.stats.max_hp)
	assert_eq(run.combat.player.mp, carried_mp)


## GDD §9: fugir não dá Poder.
func test_flee_gives_nothing() -> void:
	var run: RunState = _run(3)
	_force_option(run, MapNode.Kind.BATTLE)
	run.choose_node(run.options()[0].id)
	var guard: int = 0
	while run.combat.outcome == Combat.Outcome.ONGOING and guard < 60:
		guard += 1
		run.combat.player.hp = run.combat.player.stats.max_hp
		run.combat.act(Combat.Action.FLEE)
	assert_eq(run.combat.outcome, Combat.Outcome.FLED)
	run.finish_fight()
	assert_almost_eq(run.power, 1.0, 0.0001)
	assert_eq(run.gold, 0)
	assert_eq(run.phase, RunState.Phase.CHOOSING, "sem loja depois da fuga")


## GDD §4: morrer encerra a Descida.
func test_defeat_ends_the_run() -> void:
	var run: RunState = _run()
	_force_option(run, MapNode.Kind.BATTLE, "infected_citizen", 1)
	run.choose_node(run.options()[0].id)
	run.combat.enemy.hp = 99999
	var guard: int = 0
	while run.combat.outcome == Combat.Outcome.ONGOING and guard < 500:
		guard += 1
		run.combat.act(Combat.Action.ATTACK)
	assert_eq(run.combat.outcome, Combat.Outcome.DEFEAT)
	assert_true(run.finish_fight())
	assert_eq(run.phase, RunState.Phase.DEFEAT)
	assert_true(run.is_over())
	assert_eq(run.options().size(), 0)
	assert_eq(run.history.back().type, RunEvent.Type.ENDED)


func test_items_used_in_fight_leave_inventory() -> void:
	var run: RunState = _run()
	_force_option(run, MapNode.Kind.BATTLE)
	run.choose_node(run.options()[0].id)
	run.combat.player.hp = 40
	run.combat.act(Combat.Action.ITEM, null, _data.combat_item("murky_potion"))
	assert_eq(run.available_in_fight("murky_potion"), 1)
	assert_eq(run.consumable_count("murky_potion"), 2, "só sai ao fechar a luta")
	_win(run)
	run.finish_fight()
	var dropped: int = 1 if str(run.last_reward["consumable"]) == "murky_potion" else 0
	assert_eq(run.consumable_count("murky_potion"), 1 + dropped, "uma usada, mais o que caiu")


func test_chest_gives_gold() -> void:
	var run: RunState = _run()
	var node: MapNode = _force_option(run, MapNode.Kind.CHEST)
	assert_true(run.choose_node(node.id))
	assert_between(run.gold, 8, 40, "1 a 3 vezes o ouro de uma batalha de nível 1")
	assert_eq(run.phase, RunState.Phase.CHOOSING)
	assert_eq(run.current_node_id, node.id)


## GDD §12: 6 Brasas; Descansar custa 3 e recupera 40%; skill custa 2 (ADR-0011).
func test_campfire() -> void:
	var run: RunState = _run()
	var node: MapNode = _force_option(run, MapNode.Kind.BONFIRE)
	assert_true(run.choose_node(node.id))
	assert_eq(run.phase, RunState.Phase.CAMPFIRE)
	assert_eq(run.embers, 0, "a fogueira abre apagada (ADR-0028)")
	assert_false(run.rest(), "sem acender, sem Brasas")
	assert_eq(run.consumable_count("firewood"), 1, "a Descida comeca com 1 Lenha")
	assert_true(run.light_campfire())
	assert_eq(run.consumable_count("firewood"), 0)
	assert_false(run.light_campfire(), "ja esta acesa")
	assert_eq(run.embers, 6)
	run.hp = 50
	run.mp = 0
	assert_true(run.rest())
	assert_eq(run.hp, 50 + 52, "40% de 130")
	assert_eq(run.mp, 8, "40% de 20")
	assert_eq(run.embers, 3)
	assert_false(run.use_campfire_skill("fireball"), "skill de outra classe ou inexistente")
	assert_true(run.use_campfire_skill("sharpen_blade"))
	assert_eq(run.embers, 1)
	assert_eq(int(run.buffs["sharpen_blade"]), 3, "dura 3 combates (GDD §8)")
	assert_false(run.use_campfire_skill("reinforce_shield"), "falta Brasa")
	assert_false(run.rest(), "falta Brasa")
	assert_true(run.leave_campfire())
	assert_eq(run.phase, RunState.Phase.CHOOSING)


## GDD §8: +15% de dano e +15% de DEF por 3 combates; contam ao começar a luta.
func test_campfire_buffs_change_fight_stats() -> void:
	var run: RunState = _run()
	run.buffs["sharpen_blade"] = 3
	run.buffs["reinforce_shield"] = 1
	assert_eq(run.player_stats().strength, roundi(14 * 1.15))
	assert_eq(run.player_stats().defense, roundi(12 * 1.15))
	_force_option(run, MapNode.Kind.BATTLE)
	run.choose_node(run.options()[0].id)
	assert_eq(run.combat.player.stats.strength, 16)
	assert_eq(run.combat.player.stats.defense, 14)
	assert_eq(int(run.buffs["sharpen_blade"]), 2)
	assert_false(run.buffs.has("reinforce_shield"), "a última luta do buff já começou")


## GDD §15: loja, compra e atualização; equipamento muda os atributos (ADR-0011).
func test_shop_buy_equip_and_reroll() -> void:
	var run: RunState = _run()
	run.gold = 500
	run._open_shop()
	run.shop_offer = ["worn_longsword", "dented_plate", "murky_potion", "dirty_ether"] as Array[String]
	assert_true(run.buy("worn_longsword"))
	assert_eq(run.gold, 410)
	assert_eq(run.equipment["weapon"], "worn_longsword")
	assert_eq(run.player_stats().strength, 14 + 3)
	assert_false(run.buy("worn_longsword"), "já saiu da loja")
	assert_true(run.buy("dented_plate"))
	assert_eq(run.player_stats().defense, 12 + 5)
	assert_eq(run.player_stats().speed, 7 - 2, "placa: VEL -2 (GDD §10)")
	assert_true(run.reroll_shop())
	assert_eq(run.gold, 290 - 15)
	assert_eq(run.shop_offer.size(), 4)
	assert_true(run.reroll_shop())
	assert_eq(run.gold, 275 - 25)
	run.gold = 10
	assert_false(run.reroll_shop(), "sem ouro")
	assert_false(run.buy("murky_potion"), "sem ouro")


## GDD §10: até 8 consumíveis.
func test_consumable_limit() -> void:
	var run: RunState = _run()
	run.gold = 500
	run._open_shop()
	run.consumables["firewood"] = 0
	run.shop_offer = ["murky_potion"] as Array[String]
	run.consumables["murky_potion"] = 8
	assert_false(run.can_buy("murky_potion"))
	run.consumables["murky_potion"] = 7
	assert_true(run.buy("murky_potion"))
	assert_eq(run.total_consumables(), 8)


## Com um cenário só, vencer o chefe é vencer a Descida (ADR-0011).
func test_beating_the_boss_wins_the_run() -> void:
	var run: RunState = _run()
	run.current_node_id = run.map.node_at(run.map.layer_count, 0).id
	assert_eq(run.options().size(), 1)
	assert_true(run.choose_node(run.map.boss_id))
	assert_eq(run.combat.enemy.display_name, "O Coveiro")
	assert_false(run.combat.enemy.can_flee)
	_win(run)
	run.finish_fight()
	assert_eq(run.phase, RunState.Phase.VICTORY)
	assert_almost_eq(run.power, 1.0 + 0.4 * 6 * 4, 0.0001, "Poder ×4 do chefe (GDD §9)")


func test_two_scenarios_move_to_the_next_map() -> void:
	var scenarios: Array[String] = ["abandoned_city", "abandoned_city"]
	var run: RunState = RunState.new(_data, 1, "warrior", scenarios)
	var first_map: MapGraph = run.map
	run.current_node_id = run.map.node_at(run.map.layer_count, 0).id
	run.choose_node(run.map.boss_id)
	_win(run)
	run.finish_fight()
	assert_eq(run.phase, RunState.Phase.CHOOSING)
	assert_eq(run.scenario_index, 1)
	assert_ne(run.map, first_map)
	assert_eq(run.current_node_id, run.map.start_id)


## ADR-0016: a derrota guarda quem matou a Bibiana e os Ecos só valem no fim.
func test_defeat_records_killer_and_echoes_only_when_over() -> void:
	var run: RunState = RunState.new(DataLoader.load_all(), 8)
	var option: MapNode = run.options()[0]
	option.kind = MapNode.Kind.BATTLE
	option.enemy_id = "giant_rat"
	option.level = 3
	run.choose_node(option.id)
	assert_eq(run.echoes_earned(), 0, "Descida em andamento não credita")
	run.combat.player.hp = 1
	run.combat.enemy.stats.strength = 200
	var guard: int = 0
	while run.combat.outcome == Combat.Outcome.ONGOING and guard < 100:
		guard += 1
		run.combat.act(Combat.Action.DEFEND)
	run.finish_fight()
	assert_eq(run.phase, RunState.Phase.DEFEAT)
	assert_eq(run.defeated_by_id, "giant_rat")
	assert_eq(run.defeated_by_level, 3)
	assert_eq(run.bosses_defeated(), 0)
	assert_eq(run.echoes_earned(), RunRules.echoes(run.nodes_cleared, 0))
	assert_gt(run.echoes_earned(), 0, "morrer também credita Ecos")


## ADR-0027 (D5): o baú pode ser multiplicado uma vez, de forma moderada.
func test_chest_boost_by_lucky_coin_or_ad_once() -> void:
	var run: RunState = _run(9)
	var node: MapNode = _force_option(run, MapNode.Kind.CHEST)
	run.choose_node(node.id)
	assert_false(run.last_chest.is_empty())
	assert_false(run.can_boost_chest("lucky_coin"), "sem Moeda da Sorte")
	assert_false(run.can_boost_chest("outro"))
	run.consumables[RunRules.LUCKY_COIN_ID] = 1
	var gold_before: int = run.gold
	var base: int = int(run.last_chest["gold"])
	assert_true(run.boost_chest("lucky_coin"))
	assert_eq(run.consumable_count(RunRules.LUCKY_COIN_ID), 0, "gastou a moeda")
	var percent: int = int(run.last_chest["multiplier"])
	assert_true([125, 150, 200].has(percent))
	assert_eq(run.gold, gold_before + roundi(base * (percent - 100) / 100.0))
	assert_false(run.can_boost_chest("ad"), "só uma vez por baú")
	assert_false(run.boost_chest("ad"))


func test_chest_multiplier_weights_are_moderate() -> void:
	var loot: Pcg32 = RngStreams.new(3).loot()
	var counts: Dictionary = {125: 0, 150: 0, 200: 0}
	for draw: int in 4000:
		counts[RunRules.chest_multiplier(loot)] += 1
	assert_between(counts[125], 1800, 2200, "50%")
	assert_between(counts[150], 1250, 1550, "35%")
	assert_between(counts[200], 480, 720, "15%")


## ADR-0028: sem Lenha a fogueira fica apagada; sair sem acender nao gasta nada.
func test_dark_campfire_without_firewood_costs_nothing() -> void:
	var run: RunState = _run()
	run.consumables["firewood"] = 0
	var node: MapNode = _force_option(run, MapNode.Kind.BONFIRE)
	run.choose_node(node.id)
	assert_false(run.can_light_campfire())
	assert_false(run.light_campfire())
	assert_eq(run.embers, 0)
	assert_true(run.leave_campfire())
	assert_eq(run.consumable_count("firewood"), 0)


func test_firewood_is_expensive_and_drops_rarely() -> void:
	assert_gte(int(_data.items["firewood"]["price"]), 100, "Lenha cara (D2)")
	var drops: int = 0
	for run_seed: int in 400:
		var run: RunState = RunState.new(_data, run_seed)
		run.consumables["firewood"] = 0
		run._roll_firewood(RunRules.FIREWOOD_DROP_PERCENT["elite"])
		drops += run.consumable_count("firewood")
	assert_between(drops, 40, 120, "perto de 20% em 400")


## ADR-0028: cada mapa garante os Galhos Secos de uma fogueira; o chefe solta mais um.
func test_every_map_grants_one_firewood_and_the_boss_drops_one() -> void:
	var scenarios: Array[String] = ["abandoned_city", "abandoned_city"]
	var run: RunState = RunState.new(_data, 4, "warrior", scenarios)
	assert_eq(run.consumable_count("firewood"), 1, "o primeiro mapa garante 1")
	var node: MapNode = _force_option(run, MapNode.Kind.BOSS, "gravedigger", 6)
	run.choose_node(node.id)
	_win(run)
	run.finish_fight()
	assert_eq(run.scenario_index, 1, "foi para o segundo mapa")
	assert_eq(run.consumable_count("firewood"), 3, "1 que sobrou, 1 do chefe e 1 do mapa novo")
