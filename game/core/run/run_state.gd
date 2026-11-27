class_name RunState
extends RefCounted
## Estado de uma Descida (GDD §4): semente, cenário e mapa, nó atual, Poder, ouro, HP
## e MP, inventário, equipamento e buffs de fogueira. Cada ação pública só vale na fase
## certa; ação inválida devolve false e não muda nada. Cada mudança vira um [RunEvent]
## em [member history]. Leituras no ADR-0011.

enum Phase { CHOOSING, FIGHT, SHOP, CAMPFIRE, VICTORY, DEFEAT, EVENT }

const PLAYER_NAME: String = "Bibiana"

var data: GameData
var streams: RngStreams
var coin: CoinState = CoinState.new()
var class_id: String = "warrior"
var scenario_ids: Array[String] = []
var scenario_index: int = 0
var map: MapGraph
var current_node_id: int = 0
var phase: Phase = Phase.CHOOSING
var power: float = RunRules.STARTING_POWER
var gold: int = 0
var hp: int = 1
var mp: int = 0
## Id do consumível -> quantidade.
var consumables: Dictionary = {}
## Slot -> id do item equipado.
var equipment: Dictionary = {}
## Id da skill de fogueira -> lutas restantes.
var buffs: Dictionary = {}
var embers: int = 0
## Doenças ativas (ADR-0030): persistem entre lutas e se tratam na fogueira.
var diseases: Array[String] = []
## A fogueira do nó atual foi acesa? Acender gasta 1 Galho Seco (ADR-0028).
var campfire_lit: bool = false
var shop_offer: Array[String] = []
var shop_rerolls: int = 0
## Skills de combate aprendidas, em ordem, e a skill à venda na loja (ADR-0024).
var learned_skills: Array[String] = []
var skill_offer: String = ""
var combat: Combat
var nodes_cleared: int = 0
## Inimigos derrotados na Descida e o que a última vitória rendeu (ADR-0021): quem, nível,
## Poder, ouro e os atributos antes e depois. Só para a apresentação.
var enemies_defeated: int = 0
var last_reward: Dictionary = {}
## Equipamento caído na última vitória, à espera de Equipar ou Vender (ADR-0022).
var pending_drop: String = ""
## Último baú aberto: {gold, boosted, multiplier}; vazio se não há baú para o jogador ver
## (ADR-0027). A apresentação limpa depois do painel.
var last_chest: Dictionary = {}
## Evento em andamento no nó atual e resultado da última escolha de evento (ADR-0033).
var current_event_id: String = ""
var last_event_result: Dictionary = {}
var seen_events: Array[String] = []
## Bônus ou penalidade temporária de CRIT vindo de evento de mapa (D6, ADR-0033).
var event_crit_bonus: int = 0
var event_crit_combats: int = 0
## Quem derrotou a Bibiana (id do inimigo, nível, vida restante % e golpe fatal), para a tela de morte (GDD §26).
var defeated_by_id: String = ""
var defeated_by_level: int = 0
var defeated_by_hp_percent: int = 0
var defeated_by_move: String = ""
## Primeira Descida (runs_played == 0; F-019, ADR-0031): elementos garantidos e Ecos em dobro.
var first_run: bool = false
var first_chest_opened: bool = false
## Melhorias do Santuário ativas nesta Descida e IDs dos inimigos vencidos para o Códice (ADR-0034).
var meta_unlocks: Array[String] = []
var defeated_enemy_ids: Array[String] = []
var history: Array[RunEvent] = []
## Simulações da checagem de vencibilidade de cada mapa (GDD §5; 0 desliga).
var winnability_runs: int = 0
var is_probe: bool = false
## Resultado da checagem do mapa do cenário atual.
var map_check: Winnability

## Roaming boss (GDD §13, ADR-0066): medidor de alarme, distância em nós (-1 fora do mapa), encontro
## pendente (intercepta o próximo movimento), já derrotado nesta Descida e luta em andamento.
var alarm: int = 0
var pursuer_distance: int = -1
var pursuer_pending: bool = false
var pursuer_defeated: bool = false
var roaming_fight: bool = false
var roaming_level: int = 0
## Depuração e testes: liga o roaming boss mesmo em cenário sem a flag.
var roaming_override: bool = false


func _init(game_data: GameData, run_seed: int, run_class: String = "warrior", run_scenarios: Array[String] = [],
		map_check_runs: int = 0, given_map: MapGraph = null, is_first_run: bool = false,
		run_unlocks: Array = []) -> void:
	data = game_data
	winnability_runs = map_check_runs
	first_run = is_first_run
	for unlock_id: Variant in run_unlocks:
		var uid: String = str(unlock_id)
		if not meta_unlocks.has(uid):
			meta_unlocks.append(uid)
	streams = RngStreams.new(run_seed)
	class_id = run_class
	scenario_ids = run_scenarios.duplicate()
	if scenario_ids.is_empty():
		for scenario_id: String in data.scenarios:
			scenario_ids.append(scenario_id)
	var entry: Dictionary = data.classes[class_id]
	for skill_id: Variant in entry["skills"]:
		learned_skills.append(str(skill_id))
	if meta_unlocks.has("tome_of_fury") and not learned_skills.has(SanctuaryRules.FURY_STARTING_SKILL) and learned_skills.size() < RunRules.MAX_SKILLS:
		learned_skills.append(SanctuaryRules.FURY_STARTING_SKILL)
	equipment["weapon"] = str(entry["starting_weapon"])
	equipment["armor"] = str(entry["starting_armor"])
	for item_id: String in RunRules.STARTING_ITEMS:
		consumables[item_id] = int(RunRules.STARTING_ITEMS[item_id])
	if meta_unlocks.has("pack_of_provisions"):
		gold += SanctuaryRules.PROVISIONS_STARTING_GOLD
		if total_consumables() < RunRules.MAX_CONSUMABLES:
			consumables[SanctuaryRules.PROVISIONS_STARTING_ITEM] = consumable_count(SanctuaryRules.PROVISIONS_STARTING_ITEM) + 1
	if meta_unlocks.has("tome_of_breath") and not learned_skills.has(SanctuaryRules.BREATH_STARTING_SKILL) and learned_skills.size() < RunRules.MAX_SKILLS:
		learned_skills.append(SanctuaryRules.BREATH_STARTING_SKILL)
	if meta_unlocks.has("potion_belt") and total_consumables() < RunRules.MAX_CONSUMABLES:
		consumables[SanctuaryRules.BELT_STARTING_ITEM] = consumable_count(SanctuaryRules.BELT_STARTING_ITEM) + 1
	var stats: Stats = player_stats()
	hp = stats.max_hp
	mp = stats.max_mp
	if given_map != null:
		# Simulação da checagem de vencibilidade: usa o mapa dado, sem gerar outro.
		is_probe = true
		map = given_map
		current_node_id = map.start_id
		map_check = Winnability.new()
	else:
		_enter_scenario(0)


# --- Consultas -------------------------------------------------------------------

func is_over() -> bool:
	return phase == Phase.VICTORY or phase == Phase.DEFEAT


func scenario() -> Dictionary:
	return data.scenario(scenario_ids[scenario_index])


func current_node() -> MapNode:
	return map.node_by_id(current_node_id)


## Os destinos que o jogador vê agora (GDD §5).
func options() -> Array[MapNode]:
	if phase != Phase.CHOOSING:
		return []
	return map.options_from(current_node_id)


## Atributos da Bibiana agora: classe e Poder (GDD §8 e §9), mais equipamento e buffs
## de fogueira ativos (ADR-0011).
func player_stats() -> Stats:
	return _stats_for(equipment)


## Atributos se [param item_id] fosse equipado no lugar do que está no espaço dele.
func stats_with(item_id: String) -> Stats:
	var trial: Dictionary = equipment.duplicate()
	trial[str(data.items[item_id]["slot"])] = item_id
	return _stats_for(trial)


