"""Add a progress-driven guidance option to the MIT Quest Log ESD menus.

Inputs are pinned, local source snapshots. No live game memory or saves are changed.
"""
import argparse
import json
import re
import shutil
import unicodedata
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parent.parent
VENDOR = ROOT / 'vendor/questlog-next'


def source_steps(source):
    # Ignore disabled experiments; declarations are one balanced macro per line.
    clean = re.sub(r'/\*.*?\*/', '', source, flags=re.S)
    clean = re.sub(r'//[^\n]*', '', clean)
    quests = {}
    for m in re.finditer(r'ADD_TALK_LIST_(IF_)?DATA_ARGS\((\w+)_q(\d+),\s*\d+,\s*(\d+)(?:,\s*(.*))?\);', clean):
        conditional, name, stage, message, expr = m.groups()
        quests.setdefault(name, {})[int(stage)] = (int(message), expr if conditional else None)
    return quests


def source_menus(source):
    clean = re.sub(r'/\*.*?\*/', '', source, flags=re.S)
    clean = re.sub(r'//[^\n]*', '', clean)
    return {m[1]: m[2] for m in re.finditer(
        r'ADD_TALK_LIST_IF_DATA_ARGS\((\w+)_quest,\s*\d+,\s*\d+,\s*(.*)\);', clean)}


