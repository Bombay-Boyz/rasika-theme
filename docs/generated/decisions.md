# Implementation decisions

Everything below is OUR decision, not the PDF's.

| Decision | Value | Status | Reason |
| --- | --- | --- | --- |
| `color.bg` | → `color.ink` | inferred — adjustable | Alias of ink: the task's CSS API names the editor background 'bg'. |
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
| `editor.active-line-number` | dark `#F4B03E` / light `#A85F00` | inferred — adjustable |  |
| `editor.cursor` | dark `#F4B03E` / light `#F4B03E` | inferred — adjustable |  |
| `editor.active-tab-marker` | dark `#F4B03E` / light `#F4B03E` | inferred — adjustable |  |
| `editor.diff-added` | dark `#7CC49A` / light `#2A7D52` | inferred — adjustable |  |
| `editor.diff-removed` | dark `#F0646E` / light `#C93A45` | inferred — adjustable |  |
| `editor.diff-changed` | dark `#6FB1E8` / light `#2563B0` | inferred — adjustable |  |
| `editor.status-passed` | dark `#7CC49A` / light `#2A7D52` | inferred — adjustable |  |
| `editor.status-building` | dark `#6FB1E8` / light `#2563B0` | inferred — adjustable |  |
| `editor.status-hole` | dark `#F0646E` / light `#C93A45` | inferred — adjustable |  |
| `editor.status-failed` | dark `#F0646E` / light `#C93A45` | inferred — adjustable |  |
| `editor.ghci-output` | dark `#9C90B3` / light `#6B5F82` | inferred — adjustable |  |
| `editor.ghci-error` | dark `#F0646E` / light `#C93A45` | inferred — adjustable |  |
| `ansi.black` | dark `#2A2138` / light `#EFE9F7` | inferred — adjustable | Semantic ANSI slot; see Rasika.Core.Palette16. |
| `ansi.red` | dark `#F0646E` / light `#C93A45` | inferred — adjustable | Semantic ANSI slot; see Rasika.Core.Palette16. |
| `ansi.green` | dark `#7CC49A` / light `#2A7D52` | inferred — adjustable | Semantic ANSI slot; see Rasika.Core.Palette16. |
| `ansi.yellow` | dark `#F4B03E` / light `#A85F00` | inferred — adjustable | Semantic ANSI slot; see Rasika.Core.Palette16. |
| `ansi.blue` | dark `#6FB1E8` / light `#2563B0` | inferred — adjustable | Semantic ANSI slot; see Rasika.Core.Palette16. |
| `ansi.magenta` | dark `#9B7BE0` / light `#6A44B8` | inferred — adjustable | Semantic ANSI slot; see Rasika.Core.Palette16. |
| `ansi.cyan` | dark `#76BBC1` / light `#287081` | inferred — adjustable | Semantic ANSI slot; see Rasika.Core.Palette16. |
| `ansi.white` | dark `#9C90B3` / light `#6B5F82` | inferred — adjustable | Semantic ANSI slot; see Rasika.Core.Palette16. |
| `ansi.bright-black` | dark `#7F7396` / light `#8A7FA0` | inferred — adjustable | Semantic ANSI slot; see Rasika.Core.Palette16. |
| `ansi.bright-red` | dark `#EF8590` / light `#A03241` | inferred — adjustable | Semantic ANSI slot; see Rasika.Core.Palette16. |
| `ansi.bright-green` | dark `#98CDB1` / light `#28644A` | inferred — adjustable | Semantic ANSI slot; see Rasika.Core.Palette16. |
| `ansi.bright-yellow` | dark `#F2BE6C` / light `#874E0D` | inferred — adjustable | Semantic ANSI slot; see Rasika.Core.Palette16. |
| `ansi.bright-blue` | dark `#8FBFEB` / light `#255191` | inferred — adjustable | Semantic ANSI slot; see Rasika.Core.Palette16. |
| `ansi.bright-magenta` | dark `#B096E5` / light `#583A97` | inferred — adjustable | Semantic ANSI slot; see Rasika.Core.Palette16. |
| `ansi.bright-cyan` | dark `#94C6CE` / light `#275B6E` | inferred — adjustable | Semantic ANSI slot; see Rasika.Core.Palette16. |
| `ansi.bright-white` | dark `#EDE7F5` / light `#231A33` | inferred — adjustable | Semantic ANSI slot; see Rasika.Core.Palette16. |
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