func _stats_for(worn: Dictionary) -> Stats:
	var stats: Stats = data.class_stats(class_id).scaled_for_power(power)
	if meta_unlocks.has("blessing_iron_skin"):
		stats.max_hp = roundi(stats.max_hp * (1.0 + SanctuaryRules.IRON_SKIN_HP_PERCENT / 100.0))
		stats.defense = roundi(stats.defense * (1.0 + SanctuaryRules.IRON_SKIN_DEF_PERCENT / 100.0))
	if meta_unlocks.has("smith_edge"):
		stats.strength = roundi(stats.strength * (1.0 + SanctuaryRules.SMITH_STRENGTH_PERCENT / 100.0))
	if meta_unlocks.has("luck_almanac"):
		stats.luck += SanctuaryRules.LUCK_ALMANAC_BONUS
	for slot: String in worn:
		var mods: Dictionary = data.items[worn[slot]].get("stats", {})
		for key: String in mods:
			var field: String = _stat_field(key)
			stats.set(field, int(stats.get(field)) + int(mods[key]))
	for skill_id: String in buffs:
		var skill: Dictionary = data.campfire_skills[skill_id]
		var factor: float = 1.0 + int(skill["percent"]) / 100.0
		match str(skill["effect"]):
			"damage_up":
				stats.strength = roundi(stats.strength * factor)
				stats.mind = roundi(stats.mind * factor)
			"defense_up":
				stats.defense = roundi(stats.defense * factor)
			"crit_up":
				stats.crit += int(skill["percent"])
	if event_crit_combats > 0:
		stats.crit = maxi(0, stats.crit + event_crit_bonus)
	stats.max_hp = maxi(roundi(stats.max_hp * Diseases.max_hp_factor(diseases)), 1)
	stats.speed = maxi(stats.speed, 1)
	return stats


## Chefes derrotados até agora: os cenários já vencidos, mais o último se a Descida foi vencida.
func bosses_defeated() -> int:
	return scenario_index + (1 if phase == Phase.VICTORY else 0)


## Nível da Bibiana agora (ADR-0023).
func level() -> int:
	return RunRules.level_of(power)


## Ecos desta Descida; só valem depois do fim (ADR-0016, ADR-0031).
func echoes_earned() -> int:
	if not is_over():
		return 0
	return RunRules.echoes(nodes_cleared, bosses_defeated(), first_run)


## Dica tática da "morte que ensina" (GDD §26, ADR-0031), baseada no inimigo e no estado da Descida.
func teaching_tip() -> String:
	if phase != Phase.DEFEAT:
		return "O caminho cedeu à sua lâmina. Os Ecos fortalecem o Santuário para as próximas Descidas."
	if not diseases.is_empty():
		return "Dica: a Leptospirose reduz 15% do HP máximo até ser tratada por 1 Brasa na fogueira."
	if consumable_count(RunRules.LUCKY_COIN_ID) > 0:
		return "Dica: você tinha Moeda da Sorte na mochila. Arme-a antes de um lance de moeda perigoso para re-jogar se errar."
	if consumable_count("murky_potion") > 0:
		return "Dica: sobraram Poções Turvas na mochila. Beba antes de um golpe forte ou de moeda quando o HP cair."
	if defeated_by_id == "gravedigger":
		return "Dica: contra O Coveiro, Defenda quando aparecer o aviso dourado de MOEDA (Pá enferrujada ou Enterrar vivo) para cortar o dano e a Maldição."
	if defeated_by_id == "bell_warden":
		return "Dica: o Carcereiro do Sino pune quem Defende duas vezes seguidas com o Golpe de Jaula. Guarde a Defesa para o Badalo Ensurdecedor."
	if defeated_by_id == "rotten_executioner":
		return "Dica: a Guilhotina do Carrasco aplica Maldição na Coroa. Defender com o Guerreiro anula a penalidade da moeda."
	return "Dica: observe o aviso do próximo golpe inimigo. Defender reduz o dano pela metade e protege contra a consequência da Coroa."


## Resumo de fim de Descida ("morte que ensina", GDD §26, ADR-0031): o que aconteceu,
## o que foi conquistado e o que fica para a próxima Descida.
func end_summary(total_echoes_after: int = -1) -> Dictionary:
	var victory: bool = phase == Phase.VICTORY
	var earned: int = echoes_earned()
	var total: int = total_echoes_after if total_echoes_after >= 0 else earned
	var killer_name: String = str(data.enemies[defeated_by_id]["name"]) if data.enemies.has(defeated_by_id) else "?"
	var killer_line: String = ""
	if not victory:
		killer_line = "Derrotada por %s, nível %d, que ficou com %d%% da vida." % [
			killer_name, defeated_by_level, maxi(defeated_by_hp_percent, 1)]
	var reached_layer: int = maxi(current_node().layer, 0) if map != null and current_node() != null else 0
	var total_layers: int = map.layer_count if map != null else 6
	reached_layer = mini(reached_layer, total_layers)
	var accomplished: String = "Conquistado: camada %d de %d, Nível %d (Poder %.2f), ouro %d, %d nós, %d inimigos derrotados, %d chefe(s)." % [
		reached_layer, total_layers, level(), power, gold, nodes_cleared, enemies_defeated, bosses_defeated()]
	var bonus_tag: String = " (em dobro na 1ª Descida!)" if first_run else ""
	var next_line: String = "Ecos ganhos: +%d%s (total %d). Nenhuma Descida se perde: os Ecos ficam para a próxima Descida." % [
		earned, bonus_tag, total]
	# Próximo desbloqueio do Santuário: o mais barato ainda não comprado (revisão de game design).
	var unlock_line: String = ""
	var cheapest: Dictionary = {}
	for entry: Dictionary in SanctuaryRules.catalog():
		if meta_unlocks.has(str(entry["id"])):
			continue
		if cheapest.is_empty() or int(entry["cost"]) < int(cheapest["cost"]):
			cheapest = entry
	if not cheapest.is_empty():
		var missing: int = maxi(int(cheapest["cost"]) - total, 0)
		unlock_line = "Próximo no Santuário: %s (custo %d Ecos%s)." % [str(cheapest["name"]), int(cheapest["cost"]),
			", já dá para comprar" if missing == 0 else ", faltam %d" % missing]
	return {
		"victory": victory,
		"first_run": first_run,
		"unlock_line": unlock_line,
		"echoes": earned,
		"killer_line": killer_line,
		"tip_line": teaching_tip(),
		"accomplished_line": accomplished,
		"next_line": next_line,
	}


## Skills aprendidas, prontas para o combate.
func skills() -> Array[CombatSkill]:
	var found: Array[CombatSkill] = []
	for skill_id: String in learned_skills:
		found.append(data.combat_skill(skill_id))
	return found


func can_buy_skill() -> bool:
	if phase != Phase.SHOP or skill_offer.is_empty() or learned_skills.size() >= RunRules.MAX_SKILLS:
		return false
	return gold >= data.skill_price(skill_offer)


func buy_skill() -> bool:
	if not can_buy_skill():
		return false
	var price: int = data.skill_price(skill_offer)
	gold -= price
	learned_skills.append(skill_offer)
	_emit(RunEvent.Type.SPENT, skill_offer, price)
	skill_offer = ""
	return true


## Dá para multiplicar o baú agora? Uma vez por baú; a Moeda da Sorte gasta uma moeda, o
## anúncio (opcional, GDD §16) é de graça (ADR-0027).
func can_boost_chest(source: String) -> bool:
	if phase != Phase.CHOOSING or last_chest.is_empty() or bool(last_chest["boosted"]):
		return false
	if source == "lucky_coin":
		return consumable_count(RunRules.LUCKY_COIN_ID) > 0
	return source == "ad"


func boost_chest(source: String) -> bool:
	if not can_boost_chest(source):
		return false
	if source == "lucky_coin":
		consumables[RunRules.LUCKY_COIN_ID] = consumable_count(RunRules.LUCKY_COIN_ID) - 1
		_emit(RunEvent.Type.ITEM_USED, RunRules.LUCKY_COIN_ID, 1)
	var percent: int = RunRules.chest_multiplier(streams.loot())
	var base: int = int(last_chest["gold"])
	var bonus: int = roundi(base * (percent - 100) / 100.0)
	_gain_gold(bonus, "chest_boost")
	if percent >= 200 and total_consumables() < RunRules.MAX_CONSUMABLES:
		consumables["murky_potion"] = consumable_count("murky_potion") + 1
		_emit(RunEvent.Type.ITEM_GAINED, "murky_potion", 1)
		last_chest["potion"] = true
	last_chest["boosted"] = true
	last_chest["multiplier"] = percent
	last_chest["bonus"] = bonus
	return true


