# Localisation

Heist Roulette ships in English plus French, German, Spanish, Brazilian Portuguese and Simplified Chinese (#96). Translations are gettext `.po` files in `locale/`, keyed by the English text. Players pick a language in **Settings → Graphics → Language** ("System default" follows the OS).

## For contributors: writing translatable code

`tools/check.sh` runs `tools/i18n/extract.py --check`, which fails when player-facing text can't be translated or `locale/` is out of date.

| Situation | Write |
|---|---|
| Text in a Node script | `tr("Pick the lock")` |
| Text in a `static func` (no `tr()` there) | `I18n.t("Pick the lock")` |
| Text with values | `tr("Next job: %s") % name` (translate the format, then fill it in; never `tr("Next job: " + name)`) |
| Straight onto a Label/Button | `label.text = "Host"` is fine: Controls translate their own text |
| Interaction prompts (`"prompt": "..."` / `"hint": "..."`) | Plain English is fine: `player.gd` translates them when shown. A prompt with values is translated where it's built: `{"prompt": tr("Take their %s") % thing}` |
| Data tables (objective texts, sabotage tasks, unlock/tool/level names, achievements) | Plain English in the table; translate where it's shown: `I18n.t(def.text)` |
| Text **the host builds and syncs** (result line, alarm reason, payout lines) | `I18n.pack("Clean getaway! The crew escaped with $%s.", [cash])` on the host, `I18n.show(text)` where it's displayed, so every player sees their own language |
| Not player-facing (node names, ids, debug output) | `print(...)` is ignored; otherwise end the line with `# i18n-ignore` |

Then run:

```
python3 tools/i18n/extract.py
```

(`python` on Windows.) It rewrites `locale/messages.pot` and adds the new English strings, untranslated, to every `.po`. Commit them with your change.

Tips:

- Whole sentences, not fragments glued together: word order differs between languages.
- Keep `%s` / `%d` in translations exactly as in the English (the check enforces it).
- Leave room: German and French run ~30 % longer. Test with the **Pseudo (testing)** language, which accents and stretches every translated string, so untranslated text and clipped layouts stand out.

## For translators

1. Open `locale/<language>.po` in a PO editor (Poedit, or any text editor).
2. Fill in each `msgstr`. An empty `msgstr` shows the English text.
3. Keep placeholders (`%s`, `%d`, `%02d`, `$%s`) and `\n` line breaks.
4. Run `python3 tools/i18n/extract.py --check` (it checks placeholders), then open a PR.

Lines starting `#~` are translations whose English text was removed or changed; reuse them if they still fit, then delete them.

## Known gaps

- Chinese uses Noto Sans SC (`assets/fonts/shared/noto_sans_sc_regular.otf`, OFL: `docs/licenses/noto-sans-sc-OFL.txt`) as a fallback of the default font, so Steam names in Chinese render in every language too.
- **The translations are a machine-drafted first pass** (owner's decision on #96): playable, but native speakers must review them before launch. Each .po carries `X-Review-Status: machine-drafted first pass, needs native review` until then.
- Grammatical gender and plurals: some prompts insert a role name ("Grab the %s"). Translators can reword around it; if a language needs real plural/gender forms, switch that string to `tr_n()` / separate strings.
