# alethic-stellogen

**A fork of [Stellogen](https://github.com/engboris/stellogen) (from commit `bf99284`) adding Wo-faithful normalisation and alethic weight semantics.**

![Status: Experimental](https://img.shields.io/badge/status-experimental-orange)
![License: GPL-3.0](https://img.shields.io/badge/license-GPL--3.0-blue)
![OCaml](https://img.shields.io/badge/built_with-OCaml-ec6813)

`alethic-stellogen` extends Stellogen with tree-diagram normalisation faithful to Jean-Yves Girard's *ヲ, clef de voûte logique* and computes alethic weights, gains, and visibility (truth relative to a finite *usine*). Upstream `exec`, `==`, and `~=` keep their original semantics; all alethic-stellogen features are opt-in.

**Status**: Experimental research fork — Wo-faithful normaliser, alethic weights, language forms, and test oracles T1–T11 implemented.

---

## What alethic-stellogen Adds (Opt-In)

- **Wo-faithful normalisation ([wo.ml](src/eval/wo.ml)):** tree diagrams rooted at the gardien's petiole `(%wo X)`, free copying of stars, dead diagrams discarded, closed-component detection (`closed_component`), bounded search (`--bound`, `--max-nodes` → `sn_not_established`), slice-ban checking grouped per switching, and per-diagram provenance.
- **Alethic & normative classification ([weight.ml](src/core/weight.ml)):** `%wo`, `%fu`, and `%norm` primitives; star/constellation weight (Wo Def. 18), gain (Def. 19), and truth/visibility relative to a finite *usine* (Def. 20).
- **New `.sg` forms:**
  - `(visible D Dogs [Cerberi])` — asserts orthogonality (`D ⊥ G` for dogs, `!D ⊥ G` for cerberi) in every switching and gain ≥ 0 everywhere
  - `(invisible D Dogs [Cerberi])` — asserts orthogonality and at least one negative gain
  - `(check-weight D Dogs [Cerberi])` — prints the gain per gardien and switching
  - `(exec-weight e ...)` — runs upstream `exec` with provenance ([exec_weight.ml](src/eval/exec_weight.ml)) and prints each result star with the weight of the star uses that produced it
- **CLI extensions:** `sgen check` and `sgen eval` accept `--bound N` (default `70`), `--max-nodes N` (default `200000`), and `--report file.csv` (one row per gardien and switching: `gardien,switching,verdict,weight,vertices`).
- **Lazy definition lookup:** `find_with_solution` in [evaluator.ml](src/eval/evaluator.ml) only renames a definition's value when a lookup matches with a non-empty substitution.

### Alethic Quick Example

```stellogen
; Design rays are positive (+); gardien rays are negative (-)
; plus one neutral (%wo X) petiole ray per gardien.
(spec d-fu      { [(+%fu X)] })
(spec dog-fu    { [(-%fu X) (%wo X)] })
(spec triv-cerb { [(%wo X)] })

§(visible #d-fu #dog-fu #triv-cerb)
§(check-weight #d-fu #dog-fu #triv-cerb)

; Equivalence ⟦を'(x), ふ(x)⟧ between フ and ヲ weighs -1 (invisible):
(spec d-eq    { [(+%wo (%norm X)) (+%fu X)] })
(spec dogs-eq
  { [(-%wo (%norm X)) (%wo X)] [(-%fu X)] }
  { [(-%fu X) (%wo X)] [(-%wo (%norm X))] })

§(invisible #d-eq #dogs-eq)

; Provenance-tracked weight on ordinary exec:
(exec-weight [(+%fu a)] [(-%fu X) (%wo X)])
```

Run it with:

```bash
dune build bin/sgen.exe
dune exec sgen -- check --report report.csv test/alethic/basics.sg
dune exec sgen -- run test/alethic/basics.sg
```

### Testing

```bash
dune runtest                 # All unit tests (T1–T10), cram tests, and upstream regression (T11)
dune exec test/test_wo.exe   # Wo-faithful normaliser (T10)
dune exec test/test_weight.exe  # Weights, QCheck properties & Girard oracles (T1–T9)
dune build @test/alethic     # End-to-end .sg cram tests
```

### Specification & References

- **[alethic-stellogen-specification.md](alethic-stellogen-specification.md)** — Full specification: design decisions (D1–D6), conventions, normalisation rules, weight/gain/truth definitions, language additions, open-question defaults (Q1–Q6), and test oracles (T1–T11).
- Jean-Yves Girard, *[ヲ, clef de voûte logique](https://girard.perso.math.cnrs.fr/wo.pdf)* — diagrams, normal forms, normative vs. alethic loci, Defs. 18–20, フ vs. ヲ, 0 and ⊤.
- Jean-Yves Girard, *[L'incomplétude ou le foutu second ordre](https://girard.perso.math.cnrs.fr/second.pdf)* — ∀/∃ usine, déréalisme, three ∀ values.

---

## About Upstream Stellogen

Stellogen is a research language exploring what programming looks like without
primitive types or fixed logical rules, just elementary interactive building
blocks based on **term unification**.

---

## Why Stellogen?

Traditional typed languages use types to constrain programs and ensure
correctness. Types act as **questions**, programs as **answers**. This is
powerful but also constraining, it defines which questions you can even ask.

**Stellogen explores a different path**:
- Computation and typing use the same mechanism (term unification)
- No primitive types or fixed logic imposed from above
- The compiler only checks that blocks connect: **semantic power belongs to you**

This shifts responsibility from the language designer to the user. With that
power comes the need for discipline, but also the freedom to explore
computational models that don't fit traditional type systems.

### Influences

Stellogen draws inspiration from:
- **Prolog/Datalog** - Unification and logic programming
- **Smalltalk** - Minimalism and message-passing
- **Rocq (Coq)** - Proof-as-program paradigm
- **Scheme/Racket** - Metaprogramming philosophy
- **Shen** - Optional type systems and user responsibility
- **Girard's Transcendental Syntax** - Theoretical foundation

## What Makes Stellogen Different?

- **No primitive types** - Types are user-defined as sets of interactive tests
- **Unification everywhere** - The same mechanism handles both computation and type checking
- **Logic-agnostic** - Build your own logic rather than conforming to one imposed by the language
- **Multi-paradigm** - Express logic programming, functional, imperative, or OO styles using the same underlying mechanism

Stellogen's constellation-based model supports multiple programming paradigms:

| Paradigm        | Stellogen Equivalent                                     |
| --------------- | -------------------------------------------------------- |
| Logic           | Constellations (elementary blocks)                       |
| Functional      | Layered constellations enforcing order of interaction    |
| Imperative      | Iterative recipes for building constellations            |
| Object-oriented | Structured constellations                                |

---

## Quick Example

```stellogen
; Define variable x as positive first-order term +f(a)
(def x (+f a))

; Define variable y as block of terms containing +f(X) and X
(def y [(-f X) X])

; Display [(-f X) X] on screen
(show #y)

; Make x and y interact along (+f a) and (-f X)
; The conflict is resolved and propagated to the other term X
; It results in [a]
(def result (exec #x #y))

; Display result [a] on screen
(show #result)
```

---

## Getting Started

### 1. Install

**Option A: Download Binary** (fastest)
- Get the latest release from [Releases](https://github.com/engboris/stellogen/releases)
then put the executable in your PATH as `sgen`.

**Option B: Install via opam** (up-to-date and more convenient)
```bash
opam pin stellogen https://github.com/engboris/stellogen.git
# The command sgen is directly accessible from your PATH
```

**Option C: Build from Source**
```bash
# Install dependencies
opam install . --deps-only --with-test

# Build
dune build

# Executable will be in _build/default/bin/
# You can put it in your PATH for more convenience
```

**Option D: Build with Nix**
```bash
nix build

```
If you wish, you can explicitly specify the derivation, like `nix build .#default`:
- `default`/`stellogen`: The default binary
- `stellogen-minimal`: Minimal version without documentation and JavaScript
- `stellogen-web`: JavaScript version
- `playground`: Playground files you can host with e.g. `python3 -m http.server` or directly with `nix run .#playground`
- `docs`: Documentation
### 2. Run Your First Program

Assuming the executable is named `sgen` and that it is in your PATH:

```bash
sgen eval examples/hello.sg
```

### 3. Learn the Basics

- **Quick tutorial**: https://github.com/engboris/stellogen/wiki/Basics-of-Stellogen
- **Examples**: Explore [`examples/`](examples/) directory

---

## Commands

Stellogen provides five main commands:

### `eval` - Evaluate a Program

Evaluate both phases of a program, the check phase first and the run
phase only if it passed. This is the normal way to invoke a Stellogen
file:

```bash
sgen eval <filename>
```

**Example**:
```bash
sgen eval examples/hello.sg
```

A failing assertion means the run phase is never attempted.

### `run` - Run Phase Only

Execute the run phase, skipping every check:

```bash
sgen run <filename>
```

Since nothing at runtime verifies that checking ever happened, a program
shipped this way needs `sgen check` to have passed first.

### `check` - Check Phase Only

Evaluate the check phase alone: specifications, `§` items, `visible` / `invisible` / `check-weight` forms, and type assertions written with `::`. This is what a CI gate runs.

```bash
sgen check [--bound N] [--max-nodes N] [--report file.csv] <filename>
```

### `preprocess` - View Preprocessed Code

Show how macros expand and code is preprocessed:

```bash
sgen preprocess <filename>
```

Useful for debugging macro expansions and understanding how syntactic sugar is desugared.

### `trace` - Interactive Execution Trace

Step through program execution and visualize how stars interact:

```bash
sgen trace <filename>
```

Shows each fusion step with visual arrows pointing to the exact rays being connected. Press Enter to advance through each step.

For re-running on file changes during development, use a general-purpose
watcher such as `entr` or `watchexec`, e.g. `ls myprogram.sg | entr sgen eval
myprogram.sg`.

---

**Ready to explore?** Dive into the [Quick Tutorial](https://github.com/engboris/stellogen/wiki/Basics-of-Stellogen)!
