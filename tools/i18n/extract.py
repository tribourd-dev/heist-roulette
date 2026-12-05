#!/usr/bin/env python3
"""Localisation string extractor and lint (#96). See docs/localisation.md.

  python3 tools/i18n/extract.py           write locale/messages.pot and add new
                                          entries (empty) to every locale/*.po
  python3 tools/i18n/extract.py --check   exit 1 if messages.pot or a .po is out
                                          of date, a translation breaks a %
                                          placeholder, or player-facing text in
                                          a script isn't translatable (lint)

What counts as translatable text (collected into the .pot):
  - tr("...") and I18n.t("...") literals, in any script;
  - values of the keys "text", "name", "prompt", "hint", "title" in dictionary
    literals ("prompt": "Pick the lock");
  - literals assigned to .text / placeholder_text / tooltip_text (Controls
    translate those themselves), and items added with add_item("...");
  - every string in the data tables listed in DATA_FILES;
  - text = "..." lines in .tscn scenes.

The lint flags sentence-like string literals in scripts that none of the above
collects (so they can't be translated), except on lines that are clearly not
player-facing: print/push_warning/push_error, load/preload paths, comments, and
lines marked "# i18n-ignore".
"""
import os
import re
import sys

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
POT = os.path.join(ROOT, "locale", "messages.pot")
SCAN_DIRS = ["scripts", "scenes"]

STR = r'"((?:[^"\\]|\\.)*)"'
MARKERS = [re.compile(r'(?<![A-Za-z_])tr\(\s*' + STR), re.compile(r'I18n\.(?:t|pack)\(\s*' + STR)]
# Dev-only scripts: never shown to players.
# Talk to anyone (#383): prompts, memories and the scripted brain's lines are
# the English model's language (translation is a non-goal of that spec).
FILE_IGNORE = re.compile(r'(^|/)dev_[a-z_]+\.gd$|(^|/)net_util\.gd$|(^|/)scripts/dev/'
                         r'|(^|/)scripts/talk/(npc_roles|npc_mind|witness|talk_director|brain_scripted|brain_llama|talk_log|talk_lobby|spoken_orders|orders_check|whisper_server|line_quality)\.gd$')
KEYS = re.compile(r'"(?:text|name|prompt|hint|title)"\s*:\s*' + STR)
ASSIGN = re.compile(r'(?:\.|\b)(?:text|placeholder_text|tooltip_text)\s*=\s*' + STR)
ADD_ITEM = re.compile(r'(?:add_item|_grid|_label|_check\(\s*\w+,|_slider\(\s*\w+,|_choice\(\s*\w+,)\(?\s*' + STR)
# Names and texts stored for later display (translated where shown).
STORED = re.compile(r'(?:role_name|lock_name|alarm_text|[A-Z_]*_TEXT|[A-Z_]*_TITLE)\s*:?=\s*' + STR)
ALARM_CALL = re.compile(r'raise_alarm\(\s*' + STR)
ANY = re.compile(STR)
# Whole-file data tables: every literal that looks like text is translatable.
DATA_FILES = ["scripts/gameplay/sabotage_tasks.gd", "scripts/gameplay/achievements.gd", "scripts/gameplay/unlocks.gd",
              "scripts/audio/barks.gd", "scripts/npc/npc_lines.gd", "scripts/gameplay/holdup_lines.gd",
              "scripts/levels/bank_level.gd", "scripts/levels/jewelry_level.gd", "scripts/levels/casino_level.gd",
              "scripts/levels/depot_level.gd", "scripts/levels/training_level.gd", "scripts/levels/chemical_level.gd",
              "scripts/levels/museum_level.gd", "scripts/levels/mansion_level.gd",
              "scripts/levels/marina_level.gd", "scripts/levels/grand_bank/grand_bank_level.gd",
              "scripts/levels/high_street/high_street_level.gd", "scripts/levels/high_street/hs_room_roles.gd",
              "scripts/levels/high_street/hs_vault_routes.gd",
              "scripts/levels/grand_bank/gb_vault_routes.gd", "scripts/gameplay/manual_item.gd",
              "scripts/ui/manual_notes.gd"]
