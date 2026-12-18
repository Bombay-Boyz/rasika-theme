# Rasika: Vision Document

*The editor built for one language, and built to be the reference every other editor is measured against.*

**Status:** Draft v0.4, for review
**Platform:** Linux (terminal)
**Language support:** Haskell only

---

## 1. Vision

Haskell is one of the most beautiful languages ever designed, yet its tooling makes newcomers give up before they experience that beauty. This is my attempt to bridge that gap.

*Rasika* means a connoisseur, one who savors what is beautiful. A person who uses Rasika is a connoisseur who understands and appreciates the elegance of the language called Haskell.

Rasika is a Haskell development environment. It has a free, terminal-based, modal editor built exclusively for Haskell. It is a single binary. You download it, run it, and start writing Haskell. There is no configuration, no plugin hunt, and no toolchain decision to make. It detects the compiler, language server and other components required to get the development environment ready

General-purpose editors must serve every language, so Haskell is never their whole focus. Rasika serves one language, so it can go much deeper. Its goal is to become the editor that every other Haskell setup gets compared against, and to be remembered long after its first release. Rasika should be the de facto Haskell development environment for everyone on Linux, and for Windows users through WSL2.

## 2. The Problem

**Beginners meet choices before they meet code.** Cabal or Stack? Emacs or VS Code or Vim? Which HLS version matches which GHC? Every question has a loud community behind each answer, and a newcomer cannot evaluate any of them. Many quit.

**Experienced users pay a recurring tax.** Setups break when GHC or HLS versions drift. Configuration is fragile and time-consuming. Editors treat Haskell as one language among dozens, so Haskell-specific workflows stay shallow.

**GHC's most valuable information is hidden.** Type errors are the daily experience of Haskell development, and they are rendered as walls of text. The information needed to fix them exists, but no editor presents it well.

## 3. Principles

1. **Zero configuration.** Rasika works the moment it starts. If a feature needs setup, the feature is not finished.
2. **Opinionated by design.** Rasika makes the decisions so the user does not have to. One recommended path, clearly signposted.
3. **Haskell only.** No other languages, no compromises for them. Depth beats breadth.
4. **Joy over checklist.** Speed, clarity, and calm matter more than feature counts. The editor should feel effortless.
5. **Errors are teachers.** Every diagnostic should explain itself and point to a fix.
6. **Never leave the user stranded.** When something fails, show one clear next step, never a stack trace.
7. **Consistency is the product.** The experience is the same on every machine and in every release.
8. **Craft above all.** Every feature ships finished, polished, and fast, or it does not ship.
9. **Private by default.** No telemetry and no accounts. Rasika uses the network only for what it needs in order to work: installing and updating the toolchain, fetching packages and documentation, and checking for signed updates. Nothing else leaves the user's machine.

## 4. Who It Is For

- **Beginners:** they install one binary and write, run, and understand their first program in minutes, without reading a setup guide.
- **Working Haskell developers:** they get a faster, deeper daily environment than their current editor plus HLS stack.
- **Educators and teams:** they can say "install Rasika" and know every student or colleague has the identical environment.

## 5. Form and Interaction

Rasika is a **terminal editor with modal editing**. It ships with no GUI of its own (see Section 9). It targets **Linux first and focuses only on Linux**, so it can be excellent there.

- **Modal editing:** Vim-compatible fundamentals so existing muscle memory works, with Haskell-aware extensions layered on top.
- **Multi-window:** splits, panes, and tabs are built in, including dedicated panes for diagnostics, the REPL, documentation, tests, and profiling. Terms used in this document: a **window** is one of the side-by-side regions of the screen; a **pane** is a subdivision inside a window; a **tab** holds a whole arrangement of windows.
- **Discoverable:** pressing a leader key shows every available command with a short description, so nothing has to be memorized to be used.
- **Fast:** input latency and startup time are treated as features, measured, and defended in every release.
- **Portable:** a single static binary, no runtime dependencies to manage. The linking approach (for example, musl) is settled during the spike (Section 12).
- **Terminal-native:** works over SSH and inside tmux, and integrates with the system clipboard.

### The Default Experience

The first launch is the most important moment in the product. After the binary is installed and run, Rasika opens with no prompts, no dialogs, and no setup, into two windows side by side:

- **Left window, two panes.** A narrow pane shows the project's files and folders, as in a typical modern editor. Beside it, a wider pane shows the starter program, already open: a Haskell "hello world" that prints **Hello Rasika**. This greeting is part of the default starter project and is the same every time.
- **Right window, a terminal.** An integrated shell pane, part of Rasika itself.
- **One action to run.** A single button (clickable in the terminal, and also bound to one key) compiles the program and shows its output, Hello Rasika, in the terminal pane on the right.