func consumable_count(item_id: String) -> int:
	return int(consumables.get(item_id, 0))


func total_consumables() -> int:
	var total: int = 0
	for item_id: String in consumables:
		total += int(consumables[item_id])
	return total


## Quantos ainda podem ser usados na luta em andamento.
func available_in_fight(item_id: String) -> int:
	if combat == null:
		return consumable_count(item_id)
	return consumable_count(item_id) - _used_in_fight(item_id)


func campfire_skills() -> Array[String]:
	var found: Array[String] = []
	for skill_id: Variant in data.classes[class_id]["campfire_skills"]:
		found.append(str(skill_id))
	return found


func item_price(item_id: String) -> int:
	return int(data.items[item_id]["price"])


# --- Mapa ------------------------------------------------------------------------

func choose_node(node_id: int) -> bool:
	if phase != Phase.CHOOSING:
		return false
	var chosen: MapNode = null
	for option: MapNode in options():
		if option.id == node_id:
			chosen = option
	if chosen == null:
		return false
	# O Perseguidor alcançou a Bibiana: a luta é forçada antes de ela se mover (GDD §13, item 3).
	if pursuer_pending:
		_begin_roaming_fight()
		return true
	_advance_pursuer(chosen)
	current_node_id = node_id
	_emit(RunEvent.Type.NODE, MapNode.KIND_LETTERS[chosen.kind], node_id)
	if chosen.is_fight():
		_begin_fight(chosen)
	elif chosen.kind == MapNode.Kind.CHEST:
		var level: int = RunRules.layer_level(chosen.layer, map.layer_count,
			int(scenario()["min_level"]), int(scenario()["max_level"]))
		var gold_before_chest: int = gold
		_gain_gold(RunRules.chest_gold(level, streams.loot(), player_stats().luck), "chest")
		last_chest = {"gold": gold - gold_before_chest, "boosted": false, "multiplier": 100}
		if first_run and not first_chest_opened:
			first_chest_opened = true
			var uncommon_pool: Array[String] = _drop_pool("uncommon", false)
			if not uncommon_pool.is_empty():
				var chest_item: String = uncommon_pool[streams.loot().draw_index(uncommon_pool.size())]
				var slot: String = str(data.items[chest_item]["slot"])
				var old_id: String = str(equipment.get(slot, ""))
				if old_id.is_empty() or str(data.items[old_id]["rarity"]) == "worn":
					var old_max: int = player_stats().max_hp
					equipment[slot] = chest_item
					_adjust_hp(old_max)
					_emit(RunEvent.Type.EQUIPPED, chest_item)
				last_chest["item"] = chest_item
			if total_consumables() < RunRules.MAX_CONSUMABLES:
				_grant_lucky_coin()
				last_chest["lucky_coin"] = true
		else:
			_roll_lucky_coin(RunRules.LUCKY_COIN_CHEST_PERCENT)
		_roll_firewood(RunRules.FIREWOOD_CHEST_PERCENT)
		nodes_cleared += 1
		_apply_luck_to_layer(chosen.layer + 1)
	elif chosen.kind == MapNode.Kind.BONFIRE:
		embers = 0
		campfire_lit = false
		phase = Phase.CAMPFIRE
		_emit(RunEvent.Type.CAMPFIRE, "open", embers)
	elif chosen.kind == MapNode.Kind.EVENT:
		current_event_id = _draw_event_id()
		last_event_result = {}
		phase = Phase.EVENT
		_emit(RunEvent.Type.EVENT, current_event_id, node_id)
	else:
		nodes_cleared += 1
		_apply_luck_to_layer(chosen.layer + 1)
	return true


# --- Eventos de mapa (GDD §5 e §6, D6, ADR-0033) -----------------------------------

func current_event() -> Dictionary:
	if current_event_id.is_empty() or not data.events.has(current_event_id):
		return {}
	return data.events[current_event_id]


func can_choose_event_option(option_index: int) -> bool:
	if phase != Phase.EVENT or current_event_id.is_empty() or not data.events.has(current_event_id):
		return false
	var choices: Array = data.events[current_event_id]["choices"]
	if option_index < 0 or option_index >= choices.size():
		return false
	var choice: Dictionary = choices[option_index]
	if gold < int(choice.get("cost_gold", 0)):
		return false
	var cost_item: String = str(choice.get("cost_item", ""))
	if not cost_item.is_empty() and consumable_count(cost_item) <= 0:
		return false
	var cost_hp_pct: int = int(choice.get("cost_hp_percent", 0))
	if cost_hp_pct > 0:
		var hp_cost: int = maxi(1, roundi(player_stats().max_hp * cost_hp_pct / 100.0))
		if hp <= hp_cost:
			return false
	return true


func choose_event_option(option_index: int, called_side: int = CoinRules.HEADS, forced_coin: int = -1) -> bool:
	if not can_choose_event_option(option_index):
		return false
	var event_def: Dictionary = data.events[current_event_id]
	var choice: Dictionary = event_def["choices"][option_index]
	var cost_gold: int = int(choice.get("cost_gold", 0))
	if cost_gold > 0:
		gold -= cost_gold
		_emit(RunEvent.Type.SPENT, "event:" + str(choice["id"]), cost_gold)
	var cost_item: String = str(choice.get("cost_item", ""))
	if not cost_item.is_empty():
		consumables[cost_item] = consumable_count(cost_item) - 1
		_emit(RunEvent.Type.ITEM_USED, cost_item, 1)
	var cost_hp_pct: int = int(choice.get("cost_hp_percent", 0))
	if cost_hp_pct > 0:
		var hp_cost: int = maxi(1, roundi(player_stats().max_hp * cost_hp_pct / 100.0))
		hp = maxi(1, hp - hp_cost)
	var is_coin: bool = bool(choice.get("coin", false))
	var coin_success: bool = true
	var outcome: Dictionary
	if is_coin:
		coin_success = streams.coin().draw_percent(CoinRules.chance())
		if forced_coin >= 0:
			coin_success = forced_coin == 1
		coin.record(coin_success)
		outcome = choice["heads"] if coin_success else choice["tails"]
		_emit(RunEvent.Type.EVENT_COIN, str(choice["id"]), 1 if coin_success else 0)
	else:
		outcome = choice["outcome"]
	var effect_lines: Array[String] = _apply_event_outcome(outcome)
	var resolved_event_id: String = current_event_id
	last_event_result = {
		"event_id": resolved_event_id,
		"title": str(event_def["title"]),
		"choice_id": str(choice["id"]),
		"choice_label": str(choice["label"]),
		"coin": is_coin,
		"coin_called": called_side,
		"coin_success": coin_success,
		"text": str(outcome["text"]),
		"effects": effect_lines,
	}
	_emit(RunEvent.Type.EVENT_CHOICE, "%s:%s" % [resolved_event_id, str(choice["id"])], option_index)
	current_event_id = ""
	phase = Phase.CHOOSING
	nodes_cleared += 1
	_apply_luck_to_layer(current_node().layer + 1)
	return true


