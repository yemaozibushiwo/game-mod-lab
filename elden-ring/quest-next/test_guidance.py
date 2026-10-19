import json
import re
import tempfile
import unittest
from pathlib import Path

from generate import ROOT, VENDOR, build, source_steps, source_menus, display_width


def evaluate(expr, flags=None, goods=None, counters=None):
    flags, goods, counters = flags or set(), goods or {}, counters or {}
    def compare(actual, desired, op=0):
        return {-2: actual < desired, -1: actual <= desired, 0: actual == desired,
                1: actual >= desired, 2: actual > desired}[op]
    env = {
        'esd_get_flag': lambda f, v=1: int(f in flags) == v,
        'esd_compare_inventory': lambda i, v=0, op=0: compare(goods.get(i, 0), v, op),
        'esd_get_flag_value': lambda i, v=0, op=0: compare(counters.get(i, 0), v, op),
        'esd_and': lambda a, b: a and b,
        'esd_or': lambda a, b: a or b,
        'esd_not': lambda a: not a,
    }
    assert re.fullmatch(r'[\w\s(),-]+', expr)
    return eval(expr, {'__builtins__': {}}, env)


class GuidanceTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.output = ROOT / 'build/quest-next/test-generated'
        cls.manifest = build(cls.output)

    def select(self, name, **state):
        for row in self.manifest[name]:
            if row['when'] is None or evaluate(row['when'], **state):
                return row
        self.fail('No guidance fallback')

    def visible(self, name, **state):
        terminal = self.manifest[name][0]
        return (evaluate(terminal['discoveredWhen'], **state)
                and not evaluate(terminal['when'], **state))

    def test_all_quests_have_guidance_and_preserve_history(self):
        original = (VENDOR / 'src/erquestlog_quests.hpp').read_text(encoding='utf-8-sig')
        generated = (self.output / 'src/erquestlog_quests.hpp').read_text(encoding='utf-8')
        self.assertEqual(source_steps(original), source_steps(generated))
        self.assertEqual(len(self.manifest), 34)
        messages = []
        for name, rules in self.manifest.items():
            self.assertIsNone(rules[-1]['when'])
            self.assertTrue(all(row['when'] is not None for row in rules[:-1]))
            self.assertTrue(rules[0]['terminal'])
            self.assertIn(f'ADD_TALK_LIST_IF_DATA_ARGS({name}_guide, 90, 88000000, esd_not({name}_complete))', generated)
            self.assertIn(f'&{name}_guide_transition,', generated)
            self.assertIn(f'talk_comm::add_talk_list_data_if, {name}_guide_args', generated)
            for row in rules[1:]:
                self.assertTrue(row['text'])
                self.assertLessEqual(len(row['text']), 520)
                messages.extend(page['message'] for page in row['pages'])
        self.assertEqual(len(messages), len(set(messages)))

    def test_ranni_does_not_skip_ahead_due_to_unset_flag(self):
        self.assertIn('三名部下', self.select('ranni')['text'])
        self.assertIn('希芙拉河', self.select('ranni', flags={1034509416})['text'])
        self.assertIn('击败拉塔恩', self.select('ranni', flags={1044369214})['text'])
        self.assertIn('诺克隆恩', self.select('ranni', flags={9130})['text'])
        self.assertIn('月光祭坛', self.select('ranni', goods={8121: 1})['text'])

    def test_death_and_branch_priority(self):
        self.assertTrue(self.select('kenneth', flags={1046369207, 3583})['terminal'])
        self.assertIn('帮助米莉森', self.select('millicent', flags={4183, 15009210})['text'])
        self.assertTrue(self.select('millicent', flags={4183}, goods={1250: 1})['terminal'])
        self.assertIn('回菈妮魔法师塔', self.select('blaidd', flags={1052389305, 1034509406})['text'])

    def test_counter_nine_is_complete_and_frenzy_takes_priority(self):
        self.assertIn('九个死根已交齐', self.select('gurranq', counters={1051439230: 9})['text'])
        self.assertIn('狂暴', self.select('gurranq', counters={1051439230: 4})['text'])
        self.assertIn('第五个', self.select('gurranq', flags={1051439211}, counters={1051439230: 4})['text'])

    def test_blaidd_disappears_only_at_the_terminal_state(self):
        discovered = {1042369320, 1052389305, 1034509406}
        self.assertTrue(self.visible('blaidd', flags=discovered))
        self.assertFalse(self.visible('blaidd', flags=discovered | {3603}))
        self.assertTrue(self.select('blaidd', flags=discovered | {3603})['terminal'])
        # Hide completion must take priority over the earlier Ranni-linked rule.
        self.assertEqual(self.select('blaidd', flags=discovered | {3603})['pages'], [])
        self.assertFalse(self.visible('blaidd', flags=set()))

    def test_ends_do_not_hide_pending_rewards_or_linked_characters(self):
        self.assertTrue(self.select('latenna', flags={1047589206})['terminal'])
        self.assertTrue(self.select('ranni', flags={1034509406})['terminal'])
        self.assertTrue(self.select('nepheli', flags={10009716})['terminal'])
        self.assertFalse(self.select('nepheli', flags={4229}).get('terminal', False))
        self.assertTrue(self.select('fia', goods={8183: 1})['terminal'])
        self.assertFalse(self.select('fia', flags={12039161}).get('terminal', False))
        self.assertTrue(self.select('gurranq', flags={1051432709}, counters={1051439230: 9})['terminal'])
        self.assertFalse(self.select('gurranq', counters={1051439230: 9}).get('terminal', False))
        self.assertFalse(self.select('d', flags={4043}).get('terminal', False))
        self.assertTrue(self.select('d', flags={12039005})['terminal'])
        self.assertFalse(self.select('corhyn', flags={4203, 11009555}).get('terminal', False))
        self.assertTrue(self.select('corhyn', flags={4203})['terminal'])
        self.assertFalse(self.select('ansbach', flags={4403}).get('terminal', False))
        self.assertTrue(self.select('ansbach', flags={4403, 4423})['terminal'])
        self.assertFalse(self.select('trina', flags={22009239}).get('terminal', False))
        self.assertTrue(self.select('trina', flags={20010800})['terminal'])
        self.assertFalse(self.select('igon', flags={2054399208}).get('terminal', False))
        self.assertTrue(self.select('igon', flags={2054390800})['terminal'])

    def test_generated_visibility_and_terminal_guards_match(self):
        generated = (self.output / 'src/erquestlog_quests.hpp').read_text(encoding='utf-8')
        menus = source_menus(generated)
        self.assertEqual(set(menus), set(self.manifest))
        for name, rules in self.manifest.items():
            condition = re.search(rf'esd_expression {name}_complete = (.*);', generated)[1]
            self.assertEqual(condition, rules[0]['when'])
            self.assertEqual(menus[name], f'esd_and({rules[0]["discoveredWhen"]}, esd_not({name}_complete))')
            self.assertIn(f'{name}_guide_finished(&quest_log_state,', generated)
        # No forward references in the heading's initializer.
        separator = re.search(r'const esd_expression show_separator = (.*);', generated)[1]
        self.assertNotIn('_complete', separator)
        self.assertFalse(evaluate(separator))
        self.assertTrue(evaluate(separator, flags={21009212}))
        self.assertFalse(evaluate(separator, flags={21009212, 21009210}))

    def test_potion_routes_converge_and_invalid_copy_flags_are_ignored(self):
        source = source_steps((VENDOR / 'src/erquestlog_quests.hpp').read_text(encoding='utf-8-sig'))
        for stage in (2, 3, 4):
            flag = int(re.search(r'esd_get_flag\((\d+)', source['seluvis'][stage][1])[1])
            self.assertIn('报告', self.select('seluvis', flags={flag})['text'])
        self.assertNotEqual(self.select('d', flags={3429})['label'], '记录 99')
        self.assertNotEqual(self.select('gowry', flags={3429})['label'], '记录 99')

    def test_generated_language_round_trip(self):
        rows = (self.output / 'questlog_next.lang').read_text(encoding='utf-8').splitlines()
        strings = {}
        for line in rows:
            colon = line.index(':')
            key = line[1:colon - 1]
            value = line[colon + 3:-1].replace('\\n', '\n')
            strings[int(key)] = value
        for quest in self.manifest.values():
            for rule in quest[1:]:
                for page in rule['pages']:
                    self.assertEqual(strings[page['message']], page['text'])

    def test_full_dialog_fits_and_does_not_lose_any_text(self):
        for quest in self.manifest.values():
            for rule in quest[1:]:
                self.assertEqual(len(rule['pages']), 1)
                joined = ''.join(page['body'] for page in rule['pages'])
                self.assertEqual(re.sub(r'\s+', '', joined), re.sub(r'\s+', '', rule['text']))
                for page in rule['pages']:
                    lines = page['text'].splitlines()
                    self.assertLessEqual(len(lines), 11)
                    self.assertTrue(all(display_width(line) <= 60 for line in lines))
                    self.assertNotIn('确认继续', page['text'])


if __name__ == '__main__':
    unittest.main()
