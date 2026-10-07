# Implementation decisions

Everything below is OUR decision, not the PDF's.

| Decision | Value | Status | Reason |
| --- | --- | --- | --- |
| `color.saffron-ink` | dark `#F4B03E` / light `#A85F00` | sampled — normative pending brand confirmation | Legibility tier: light = #A85F00, sampled from the PDF p.5 syntax render, because saffron is too light to read as text on light surfaces. Dark = saffron. |
| `color.cardamom-ink` | dark `#7CC49A` / light `#2A7D52` | sampled — normative pending brand confirmation | Legibility tier: light = #2A7D52, sampled from the PDF p.5 syntax render, because cardamom is too light to read as text on light surfaces. Dark = cardamom. |
| `color.bg` | → `color.ink` | inferred — adjustable | Alias of ink: the task's CSS API names the editor background 'bg'. |
| `semantic.warning` | → `color.saffron-ink` | inferred — adjustable | Saffron for warnings comes from the task's state map; the PDF is silent. |
| `syntax.variable.colour` | → `semantic.foreground` | inferred — adjustable |  |
| `syntax.variable.slant` | `upright` | inferred — adjustable |  |
| `syntax.variable.line` | `no-line` | inferred — adjustable |  |
| `syntax.parameter.colour` | → `semantic.foreground` | inferred — adjustable |  |
| `syntax.parameter.slant` | `upright` | inferred — adjustable |  |
| `syntax.parameter.line` | `no-line` | inferred — adjustable |  |
| `syntax.pattern.colour` | → `semantic.foreground` | inferred — adjustable |  |
| `syntax.pattern.slant` | `upright` | inferred — adjustable |  |
| `syntax.pattern.line` | `no-line` | inferred — adjustable |  |
| `syntax.type-operator.colour` | → `semantic.foreground` | inferred — adjustable |  |
| `syntax.type-operator.slant` | `upright` | inferred — adjustable |  |
| `syntax.type-operator.line` | `no-line` | inferred — adjustable |  |
| `syntax.char.colour` | → `semantic.literal` | inferred — adjustable |  |
| `syntax.char.slant` | `upright` | inferred — adjustable |  |
| `syntax.char.line` | `no-line` | inferred — adjustable |  |
| `syntax.boolean.colour` | → `semantic.constructor` | inferred — adjustable |  |
| `syntax.boolean.slant` | `upright` | inferred — adjustable |  |
| `syntax.boolean.line` | `no-line` | inferred — adjustable |  |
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
| `type.label.family` | → `type.family.figtree` | inferred — adjustable | Derived conservatively from the PDF scale. |
| `type.label.weight` | 500 | inferred — adjustable | Derived conservatively from the PDF scale. |
| `type.label.size` | 14px | inferred — adjustable | Derived conservatively from the PDF scale. |
| `type.label.leading` | 1.30 | inferred — adjustable | Derived conservatively from the PDF scale. |
| `type.caption.family` | → `type.family.figtree` | inferred — adjustable | Derived conservatively from the PDF scale. |
| `type.caption.weight` | 400 | inferred — adjustable | Derived conservatively from the PDF scale. |
| `type.caption.size` | 12px | inferred — adjustable | Derived conservatively from the PDF scale. |
| `type.caption.leading` | 1.50 | inferred — adjustable | Derived conservatively from the PDF scale. |
| `radius.flush` | 0px | inferred — adjustable | PDF p.9 shows 6 / 12 / 16; others inferred. |
| `radius.small` | 4px | inferred — adjustable | PDF p.9 shows 6 / 12 / 16; others inferred. |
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