The goal is that a complete beginner goes from download to seeing working Haskell run in under five minutes (Section 13). On first launch, Rasika shows visible progress while it installs the recommended toolchain; this asks nothing of the user. Every launch after the first opens directly into this layout.

## 6. Compatibility

Rasika begins by supporting **only the recommended GHC release** on Linux, the one that has the widest compatibility with the package ecosystem and full HLS support. The user is never asked to install or choose a GHC version; Rasika installs the recommended one and sets the project up around it. The toolchain lives in Rasika's own private directory, separate from any ghcup, GHC, or Cabal installation the user already has, so Rasika does not interfere with it, at the cost of some extra disk space. Support is enforced by automated testing, so the promise is verified, not aspirational. The recommended GHC changes rarely, only once a newer release is fully supported by HLS and the package ecosystem, and users get advance notice before it does.

The plan is to widen support later to **every major GHC release that HLS supports**, no more and no less. Rasika will never support a GHC release that HLS does not support, because the experience would not work. When HLS drops a GHC version, Rasika does too, and says so clearly.

Projects pinned to an older GHC are still opened. Rasika explains clearly that the project needs the recommended GHC, and offers a one-key migration. If migration is not possible, it says why, instead of simply refusing.

**Toolchain.** Cabal is the de facto toolchain for every project. Rasika uses Cabal for all building, running, and testing, and gives `cabal build`, `cabal check`, `cabal test`, and `cabal run` default keystrokes. For reproducible builds, new projects import the Stackage snapshot that matches the recommended GHC, so package versions are known to work together. If a Stackage snapshot does not yet exist for the recommended GHC, Rasika falls back to Cabal's own solver until one appears.

**Stack projects.** Rasika opens Stack projects and gives them full editing and language intelligence, but it configures HLS to load them through Cabal and builds them with Cabal, so diagnostics and builds always agree, using the project's `.cabal` file (generated from `package.yaml` by hpack where needed). Stack is a manual fallback: Rasika never runs it automatically and gives it no default keystrokes, but the user can run Stack themselves in the integrated terminal pane. Rasika never modifies or deletes `stack.yaml`, so Stack keeps working alongside it. If Rasika needs to add a `hie.yaml` to a Stack project for this, it tells the user once, in plain words, and never does it silently. If a Stack project cannot be solved by Cabal, Rasika shows one clear next step rather than a solver dump. Stack is not installed by default, so a beginner never downloads or meets it. When Rasika detects a `stack.yaml` and Stack is missing, it offers a one-key install through ghcup, or the user can continue with Cabal. Because Cabal resolves dependencies itself, package versions may differ from those of the Stack resolver, and Rasika says so the first time it builds such a project.

Rasika does not build GHC, HLS, or Hoogle. It orchestrates them so well that users forget they are separate tools.

## 7. Signature Feature: Tadka Diagnostics

Tadka is a diagnostic rendering library, created by the author of Rasika, that gives miette-style error presentation. It is Rasika's centerpiece.

Where other editors show GHC's raw text, Rasika shows:

- Labeled source spans pointing at exactly what went wrong.
- Aligned **expected vs. actual** type comparisons, with the point of divergence highlighted.
- Clear, plain-language explanations alongside GHC's own message.
- Links from every GHC error code to a written explanation and examples.
- Ranked, one-key fixes where fixes exist.
- **Error deltas:** a view of only what the last edit broke or fixed, so cascading errors stay manageable.
- A friendly tip, when an error appears in a binding without a type signature, that adding one can make the error's location clearer (see Section 8.3). This is a suggestion, never a warning.

Tadka is integrated into Rasika at a deep level, so the experience is tightly coordinated rather than a bolt-on.

## 8. The Complete Feature Catalog

Everything below is part of the product. Nothing is postponed in principle. The internal build order is described in Section 12.

### 8.1 Editing core

- Full modal editing: normal, insert, visual (character, line, block), command, and replace modes.
- Motions, operators, text objects, registers, marks, macros, dot-repeat, and jump lists.
- **Selection-first multi-cursor mode** for refactoring several places at once.
- **Undo tree** with branches, saved across sessions.
- Structure-aware text objects from the parse tree: around function, pattern, type signature, instance, data declaration, `where` block, `do` block, and guard.
- **Structural editing:** move, swap, wrap, and unwrap expressions and arguments without breaking layout.
- Layout-aware indentation that understands Haskell's whitespace rules, with correct behavior for `where`, `case`, `do`, `let`, and guards.
- Automatic crash recovery, autosave, and swap protection, so work is never lost.
- Handles very large files without slowing down.
- Clipboard integration, including over SSH.

