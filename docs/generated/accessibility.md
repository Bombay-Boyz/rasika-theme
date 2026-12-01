# Contrast audit

## Waivers

4 rows are waived, all in Light mode, all for the meaning `current`, ratios 1.56:1 to 1.89:1 against the 3.0:1 that non-text marks need.
Text is never waived. Compensating cue: Position is also carried by the current-line plane, the active tab's raised surface and its text weight (shape, surface and weight, not colour alone).

| Mode | Foreground | Background | Use | Ratio | Required | Result | Meanings |
| --- | --- | --- | --- | --- | --- | --- | --- |
| Dark | `#786E87` line-strong | floor | glyph-use | 3.85:1 | 3.0:1 | PASS | boundary |
| Dark | `#786E87` line-strong | plane | glyph-use | 3.59:1 | 3.0:1 | PASS | boundary |
| Dark | `#786E87` line-strong | lift | glyph-use | 3.19:1 | 3.0:1 | PASS | boundary |
| Dark | `#786E87` line-strong | selection | glyph-use | 3.16:1 | 3.0:1 | PASS | boundary |
| Dark | `#EDE7F5` text | floor | text-use | 15.27:1 | 4.5:1 | PASS | foreground |
| Dark | `#EDE7F5` text | plane | text-use | 14.21:1 | 4.5:1 | PASS | foreground |
| Dark | `#EDE7F5` text | lift | text-use | 12.64:1 | 4.5:1 | PASS | foreground |
| Dark | `#EDE7F5` text | selection | text-use | 12.52:1 | 4.5:1 | PASS | foreground |
| Dark | `#9C90B3` muted | floor | text-use | 6.21:1 | 4.5:1 | PASS | subtle |
| Dark | `#9C90B3` muted | plane | text-use | 5.78:1 | 4.5:1 | PASS | subtle |
| Dark | `#9C90B3` muted | lift | text-use | 5.14:1 | 4.5:1 | PASS | subtle |
| Dark | `#9C90B3` muted | selection | text-use | 5.09:1 | 4.5:1 | PASS | subtle |
| Dark | `#9B7BE0` violet | floor | text-use | 5.55:1 | 4.5:1 | PASS | action |
| Dark | `#9B7BE0` violet | floor | glyph-use | 5.55:1 | 3.0:1 | PASS | focus |
| Dark | `#9B7BE0` violet | plane | text-use | 5.16:1 | 4.5:1 | PASS | action |
| Dark | `#9B7BE0` violet | plane | glyph-use | 5.16:1 | 3.0:1 | PASS | focus |
| Dark | `#9B7BE0` violet | lift | text-use | 4.59:1 | 4.5:1 | PASS | action |
| Dark | `#9B7BE0` violet | lift | glyph-use | 4.59:1 | 3.0:1 | PASS | focus |
| Dark | `#9B7BE0` violet | selection | text-use | 4.55:1 | 4.5:1 | PASS | action |
| Dark | `#9B7BE0` violet | selection | glyph-use | 4.55:1 | 3.0:1 | PASS | focus |
| Dark | `#F4B03E` saffron | floor | glyph-use | 9.79:1 | 3.0:1 | PASS | current |
| Dark | `#F4B03E` saffron | plane | glyph-use | 9.11:1 | 3.0:1 | PASS | current |
| Dark | `#F4B03E` saffron | lift | glyph-use | 8.1:1 | 3.0:1 | PASS | current |
| Dark | `#F4B03E` saffron | selection | glyph-use | 8.03:1 | 3.0:1 | PASS | current |
| Dark | `#F0646E` chili | floor | text-use | 5.94:1 | 4.5:1 | PASS | error hole |
| Dark | `#F0646E` chili | plane | text-use | 5.53:1 | 4.5:1 | PASS | error hole |
| Dark | `#F0646E` chili | lift | text-use | 4.92:1 | 4.5:1 | PASS | error hole |
| Dark | `#F0646E` chili | selection | text-use | 4.87:1 | 4.5:1 | PASS | error hole |
| Dark | `#6FB1E8` indigo | floor | text-use | 8.03:1 | 4.5:1 | PASS | info link |
| Dark | `#6FB1E8` indigo | plane | text-use | 7.48:1 | 4.5:1 | PASS | info link |
| Dark | `#6FB1E8` indigo | lift | text-use | 6.65:1 | 4.5:1 | PASS | info link |
| Dark | `#6FB1E8` indigo | selection | text-use | 6.59:1 | 4.5:1 | PASS | info link |
| Dark | `#F4B03E` saffron-ink | floor | text-use | 9.79:1 | 4.5:1 | PASS | warning keyword |
| Dark | `#F4B03E` saffron-ink | plane | text-use | 9.11:1 | 4.5:1 | PASS | warning keyword |
| Dark | `#F4B03E` saffron-ink | lift | text-use | 8.1:1 | 4.5:1 | PASS | warning keyword |
| Dark | `#F4B03E` saffron-ink | selection | text-use | 8.03:1 | 4.5:1 | PASS | warning keyword |
| Dark | `#7CC49A` cardamom-ink | floor | text-use | 8.99:1 | 4.5:1 | PASS | success |
| Dark | `#7CC49A` cardamom-ink | plane | text-use | 8.37:1 | 4.5:1 | PASS | success |
| Dark | `#7CC49A` cardamom-ink | lift | text-use | 7.44:1 | 4.5:1 | PASS | success |
| Dark | `#7CC49A` cardamom-ink | selection | text-use | 7.38:1 | 4.5:1 | PASS | success |
| Dark | `#17111F` on-violet | fill:violet | text-use | 5.55:1 | 4.5:1 | PASS | on-action |
| Dark | `#2A1B00` on-saffron | fill:saffron | text-use | 8.86:1 | 4.5:1 | PASS | on-current |
| Dark | `#B39BEF` syn-type | floor | text-use | 7.79:1 | 4.5:1 | PASS | type constructor |
| Dark | `#B39BEF` syn-type | plane | text-use | 7.25:1 | 4.5:1 | PASS | type constructor |
| Dark | `#B39BEF` syn-type | lift | text-use | 6.45:1 | 4.5:1 | PASS | type constructor |
| Dark | `#B39BEF` syn-type | selection | text-use | 6.39:1 | 4.5:1 | PASS | type constructor |
| Dark | `#7DB7EE` syn-function | floor | text-use | 8.69:1 | 4.5:1 | PASS | function |
| Dark | `#7DB7EE` syn-function | plane | text-use | 8.09:1 | 4.5:1 | PASS | function |
| Dark | `#7DB7EE` syn-function | lift | text-use | 7.2:1 | 4.5:1 | PASS | function |
| Dark | `#7DB7EE` syn-function | selection | text-use | 7.13:1 | 4.5:1 | PASS | function |
| Dark | `#86CBA2` syn-string | floor | text-use | 9.75:1 | 4.5:1 | PASS | literal |
| Dark | `#86CBA2` syn-string | plane | text-use | 9.07:1 | 4.5:1 | PASS | literal |
| Dark | `#86CBA2` syn-string | lift | text-use | 8.07:1 | 4.5:1 | PASS | literal |
| Dark | `#86CBA2` syn-string | selection | text-use | 8.0:1 | 4.5:1 | PASS | literal |
| Dark | `#EE8FB5` syn-number | floor | text-use | 8.12:1 | 4.5:1 | PASS | number pragma |
| Dark | `#EE8FB5` syn-number | plane | text-use | 7.56:1 | 4.5:1 | PASS | number pragma |
| Dark | `#EE8FB5` syn-number | lift | text-use | 6.72:1 | 4.5:1 | PASS | number pragma |
| Dark | `#EE8FB5` syn-number | selection | text-use | 6.66:1 | 4.5:1 | PASS | number pragma |
| Dark | `#BDB1D6` syn-operator | floor | text-use | 9.17:1 | 4.5:1 | PASS | operator |
| Dark | `#BDB1D6` syn-operator | plane | text-use | 8.54:1 | 4.5:1 | PASS | operator |
| Dark | `#BDB1D6` syn-operator | lift | text-use | 7.59:1 | 4.5:1 | PASS | operator |
| Dark | `#BDB1D6` syn-operator | selection | text-use | 7.52:1 | 4.5:1 | PASS | operator |
| Dark | `#9388A7` syn-comment | floor | text-use | 5.56:1 | 4.5:1 | PASS | comment |
| Dark | `#9388A7` syn-comment | plane | text-use | 5.18:1 | 4.5:1 | PASS | comment |
| Dark | `#9388A7` syn-comment | lift | text-use | 4.6:1 | 4.5:1 | PASS | comment |
| Dark | `#9388A7` syn-comment | selection | text-use | 4.56:1 | 4.5:1 | PASS | comment |
| Light | `#887E97` line-strong | floor | glyph-use | 3.55:1 | 3.0:1 | PASS | boundary |
| Light | `#887E97` line-strong | plane | glyph-use | 3.83:1 | 3.0:1 | PASS | boundary |
| Light | `#887E97` line-strong | lift | glyph-use | 3.23:1 | 3.0:1 | PASS | boundary |
| Light | `#887E97` line-strong | selection | glyph-use | 3.17:1 | 3.0:1 | PASS | boundary |
| Light | `#231A33` text | floor | text-use | 15.36:1 | 4.5:1 | PASS | foreground |
| Light | `#231A33` text | plane | text-use | 16.57:1 | 4.5:1 | PASS | foreground |
| Light | `#231A33` text | lift | text-use | 13.95:1 | 4.5:1 | PASS | foreground |
| Light | `#231A33` text | selection | text-use | 13.71:1 | 4.5:1 | PASS | foreground |
| Light | `#6B5F82` muted | floor | text-use | 5.43:1 | 4.5:1 | PASS | subtle |
| Light | `#6B5F82` muted | plane | text-use | 5.86:1 | 4.5:1 | PASS | subtle |
| Light | `#6B5F82` muted | lift | text-use | 4.93:1 | 4.5:1 | PASS | subtle |
| Light | `#6B5F82` muted | selection | text-use | 4.85:1 | 4.5:1 | PASS | subtle |
| Light | `#6A44B8` violet | floor | text-use | 6.21:1 | 4.5:1 | PASS | action |
| Light | `#6A44B8` violet | floor | glyph-use | 6.21:1 | 3.0:1 | PASS | focus |
| Light | `#6A44B8` violet | plane | text-use | 6.71:1 | 4.5:1 | PASS | action |
| Light | `#6A44B8` violet | plane | glyph-use | 6.71:1 | 3.0:1 | PASS | focus |
| Light | `#6A44B8` violet | lift | text-use | 5.64:1 | 4.5:1 | PASS | action |
| Light | `#6A44B8` violet | lift | glyph-use | 5.64:1 | 3.0:1 | PASS | focus |
| Light | `#6A44B8` violet | selection | text-use | 5.55:1 | 4.5:1 | PASS | action |
| Light | `#6A44B8` violet | selection | glyph-use | 5.55:1 | 3.0:1 | PASS | focus |
| Light | `#F4B03E` saffron | floor | glyph-use | 1.75:1 | 3.0:1 | FAIL (waived) | current |
| Light | `#F4B03E` saffron | plane | glyph-use | 1.89:1 | 3.0:1 | FAIL (waived) | current |
| Light | `#F4B03E` saffron | lift | glyph-use | 1.59:1 | 3.0:1 | FAIL (waived) | current |
| Light | `#F4B03E` saffron | selection | glyph-use | 1.56:1 | 3.0:1 | FAIL (waived) | current |
| Light | `#BE3741` chili | floor | text-use | 5.1:1 | 4.5:1 | PASS | error hole |
| Light | `#BE3741` chili | plane | text-use | 5.51:1 | 4.5:1 | PASS | error hole |
| Light | `#BE3741` chili | lift | text-use | 4.63:1 | 4.5:1 | PASS | error hole |
| Light | `#BE3741` chili | selection | text-use | 4.56:1 | 4.5:1 | PASS | error hole |
| Light | `#2563B0` indigo | floor | text-use | 5.57:1 | 4.5:1 | PASS | info link |
| Light | `#2563B0` indigo | plane | text-use | 6.02:1 | 4.5:1 | PASS | info link |
| Light | `#2563B0` indigo | lift | text-use | 5.06:1 | 4.5:1 | PASS | info link |
| Light | `#2563B0` indigo | selection | text-use | 4.98:1 | 4.5:1 | PASS | info link |
| Light | `#9C5800` saffron-ink | floor | text-use | 5.11:1 | 4.5:1 | PASS | warning keyword |
| Light | `#9C5800` saffron-ink | plane | text-use | 5.51:1 | 4.5:1 | PASS | warning keyword |
| Light | `#9C5800` saffron-ink | lift | text-use | 4.64:1 | 4.5:1 | PASS | warning keyword |
| Light | `#9C5800` saffron-ink | selection | text-use | 4.56:1 | 4.5:1 | PASS | warning keyword |
| Light | `#28764D` cardamom-ink | floor | text-use | 5.14:1 | 4.5:1 | PASS | success |
| Light | `#28764D` cardamom-ink | plane | text-use | 5.54:1 | 4.5:1 | PASS | success |
| Light | `#28764D` cardamom-ink | lift | text-use | 4.66:1 | 4.5:1 | PASS | success |
| Light | `#28764D` cardamom-ink | selection | text-use | 4.59:1 | 4.5:1 | PASS | success |
| Light | `#FFFFFF` on-violet | fill:violet | text-use | 6.71:1 | 4.5:1 | PASS | on-action |
| Light | `#2A1B00` on-saffron | fill:saffron | text-use | 8.86:1 | 4.5:1 | PASS | on-current |
| Light | `#6A44B8` syn-type | floor | text-use | 6.21:1 | 4.5:1 | PASS | type constructor |
| Light | `#6A44B8` syn-type | plane | text-use | 6.71:1 | 4.5:1 | PASS | type constructor |
| Light | `#6A44B8` syn-type | lift | text-use | 5.64:1 | 4.5:1 | PASS | type constructor |
| Light | `#6A44B8` syn-type | selection | text-use | 5.55:1 | 4.5:1 | PASS | type constructor |
| Light | `#1F5FAE` syn-function | floor | text-use | 5.89:1 | 4.5:1 | PASS | function |
| Light | `#1F5FAE` syn-function | plane | text-use | 6.35:1 | 4.5:1 | PASS | function |
| Light | `#1F5FAE` syn-function | lift | text-use | 5.34:1 | 4.5:1 | PASS | function |
| Light | `#1F5FAE` syn-function | selection | text-use | 5.25:1 | 4.5:1 | PASS | function |
| Light | `#28764D` syn-string | floor | text-use | 5.14:1 | 4.5:1 | PASS | literal |
| Light | `#28764D` syn-string | plane | text-use | 5.54:1 | 4.5:1 | PASS | literal |
| Light | `#28764D` syn-string | lift | text-use | 4.66:1 | 4.5:1 | PASS | literal |
| Light | `#28764D` syn-string | selection | text-use | 4.59:1 | 4.5:1 | PASS | literal |
| Light | `#B3306B` syn-number | floor | text-use | 5.48:1 | 4.5:1 | PASS | number pragma |
| Light | `#B3306B` syn-number | plane | text-use | 5.91:1 | 4.5:1 | PASS | number pragma |
| Light | `#B3306B` syn-number | lift | text-use | 4.97:1 | 4.5:1 | PASS | number pragma |
| Light | `#B3306B` syn-number | selection | text-use | 4.89:1 | 4.5:1 | PASS | number pragma |
| Light | `#5A4C73` syn-operator | floor | text-use | 7.16:1 | 4.5:1 | PASS | operator |
| Light | `#5A4C73` syn-operator | plane | text-use | 7.73:1 | 4.5:1 | PASS | operator |
| Light | `#5A4C73` syn-operator | lift | text-use | 6.51:1 | 4.5:1 | PASS | operator |
| Light | `#5A4C73` syn-operator | selection | text-use | 6.4:1 | 4.5:1 | PASS | operator |
| Light | `#6E6483` syn-comment | floor | text-use | 5.1:1 | 4.5:1 | PASS | comment |
| Light | `#6E6483` syn-comment | plane | text-use | 5.51:1 | 4.5:1 | PASS | comment |
| Light | `#6E6483` syn-comment | lift | text-use | 4.63:1 | 4.5:1 | PASS | comment |
| Light | `#6E6483` syn-comment | selection | text-use | 4.56:1 | 4.5:1 | PASS | comment |
