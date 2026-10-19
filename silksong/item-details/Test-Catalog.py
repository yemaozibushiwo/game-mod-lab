"""Offline regression checks for item coverage and authoritative damage selection."""
import json
import pathlib
import re
import unittest

HERE = pathlib.Path(__file__).resolve().parent
C = json.loads((HERE / 'catalog.json').read_text(encoding='utf-8'))
SOURCE = (HERE / 'ToolFacts.cs').read_text(encoding='utf-8')


class CatalogTests(unittest.TestCase):
    def test_complete_tool_coverage(self):
        tools = {i['name'] for i in C['items'] if i['category'] == '工具/丝技能'}
        cases = re.findall(r'case "([^"]+)":', SOURCE)
        self.assertEqual(len(tools), 66)
        self.assertEqual(len(cases), len(set(cases)))
        self.assertEqual(tools, set(cases))

    def test_item_catalog_totals(self):
        self.assertEqual(sum(C['counts'].values()), len(C['items']))
        for category, expected in [('收藏/消耗/任务品', 83), ('材料图鉴', 43), ('单件古物', 21), ('纹章', 11), ('商店商品', 86)]:
            self.assertEqual(C['counts'][category], expected)
        keys = [(i['category'], i['name']) for i in C['items']]
        self.assertEqual(len(keys), len(set(keys)))

    def test_all_used_numeric_references_exist(self):
        keys = re.findall(r'(?:Damage\(lines,|D\()\s*"([^"]+)"', SOURCE)
        # Dazzle prefixes are intentionally completed according to upgrade state.
        for key in keys:
            if key != 'hero_dazzle_flash':
                self.assertIn(key, C['damage_references'])
        effects = {p['name'] + '.' + k for p in C['effect_profiles'] for k in p['values']}
        for key in re.findall(r'E\("([^"]+)"', SOURCE):
            self.assertIn(key, effects)
        for key in re.findall(r'H\("([^"]+)"', SOURCE):
            self.assertIn(key, C['hero_constants'])

    def test_damage_reference_overrides_stale_prefab(self):
        rows = [a for a in C['attack_components'] if a['tool'] == 'Dazzle Bind']
        self.assertTrue(any(a['serialized_damage'] == 15 and a['base_damage'] == 11 for a in rows))
        rows = [a for a in C['attack_components'] if a['tool'] == 'Dazzle Bind Upgraded']
        self.assertTrue(any(a['serialized_damage'] == 35 and a['base_damage'] == 15 for a in rows))

    def test_silk_bomb_uses_needle_not_damage_reference(self):
        rows = [a for a in C['attack_components'] if a['tool'] == 'Silk Bomb']
        self.assertTrue(any(a['uses_needle'] and abs(a['needle_multiplier'] - 2.1) < 0.0001 for a in rows))
        self.assertIn('case "Silk Bomb": NeedleDamage(lines, 2.1f)', SOURCE)

    def test_multi_hit_counts_not_added_into_total_damage(self):
        for tool, hits, steps in [('Conch Drill', 6, 5), ('Cogwork Saw', 7, 10)]:
            rows = [a for a in C['attack_components'] if a['tool'] == tool]
            self.assertTrue(any(a['hit_limit'] == hits and a['physics_steps'] == steps for a in rows), tool)

    def test_fixed_projectile_damage(self):
        for tool, name, damage in [('Rosary Cannon', 'Geo Small Projectile', 1), ('Bell Bind', 'damager', 9)]:
            rows = [a for a in C['attack_components'] if a['tool'] == tool and a['name'] == name]
            self.assertTrue(rows)
            self.assertTrue(all(a['base_damage'] == damage and not a['uses_needle'] and not a['hero_affectors'] for a in rows))

    def test_liquid_states_and_repair_currency(self):
        tools = {i['name']: i['values'] for i in C['items'] if i['category'] == '工具/丝技能'}
        self.assertEqual(tools['Lifeblood Syringe']['refillsMax'], 20)
        brew = tools['Flea Brew']
        self.assertEqual((brew['refillsMax'], brew['bottleCost'], brew['replenishResource']), (30, 10, 1))
        self.assertTrue(brew['hasUsableEmptyState'])
        self.assertIn('fullState', brew)
        self.assertIn('usableEmptyState', brew)

    def test_prevent_storage_increase_for_emergency_items(self):
        tools = {i['name']: i['values'] for i in C['items'] if i['category'] == '工具/丝技能'}
        for name in ['Reserve Bind', 'Fractured Mask']:
            self.assertEqual(tools[name]['baseStorageAmount'], 1)
            self.assertTrue(tools[name]['preventStorageIncrease'])


if __name__ == '__main__':
    unittest.main(verbosity=2)