def build(output):
    output = Path(output).resolve()
    if output == VENDOR or ROOT not in output.parents:
        raise ValueError('Output must be a separate directory inside the workspace')
    shutil.copytree(VENDOR, output, dirs_exist_ok=True)
    src = (VENDOR / 'src/erquestlog_quests.hpp').read_text(encoding='utf-8-sig')
    # Repair the accidentally enabled upstream test condition before filtering.
    src = src.replace('esd_and(esd_get_flag(4700), esd_compare_inventory(2962, 1))',
                      'esd_or(esd_or(esd_get_flag(1041389406), esd_get_flag(1041382735)), esd_get_flag(11109255))')
    steps = source_steps(src)
    discovered = source_menus(src)
    mapping = json.loads((HERE / 'guidance.json').read_text(encoding='utf-8'))
    endings = json.loads((HERE / 'endings.json').read_text(encoding='utf-8'))
    translations = json.loads((HERE / 'data/questpath-schinese.json').read_text(encoding='utf-8-sig'))
    assert set(mapping) == set(steps), (set(mapping) ^ set(steps))
    assert set(mapping) == set(endings) == set(discovered)
    messages = {88000000: '下一步：地点与条件'}
    manifest = {}
    count = 0
    for name, spec in mapping.items():
        qid = spec['quest']
        complete = endings[name]['when']
        # Gate both the main NPC row and the guidance entry. A terminal branch
        # also returns to the main list if progress changes in an open submenu.
        pattern = rf'(?m)^(ADD_TALK_LIST_IF_DATA_ARGS\({name}_quest,\s*\d+,\s*\d+,\s*)(.*)(\);)$'
        src, n = re.subn(pattern, lambda m:
            f'esd_expression {name}_complete = {complete};\n'
            + m[1] + f'esd_and({m[2]}, esd_not({name}_complete))' + m[3], src)
        assert n == 1, name
        rules = []
        # Explicit rules have priority, then completed history in reverse order.
        for extra in spec.get('priority', []):
            rules.append((extra['when'], extra, extra.get('label', '分支')))
        for stage in sorted(steps[name], reverse=True):
            target = spec['stages'].get(str(stage))
            if target is None:
                continue
            expr = steps[name][stage][1]
            if isinstance(target, dict) and 'when' in target:
                expr = target['when']
            if expr:
                rules.append((expr, target, f'记录 {stage}'))
        rules.append((None, spec['fallback'], '未记录后续进度'))
        declarations = [f'// Quest Next: {name}; evaluated by the game, no save writes.',
                        f'ADD_TALK_LIST_IF_DATA_ARGS({name}_guide, 90, 88000000, esd_not({name}_complete));',
                        f'ezs::transition {name}_guide_finished(&quest_log_state, std::span<unsigned char>({name}_complete));']
        manifest[name] = [{'when': complete, 'terminal': True, 'label': '无后续',
                           'text': '', 'message': None, 'pages': [],
                           'discoveredWhen': discovered[name], 'reason': endings[name]['reason']}]
        for i, (expr, target, label) in enumerate(rules):
            text = make_text(target, qid, translations)
            if len(text) > 520:
                raise ValueError(f'{name}/{label} is too long ({len(text)} characters)')
            state = f'{name}_guide_{i}'
            pages = [full_dialog(text)]
            page_records = []
            for p in range(1, len(pages)):
                declarations.append(f'extern ezs::state {state}_page_{p};')
            for p, page in enumerate(pages):
                msg = 88000000 + qid * 10000 + i * 100 + p + 1
                page_state = state if p == 0 else f'{state}_page_{p}'
                target_state = f'&{state}_page_{p+1}' if p + 1 < len(pages) else f'&{name}_quest_state'
                messages[msg] = page
                declarations.append(f'OPEN_GENERIC_DIALOG_MSG({8800000 + qid * 1000 + i * 20 + p}, {page_state}, {target_state}, {msg});')
                # Only guidance uses the centered box. Original history stays intact.
                declarations.append(f'[[maybe_unused]] const bool {page_state}_center = []() {{ {page_state}_v01 = esd_int(1); return true; }}();')
                page_records.append({'message': msg, 'text': page, 'body': page.split('\n', 1)[1]})
            msg = page_records[0]['message']
            if expr:
                declarations.append(f'esd_expression {state}_condition = {expr};')
                declarations.append(f'ezs::transition {state}_match(&{state}, std::span<unsigned char>({state}_condition));')
            else:
                declarations.append(f'ezs::transition {state}_match(&{state}, evals::else_evaluator);')
            manifest[name].append({'when': expr, 'message': msg, 'text': text, 'label': label, 'pages': page_records})
        pointers = ', '.join([f'&{name}_guide_finished'] +
                             [f'&{name}_guide_{i}_match' for i in range(len(rules))])
        declarations.extend([
            f'std::array<ezs::transition *, {len(rules)+1}> {name}_guide_choices = {{{pointers}}};',
            f'ezs::state {name}_guide_selector = {{.id = {8900000 + qid}, .transitions = {name}_guide_choices}};',
            f'ezs::transition {name}_guide_transition(&{name}_guide_selector, evals::get_talk_list[90]);',
            '',
        ])
        pattern = rf'std::array<ezs::event, (\d+)> {name}_quest_events = \{{(.*?)\n\}};'
        def inject_events(m):
            body = m[2]
            needle = 'ezs::event{talk_comm::clear_talk_list_data},'
            assert body.count(needle) == 1
            body = body.replace(needle, needle + f'\n    ezs::event{{talk_comm::add_talk_list_data_if, {name}_guide_args}},')
            return '\n'.join(declarations) + f'\nstd::array<ezs::event, {int(m[1])+1}> {name}_quest_events = {{{body}\n}};'
        src, n = re.subn(pattern, inject_events, src, flags=re.S)
        assert n == 1, name
        src, n = re.subn(rf'(std::array<ezs::transition \*, \d+> {name}_quest_list_transitions = \{{)',
                         rf'\1\n    &{name}_guide_transition,', src)
        assert n == 1, name
        count += len(rules)
    # Do not leave an empty DLC heading after its last active quest disappears.
    dlc_names = [name for name, spec in mapping.items() if spec['quest'] >= 29]
    dlc_visible = [f'esd_and({discovered[name]}, esd_not({name}_complete))' for name in dlc_names]
    separator = dlc_visible[-1]
    for expr in reversed(dlc_visible[:-1]):
        separator = f'esd_or({expr}, {separator})'
    # The six combined DLC visibility expressions exceed the upstream 256-byte
    # buffer. Keep the same evaluator encoding with bounded 1024-byte storage.
    utils = output / 'src/erquestlog_talkscript_utils.hpp'
    utils_text = utils.read_text(encoding='utf-8')
    utils_text = utils_text.replace('std::array<unsigned char, 256> esd_expression',
                                    'std::array<unsigned char, 1024> esd_expression', 1)
    utils.write_text(utils_text, encoding='utf-8')
    # The heading precedes the per-NPC definitions. Inline the terminal tests
    # here to avoid copying globals before their dynamic initialization.
    for name in dlc_names:
        separator = separator.replace(f'{name}_complete', endings[name]['when'])
    src, n = re.subn(r'const esd_expression show_separator\s*=.*?;',
                     f'const esd_expression show_separator = {separator};', src, count=1, flags=re.S)
    assert n == 1
    (output / 'src/erquestlog_quests.hpp').write_text(src, encoding='utf-8')
    ezpath = output / 'src/from/ezstate.hpp'
    eztext = ezpath.read_text(encoding='utf-8')
    marker = '    template <size_t evaluator_chars>'
    eztext = eztext.replace(marker, '    inline transition(state *target, std::span<unsigned char> expression)\n'
                            '        : target_state(target), evaluator(expression) {}\n\n' + marker, 1)
    ezpath.write_text(eztext, encoding='utf-8')
    msgpath = output / 'src/erquestlog_messages.cpp'
    msgtext = msgpath.read_text(encoding='utf-8')
    # Resolve Steam exports dynamically: avoids vendoring the SDK import library.
    start = msgtext.index('struct ISteamApps;')
    end = msgtext.index('std::map<std::string, std::wstring> questlog_strings;')
    msgtext = msgtext[:start] + '''#include <windows.h>
static std::string get_steam_language()
{
    auto module = GetModuleHandleW(L"steam_api64.dll");
    if (!module) return "schinese";
    auto apps = reinterpret_cast<void *(*)()>(GetProcAddress(module, "SteamAPI_SteamApps_v008"));
    auto lang = reinterpret_cast<const char *(*)(void *)>(GetProcAddress(module, "SteamAPI_ISteamApps_GetCurrentGameLanguage"));
    if (!apps || !lang) return "schinese";
    auto api = apps();
    const char *value = api ? lang(api) : nullptr;
    return value ? value : "schinese";
}

''' + msgtext[end:]
    needle = '    questlog_strings = readFileToMap(folder, language);'
    msgtext = msgtext.replace(needle, needle + '''
    if (std::filesystem::exists(folder / "questlog_lang" / "questlog_next.lang")) {
        auto guidance = readFileToMap(folder, "questlog_next");
        questlog_strings.insert(guidance.begin(), guidance.end());
        spdlog::info("Quest Next loaded {} guidance messages", guidance.size());
    }
''', 1)
    msgpath.write_text(msgtext, encoding='utf-8')
    dllpath = output / 'src/dllmain.cpp'
    dll = dllpath.read_text(encoding='utf-8')
    needle = '    modutils::initialize();'
    dll = dll.replace(needle, '''    auto game = reinterpret_cast<unsigned char *>(GetModuleHandleW(nullptr));
    auto dos = reinterpret_cast<IMAGE_DOS_HEADER *>(game);
    auto nt = reinterpret_cast<IMAGE_NT_HEADERS64 *>(game + dos->e_lfanew);
    // Same builds as elden-ring/GameBuild.hpp; the four upstream AOBs were checked on each.
    bool verified =
        (nt->FileHeader.TimeDateStamp == 0x6A96B418 && nt->OptionalHeader.SizeOfImage == 0x05E0DA00) ||  // 1.17.1
        (nt->FileHeader.TimeDateStamp == 0x6AABF7E7 && nt->OptionalHeader.SizeOfImage == 0x05DFD600);    // 2.7.2.0
    if (!verified) {
        spdlog::error("Quest Next: unsupported executable; no hooks installed");
        return;
    }
''' + needle, 1)
    dllpath.write_text(dll, encoding='utf-8')
    # The upstream parser interprets only newline escapes, not JSON quote escapes.
    lines = []
    for key, value in messages.items():
        assert '"' not in value and '\\' not in value and '%' not in value
        lines.append(f'"{key}": "' + value.replace('\n', '\\n') + '"')
    (output / 'questlog_next.lang').write_text('\n'.join(lines) + '\n', encoding='utf-8')
    (output / 'manifest.json').write_text(json.dumps(manifest, ensure_ascii=False, indent=2), encoding='utf-8')
    shutil.copyfile(HERE / 'CMakeLists.txt', output / 'CMakeLists.txt')
    print(f'Generated {len(mapping)} quest menus, {count} guidance branches, {len(messages)} messages')
    return manifest