func _apply_event_outcome(outcome: Dictionary) -> Array[String]:
	var effect_lines: Array[String] = []
	var delta_gold: int = int(outcome.get("gold", 0))
	if delta_gold > 0:
		_gain_gold(delta_gold, "event")
		effect_lines.append("Ouro +%d (total %d)." % [delta_gold, gold])
	elif delta_gold < 0:
		var lost: int = mini(gold, -delta_gold)
		if lost > 0:
			gold -= lost
			_emit(RunEvent.Type.SPENT, "event_loss", lost)
		effect_lines.append("Ouro -%d (total %d)." % [lost, gold])
	var delta_power: float = float(outcome.get("power", 0.35))
	if delta_power > 0.0:
		_gain_power(delta_power)
		effect_lines.append("Poder +%.2f (total %.2f)." % [delta_power, power])
	var c_bonus: int = int(outcome.get("crit_bonus", 0))
	var c_combats: int = int(outcome.get("crit_combats", 0))
	if c_bonus != 0 and c_combats > 0:
		event_crit_bonus = c_bonus
		event_crit_combats = c_combats
		effect_lines.append("CRIT %+d pontos por %d lutas." % [c_bonus, c_combats])
	var buff_id: String = str(outcome.get("buff", ""))
	if not buff_id.is_empty() and data.campfire_skills.has(buff_id):
		var skill_def: Dictionary = data.campfire_skills[buff_id]
		buffs[buff_id] = int(skill_def["combats"])
		effect_lines.append("Buff: %s por %d lutas." % [str(skill_def["name"]), int(skill_def["combats"])])
	var dis_id: String = str(outcome.get("disease", ""))
	if dis_id == "cure":
		if not diseases.is_empty():
			var old_max: int = player_stats().max_hp
			var cured: String = diseases[0]
			diseases.remove_at(0)
			_adjust_hp(old_max)
			effect_lines.append("Curou doença: %s." % Diseases.display_name(cured))
	elif not dis_id.is_empty() and not diseases.has(dis_id):
		var old_max: int = player_stats().max_hp
		diseases.append(dis_id)
		_adjust_hp(old_max)
		effect_lines.append("Contraiu doença: %s (-15%% de HP máx.)." % Diseases.display_name(dis_id))
	var hp_pct: int = int(outcome.get("hp_percent", 0))
	if hp_pct != 0:
		var max_h: int = player_stats().max_hp
		var delta_hp: int = roundi(max_h * hp_pct / 100.0)
		hp = clampi(hp + delta_hp, 1, max_h)
		effect_lines.append("HP %+d (%d/%d)." % [delta_hp, hp, max_h])
	var mp_pct: int = int(outcome.get("mp_percent", 0))
	if mp_pct != 0:
		var max_m: int = player_stats().max_mp
		var delta_mp: int = roundi(max_m * mp_pct / 100.0)
		mp = clampi(mp + delta_mp, 0, max_m)
		effect_lines.append("MP %+d (%d/%d)." % [delta_mp, mp, max_m])
	var item_id: String = str(outcome.get("item", ""))
	if not item_id.is_empty() and data.items.has(item_id):
		var slot: String = str(data.items[item_id]["slot"])
		if slot == "consumable":
			if total_consumables() < RunRules.MAX_CONSUMABLES:
				consumables[item_id] = consumable_count(item_id) + 1
				_emit(RunEvent.Type.ITEM_GAINED, item_id, 1)
				effect_lines.append("Recebeu: %s." % str(data.items[item_id]["name"]))
		else:
			var old_max: int = player_stats().max_hp
			equipment[slot] = item_id
			_adjust_hp(old_max)
			_emit(RunEvent.Type.EQUIPPED, item_id)
			effect_lines.append("Equipou: %s." % str(data.items[item_id]["name"]))
	return effect_lines


func _draw_event_id() -> String:
	var all_ids: Array[String] = data.scenario_events(scenario_ids[scenario_index])
	if all_ids.is_empty():
		var keys: Array = data.events.keys()
		keys.sort()
		for k: Variant in keys:
			all_ids.append(str(k))
	var pool: Array[String] = []
	for event_id: String in all_ids:
		if not seen_events.has(event_id):
			pool.append(event_id)
	if pool.is_empty():
		seen_events.clear()
		pool = all_ids.duplicate()
	var picked: String = pool[streams.loot().draw_index(pool.size())]
	seen_events.append(picked)
	return picked


# --- Luta ------------------------------------------------------------------------

## Fecha a luta já terminada e aplica o resultado: Poder e ouro na vitória (GDD §9 e
## §15), nada na fuga, fim da Descida na derrota.
func finish_fight() -> bool:
	if phase != Phase.FIGHT or combat == null or combat.outcome == Combat.Outcome.ONGOING:
		return false
	var node: MapNode = current_node()
	for item_id: String in consumables.keys():
		var used: int = _used_in_fight(item_id)
		if used > 0:
			consumables[item_id] = consumable_count(item_id) - used
			_emit(RunEvent.Type.ITEM_USED, item_id, used)
	hp = combat.player.hp
	mp = combat.player.mp
	diseases.assign(combat.player.diseases)
	var enemy_hp_pct: int = combat.enemy.hp_percent()
	var fatal_move: String = _fatal_move_id(combat)
	var outcome: Combat.Outcome = combat.outcome
	combat = null
	_emit(RunEvent.Type.FIGHT_ENDED, "", outcome)
	if roaming_fight:
		return _finish_roaming_fight(outcome, enemy_hp_pct, fatal_move)
	nodes_cleared += 1
	match outcome:
		Combat.Outcome.DEFEAT:
			defeated_by_id = node.enemy_id
			defeated_by_level = node.level
			defeated_by_hp_percent = enemy_hp_pct
			defeated_by_move = fatal_move
			_end(false)
		Combat.Outcome.FLED:
			phase = Phase.CHOOSING
			_apply_luck_to_layer(node.layer + 1)
			_raise_alarm(RoamingRules.ALARM_FLEE)
		Combat.Outcome.VICTORY:
			var enemy_type: String = RunRules.enemy_type_for(node.kind, node.is_mutated())
			var stats_before: Stats = player_stats()
			var gold_before: int = gold
			var power_gain: float = RunRules.power_gain(node.level, enemy_type)
			_gain_power(power_gain)
			_gain_gold(RunRules.gold_drop(node.level, enemy_type, streams.loot()), "fight")
			enemies_defeated += 1
			defeated_enemy_ids.append(node.enemy_id)
			if node.kind == MapNode.Kind.ELITE:
				_raise_alarm(RoamingRules.ALARM_ELITE)
			last_reward = {"enemy_id": node.enemy_id, "mutation": node.mutation, "level": node.level,
				"power": power_gain, "gold": gold - gold_before, "before": stats_before, "after": player_stats()}
			_roll_drops(enemy_type)
			if node.kind == MapNode.Kind.BOSS:
				if scenario_index + 1 < scenario_ids.size():
					_enter_scenario(scenario_index + 1)
				else:
					_end(true)
			else:
				_apply_luck_to_layer(node.layer + 1)
				_open_shop()
	return true


# --- Roaming boss (GDD §13, ADR-0066) --------------------------------------------------

func roaming_enabled() -> bool:
	return (roaming_override or RoamingRules.enabled_for(scenario())) and data.enemies.has(RoamingRules.ENEMY_ID)


func pursuer_active() -> bool:
	return pursuer_distance >= 0 or pursuer_pending


## Sobe o medidor; ao encher, o Perseguidor entra no mapa a [constant RoamingRules.START_DISTANCE] nós
## e o sino toca duas vezes. Não sobe com o Perseguidor ativo ou já derrotado.
func _raise_alarm(amount: int) -> void:
	if not roaming_enabled() or pursuer_active() or pursuer_defeated or is_over():
		return
	alarm += amount
	if alarm >= RoamingRules.ALARM_THRESHOLD and current_node().layer >= RoamingRules.MIN_LAYER:
		alarm = 0
		pursuer_distance = RoamingRules.START_DISTANCE
		_emit(RunEvent.Type.PURSUER, "alarm", pursuer_distance)


## A cada nó que o jogador escolhe, o Perseguidor avança 1; ele nunca entra em fogueira (não avança
## quando o destino é uma fogueira). Ao chegar a 0, o encontro fica pendente.
func _advance_pursuer(chosen: MapNode) -> void:
	if pursuer_distance < 0 or chosen.kind == MapNode.Kind.BONFIRE:
		return
	pursuer_distance -= 1
	_emit(RunEvent.Type.PURSUER, "step", pursuer_distance)
	if pursuer_distance <= 0:
		pursuer_distance = -1
		pursuer_pending = true
		_emit(RunEvent.Type.PURSUER, "caught", 0)


func _begin_roaming_fight() -> void:
	pursuer_pending = false
	pursuer_distance = -1
	roaming_fight = true
	var node: MapNode = current_node()
	roaming_level = RunRules.layer_level(node.layer, map.layer_count, int(scenario()["min_level"]),
		int(scenario()["max_level"])) + RoamingRules.LEVEL_BONUS
	_start_combat(RoamingRules.ENEMY_ID, roaming_level, "", false)