### 8.2 Language intelligence (via HLS and GHC)

- Diagnostics, hover, completion, signature help, and go-to-definition, declaration, type definition, and implementation.
- Find references, document highlights, call hierarchy, and type hierarchy.
- Document and workspace symbols, outline view, folding, and selection ranges.
- Inlay hints for inferred types, record fields, and implicit arguments.
- Code lenses and code actions: add missing imports, remove unused imports, organize imports, add pragmas, insert type signatures, case split, expand record wildcards, and fill typed holes.
- Rename across modules.
- **Evaluate in place:** run `>>>` expressions in comments and see results inline.
- Semantic-token highlighting layered over instant tree-sitter highlighting.
- Formatting with a single blessed formatter, Ormolu, chosen for the user because it has no configuration and is widely used.
- HLint suggestions with one-key fixes.

### 8.3 Haskell-specific niceties

- **Typed holes** shown with GHC's fits, ranked and accepted with one key.
- **Pragma and extension support:** completion for every `LANGUAGE` extension, with a short explanation and example of each.
- **Warning explainer:** every GHC warning flag documented in place.
- **Template Haskell splice viewer:** see what a splice expands to.
- Literate Haskell support.
- Haddock rendering in hover and a documentation pane.
- **Cabal file intelligence:** highlighting, completion, validation, and jump-to-module for `.cabal` and `cabal.project` files. Stack projects are opened and built with Cabal (see Section 6).
- Instance and typeclass navigation: jump to instances, show all instances for a type.
- Automatic HLS configuration for the project, always through Cabal, so `hie.yaml` is never a beginner's problem.
- **Signature awareness, as a friendly habit.** GHC infers types wherever the user has not written them, and when the inferred type is not what the user intended, the resulting errors can be confusing and appear far from their cause. Rasika encourages, but never requires, writing type signatures by hand:
  - Signatures the user wrote and signatures GHC inferred are shown in different styles. Inferred signatures appear as dimmed inline text above the binding, so it is always clear which types were declared and which were guessed.
  - One key writes the signature. Rasika shows the inferred type first, as something to confirm or edit, so the user decides what the type should be.
  - When an error appears in a binding with no signature, Tadka adds a gentle tip: writing the signature states the intended type and usually makes the error's location clearer.
  - These are tips in the spirit of good habits, not warnings or errors. Nothing is enforced, and Rasika does not nag, particularly about small local helpers, where inferred types are normal.

### 8.4 Documentation and discovery

- **Hoogle** search by name or by type, integrated and offline-capable.
- Offline documentation browser for installed packages, in a pane.
- Hackage package search, with one-key "add dependency" that edits the `.cabal` file correctly.
- Type-directed "what can I do with this?" search on the expression under the cursor.

### 8.5 Build, run, and test

- **Default Cabal keystrokes:** one key each for `cabal build`, `cabal check`, `cabal test`, and `cabal run`, with output in a pane. Stack has no keystrokes and is run manually in the terminal pane (see Section 6).
- **Continuous build feedback:** a background build that updates diagnostics as files change, with build status always visible.
- **GHCi pane** with send-line, send-selection, reload, and type-of commands.
- Multi-component and multi-package projects handled seamlessly, with quick switching between modules, tests, and components.
- **Test runner** for tasty, hspec, HUnit, and doctest, with results in a pane and failures shown inline.
- **Live property checking** for QuickCheck and Hedgehog, with shrunk counterexamples shown inline.
- **Coverage** shown in the gutter from HPC.
- Benchmark runner with results view for criterion and tasty-bench.

### 8.6 Debugging and performance

- **Integrated debugger:** breakpoints, stepping, and variable inspection.
- **Profiling viewer:** cost-centre and time profiles rendered in the terminal, with flame-graph-style views.
- Heap and event-log viewers for diagnosing space leaks and concurrency problems.
- **Compiler-internals panel:** Core, STG, and specialization beside the source, with warnings for missed optimizations and likely space leaks.

### 8.7 Deep analysis (the signature features)

- **Unification-chain explanation:** "why did GHC infer this?" on any type error, stepped through visually.
- **Type-flow view:** the type at every stage of a `.`, `$`, or `>>=` pipeline, shown inline.
- **Smart hole filling:** candidates ranked by fit, locality, and usage.
- **Semantic refactoring:** change a type and propagate the change across call sites, extract functions with inferred signatures, and move definitions between modules.
- **Dependency safety:** PVP-aware checks and breakage warnings before a package bump, plus notices for outdated and vulnerable dependencies.