# The NPC line table (pre-recorded talk lines): every line is a caption, but the
# actor's direction (a tone: the string before a list of takes, or a line marked
# i18n-ignore) isn't player-facing.
TALK_TABLE = "scripts/talk/talk_lines.gd"
TONE = re.compile(STR + r'\s*,\s*\[')
# A literal "looks like text" if it has a letter and a space, or is a capitalised word.
TEXTY = re.compile(r'([A-Za-z].* .*[A-Za-z])|(^[A-Z][a-z]+[.!?…]?$)')
SKIP_LINE = re.compile(r'^\s*#|print\(|push_warning\(|push_error\(|printerr\(|load\(|i18n-ignore|assert|RegEx|class_name|extends '
                       r'|get_node|\.name = |_box\(|_add_scripted_obstacle\(|bus|sidechain|singleton|get_environment|OS\.get_name')


def code_part(line):
    """The line without a trailing # comment (a # inside a string is kept)."""
    in_str = False
    for i, ch in enumerate(line):
        if ch == '"' and (i == 0 or line[i - 1] != "\\"):
            in_str = not in_str
        elif ch == "#" and not in_str:
            return line[:i]
    return line


def unescape(s):
    return s.encode("utf-8").decode("unicode_escape").encode("latin-1").decode("utf-8")


def files():
    for d in SCAN_DIRS:
        for root, _, fs in os.walk(os.path.join(ROOT, d)):
            for f in sorted(fs):
                if f.endswith(".gd") or f.endswith(".tscn"):
                    yield os.path.join(root, f)


def rel(p):
    return os.path.relpath(p, ROOT).replace(os.sep, "/")


def collect():
    """msgid -> sorted list of 'file:line' references; plus lint problems."""
    msgs = {}
    problems = []
    for path in files():
        r = rel(path)
        if FILE_IGNORE.search(r):
            continue
        data_file = r in DATA_FILES
        with open(path, encoding="utf-8") as fh:
            lines = fh.read().split("\n")
        for n, line in enumerate(lines, 1):
            found = []
            tones = set()
            raw = line
            if path.endswith(".tscn"):
                m = re.match(r'^text = ' + STR + r'\s*$', line)
                if m:
                    found.append(m.group(1))
            else:
                if re.match(r'^\s*#', line):
                    continue
                raw = line
                line = code_part(line)
                for rx in MARKERS + [KEYS, ASSIGN, ADD_ITEM, STORED, ALARM_CALL]:
                    found += rx.findall(line)
                if data_file and not SKIP_LINE.search(line):
                    found += [s for s in ANY.findall(line) if TEXTY.search(s)]
                if r == TALK_TABLE:
                    tones = set(TONE.findall(line))
                    if "i18n-ignore" in raw:
                        tones |= set(ANY.findall(line))
                    found += [s for s in ANY.findall(line) if TEXTY.search(s) and s not in tones]
            for s in found:
                u = unescape(s)
                if u.strip() and re.search(r'[A-Za-z]', u):
                    msgs.setdefault(u, set()).add(r)  # file only: line numbers would churn on every edit
            # Lint: texty literals on this line that weren't collected.
            if path.endswith(".gd") and not SKIP_LINE.search(raw if not path.endswith(".tscn") else line):
                for s in ANY.findall(line):
                    if TEXTY.search(s) and s not in found and s not in tones and not _not_text(s):
                        problems.append("%s:%d: %s" % (r, n, s))
    return {k: sorted(v) for k, v in msgs.items()}, problems


def _not_text(s):
    # Ids, paths, node paths, format-only strings, and the like.
    if not re.search(r'[A-Za-z]', re.sub(r'%[-+ 0#]*[0-9.]*[sdfx]', '', s)):
        return True
    return bool(re.match(r'^[a-z0-9_./:%\-\[\]]+$', s)) or s.startswith(("res://", "user://", "/root")) \
        or "%s" == s.strip() or bool(re.match(r'^[a-z_]+( [a-z_]+)*$', s) and "_" in s)


def po_escape(s):
    return s.replace("\\", "\\\\").replace('"', '\\"').replace("\n", "\\n").replace("\t", "\\t")


def write_pot(msgs):
    out = ['# Heist Roulette player-facing text. Generated by tools/i18n/extract.py: do not edit.',
           'msgid ""', 'msgstr ""', '"Content-Type: text/plain; charset=UTF-8\\n"', '']
    for mid in sorted(msgs):
        for ref in msgs[mid][:3]:
            out.append("#: " + ref)
        if "%" in mid:
            out.append("#, c-format")
        out.append('msgid "%s"' % po_escape(mid))
        out.append('msgstr ""')
        out.append("")
    return "\n".join(out)