## Fim da luta contra o roaming boss: Poder ×3, ouro, drop e Moeda da Sorte; derrota encerra a Descida.
func _finish_roaming_fight(outcome: Combat.Outcome, enemy_hp_pct: int, fatal_move: String) -> bool:
	roaming_fight = false
	if outcome == Combat.Outcome.FLED:
		# Inalcançável (sem fuga), mas nunca conta como vitória.
		phase = Phase.CHOOSING
		return true
	if outcome == Combat.Outcome.DEFEAT:
		defeated_by_id = RoamingRules.ENEMY_ID
		defeated_by_level = roaming_level
		defeated_by_hp_percent = enemy_hp_pct
		defeated_by_move = fatal_move
		_end(false)
		return true
	var stats_before: Stats = player_stats()
	var gold_before: int = gold
	var power_gain: float = RunRules.power_gain(roaming_level, "roaming_boss")
	_gain_power(power_gain)
	_gain_gold(RunRules.gold_drop(roaming_level, "roaming_boss", streams.loot()), "fight")
	enemies_defeated += 1
	defeated_enemy_ids.append(RoamingRules.ENEMY_ID)
	pursuer_defeated = true
	last_reward = {"enemy_id": RoamingRules.ENEMY_ID, "mutation": "", "level": roaming_level,
		"power": power_gain, "gold": gold - gold_before, "before": stats_before, "after": player_stats()}
	_roll_drops("elite")
	if total_consumables() < RunRules.MAX_CONSUMABLES:
		_grant_lucky_coin()
	_open_shop()
	return true


func _begin_fight(node: MapNode) -> void:
	_start_combat(node.enemy_id, node.level, node.mutation, node.kind == MapNode.Kind.AMBUSH)


func _start_combat(enemy_id: String, level: int, mutation: String, ambushed: bool) -> void:
	var veteran: bool = str(data.classes[class_id]["passive"]) == "veteran"
	var unit: Combatant = Combatant.player(PLAYER_NAME, player_stats(), veteran)
	unit.hp = clampi(hp, 1, unit.stats.max_hp)
	unit.mp = clampi(mp, 0, unit.stats.max_mp)
	# Os buffs valem nesta luta e contam ao começar (ADR-0011, ADR-0033).
	for skill_id: String in buffs.keys():
		buffs[skill_id] = int(buffs[skill_id]) - 1
		if int(buffs[skill_id]) <= 0:
			buffs.erase(skill_id)
	if event_crit_combats > 0:
		event_crit_combats -= 1
		if event_crit_combats <= 0:
			event_crit_bonus = 0
	unit.diseases = diseases.duplicate()
	combat = Combat.new(unit, data.make_enemy(enemy_id, level, mutation), streams, coin)
	combat.ambushed = ambushed
	combat.lucky_coins = consumable_count(RunRules.LUCKY_COIN_ID)
	phase = Phase.FIGHT
	_emit(RunEvent.Type.FIGHT_STARTED, enemy_id, level)
	combat.start()


func _used_in_fight(item_id: String) -> int:
	if combat == null:
		return 0
	var used: int = 0
	for event: CombatEvent in combat.history:
		# Moeda da Sorte gasta: o lance foi rejogado (ADR-0026).
		if item_id == RunRules.LUCKY_COIN_ID and event.type == CombatEvent.Type.COIN and event.extra == 1:
			used += 1
		if event.type == CombatEvent.Type.ACTION and event.side == Combatant.PLAYER and event.label == item_id:
			used += 1
	return used


# --- Fogueira (GDD §12) ------------------------------------------------------------

## Acende a fogueira do nó, gastando 1 Galho Seco, e dá as Brasas (GDD §12, ADR-0028).
func can_light_campfire() -> bool:
	return phase == Phase.CAMPFIRE and not campfire_lit and consumable_count(RunRules.FIREWOOD_ID) > 0


func light_campfire() -> bool:
	if not can_light_campfire():
		return false
	consumables[RunRules.FIREWOOD_ID] = consumable_count(RunRules.FIREWOOD_ID) - 1
	_emit(RunEvent.Type.ITEM_USED, RunRules.FIREWOOD_ID, 1)
	campfire_lit = true
	embers = RunRules.EMBERS + (SanctuaryRules.GRAVEDIGGER_EXTRA_EMBERS if meta_unlocks.has("gravedigger_chronicle") else 0)
	if meta_unlocks.has("tome_of_edge") and data.campfire_skills.has(SanctuaryRules.EDGE_CAMPFIRE_BUFF):
		buffs[SanctuaryRules.EDGE_CAMPFIRE_BUFF] = maxi(
			int(buffs.get(SanctuaryRules.EDGE_CAMPFIRE_BUFF, 0)), SanctuaryRules.EDGE_CAMPFIRE_COMBATS)
	_emit(RunEvent.Type.CAMPFIRE, "lit", embers)
	return true


## Trata a primeira doença por 1 Brasa (GDD §11 e §12, ADR-0030); o HP máximo volta.
func can_treat_disease() -> bool:
	return phase == Phase.CAMPFIRE and not diseases.is_empty() and embers >= RunRules.TREAT_COST


func treat_disease() -> bool:
	if not can_treat_disease():
		return false
	var old_max: int = player_stats().max_hp
	embers -= RunRules.TREAT_COST
	_emit(RunEvent.Type.CAMPFIRE, "treat", embers)
	diseases.remove_at(0)
	_adjust_hp(old_max)
	return true


func rest() -> bool:
	if phase != Phase.CAMPFIRE or embers < RunRules.REST_COST:
		return false
	embers -= RunRules.REST_COST
	var stats: Stats = player_stats()
	hp = mini(stats.max_hp, hp + roundi(stats.max_hp * RunRules.REST_PERCENT / 100.0))
	mp = mini(stats.max_mp, mp + roundi(stats.max_mp * RunRules.REST_PERCENT / 100.0))
	_emit(RunEvent.Type.CAMPFIRE, "rest", embers)
	_raise_alarm(RoamingRules.ALARM_REST)
	return true


func use_campfire_skill(skill_id: String) -> bool:
	if phase != Phase.CAMPFIRE or embers < RunRules.CAMPFIRE_SKILL_COST or not campfire_skills().has(skill_id):
		return false
	var old_max: int = player_stats().max_hp
	embers -= RunRules.CAMPFIRE_SKILL_COST
	buffs[skill_id] = int(data.campfire_skills[skill_id]["combats"])
	_adjust_hp(old_max)
	_emit(RunEvent.Type.CAMPFIRE, skill_id, embers)
	return true


func leave_campfire() -> bool:
	if phase != Phase.CAMPFIRE:
		return false
	phase = Phase.CHOOSING
	nodes_cleared += 1
	_apply_luck_to_layer(current_node().layer + 1)
	_emit(RunEvent.Type.CAMPFIRE, "leave", embers)
	return true


# --- Loja (GDD §15) --------------------------------------------------------------------

func can_buy(item_id: String) -> bool:
	if phase != Phase.SHOP or not shop_offer.has(item_id) or gold < item_price(item_id):
		return false
	if str(data.items[item_id]["slot"]) == "consumable" and total_consumables() >= RunRules.MAX_CONSUMABLES:
		return false
	return true


func buy(item_id: String) -> bool:
	if not can_buy(item_id):
		return false
	var price: int = item_price(item_id)
	gold -= price
	shop_offer.erase(item_id)
	_emit(RunEvent.Type.SPENT, item_id, price)
	var slot: String = str(data.items[item_id]["slot"])
	if slot == "consumable":
		consumables[item_id] = consumable_count(item_id) + 1
		_emit(RunEvent.Type.ITEM_GAINED, item_id, 1)
	else:
		var old_max: int = player_stats().max_hp
		equipment[slot] = item_id
		_adjust_hp(old_max)
		_emit(RunEvent.Type.EQUIPPED, item_id)
	return true


func reroll_cost() -> int:
	return RunRules.reroll_cost(shop_rerolls)


