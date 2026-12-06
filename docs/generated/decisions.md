# Implementation decisions

Everything below is OUR decision, not the PDF's.

| Decision | Value | Status | Reason |
| --- | --- | --- | --- |
| `color.line-strong` | dark `#786E87` / light `#887E97` | inferred — adjustable | Decision C2: the edge of a control whose boundary identifies it (input, select, checkbox, radio); 3:1 on every backdrop. Line stays the decorative hairline. |
| `color.chili` | dark `#F0646E` / light `#BE3741` | inferred — adjustable | PDF pp.3-4 colour table. Decision D3: Light adjusted to AA; the guide's value is #C93A45. |
| `color.saffron-ink` | dark `#F4B03E` / light `#9C5800` | inferred — adjustable | Brand guide HTML --saffron-text. Table saffron is 1.75:1 as light-theme text; dark = saffron. Decision D3: Light adjusted to AA; the guide's value is #A85F00. |
| `color.saffron-mark` | dark `#F4B03E` / light `#B7770A` | inferred — adjustable | Decision D4: the colour of the caret, active-tab marker and rail marker. Dark = saffron; Light = the closest colour to saffron (OKLab) that is 3:1 on every light ground. Never a fill. |
| `color.cardamom-ink` | dark `#7CC49A` / light `#28764D` | inferred — adjustable | Brand guide HTML light string colour. Table cardamom is 3.97:1 as light-theme text; dark = cardamom. Decision D3: Light adjusted to AA; the guide's value is #2A7D52. |
| `color.syn-string` | dark `#86CBA2` / light `#28764D` | inferred — adjustable | Brand guide HTML --s-*: the tuned syntax tier. Decision D3: Light adjusted to AA; the guide's value is #2A7D52. |
| `color.syn-comment` | dark `#9388A7` / light `#6E6483` | inferred — adjustable | Brand guide HTML --s-*: the tuned syntax tier. Decision D3: Dark adjusted to AA; the guide's value is #7F7396. Decision D3: Light adjusted to AA; the guide's value is #8A7FA0. |
| `color.bg` | → `color.ink` | inferred — adjustable | Alias of ink: the task's CSS API names the editor background 'bg'. |
| `semantic.boundary` | → `color.line-strong` | inferred — adjustable | Decision C2: the audited edge of a control that the edge identifies; Border stays the decorative hairline. |
| `syntax.type-variable.colour` | → `semantic.type` | inferred — adjustable |  |
| `syntax.type-variable.slant` | `italic` | inferred — adjustable |  |
| `syntax.type-variable.line` | `no-line` | inferred — adjustable |  |
| `syntax.variable.colour` | → `semantic.foreground` | inferred — adjustable |  |
| `syntax.variable.slant` | `upright` | inferred — adjustable |  |
| `syntax.variable.line` | `no-line` | inferred — adjustable |  |
| `syntax.parameter.colour` | → `semantic.foreground` | inferred — adjustable |  |
| `syntax.parameter.slant` | `upright` | inferred — adjustable |  |
| `syntax.parameter.line` | `no-line` | inferred — adjustable |  |
| `syntax.pattern.colour` | → `semantic.foreground` | inferred — adjustable |  |
| `syntax.pattern.slant` | `upright` | inferred — adjustable |  |
| `syntax.pattern.line` | `no-line` | inferred — adjustable |  |
| `syntax.type-operator.colour` | → `semantic.operator` | inferred — adjustable |  |
| `syntax.type-operator.slant` | `upright` | inferred — adjustable |  |
| `syntax.type-operator.line` | `no-line` | inferred — adjustable |  |
| `syntax.punctuation.colour` | → `semantic.subtle` | inferred — adjustable |  |
| `syntax.punctuation.slant` | `upright` | inferred — adjustable |  |
| `syntax.punctuation.line` | `no-line` | inferred — adjustable |  |
| `syntax.char.colour` | → `semantic.literal` | inferred — adjustable |  |
| `syntax.char.slant` | `upright` | inferred — adjustable |  |
| `syntax.char.line` | `no-line` | inferred — adjustable |  |
| `syntax.boolean.colour` | → `semantic.constructor` | inferred — adjustable |  |
| `syntax.boolean.slant` | `upright` | inferred — adjustable |  |
| `syntax.boolean.line` | `no-line` | inferred — adjustable |  |
| `syntax.pragma-delimiter.colour` | → `semantic.subtle` | inferred — adjustable |  |
| `syntax.pragma-delimiter.slant` | `upright` | inferred — adjustable |  |
| `syntax.pragma-delimiter.line` | `no-line` | inferred — adjustable |  |
| `syntax.module.colour` | → `semantic.constructor` | inferred — adjustable |  |
| `syntax.module.slant` | `upright` | inferred — adjustable |  |
| `syntax.module.line` | `no-line` | inferred — adjustable |  |
| `syntax.import.colour` | → `semantic.keyword` | inferred — adjustable |  |
| `syntax.import.slant` | `upright` | inferred — adjustable |  |
| `syntax.import.line` | `no-line` | inferred — adjustable |  |
| `syntax.qualified.colour` | → `semantic.keyword` | inferred — adjustable |  |
| `syntax.qualified.slant` | `upright` | inferred — adjustable |  |
| `syntax.qualified.line` | `no-line` | inferred — adjustable |  |
| `syntax.annotation.colour` | → `semantic.foreground` | inferred — adjustable |  |
| `syntax.annotation.slant` | `upright` | inferred — adjustable |  |
| `syntax.annotation.line` | `no-line` | inferred — adjustable |  |
| `syntax.error.colour` | → `semantic.error` | inferred — adjustable |  |
| `syntax.error.slant` | `upright` | inferred — adjustable |  |
| `syntax.error.line` | `wavy` | inferred — adjustable |  |
| `editor.selection` | dark `#2B213C` / light `#EDE7F7` | inferred — adjustable |  |
| `editor.active-line-number` | dark `#F4B03E` / light `#9C5800` | inferred — adjustable |  |
| `editor.cursor` | dark `#F4B03E` / light `#B7770A` | inferred — adjustable |  |
| `editor.active-tab-marker` | dark `#F4B03E` / light `#B7770A` | inferred — adjustable |  |
| `editor.diff-added` | dark `#7CC49A` / light `#28764D` | inferred — adjustable |  |
| `editor.diff-removed` | dark `#F0646E` / light `#BE3741` | inferred — adjustable |  |
| `editor.diff-changed` | dark `#6FB1E8` / light `#2563B0` | inferred — adjustable |  |
| `editor.status-passed` | dark `#7CC49A` / light `#28764D` | inferred — adjustable |  |
| `editor.status-building` | dark `#6FB1E8` / light `#2563B0` | inferred — adjustable |  |
| `editor.status-hole` | dark `#F0646E` / light `#BE3741` | inferred — adjustable |  |
| `editor.status-failed` | dark `#F0646E` / light `#BE3741` | inferred — adjustable |  |
| `editor.ghci-output` | dark `#9C90B3` / light `#6B5F82` | inferred — adjustable |  |
| `editor.ghci-error` | dark `#F0646E` / light `#BE3741` | inferred — adjustable |  |
| `ansi.black` | dark `#2A2138` / light `#EFE9F7` | inferred — adjustable | Semantic ANSI slot; see Rasika.Core.Palette16. |
| `ansi.red` | dark `#F0646E` / light `#BE3741` | inferred — adjustable | Semantic ANSI slot; see Rasika.Core.Palette16. |
| `ansi.green` | dark `#7CC49A` / light `#28764D` | inferred — adjustable | Semantic ANSI slot; see Rasika.Core.Palette16. |
| `ansi.yellow` | dark `#F4B03E` / light `#9C5800` | inferred — adjustable | Semantic ANSI slot; see Rasika.Core.Palette16. |
| `ansi.blue` | dark `#6FB1E8` / light `#2563B0` | inferred — adjustable | Semantic ANSI slot; see Rasika.Core.Palette16. |
| `ansi.magenta` | dark `#9B7BE0` / light `#6A44B8` | inferred — adjustable | Semantic ANSI slot; see Rasika.Core.Palette16. |
| `ansi.cyan` | dark `#76BBC1` / light `#276D7F` | inferred — adjustable | Semantic ANSI slot; see Rasika.Core.Palette16. |
| `ansi.white` | dark `#9C90B3` / light `#6B5F82` | inferred — adjustable | Semantic ANSI slot; see Rasika.Core.Palette16. |
| `ansi.bright-black` | dark `#9388A7` / light `#6E6483` | inferred — adjustable | Semantic ANSI slot; see Rasika.Core.Palette16. |
| `ansi.bright-red` | dark `#EF8590` / light `#97303E` | inferred — adjustable | Semantic ANSI slot; see Rasika.Core.Palette16. |
| `ansi.bright-green` | dark `#98CDB1` / light `#275F47` | inferred — adjustable | Semantic ANSI slot; see Rasika.Core.Palette16. |
| `ansi.bright-yellow` | dark `#F2BE6C` / light `#7E490D` | inferred — adjustable | Semantic ANSI slot; see Rasika.Core.Palette16. |
| `ansi.bright-blue` | dark `#8FBFEB` / light `#255191` | inferred — adjustable | Semantic ANSI slot; see Rasika.Core.Palette16. |
| `ansi.bright-magenta` | dark `#B096E5` / light `#583A97` | inferred — adjustable | Semantic ANSI slot; see Rasika.Core.Palette16. |
| `ansi.bright-cyan` | dark `#94C6CE` / light `#26586C` | inferred — adjustable | Semantic ANSI slot; see Rasika.Core.Palette16. |
| `ansi.bright-white` | dark `#EDE7F5` / light `#231A33` | inferred — adjustable | Semantic ANSI slot; see Rasika.Core.Palette16. |
| `degrade.ansi16.foreground` | `default` | inferred — adjustable | Sixteen-colour terminals: the ANSI slot (0-15) carrying this meaning, or 'default' for the terminal's own foreground. See Rasika.Core.Palette16.ansiSlot. |
| `degrade.ansi16.subtle` | 8 | inferred — adjustable | Sixteen-colour terminals: the ANSI slot (0-15) carrying this meaning, or 'default' for the terminal's own foreground. See Rasika.Core.Palette16.ansiSlot. |
| `degrade.ansi16.border` | 8 | inferred — adjustable | Sixteen-colour terminals: the ANSI slot (0-15) carrying this meaning, or 'default' for the terminal's own foreground. See Rasika.Core.Palette16.ansiSlot. |
| `degrade.ansi16.boundary` | 8 | inferred — adjustable | Sixteen-colour terminals: the ANSI slot (0-15) carrying this meaning, or 'default' for the terminal's own foreground. See Rasika.Core.Palette16.ansiSlot. |
| `degrade.ansi16.action` | 5 | inferred — adjustable | Sixteen-colour terminals: the ANSI slot (0-15) carrying this meaning, or 'default' for the terminal's own foreground. See Rasika.Core.Palette16.ansiSlot. |
| `degrade.ansi16.focus` | 5 | inferred — adjustable | Sixteen-colour terminals: the ANSI slot (0-15) carrying this meaning, or 'default' for the terminal's own foreground. See Rasika.Core.Palette16.ansiSlot. |
| `degrade.ansi16.current` | 3 | inferred — adjustable | Sixteen-colour terminals: the ANSI slot (0-15) carrying this meaning, or 'default' for the terminal's own foreground. See Rasika.Core.Palette16.ansiSlot. |
| `degrade.ansi16.success` | 2 | inferred — adjustable | Sixteen-colour terminals: the ANSI slot (0-15) carrying this meaning, or 'default' for the terminal's own foreground. See Rasika.Core.Palette16.ansiSlot. |
| `degrade.ansi16.warning` | 3 | inferred — adjustable | Sixteen-colour terminals: the ANSI slot (0-15) carrying this meaning, or 'default' for the terminal's own foreground. See Rasika.Core.Palette16.ansiSlot. |
| `degrade.ansi16.error` | 1 | inferred — adjustable | Sixteen-colour terminals: the ANSI slot (0-15) carrying this meaning, or 'default' for the terminal's own foreground. See Rasika.Core.Palette16.ansiSlot. |
| `degrade.ansi16.info` | 4 | inferred — adjustable | Sixteen-colour terminals: the ANSI slot (0-15) carrying this meaning, or 'default' for the terminal's own foreground. See Rasika.Core.Palette16.ansiSlot. |
| `degrade.ansi16.link` | 4 | inferred — adjustable | Sixteen-colour terminals: the ANSI slot (0-15) carrying this meaning, or 'default' for the terminal's own foreground. See Rasika.Core.Palette16.ansiSlot. |
| `degrade.ansi16.hole` | 1 | inferred — adjustable | Sixteen-colour terminals: the ANSI slot (0-15) carrying this meaning, or 'default' for the terminal's own foreground. See Rasika.Core.Palette16.ansiSlot. |
| `degrade.ansi16.on-action` | 15 | inferred — adjustable | Sixteen-colour terminals: the ANSI slot (0-15) carrying this meaning, or 'default' for the terminal's own foreground. See Rasika.Core.Palette16.ansiSlot. |
| `degrade.ansi16.on-current` | 0 | inferred — adjustable | Sixteen-colour terminals: the ANSI slot (0-15) carrying this meaning, or 'default' for the terminal's own foreground. See Rasika.Core.Palette16.ansiSlot. |
| `degrade.ansi16.type` | 5 | inferred — adjustable | Sixteen-colour terminals: the ANSI slot (0-15) carrying this meaning, or 'default' for the terminal's own foreground. See Rasika.Core.Palette16.ansiSlot. |
| `degrade.ansi16.constructor` | 5 | inferred — adjustable | Sixteen-colour terminals: the ANSI slot (0-15) carrying this meaning, or 'default' for the terminal's own foreground. See Rasika.Core.Palette16.ansiSlot. |
| `degrade.ansi16.function` | 4 | inferred — adjustable | Sixteen-colour terminals: the ANSI slot (0-15) carrying this meaning, or 'default' for the terminal's own foreground. See Rasika.Core.Palette16.ansiSlot. |
| `degrade.ansi16.keyword` | 3 | inferred — adjustable | Sixteen-colour terminals: the ANSI slot (0-15) carrying this meaning, or 'default' for the terminal's own foreground. See Rasika.Core.Palette16.ansiSlot. |
| `degrade.ansi16.literal` | 2 | inferred — adjustable | Sixteen-colour terminals: the ANSI slot (0-15) carrying this meaning, or 'default' for the terminal's own foreground. See Rasika.Core.Palette16.ansiSlot. |
| `degrade.ansi16.number` | 13 | inferred — adjustable | Sixteen-colour terminals: the ANSI slot (0-15) carrying this meaning, or 'default' for the terminal's own foreground. See Rasika.Core.Palette16.ansiSlot. |
| `degrade.ansi16.pragma` | 13 | inferred — adjustable | Sixteen-colour terminals: the ANSI slot (0-15) carrying this meaning, or 'default' for the terminal's own foreground. See Rasika.Core.Palette16.ansiSlot. |
| `degrade.ansi16.operator` | 7 | inferred — adjustable | Sixteen-colour terminals: the ANSI slot (0-15) carrying this meaning, or 'default' for the terminal's own foreground. See Rasika.Core.Palette16.ansiSlot. |
| `degrade.ansi16.comment` | 8 | inferred — adjustable | Sixteen-colour terminals: the ANSI slot (0-15) carrying this meaning, or 'default' for the terminal's own foreground. See Rasika.Core.Palette16.ansiSlot. |
| `type.label.family` | → `type.family.figtree` | inferred — adjustable | Derived conservatively from the PDF scale. |
| `type.label.weight` | 500 | inferred — adjustable | Derived conservatively from the PDF scale. |
| `type.label.size` | 14px | inferred — adjustable | Derived conservatively from the PDF scale. |
| `type.label.leading` | 1.30 | inferred — adjustable | Derived conservatively from the PDF scale. |
| `type.caption.family` | → `type.family.figtree` | inferred — adjustable | Derived conservatively from the PDF scale. |
| `type.caption.weight` | 400 | inferred — adjustable | Derived conservatively from the PDF scale. |
| `type.caption.size` | 12px | inferred — adjustable | Derived conservatively from the PDF scale. |
| `type.caption.leading` | 1.50 | inferred — adjustable | Derived conservatively from the PDF scale. |
| `radius.flush` | 0px | inferred — adjustable | PDF p.9: 6 / 12 / 16; HTML guide: pill 999; others inferred. |
| `radius.small` | 4px | inferred — adjustable | PDF p.9: 6 / 12 / 16; HTML guide: pill 999; others inferred. |
| `border.colour-strong` | → `semantic.boundary` | inferred — adjustable | Decision C2: the edge of inputs, selects, checkboxes and radios, 3:1 on every backdrop. |
| `focus.ring-width` | 2px | inferred — adjustable | A ring thicker than the 1px hairline, for WCAG 2.4.11. |
| `focus.ring-offset` | → `space.1` | inferred — adjustable | One grid step. |
| `motion.fast` | 100ms | inferred — adjustable | Calm: short, no bounce. The PDF sets no durations. |
| `motion.normal` | 160ms | inferred — adjustable | Calm: short, no bounce. The PDF sets no durations. |
| `motion.slow` | 240ms | inferred — adjustable | Calm: short, no bounce. The PDF sets no durations. |
| `motion.easing` | `ease-out` | inferred — adjustable | Single decelerating curve. |
| `mark.wordmark-tracking` | `-0.02em` | inferred — adjustable | PDF says 'tight tracking' without a value. |
| `density.compact.pad-y` | 4px | inferred — adjustable | Control padding; the one sanctioned override axis. |
| `density.compact.pad-x` | 8px | inferred — adjustable | Control padding; the one sanctioned override axis. |
| `density.cozy.pad-y` | 8px | inferred — adjustable | Control padding; the one sanctioned override axis. |
| `density.cozy.pad-x` | 12px | inferred — adjustable | Control padding; the one sanctioned override axis. |