def make_text(target, qid, translations):
    if isinstance(target, str):
        return target
    if isinstance(target, list):
        parts = []
        for step in target:
            key = f'q{qid}.s{step}'
            parts.append('【' + translations[key + '.title'] + '】\n' + translations[key + '.next'])
        return '\n\n'.join(parts)
    if 'text' in target:
        return target['text']
    return make_text(target['steps'], qid, translations)


def display_width(text):
    return sum(2 if unicodedata.east_asian_width(char) in ('W', 'F') else 1 for char in text)


def full_dialog(text):
    # The vanilla centered messagebox has Text_0 through Text_10 layouts.
    # Its 870px text area uses 24px glyphs. Keep lines to 30 CJK characters
    # (720px), and include the complete hint in one of its eleven-line layouts.
    lines = []
    for paragraph in text.splitlines():
        current = ''
        for char in paragraph:
            if display_width(current + char) > 60:
                lines.append(current)
                current = ''
            current += char
        if current:
            lines.append(current)
    if not lines or len(lines) > 10:
        raise ValueError(f'Full guidance exceeds the centered dialog: {len(lines)} body lines')
    return '下一步：地点与条件\n' + '\n'.join(lines)


if __name__ == '__main__':
    parser = argparse.ArgumentParser()
    parser.add_argument('--output', default=str(ROOT / 'build/quest-next/patched'))
    build(parser.parse_args().output)