func reroll_shop() -> bool:
	if phase != Phase.SHOP or gold < reroll_cost():
		return false
	var cost: int = reroll_cost()
	gold -= cost
	shop_rerolls += 1
	_emit(RunEvent.Type.SPENT, "reroll", cost)
	_stock_shop()
	_emit(RunEvent.Type.SHOP, "reroll", shop_offer.size())
	return true


## Equipa o drop pendente; o item que estava no espaço é vendido a 40% (ADR-0022).
func take_drop() -> bool:
	if phase != Phase.SHOP or pending_drop.is_empty():
		return false
	var slot: String = str(data.items[pending_drop]["slot"])
	var old_id: String = str(equipment.get(slot, ""))
	if not old_id.is_empty():
		var value: int = RunRules.sell_value(item_price(old_id))
		gold += value
		_emit(RunEvent.Type.SOLD, old_id, value)
	var old_max: int = player_stats().max_hp
	equipment[slot] = pending_drop
	_adjust_hp(old_max)
	_emit(RunEvent.Type.EQUIPPED, pending_drop)
	pending_drop = ""
	return true


func sell_drop() -> bool:
	if phase != Phase.SHOP or pending_drop.is_empty():
		return false
	var value: int = RunRules.sell_value(item_price(pending_drop))
	gold += value
	_emit(RunEvent.Type.SOLD, pending_drop, value)
	pending_drop = ""
	return true


## A loja não tem o que fazer: nenhum drop pendente e ouro menor que o item mais barato que ela poderia vender
## e que a skill (ADR-0070). A tela a pula, sem mexer em nenhum sorteio.
func shop_is_useless() -> bool:
	if phase != Phase.SHOP or not pending_drop.is_empty() or can_buy_skill():
		return false
	for item_id: Variant in data.items.keys():
		var item: Dictionary = data.items[item_id]
		if int(item["price"]) > 0 and str(item["rarity"]) != "rare" and gold >= item_price(str(item_id)):
			return false
	return true


func leave_shop() -> bool:
	if phase != Phase.SHOP:
		return false
	sell_drop()
	phase = Phase.CHOOSING
	shop_offer.clear()
	skill_offer = ""
	_emit(RunEvent.Type.SHOP, "leave", 0)
	return true


## Drops da vitória (GDD §10, ADR-0022, ADR-0033), no fluxo de loot: equipamento com a chance do tipo
## de inimigo e, à parte, um consumível de cura. O mini boss garante equipamento raro, Galhos Secos e Moeda da Sorte.
func _roll_drops(enemy_type: String) -> void:
	pending_drop = ""
	last_reward["drop"] = ""
	last_reward["consumable"] = ""
	if enemy_type == "boss":
		if total_consumables() < RunRules.MAX_CONSUMABLES:
			_grant_lucky_coin()
		_roll_firewood(100)
		return
	var loot: Pcg32 = streams.loot()
	var luck: int = player_stats().luck
	var bad_luck: bool = coin.bad_luck()
	var guaranteed_rare: bool = enemy_type == "mini_boss" or (first_run and enemy_type == "elite")
	if guaranteed_rare or bad_luck or RunRules.equipment_drops(enemy_type, loot, luck):
		var rarity: String = "rare" if guaranteed_rare else RunRules.drop_rarity(
			enemy_type, loot, luck, RunRules.BAD_LUCK_RARITY_SHIFT if bad_luck else 0)
		if bad_luck and not guaranteed_rare:
			coin.losses_in_row = 0
			last_reward["bad_luck"] = true
		var pool: Array[String] = _drop_pool(rarity, false)
		if pool.is_empty():
			pool = _drop_pool("common", false)
		pending_drop = pool[loot.draw_index(pool.size())]
		_emit(RunEvent.Type.DROP, pending_drop)
	if RunRules.consumable_drops(enemy_type, loot) and total_consumables() < RunRules.MAX_CONSUMABLES:
		var potions: Array[String] = _drop_pool("", true)
		var found: String = potions[loot.draw_index(potions.size())]
		consumables[found] = consumable_count(found) + 1
		_emit(RunEvent.Type.ITEM_GAINED, found, 1)
		last_reward["consumable"] = found
	if enemy_type == "mini_boss":
		if total_consumables() < RunRules.MAX_CONSUMABLES:
			_grant_lucky_coin()
	elif enemy_type == "elite":
		if guaranteed_rare:
			if total_consumables() < RunRules.MAX_CONSUMABLES:
				_grant_lucky_coin()
		else:
			_roll_lucky_coin(RunRules.LUCKY_COIN_ELITE_PERCENT)
	elif enemy_type == "mutated":
		_roll_lucky_coin(RunRules.LUCKY_COIN_MUTATED_PERCENT)
	_roll_firewood(int(RunRules.FIREWOOD_DROP_PERCENT.get(enemy_type, 0)))
	last_reward["drop"] = pending_drop


## Moeda da Sorte (ADR-0026): chance em % mais SORTE; respeita o limite da mochila.
func _roll_lucky_coin(percent: int) -> void:
	if total_consumables() >= RunRules.MAX_CONSUMABLES:
		return
	if streams.loot().draw_percent(percent + maxi(player_stats().luck, 0)):
		_grant_lucky_coin()


## Galhos Secos (ADR-0028): chance em % mais SORTE; respeita o limite da mochila.
func _roll_firewood(percent: int) -> void:
	if percent <= 0 or total_consumables() >= RunRules.MAX_CONSUMABLES:
		return
	if streams.loot().draw_percent(percent + maxi(player_stats().luck, 0)):
		consumables[RunRules.FIREWOOD_ID] = consumable_count(RunRules.FIREWOOD_ID) + 1
		_emit(RunEvent.Type.ITEM_GAINED, RunRules.FIREWOOD_ID, 1)
		last_reward["firewood"] = true


func _grant_lucky_coin() -> void:
	consumables[RunRules.LUCKY_COIN_ID] = consumable_count(RunRules.LUCKY_COIN_ID) + 1
	_emit(RunEvent.Type.ITEM_GAINED, RunRules.LUCKY_COIN_ID, 1)
	last_reward["lucky_coin"] = true


## Ids com preço, em ordem, de uma raridade de equipamento (ou os consumíveis de cura).
func _drop_pool(rarity: String, consumable: bool) -> Array[String]:
	var pool: Array[String] = []
	var ids: Array = data.items.keys()
	ids.sort()
	for item_id: Variant in ids:
		var item: Dictionary = data.items[item_id]
		if int(item["price"]) <= 0:
			continue
		var is_consumable: bool = str(item["slot"]) == "consumable"
		if consumable:
			if is_consumable and (int(item.get("heal_hp_percent", 0)) > 0 or int(item.get("heal_mp_percent", 0)) > 0):
				pool.append(str(item_id))
		elif not is_consumable and str(item["rarity"]) == rarity:
			pool.append(str(item_id))
	return pool


func _open_shop() -> void:
	phase = Phase.SHOP
	shop_rerolls = 0
	_stock_shop()
	_stock_skill()
	_emit(RunEvent.Type.SHOP, "open", shop_offer.size())


## Uma skill da classe ainda não aprendida, sorteada no fluxo de loot (ADR-0024).
func _stock_skill() -> void:
	skill_offer = ""
	var pool: Array[String] = []
	for skill_id: String in data.shop_skill_ids(class_id):
		if not learned_skills.has(skill_id):
			pool.append(skill_id)
	if not pool.is_empty():
		skill_offer = pool[streams.loot().draw_index(pool.size())]


## Sorteia no fluxo de loot 2 equipamentos e 2 consumíveis entre os itens com preço.
func _stock_shop() -> void:
	var equipment_pool: Array[String] = []
	var consumable_pool: Array[String] = []
	var ids: Array = data.items.keys()
	ids.sort()
	for item_id: Variant in ids:
		var item: Dictionary = data.items[item_id]
		if int(item["price"]) <= 0 or str(item["rarity"]) == "rare":
			continue
		if str(item["slot"]) == "consumable":
			consumable_pool.append(str(item_id))
		else:
			equipment_pool.append(str(item_id))
	shop_offer.clear()
	_pick_into(equipment_pool, RunRules.SHOP_EQUIPMENT)
	_pick_into(consumable_pool, RunRules.SHOP_CONSUMABLES)