### 8.8 Project and workflow

- Fuzzy finder for files, symbols, and commands.
- Fast project-wide text search, built in.
- File tree, buffer list, quickfix list, and session restore.
- **Git integration:** status, diff, staging by hunk, blame, history, and merge-conflict resolution.
- Integrated terminal pane for anything else.
- Nix-aware environments detected and respected automatically.
- Spell checking for comments and documentation.

### 8.9 Learning and beginner experience

- **First-run tour and interactive tutor:** a built-in guided lesson for both the editor and Haskell.
- **"New project" command** that produces a working starting point.
- **"Explain this":** plain-language explanations of an expression, type, or error, including type-level concepts.
- Beginner-friendly error mode, gentler and more explanatory than the default, one switch away.
- A built-in glossary of Haskell terms and common GHC messages.

### 8.10 Reliability and care

- **`rasika doctor`:** a self-diagnosis command that identifies and fixes environment problems, including reporting whether Stack is installed in a Stack project and fixing it if it is not. It can also produce a report that the user may copy and share when asking for help; nothing is sent automatically.
- Silent, automatic toolchain management through ghcup, with clear fallbacks when offline.
- **Offline install bundle** for classrooms and machines without network access, containing the recommended toolchain and package snapshot.
- Automatic recovery when HLS or GHCi crashes, without losing editor state.
- **Workspace trust:** projects Rasika created itself, including the starter project, open without any question. The first time a folder Rasika did not create is opened, Rasika asks one plain-language trust question before starting HLS or running builds, because Template Haskell splices and custom `Setup.hs` scripts can run arbitrary code. Until the user answers, files open for editing but nothing from the project is run. The answer is remembered per folder. This is a safety question, not a configuration question.
- Signed, verifiable updates for the single binary.
- Light and dark themes chosen automatically, plus colorblind-safe and high-contrast themes.
- Sensible, fixed defaults: no config language, no plugin system.

## 9. Scope: What Rasika Will Not Do

Saying no is how the experience stays coherent.

- No support for other languages. Rasika edits any text file as plain text (for example [`README.md`](../README.md), `.gitignore`, YAML files, and commit messages), but provides language intelligence only for Haskell and its related project files, such as `.cabal` and `cabal.project`.
- No GUI in Rasika itself. Rasika will expose an open API so that anyone who wants a GUI can build one on top of it. Such a GUI is a front end over Rasika, and it remains Rasika: the name does not change.
- No plugin system and no scripting or configuration language. Every option is a question the user must answer.
- No competing implementations of GHC, HLS, or Hoogle.
- No telemetry.
- No platforms other than Linux, until Linux is complete. Windows users can run Rasika under WSL2, which is Linux.

## 10. Keeping the Experience Intact

Rasika will be **free for everyone, forever**. The author is comfortable with people copying it. What matters is that the experience stays the same, and that nobody ships a degraded version under the Rasika name.

The available approaches, from most to least controlling:

1. **Open source with a protected name.** A permissive or copyleft license, with "Rasika" as a trademark. Anyone may fork, but only the official project may use the name, so "Rasika" always means the intended experience.
2. **Open editor, proprietary engine.** The editor is open, while Tadka's engine and the accumulated knowledge base of GHC errors and fixes remain controlled by the project.
3. **Source-available.** The most control, at the cost of community trust, which Haskell developers weigh heavily.

An important note: standard open-source licenses do not allow restricting modification, so "copy it but don't change it" cannot be enforced by license alone. The name and trademark are the practical lever. **Recommendation: option 1 or 2**, with legal review before launch. The review includes a trademark clearance search for the names Rasika and Tadka; the name Rasika stays fixed.

**Longevity.** The project is designed to outlast any single moment in time:

- Written design principles (this document) and a strict release process.
- Minimal dependencies, reproducible builds, and a small, well-documented core, so it remains buildable and understandable for decades.
- The name "Rasika" is fixed and will not change.
- A named custodian, until the handover described below, whose role is to preserve the source, the binary, and the name, not to alter the design. This is a legal and archival arrangement, not a development team.
- **Eventual handover to the Haskell Foundation.** If no successor custodian has been found once Rasika has proven itself as the gold standard for Haskell development, the author intends to offer the entire project to the Haskell Foundation. The offer is made once, on fixed terms, and the Foundation is free to accept or decline it. The terms are: the name "Rasika", the credit to the author, and the principles in Section 3 stay intact. The principles are not negotiable. Everything else is the Foundation's to run: it may decide how to support new GHC releases, how to organize the work, and how to promote Rasika, including featuring it on its website and offering it to beginners. To keep the terms workable, they will be written into a short agreement, drafted with a lawyer before any handover, in which the trademark transfers with the project and the author is credited permanently.