def read_po(path):
    """msgid -> msgstr, plus the header block text."""
    entries = {}
    header = ""
    cur_id = cur_str = None
    mode = None
    with open(path, encoding="utf-8") as fh:
        text = fh.read()
    for line in text.split("\n") + [""]:
        if line.startswith("msgid "):
            if cur_id is not None:
                entries[cur_id] = cur_str
            cur_id, cur_str, mode = _q(line[6:]), "", "id"
        elif line.startswith("msgstr "):
            cur_str, mode = _q(line[7:]), "str"
        elif line.startswith('"') and mode:
            if mode == "id":
                cur_id += _q(line)
            else:
                cur_str += _q(line)
        elif line.strip() == "" and cur_id is not None:
            entries[cur_id] = cur_str
            cur_id = cur_str = mode = None
    header = entries.pop("", "")
    return entries, header


def _q(s):
    s = s.strip()[1:-1]
    return s.replace('\\n', '\n').replace('\\t', '\t').replace('\\"', '"').replace('\\\\', '\\')


def write_po(lang, msgs, old, header):
    if not header:
        header = "Content-Type: text/plain; charset=UTF-8\nLanguage: %s\n" % lang
    out = ['# Heist Roulette, %s. Fill in msgstr; empty = shown in English. See docs/localisation.md.' % lang,
           'msgid ""', 'msgstr ""']
    for h in header.split("\n"):
        if h:
            out.append('"%s\\n"' % po_escape(h))
    out.append("")
    for mid in sorted(msgs):
        if "%" in mid:
            out.append("#, c-format")
        out.append('msgid "%s"' % po_escape(mid))
        out.append('msgstr "%s"' % po_escape(old.get(mid, "")))
        out.append("")
    # Translations whose English text no longer exists are kept as obsolete
    # comments, so a translator can reuse them.
    for mid in sorted(set(old) - set(msgs)):
        if old[mid]:
            out.append('#~ msgid "%s"' % po_escape(mid))
            out.append('#~ msgstr "%s"' % po_escape(old[mid]))
            out.append("")
    return "\n".join(out)


PLACEHOLDER = re.compile(r'%[-+ 0#]*\d*(?:\.\d+)?[sdfxXc%]')


def placeholder_problems(lang, entries):
    probs = []
    for mid, mstr in entries.items():
        if mstr and sorted(PLACEHOLDER.findall(mid)) != sorted(PLACEHOLDER.findall(mstr)):
            probs.append("locale/%s.po: placeholders differ in %r -> %r" % (lang, mid, mstr))
    return probs


def main():
    sys.stdout.reconfigure(encoding="utf-8")
    check = "--check" in sys.argv
    msgs, lint = collect()
    pot = write_pot(msgs)
    problems = []
    langs = sorted(f[:-3] for f in os.listdir(os.path.join(ROOT, "locale")) if f.endswith(".po"))
    new_pos = {}
    for lang in langs:
        path = os.path.join(ROOT, "locale", lang + ".po")
        old, header = read_po(path)
        new_pos[path] = write_po(lang, msgs, old, header)
        problems += placeholder_problems(lang, old)
    if check:
        cur = open(POT, encoding="utf-8").read() if os.path.exists(POT) else ""
        if cur != pot:
            problems.append("locale/messages.pot is out of date: run python3 tools/i18n/extract.py")
        for path, text in new_pos.items():
            if open(path, encoding="utf-8").read() != text:
                problems.append("%s is out of date: run python3 tools/i18n/extract.py" % rel(path))
        problems += ["not translatable (wrap in tr() / I18n.t(), or mark the line # i18n-ignore): " + p for p in lint]
        for p in problems:
            print("  " + p)
        if problems:
            print("I18N CHECK FAILED: %d problem(s) (docs/localisation.md)" % len(problems))
            return 1
        print("I18N CHECK PASSED: %d strings, %d languages" % (len(msgs), len(langs)))
        return 0
    with open(POT, "w", encoding="utf-8", newline="\n") as fh:
        fh.write(pot)
    for path, text in new_pos.items():
        with open(path, "w", encoding="utf-8", newline="\n") as fh:
            fh.write(text)
    print("wrote locale/messages.pot: %d strings; updated %d .po files" % (len(msgs), len(langs)))
    for p in lint:
        print("  not translatable: " + p)
    return 0


if __name__ == "__main__":
    sys.exit(main())
