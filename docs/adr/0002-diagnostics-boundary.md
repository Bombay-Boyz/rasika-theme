# 0002 — Diagnostics: Tadka stays independent and emits semantic roles, never escape codes

Status: proposed · Needs verification: Tadka requires GHC ≥ 9.6; this was analysed from source, not built.

## Context (read from github.com/Bombay-Boyz/tadka)

- Tadka's public `Doc Ann` output promises annotated structure, but its `Ann` has four roles (emphasis, code,
  filename, keyword) and the graphical renderer builds each line as `Text` with ANSI and OSC 8 escape bytes
  already embedded (`colorize`), then wraps it with `pretty`. The annotations carry almost none of the meaning.
- Colours are Tadka's own: severity (`color Red <> bold`) and a palette of six raw ANSI styles cycled over labels.
- ANSI output has no golden fixtures (none contain an ESC byte); it is guarded by property tests only.
- Tadka already has an independent Unicode width/grapheme implementation (UAX #29, UCD 15.1).

## Decision in one paragraph (read this first)

Tadka is a published, independent library, so changes to it must benefit all its users and break none. A role
annotated output does: it also serves HTML or other renderers and any theme. It is an addition, not a
rewrite. If you prefer not to touch Tadka yet, the fallback is to parse Tadka's ANSI output in Rasika and map
its colour slots to brand slots. That works for severity colours and breaks if Tadka's bytes change; use it only
as a labelled stopgap.

## Decision

1. **Tadka does not depend on `rasika-theme`, and Rasika does not parse Tadka's escape codes.** Both rejected:
   the first makes Tadka a Rasika internal; the second turns structure into stringly escape soup.
2. **Fix the cause in Tadka: layout produces a role-annotated document; colour is a final fold.**

   ```haskell
   data Role = RSeverity Severity | RLabel LabelKind Int   -- primary/secondary + index
             | RCode | RFilename | RKeyword | RGutter | RLineNumber
             | RHelp | RNote | RTip | RExpected | RActual | RDivergence | RBroke | RFixed
             | RLink Text                                  -- OSC 8 target is DATA, not bytes
   layout :: Config -> Diagnostic -> Doc Role              -- pure; no colour, no escapes
   renderAnsi :: Palette -> Doc Role -> Text               -- today's behaviour, as one fold
   renderPlain :: Doc Role -> Text
   ```
   Rasika folds `SimpleDocStream Role` into `[(Attr, Text)]` with one function `Role -> Attr`.
3. **Glue lives in the editor**, the only package that knows both sides: `Role -> Meaning -> Attr`.
4. **Every role has a non-colour cue** (glyph, label text or underline), enforced by a property test over all
   roles in Tadka, so colourblind and no-colour users are served by construction.
5. **One width authority.** Tadka's width/grapheme tables become a tiny shared package that Tadka, the
   frame model and the editor all use, so carets and cells cannot disagree (a classic misalignment bug).
6. ANSI rendering moves to a sub-library (`tadka:ansi`), as the interop libraries already are, so an editor
   that renders its own cells never links `ansi-terminal`.

Considered and rejected: consuming Tadka's JSON target and re-laying-out in Rasika (duplicates the layout and
caret logic that is Tadka's reason to exist).

## Migration (characterisation first, behaviour unchanged until the last step)

1. Add ANSI golden fixtures for every existing diagnostic fixture under `ColorAlways` (none exist).
2. Introduce `Role`, thread it through the graphical renderer while still emitting identical bytes.
3. Prove equivalence: ANSI goldens byte-identical; `stripAnsi (renderAnsi d) == renderPlain d` as a property.
4. **Additive only** (a minor release under the PVP): export `layout`, `Role` and the renderers as NEW functions and
   leave today's `render`, `Doc Ann` and every existing signature untouched. Nothing a current user depends on
   changes. Deprecating the old path, if ever, is a separate major-version decision.

## What would change this decision

If Tadka's maintainers (you) decide ANSI-baked output is part of its contract, then expose roles through a
second function instead and leave `Doc Ann` as is. The boundary rule (no dependency either way) still stands.
