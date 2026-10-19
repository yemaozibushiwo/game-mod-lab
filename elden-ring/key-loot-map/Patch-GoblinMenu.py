"""Patch the official v1.17 grace menu without redistributing game assets.

Input is ESDTool's decompiled t000001000.py and unpacked EventTextForTalk FMGs.
"""

import argparse
import html
import re
import xml.etree.ElementTree as ET
from pathlib import Path


MENU_IDS = [200, *range(220, 391, 10)]
ON_COLOR = "#78c878"
OFF_COLOR = "#999999"
ITEM = re.compile(r"(?m)^(?P<indent>\s*)AddTalkListData\((?P<row>\d+), (?P<text>500\d{5}), -1\)$")
BRANCH = re.compile(
    r"(?ms)^        (?:if|elif) GetTalkListEntryResult\(\) == (\d+):\n"
    r"(.*?)(?=^        (?:elif GetTalkListEntryResult|else:)|\Z)"
)


def colored_id(text_id, enabled):
    return 50010000 + (text_id - 50000000) * 2 + (0 if enabled else 1)


def flag_condition(flags):
    return " or ".join(f"GetEventFlag({flag})" for flag in sorted(flags))


def main():
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("--source", type=Path, required=True)
    cli.add_argument("--output", type=Path, required=True)
    cli.add_argument("--chinese", type=Path, required=True)
    cli.add_argument("--english", type=Path, required=True)
    args = cli.parse_args()
    source = args.source.read_text(encoding="utf-8-sig")
    chunks = re.split(r"(?=^def t000001000_x\d+\()", source, flags=re.M)
    chunks_by_id = {}
    for chunk in chunks:
        match = re.match(r"def t000001000_x(\d+)\(", chunk)
        if match:
            chunks_by_id[int(match.group(1))] = chunk
    if any(menu not in chunks_by_id for menu in MENU_IDS):
        raise ValueError("Official menu functions differ from v1.17")

    menus = {}
    text_ids = set()
    for menu in MENU_IDS:
        body = chunks_by_id[menu]
        branches = {int(row): code for row, code in BRANCH.findall(body)}
        entries = []
        for match in ITEM.finditer(body):
            row, text_id = int(match["row"]), int(match["text"])
            if row == 99 or row not in branches:
                continue
            branch = branches[row]
            leaf = re.search(r"t000001000_x210\(flag1=(\d+)\)", branch)
            child = re.search(r"t000001000_x(\d+)\(\)", branch)
            if leaf:
                entries.append((row, text_id, "flag", int(leaf[1])))
                text_ids.add(text_id)
            elif child and int(child[1]) in MENU_IDS:
                entries.append((row, text_id, "child", int(child[1])))
                text_ids.add(text_id)
        menus[menu] = entries

    # These two flags are the original menu's progression-specific hide controls.
    menus[390] = [(1, 50000256, "flag", 10007066), (2, 50000257, "flag", 10007205)]
    menus[200].append((13, 50000006, "child", 390))
    text_ids.add(50000006)
    text_ids.update((50000256, 50000257))
    if len({value for entries in menus.values() for _, _, kind, value in entries if kind == "flag"}) < 140:
        raise ValueError("Too few category flags found; inspect the upstream script")

    def descendants(menu):
        result = set()
        for _, _, kind, value in menus[menu]:
            result.update((value,) if kind == "flag" else descendants(value))
        return result

    def replace_item(match, menu):
        row, text_id, indent = int(match["row"]), int(match["text"]), match["indent"]
        entry = next((item for item in menus[menu] if item[:2] == (row, text_id)), None)
        if entry is None:
            return match[0]
        _, _, kind, value = entry
        condition = flag_condition({value} if kind == "flag" else descendants(value))
        return (f"{indent}if {condition}:\n"
                f"{indent}    AddTalkListData({row}, {colored_id(text_id, True)}, -1)\n"
                f"{indent}else:\n"
                f"{indent}    AddTalkListData({row}, {colored_id(text_id, False)}, -1)")

    for menu in MENU_IDS:
        body = chunks_by_id[menu]
        if menu == 390:
            for row, text_id, _, flag in menus[390]:
                original = f"AddTalkListDataIf(GetEventFlag({118 if row == 1 else 1048570350}), {row}, {text_id}, -1)"
                replacement = (f"AddTalkListDataIf(GetEventFlag({118 if row == 1 else 1048570350}) and "
                               f"GetEventFlag({flag}), {row}, {colored_id(text_id, True)}, -1)\n"
                               f"        AddTalkListDataIf(GetEventFlag({118 if row == 1 else 1048570350}) and "
                               f"not GetEventFlag({flag}), {row}, {colored_id(text_id, False)}, -1)")
                if original not in body:
                    raise ValueError(f"Missing special row {row} in x390")
                body = body.replace(original, replacement, 1)
        else:
            body = ITEM.sub(lambda match: replace_item(match, menu), body)
            body, count = re.subn(
                r"(?m)^(?P<indent>\s*)assert t000001000_x210\(flag1=(?P<flag>\d+)\)$",
                lambda match: (
                    f"{match['indent']}if GetEventFlag({match['flag']}):\n"
                    f"{match['indent']}    SetEventFlag({match['flag']}, FlagState.Off)\n"
                    f"{match['indent']}else:\n"
                    f"{match['indent']}    SetEventFlag({match['flag']}, FlagState.On)"
                ), body)
            if count != sum(kind == "flag" for _, _, kind, _ in menus[menu]):
                raise ValueError(f"Flag dispatch differs in x{menu}")
        chunks_by_id[menu] = body

    # Add the single entry to the top-level settings menu.
    top = chunks_by_id[200]
    anchor = "        AddTalkListData(15, 50000005, -1)"
    if top.count(anchor) != 1:
        raise ValueError("Missing top-level insertion point")
    top = top.replace(anchor, anchor + "\n        AddTalkListData(16, 50000009, -1)")
    anchor = "        elif GetTalkListEntryResult() == 14:"
    if top.count(anchor) != 1:
        raise ValueError("Missing top-level dispatch point")
    top = top.replace(anchor, "        elif GetTalkListEntryResult() == 16:\n"
                              "            assert t000001000_x400()\n" + anchor)
    chunks_by_id[200] = top
    chunks_by_id[210] = ""  # The old Show/Hide submenu is now unreachable.

    def enabled_menu(menu):
        out = [f"def t000001000_x{menu + 200}():",
               "    assert GetCurrentStateElapsedTime() > 0.1",
               "    ClearPreviousMenuSelection()", "    while True:",
               "        ClearTalkListData()"]
        for row, text_id, kind, value in menus[menu]:
            flags = {value} if kind == "flag" else descendants(value)
            if flags:
                out.append(f"        AddTalkListDataIf({flag_condition(flags)}, {row}, {colored_id(text_id, True)}, -1)")
        all_flags = descendants(menu)
        out.extend([f"        AddTalkListDataIf(not ({flag_condition(all_flags)}), 98, 50000010, -1)",
                    "        AddTalkListData(99, 50000001, -1)",
                    "        SetCanOpenMap(True)",
                    "        ShowShopMessage(TalkOptionsType.Regular)",
                    "        assert not (CheckSpecificPersonMenuIsOpen(1, 0) and not CheckSpecificPersonGenericDialogIsOpen(0))"])
        for index, (row, _, kind, value) in enumerate(menus[menu]):
            out.append(f"        {'if' if index == 0 else 'elif'} GetTalkListEntryResult() == {row}:")
            out.append(f"            {'SetEventFlag(' + str(value) + ', FlagState.Off)' if kind == 'flag' else 'assert t000001000_x' + str(value + 200) + '()'}")
        out.extend(["        else:", "            return 0", ""])
        return "\n".join(out)

    patched = "".join(chunks_by_id.get(int(re.match(r"def t000001000_x(\d+)\(", chunk)[1]), chunk)
                      if re.match(r"def t000001000_x(\d+)\(", chunk) else chunk for chunk in chunks)
    if "t000001000_x210(" in patched:
        raise ValueError("A Show/Hide submenu call remains in the patched script")
    patched += "\n" + "\n".join(enabled_menu(menu) for menu in MENU_IDS)
    args.output.write_text(patched, encoding="utf-8")

    for path, title, empty in ((args.chinese, "已开启的项目", "当前没有已开启的项目"),
                               (args.english, "Enabled items", "No enabled items")):
        xml = path.read_text(encoding="utf-8-sig")
        root = ET.fromstring(xml)
        existing = {int(e.attrib["id"]): e.text or "" for e in root.find("entries")}
        additions = {50000009: title, 50000010: empty}
        for text_id in text_ids:
            if text_id not in existing:
                raise ValueError(f"Missing FMG label {text_id}: {path}")
            label = re.sub(r"</?font\b[^>]*>", "", existing[text_id])
            additions[colored_id(text_id, True)] = f'<font color="{ON_COLOR}">{label}</font>'
            additions[colored_id(text_id, False)] = f'<font color="{OFF_COLOR}">{label}</font>'
        # Reinstallation may start from an archive built by an earlier run.
        for text_id in additions:
            xml = re.sub(rf'<text id="{text_id}">.*?</text>\s*', "", xml, count=1, flags=re.S)
        insert = "\n".join(f'<text id="{key}">{html.escape(value)}</text>' for key, value in sorted(additions.items()))
        path.write_text(xml.replace("</entries>", insert + "\n</entries>"), encoding="utf-8")
    print(f"Patched {len(text_ids)} menu labels and {len(descendants(200))} distinct flags")


if __name__ == "__main__":
    main()