func _pick_into(pool: Array[String], count: int) -> void:
	var shuffled: Array = streams.loot().shuffled_copy(pool)
	for index: int in mini(count, shuffled.size()):
		shop_offer.append(str(shuffled[index]))


# --- Internos --------------------------------------------------------------------------

func _enter_scenario(index: int) -> void:
	# Cada mapa garante (antes de gerar o mapa: a checagem de vencibilidade conta com eles) os Galhos Secos de uma fogueira (ADR-0028); o resto é recurso raro.
	consumables[RunRules.FIREWOOD_ID] = consumable_count(RunRules.FIREWOOD_ID) + RunRules.FIREWOOD_PER_MAP
	_emit(RunEvent.Type.ITEM_GAINED, RunRules.FIREWOOD_ID, RunRules.FIREWOOD_PER_MAP)
	scenario_index = index
	# Cada cenário começa sem alarme e sem Perseguidor (GDD §13).
	alarm = 0
	pursuer_distance = -1
	pursuer_pending = false
	pursuer_defeated = false
	var entry: Dictionary = scenario()
	var config: MapConfig = MapConfig.for_layers(int(entry["layers"]))
	config.weight_event = RunRules.PROTOTYPE_EVENT_WEIGHT
	var target: float = RunRules.FIRST_RUN_WINNABLE_TARGET if (first_run and index == 0) else float(entry["winnable_target"])
	phase = Phase.CHOOSING
	map_check = Winnability.new()
	for attempt: int in Winnability.MAX_MAPS:
		map = MapGenerator.generate(config, streams.map())
		_assign_enemies(entry)
		if first_run and index == 0:
			_apply_first_run_guarantees(entry, config)
			_restore_route_fights(entry)
		current_node_id = map.start_id
		if winnability_runs <= 0:
			break
		# GDD §5: o mapa precisa de um caminho vencível; se não der, descarta e gera outro.
		if map_check.check(self, config, winnability_runs, target, attempt):
			break
		if attempt < Winnability.MAX_MAPS - 1:
			map_check.maps_discarded += 1
	_emit(RunEvent.Type.SCENARIO, scenario_ids[index], index)


## Depois das garantias da 1ª Descida (que trocam nós por baú), reaplica a regra de 2 lutas por rota
## (ADR-0067) convertendo nós tardios; o baú garantido da camada 2 fica protegido e cada nó convertido
## recebe o Cidadão Infectado no nível da camada, como as outras garantias.
func _restore_route_fights(entry: Dictionary) -> void:
	var protected: PackedInt32Array = PackedInt32Array()
	for node: MapNode in map.layer_nodes(2):
		if node.kind == MapNode.Kind.CHEST:
			protected.append(node.id)
	for id: int in MapGenerator.ensure_fights_on_every_route(map, protected):
		var node: MapNode = map.node_by_id(id)
		node.enemy_id = RunRules.FIRST_RUN_FIRST_ENEMY
		node.level = RunRules.layer_level(node.layer, map.layer_count, int(entry["min_level"]), int(entry["max_level"]))
		node.mutation = ""


## Garantias da primeira Descida (F-019, ADR-0031): camada 1 sempre com Cidadão Infectado
## (mostra o aviso e o lance de moeda no 2º turno), baú garantido na camada 2, elite
## garantido no meio do mapa (camada 3 ou 4) e níveis comuns suavizados para que quase
## todos cheguem ao Coveiro.
func _apply_first_run_guarantees(entry: Dictionary, config: MapConfig) -> void:
	var low: int = int(entry["min_level"])
	var high: int = int(entry["max_level"])
	for option: MapNode in map.layer_nodes(1):
		option.kind = MapNode.Kind.BATTLE
		option.enemy_id = RunRules.FIRST_RUN_FIRST_ENEMY
		option.level = low
	var has_early_chest: bool = false
	for node: MapNode in map.layer_nodes(2):
		if node.kind == MapNode.Kind.CHEST and (node.column == 1 or node.column == 2):
			has_early_chest = true
	if not has_early_chest:
		for col: int in [1, 2, 0, 3]:
			var candidate: MapNode = map.node_at(2, col)
			if candidate == null or candidate.kind == MapNode.Kind.BONFIRE:
				continue
			var saved_kind: MapNode.Kind = candidate.kind
			var saved_enemy: String = candidate.enemy_id
			var saved_level: int = candidate.level
			var saved_mutation: String = candidate.mutation
			var changed_children: Array[Array] = []
			for next_id: int in candidate.next_ids:
				var child: MapNode = map.node_by_id(next_id)
				if child.kind == MapNode.Kind.CHEST:
					changed_children.append([child, child.kind, child.enemy_id, child.level, child.mutation])
					child.kind = MapNode.Kind.BATTLE
					child.enemy_id = RunRules.FIRST_RUN_FIRST_ENEMY
					child.level = RunRules.layer_level(child.layer, map.layer_count, low, high)
					child.mutation = ""
			candidate.kind = MapNode.Kind.CHEST
			candidate.enemy_id = ""
			candidate.level = 0
			candidate.mutation = ""
			if MapRules.find_violations(map, config).is_empty():
				break
			candidate.kind = saved_kind
			candidate.enemy_id = saved_enemy
			candidate.level = saved_level
			candidate.mutation = saved_mutation
			for item: Array in changed_children:
				var child_node: MapNode = item[0]
				child_node.kind = item[1]
				child_node.enemy_id = str(item[2])
				child_node.level = int(item[3])
				child_node.mutation = str(item[4])
	var has_mid_elite: bool = false
	for mid_layer: int in [3, 4]:
		for node: MapNode in map.layer_nodes(mid_layer):
			if node.kind == MapNode.Kind.ELITE:
				has_mid_elite = true
	if not has_mid_elite:
		for mid_layer: int in [4, 3]:
			var placed: bool = false
			for col: int in [2, 1, 0, 3]:
				var candidate: MapNode = map.node_at(mid_layer, col)
				if candidate == null or candidate.kind == MapNode.Kind.BONFIRE or candidate.kind == MapNode.Kind.CHEST:
					continue
				var saved_kind: MapNode.Kind = candidate.kind
				var saved_enemy: String = candidate.enemy_id
				var saved_level: int = candidate.level
				var saved_mutation: String = candidate.mutation
				candidate.kind = MapNode.Kind.ELITE
				candidate.enemy_id = str(entry["elite_enemies"][0])
				candidate.level = mini(RunRules.layer_level(mid_layer, map.layer_count, low, high) + RunRules.ELITE_LEVEL_BONUS, high)
				candidate.mutation = ""
				if MapRules.find_violations(map, config).is_empty():
					placed = true
					break
				candidate.kind = saved_kind
				candidate.enemy_id = saved_enemy
				candidate.level = saved_level
				candidate.mutation = saved_mutation
			if placed:
				break
	for node: MapNode in map.nodes:
		if (node.kind == MapNode.Kind.BATTLE or node.kind == MapNode.Kind.AMBUSH) and node.layer >= 2:
			if not node.is_mutated():
				node.level = maxi(low, node.level - 1)
		elif node.kind == MapNode.Kind.BOSS:
			node.level = high + RunRules.FIRST_RUN_BOSS_LEVEL_BONUS


static func _fatal_move_id(ended_combat: Combat) -> String:
	for index: int in range(ended_combat.history.size() - 1, -1, -1):
		var event: CombatEvent = ended_combat.history[index]
		if event.type == CombatEvent.Type.DAMAGE and event.side == Combatant.PLAYER:
			return event.label
	return ""