## 11. Compatibility with the Ecosystem

Rasika builds on GHC, HLS, Hoogle, ghcup, and Cabal, and treats them with respect. Where Rasika needs new capabilities from them, the preference is to contribute upstream fixes or use their public interfaces, so the whole ecosystem benefits and Rasika stays maintainable.

## 12. Build Order

The full feature set ships together at launch. Internally, the build proceeds in this order so that something usable exists at every step and risk is retired early.

| Stage | Focus |
|---|---|
| 0 | Spike: a time-boxed prototype of the riskiest parts (GHC-API layer, HLS client basics, one real GHC error rendered by Tadka, static linking, terminal rendering, HLS loading Stack projects through Cabal, solving them with Stackage constraints, and keeping Rasika's toolchain isolated from an existing ghcup or Cabal setup) |
| 1 | Thin vertical slice: open a file, edit it, show one real GHC error rendered by Tadka |
| 2 | Modal editing core, buffers, splits, undo tree, file I/O |
| 3 | HLS client with the full set of language-intelligence features |
| 4 | Tree-sitter highlighting, text objects, structural editing |
| 5 | GHCi, Hoogle, toolchain management, project detection, first-run experience |
| 6 | Build, test, coverage, and benchmark integration |
| 7 | Git, search, navigation, and workflow features |
| 8 | Debugger, profiling, and compiler-internals panels |
| 9 | Deep analysis: unification chains, type-flow, smart holes, semantic refactoring, dependency safety |
| 10 | Tutor, learning features, `rasika doctor`, themes, updates |
| 11 | Hardening, documentation, benchmarks, and a demonstration of the full workflow |

Stage 9 is the highest-risk stage. Stage 0 is a spike, not a commitment. Its purpose is to learn what is feasible, in particular for the GHC-API layer behind Stage 9, before the design of later stages is fixed. Only when the spike is done does the project commit to the full scope, and any part the spike shows to be unworkable is redesigned first.

## 13. Measuring Success

- **Time to first program:** a beginner goes from download to running code in under five minutes.
- **Zero-config rate:** the share of first launches that need no manual intervention. Because Rasika collects no telemetry, this is measured in automated tests on clean machines across the supported Linux distributions.
- **Latency:** keystroke-to-screen time and cold-start time stay within published budgets.
- **Compatibility:** the recommended GHC passes the full automated test suite on every release, and each newly supported GHC version passes it before being added.
- **Adoption:** Rasika appears by default in "how to start with Haskell" guidance.
- **The comparison test:** other editors are described as "almost as good as Rasika for Haskell."

## 14. Key Risks

- **Scale:** the full feature set is large. Mitigation: vertical slices, strong types, AI-assisted development with rigorous review, and no fixed deadline.
- **GHC-internals dependence:** deep analysis features depend on GHC internals that change between releases. Mitigation: isolate this behind a clean interface and test against every supported version. Starting with only the recommended GHC keeps this manageable at first.
- **LSP complexity:** the HLS client is harder than it looks (async behavior, cancellation, incremental sync). Build it early.
- **Static linking:** a single static binary is harder with a GHC-API layer and C dependencies such as tree-sitter. Mitigation: settle the linking approach during the Stage 0 spike.
- **Terminal quirks:** Unicode width, colors, and resizing consume real time.
- **Scope creep in the other direction:** more features can dilute polish. Every feature must meet the craft standard, or wait.
- **Toolchain drift:** new GHC and HLS releases arrive constantly, so the compatibility matrix must be automated from the start.

## 15. Closing

Rasika is an act of care for a language that deserves better tooling. It removes the barrier that turns curious people away, and it gives experienced developers the deepest Haskell environment available. One language, done completely.

## 16. Estimated Size

These are approximate figures for the complete product as described in this document.

| Category | Approximate lines of Haskell |
|---|---|
| Source code | 130,000 to 180,000 |
| Tests | 80,000 to 120,000 |
| **Total** | **210,000 to 300,000** |

The deep-analysis features (Section 8.7) and the GHC-internals layer account for the largest share of the uncertainty in these estimates.

---

*This document is a draft for discussion. Licensing and trademark decisions should be reviewed by a qualified lawyer.*