## Inimigo, nível e mutação de cada nó de luta, sorteados no fluxo do mapa logo depois
## da geração (ADR-0011, ADR-0032): o jogador vê inimigo, mutação e nível antes de escolher (GDD §5 e §11).
func _assign_enemies(entry: Dictionary) -> void:
	var low: int = int(entry["min_level"])
	var high: int = int(entry["max_level"])
	for node: MapNode in map.nodes:
		node.mutation = ""
		if not node.is_fight():
			continue
		node.level = RunRules.layer_level(node.layer, map.layer_count, low, high)
		match node.kind:
			MapNode.Kind.BOSS:
				node.enemy_id = str(entry["boss"])
			MapNode.Kind.ELITE:
				node.level = mini(node.level + RunRules.ELITE_LEVEL_BONUS, high)
				node.enemy_id = _draw_from(entry["elite_enemies"])
			MapNode.Kind.MINI_BOSS:
				node.level = mini(node.level + RunRules.MINI_BOSS_LEVEL_BONUS, high)
				node.enemy_id = _draw_from(entry.get("mini_bosses", entry["elite_enemies"]))
			_:
				node.enemy_id = _draw_from(entry["common_enemies"])
	var mini_pool: Array = entry.get("mini_bosses", [])
	if not mini_pool.is_empty() and not first_run and streams.map().draw_percent(RunRules.mini_boss_chance(map.layer_count)):
		@warning_ignore("integer_division")
		var min_layer: int = maxi(RunRules.MINI_BOSS_MIN_LAYER, (map.layer_count + 1) / 2 + 1)
		var mb_candidates: Array[MapNode] = []
		for layer: int in range(min_layer, map.layer_count + 1):
			for node: MapNode in map.layer_nodes(layer):
				if _can_place_mini_boss(node):
					mb_candidates.append(node)
		if not mb_candidates.is_empty():
			var chosen_mb: MapNode = mb_candidates[streams.map().draw_index(mb_candidates.size())]
			chosen_mb.kind = MapNode.Kind.MINI_BOSS
			chosen_mb.mutation = ""
			chosen_mb.enemy_id = _draw_from(mini_pool)
			chosen_mb.level = mini(RunRules.layer_level(chosen_mb.layer, map.layer_count, low, high) + RunRules.MINI_BOSS_LEVEL_BONUS, high)
	var mut_pct: int = RunRules.mutation_chance(RunRules.MUTATION_BASE_PERCENT, player_stats().luck, coin.bad_luck())
	for layer: int in range(RunRules.MUTATION_MIN_LAYER, map.layer_count + 1):
		var eligible: Array[MapNode] = []
		for node: MapNode in map.layer_nodes(layer):
			if _can_mutate_node(node):
				eligible.append(node)
		if not eligible.is_empty() and streams.map().draw_percent(mut_pct):
			var picked: MapNode = eligible[streams.map().draw_index(eligible.size())]
			_mutate_node(picked, high)


## O mini boss é opcional (GDD §13): nunca substitui fogueira, baú ou evento, e todo nó anterior
## ligado a ele precisa manter ao menos uma saída que não seja elite nem mini boss.
func _can_place_mini_boss(candidate: MapNode) -> bool:
	if candidate == null or (candidate.kind != MapNode.Kind.BATTLE and candidate.kind != MapNode.Kind.AMBUSH):
		return false
	for pred: MapNode in map.layer_nodes(candidate.layer - 1):
		if not pred.next_ids.has(candidate.id) or pred.next_ids.size() <= 1:
			continue
		var has_calm_sibling: bool = false
		for next_id: int in pred.next_ids:
			if next_id == candidate.id:
				continue
			var sibling: MapNode = map.node_by_id(next_id)
			if sibling.kind != MapNode.Kind.ELITE and sibling.kind != MapNode.Kind.MINI_BOSS and not sibling.is_mutated():
				has_calm_sibling = true
		if not has_calm_sibling:
			return false
	return true


## Um nó comum só pode mutar da camada 3 em diante, no máximo 1 por camada, e sem
## fechar todas as saídas de um nó anterior em apenas elites/mutados (GDD §11, ADR-0032).
func _can_mutate_node(candidate: MapNode) -> bool:
	if candidate == null or candidate.layer < RunRules.MUTATION_MIN_LAYER:
		return false
	if candidate.kind != MapNode.Kind.BATTLE and candidate.kind != MapNode.Kind.AMBUSH:
		return false
	if candidate.is_mutated() or data.enemy_mutation(candidate.enemy_id).is_empty():
		return false
	for peer: MapNode in map.layer_nodes(candidate.layer):
		if peer.is_mutated():
			return false
	for pred: MapNode in map.layer_nodes(candidate.layer - 1):
		if not pred.next_ids.has(candidate.id) or pred.next_ids.size() <= 1:
			continue
		var has_safe_sibling: bool = false
		for next_id: int in pred.next_ids:
			if next_id == candidate.id:
				continue
			var sibling: MapNode = map.node_by_id(next_id)
			if sibling.kind != MapNode.Kind.ELITE and sibling.kind != MapNode.Kind.MINI_BOSS and not sibling.is_mutated():
				has_safe_sibling = true
		if not has_safe_sibling:
			return false
	return true


func _mutate_node(node: MapNode, max_level: int) -> void:
	node.mutation = data.enemy_mutation(node.enemy_id)
	if not node.mutation.is_empty():
		node.level = mini(node.level + RunRules.MUTATION_LEVEL_BONUS, max_level)


## Ajusta emboscadas e mutações da próxima camada (ainda na névoa até este instante)
## segundo a SORTE atual e a maré de azar da moeda (GDD §5, §7 e §11, ADR-0032).
func _apply_luck_to_layer(target_layer: int) -> void:
	if is_probe or map == null or target_layer < 2 or target_layer > map.layer_count:
		return
	var luck: int = player_stats().luck
	var bad_luck: bool = coin.bad_luck()
	var high: int = int(scenario()["max_level"])
	if target_layer >= RunRules.MUTATION_MIN_LAYER and (bad_luck or luck < 0):
		var extra_mut_pct: int = RunRules.mutation_chance(0, luck, bad_luck)
		if extra_mut_pct > 0:
			var eligible: Array[MapNode] = []
			for node: MapNode in map.layer_nodes(target_layer):
				if _can_mutate_node(node):
					eligible.append(node)
			if not eligible.is_empty() and streams.map().draw_percent(extra_mut_pct):
				var picked: MapNode = eligible[streams.map().draw_index(eligible.size())]
				_mutate_node(picked, high)
	var shift_to_ambush: int = RunRules.ambush_shift_chance(luck, bad_luck)
	var avoid_ambush: int = RunRules.ambush_avoid_chance(luck, bad_luck)
	for node: MapNode in map.layer_nodes(target_layer):
		if node.kind == MapNode.Kind.BATTLE and shift_to_ambush > 0:
			if streams.map().draw_percent(shift_to_ambush):
				node.kind = MapNode.Kind.AMBUSH
		elif node.kind == MapNode.Kind.AMBUSH and avoid_ambush > 0:
			if streams.map().draw_percent(avoid_ambush):
				node.kind = MapNode.Kind.BATTLE


func _draw_from(pool: Array) -> String:
	return str(pool[streams.map().draw_index(pool.size())])


func _gain_power(amount: float) -> void:
	var old_max: int = player_stats().max_hp
	power += amount
	_adjust_hp(old_max)
	_emit(RunEvent.Type.POWER, "", player_stats().max_hp, amount)


func _gain_gold(amount: int, source: String) -> void:
	if meta_unlocks.has("collector_purse") and amount > 0:
		amount += maxi(roundi(amount * SanctuaryRules.COLLECTOR_GOLD_PERCENT / 100.0), 1)
	gold += amount
	_emit(RunEvent.Type.GOLD, source, amount)


## Mudou o HP máximo: o atual ganha (ou perde) a mesma diferença, sem cair abaixo de 1
## nem passar do máximo (ADR-0011).
func _adjust_hp(old_max: int) -> void:
	var stats: Stats = player_stats()
	hp = clampi(hp + stats.max_hp - old_max, 1, stats.max_hp)
	mp = mini(mp, stats.max_mp)


func _end(victory: bool) -> void:
	phase = Phase.VICTORY if victory else Phase.DEFEAT
	_emit(RunEvent.Type.ENDED, "", 1 if victory else 0)


func _emit(type: RunEvent.Type, label: String = "", value: int = 0, amount: float = 0.0) -> void:
	history.append(RunEvent.make(type, label, value, amount))


## Nome do campo em [Stats] para a chave de atributo dos dados.
static func _stat_field(key: String) -> String:
	match key:
		"hp":
			return "max_hp"
		"mp":
			return "max_mp"
	return key
