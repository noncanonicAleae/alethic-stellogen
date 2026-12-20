# alethic-stellogen specification

Dec 20, 2026 · @Aléa

## Purpose, scope and decisions

alethic-stellogen is a fork of Stellogen ([engboris/stellogen](https://github.com/engboris/stellogen), commit bf99284) that normalises constellations the way Girard’s *Wo* does and decides whether a design is true (visible) by computing alethic weights. Upstream `exec`, `==` and `~=` keep their meaning; everything new is opt-in.

In scope:

- Wo-faithful normalisation: diagrams as trees rooted at the petiole, dead diagrams discarded, closed components detected, a normalisation bound, results grouped per switching.
- Provenance: each diagram records which stars it used and how the diagram instantiated them.
- Alethic and normative rays; weight (Def. 18), gain (Def. 19), truth relative to a usine (Def. 20).
- New forms to assert orthogonality and visibility from `.sg` files.

Out of scope for now: the µLL → Stellogen translator and the generation of usines, the μ usine of Nat included (a separate project whose usines this fork checks), the web playground, and any proof that a usine is representative.

| # | Decision | Consequence |
| --- | --- | --- |
| D1 | Design rays positive, gardien rays negative; the petiole’s `(%wo X)` is the only uncoloured ray. | The convention of Stellogen’s own typing examples: the tested side positive, the tests negative. |
| D2 | Superpositions are slices; orthogonality and gain are judged per switching. | Wo’s condition (20) is exactly Stellogen’s slice ban. |
| D3 | Truth is checked against a finite usine. | Verdicts read « visible relative to usine U ». Girard’s §3.2.5 stays open. |
| D4 | Upstream behaviour is unchanged. | Every upstream test passes unmodified. |
| D5 | The three ∀ values are ヲ, ヲ⊗ヲ and ヲ⅋ヲ (Wo §4.5, second-order paper). | The フ values of TS IV §3.5 are not used. |
| D6 | Test machinery is normative: & and ⊕ keys, slices, gabarits, durites, τ zones, index loci. | Only the loci of フ atoms are alethic (Wo §3.2.1). |

## Sources, terminology and reading traps

Four texts by Girard contain everything the fork needs; nothing else defines the weights.

| Source | Sections | Use |
| --- | --- | --- |
| [Wo, clef de voûte logique](https://girard.perso.math.cnrs.fr/wo.pdf) (Nov. 2026) | §2.1.2 diagrams and normal forms; §3.1.5 normative vs alethic; §3.2 Defs. 18–20, フ vs ヲ, cut table; §4.1.3 0 and ⊤ | The definitions |
| [Transcendental Syntax IV: logic without systems](https://girard.perso.math.cnrs.fr/trsy4.pdf) (May 2024) | §3 Truth: 3.3 multiplicative case and Euler–Poincaré, 3.4 objective and subjective atoms, 3.5 the three values | Intuition, oracles |
| [Tenons et mortaises](https://girard.perso.math.cnrs.fr/tenons2026.pdf) (Bologna slides, Nov. 2026) | slide 5: weights in counts of フ and ヲ; the proof of 2 ≠ 1 | Oracle |
| [L’incomplétude ou le foutu second ordre](https://girard.perso.math.cnrs.fr/second.pdf) (Oct. 2025) | §3: ∀/∃ usine, déréalisme; footnote 8 | Oracle (∀X X) |

Background only, both earlier than the weights: Boris Eng’s [gentle introduction](https://arxiv.org/abs/2012.04752) and [thesis](https://researchr.org/publication/hal-19611) (2023) on stellar resolution and the usine.

| This spec | Wo (2026) | TS IV (2024) | Meaning |
| --- | --- | --- | --- |
| alethic | aléthique | objective | Counts in the weight |
| normative | normatif | subjective | Carries no truth |
| visible design | vrai, visible | visible | Gain ≥ 0 against every counter-design |
| invisible design | invisible | invisible | Some counter-design gives a negative gain |
| `%norm` | the constant ν | — | A locus containing it is normative |
| `%wo` | を(x), normative | — | Neutral: the uncoloured ray left by a successful test. Polarised, with `%norm` in its address: the locus of ヲ (Girard’s を′) |
| `%fu` | ふ(x), alethic | — | The locus of the constant フ (Wo §4.1.1) |

Reading traps:

- In TS II, « weights » are coefficients of a non-deterministic sum, and the boolean weights of the old additive proof nets are something else again. Neither is this notion.
- In Wo, « invisible » qualifies stars in §2.1.3 (a normalisation device) and designs in §3 (a verdict).
- Girard’s constant ν marks normative loci and is unrelated to the fixpoint νQ; this spec writes it `%norm`.
- Wo Def. 19 colours the design’s vertices red; our tools put the design on the positive side. Only the side matters.
- TS IV §3.5 gives the three ∀ values as フ, フ⊗フ, フ⅋フ; Wo §4.5 and the second-order paper use ヲ, ヲ⊗ヲ, ヲ⅋ヲ. This spec uses ヲ (D5).
- Text extracted from these PDFs is mangled: ⟦ ⟧ become J K, ⅋ a backtick, « » become A B, underlines vanish, some glyphs double. Read rendered pages.

## Objects and conventions

Terms, rays, stars and constellations are Stellogen’s; the fork adds a side for every star (design or gardien) and a class for every ray (alethic or normative).

- **Addresses.** Wo’s x·t₁·…·tₙ (dots to the left) is the list `[tₙ … t₁ | X]`. The map u·v ↦ `(%cons v u)` is a bijection commuting with substitution, so unification is Wo’s.
- **Sides.** Design rays are positive, gardien rays negative; a cut joins `+L` to `-L`. A star’s side is the polarity of its coloured rays. In Wo mode a star mixing both polarities is an error.
- **The uncoloured ray.** `(%wo X)` is neutral: the new judgments read normal forms directly, so no observer star is needed. Each gardien holds exactly one neutral `%wo`; its star is the petiole, the root of every diagram.
- **Exponentials** are terms: !D appends a fresh variable to every address of D, dereliction is the constant `a`. They never change a ray’s class.
- **Superpositions.** Lamelle k of a superposition named n carries the ban `(slice (n T) k)`, T being the tranche.

Classification (Wo §3.2.1), computed on rays as the diagram instantiates them:

| Object | Normative when | Alethic when |
| --- | --- | --- |
| Ray | Its head is `%wo`, or its term contains the constant `%norm` anywhere | Otherwise |
| Star | At least one ray is normative | All rays are alethic |

Containment makes every sub-locus of a normative locus normative, as Girard requires. A variable bound to a term containing `%norm` makes its ray normative.

The two constants (Wo §4.1.1):

- フ lives at an alethic locus, `(%fu X)` (Girard’s ふ(x)). Its surmoi is the dog `[(-%fu X) (%wo X)]` and the trivial cerberus `[(%wo X)]`.
- ヲ must be delocalised to a normative locus: a polarised `%wo` ray with `%norm` in its address (Girard: を′(x), with をₖ(x) := を(x)·k). Same surmoi shape.
- The star ⟦を′(x), ふ(x)⟧ makes フ and ヲ equivalent normatively, but it weighs −1, so the equivalence is invisible.

A usine written for the fork puts `%norm` in every ヲ locus and in every locus of test machinery (D6), and none in the loci of フ atoms.

## Wo-faithful normalisation

The core is one function, `wo-normalise D G`: it returns every correct saturated diagram rooted at G’s petiole, each with its vertices, substitution and switching. Orthogonality and gain are both read off that list.

1. **Copy freely.** Every use of a star is a fresh renamed copy, a vertex. All stars of D and G are reusable, like Stellogen catalysts.
2. **Grow trees from the petiole.** Take the first open coloured ray (vertices by creation order, rays by position). Join it to every opposite-side ray with the same locus name that unifies; each success is a new diagram with one more vertex and one edge. Never join two rays already in the diagram: diagrams are trees.
3. **Drop dead diagrams.** A coloured ray with no partner kills its diagram.
4. **Read residues.** A diagram with no open coloured ray is saturated. Its residue is the star of its uncoloured rays under the final substitution.
5. **Bound the search.** Past `--bound` vertices in one diagram (default 70) or `--max-nodes` steps (default 200 000), stop with `sn_not_established`. Never loop.
6. **Look for closed components.** From each design star, grow diagrams that avoid the petiole. A saturated one has an empty residue: failure `closed_component`.
7. **Group by switching.** Slice bans are checked after each extension, as in Stellogen. Each diagram records the lamelle it fixed at each tranche it touched.

**Orthogonality** D ⊥ G holds when steps 5 and 6 pass and, for every switching σ of the tranches the diagrams touch, exactly one saturated diagram is compatible with σ and its residue is the single star `[(%wo X)]` with X a variable. A cerberus is tested against !D instead of D. An explicit mode also takes σ from the user.

| Behaviour | Upstream `exec` | `wo-normalise` |
| --- | --- | --- |
| Shape of a diagram | Graph: internal cuts close loops | Tree |
| Unmatched coloured ray | Stuck star kept in the result | Diagram dropped |
| Diagram not through the petiole | Never grown; empty stars dropped | Checked from every design star |
| Non-termination | Runs forever | `sn_not_established` at the bound |
| Superposed test | Residues keep their bans | Results grouped per switching |
| Provenance | Lost at each fusion | Kept per diagram |

## Weight, gain and truth

A design is visible relative to a usine when, in every switching of every gardien, the design stars used by the successful diagram weigh 0 or more. The definitions below are Wo §3.2, transcribed.

**Weight (Def. 18).** For a star σ = ⟦t₁, …, tₘ, u₁, …, uₙ⟧ whose tᵢ are normative and uⱼ alethic:

```latex
\varpi(\sigma) = \begin{cases} 2 - n & \text{if } m = 0 \text{ (alethic star)} \\ -n & \text{if } m \neq 0 \text{ (normative star)} \end{cases} \qquad \varpi(C) = \sum_{\sigma \in C} \varpi(\sigma) = 2N - p
```

N is the number of alethic stars of C and p its number of alethic rays. A purely normative star weighs 0; a binary alethic star (an identity axiom) weighs 0.

**Gain (Def. 19).** Let Δ be the diagram of the cut between D (or !D) and a test E whose result is ⟦を(x)⟧. D\_E is the constellation of Δ's design-side vertices, i.e. stars of D as Δ instantiates them, one per vertex. The gain is γ\_E(D) := ϖ(D\_E). Classes are computed after instantiation.

**Truth (Def. 20).** D ∈ C is true, or visible, when γ\_E(D) ≥ 0 for every counter-design E ∈ ⊢ \[∼C\], ヲ. C is true when it contains a true design. C and its envers can both be true: フ and ヲ are.

**What the fork checks.** `(visible D Dogs Cerberi)` holds when, for every gardien G and every switching σ, D ⊥ G (!D ⊥ G for a cerberus) and the one diagram compatible with σ has gain ≥ 0. This is truth relative to the usine only (D3).

**Euler–Poincaré (Wo §3.2.3, TS IV §3.3).** In a correct proof structure with N literal occurrences, n axiom classes and m switching classes, n + m − N = 1, i.e. (2n − N) + (2m − N) = 2. So when D\_E is purely alethic and E\_D⁻ is the pruned gardien side of Δ (also alethic):

```latex
\varpi(D_E) + \varpi(E_D^-) = 2
```

**Weight under cut (Wo §3.2.6).** Cutting ⟦t₁, …, tₘ, t⟧ against ⟦u, u₁, …, uₙ⟧ gives ⟦t₁, …, tₘ, u₁, …, uₙ⟧; k and l count the alethic rays of a normative star. Girard prints the right-hand column below. Recomputing it from Def. 18 gives the last column: the two N results disagree by one, the claim « weight never decreases » holds in both. Test the recomputed values.

| Case | Before | After, as printed | After, from Def. 18 |
| --- | --- | --- | --- |
| A + A ⇝ A | 2 − (m + n) | 2 − (m + n) | 2 − (m + n) |
| A + N ⇝ N | 1 − (m + l) | 2 − (m + l) | 1 − (m + l) |
| N + A ⇝ N | 1 − (k + n) | 2 − (k + n) | 1 − (k + n) |
| N + N ⇝ N | −(k + l) | −(k + l) | −(k + l), or 2 − (k + l) if the cut rays are alethic |
| N + N ⇝ A | −(k + l) | 2 − (k + l) | 2 − (k + l) |

Example of the A + N row: ⟦a, t⟧ (weight 0) cut against ⟦u, %norm-ray⟧ (weight −1) gives ⟦a, %norm-ray⟧, weight −1, not 0.

## Language additions

The fork adds two assertions and two weight reports. Weights are printed, never returned as terms, so the language gains no numbers. The assertions are new base observations (KERNEL.md, Part IV): they need the provenance that `exec` throws away.

| Form | Kind | Meaning |
| --- | --- | --- |
| `(visible D Dogs Cerberi)` | Assertion | D is orthogonal to every dog, and !D to every cerberus, in every switching, and every typechecking weight is ≥ 0 |
| `(invisible D Dogs Cerberi)` | Assertion | The same orthogonality, and some gardien gives a negative typechecking weight in some switching |
| `(check-weight D Dogs Cerberi)` | Report | Prints the weight of the typechecking (Girard’s gain): for each gardien and switching, the weight of the design stars its diagram used |
| `(exec-weight e …)` | Report | Takes the arguments of `exec` and runs it as upstream does, then prints each result star with the weight of the star uses that produced it |

Conventions behind these forms:

- D is a design; Dogs and Cerberi are galaxies of gardiens, and Cerberi may be left out. Cerberi face !D: every coloured ray `(L t)` of D becomes `(L [Zd | t])`, Zd fresh per star.
- A use, in `exec-weight`, is a reactive star or one copy of a catalyst, instantiated as the execution left it. Every use counts, whichever side it came from.
- The reports print like `show`: decimal weights in the output text, one line per gardien and switching (or per result star), and they evaluate to nothing.
- A design ray that is not positive, or a gardien ray that is not negative (`%wo` aside), is the error `side_polarity`.
- Failure reasons: `side_polarity`, `no_diagram`, `two_diagrams`, `bad_residue`, `closed_component`, `sn_not_established`, plus `negative_weight` for `visible` and `no_negative_weight` for `invisible`. Each names the gardien and the switching.
- `%wo`, `%fu` and `%norm` are written in source. Upstream’s lexer rejects every symbol that starts with `%`; the fork accepts these three and still rejects the rest. `-%fu` and `+%wo` already lex upstream.
- CLI: `sgen check` as before, plus `--bound N`, `--max-nodes N` and `--report file.csv` (one line per gardien and switching: verdict, weight, vertices).
- Upstream compatibility: every upstream test and example behaves as before.
- The fork also carries the two patches already written: lazy definition lookup (large files check about ten times faster) and the cmdliner 1.2 build fix.

## Open questions

Girard defines the gain for one diagram with residue ⟦を(x)⟧; everything around that is open. Each question below has a default the code can start with.

| # | Question | Proposed default |
| --- | --- | --- |
| Q1 | Cerberi face !D. Does every exponentiated copy of a design star count in the gain? | Yes, one term per vertex; exponent and dereliction suffixes never change a class. |
| Q2 | Condition (20) compares tranches after unification, and Girard notes it is sensitive to substitution. When are two tranches the same? | Equal as instantiated terms up to renaming, at the end of the diagram; report tranches left non-ground. |
| Q3 | A design may gain ≥ 0 in one switching and < 0 in another. | Visible only if ≥ 0 in every switching (correctness-criterion reading). |
| Q4 | Is the usine representative of all counter-designs (Wo §3.2.5)? | Unknown; every verdict names the usine it was computed against. |
| Q5 | Does a closed component affect truth? | It is an orthogonality failure; no gain is computed. |
| Q6 | Every occurrence of ヲ needs its own normative locus (をₖ(x) := を(x)·k). Who delocalises? | Whoever writes the usine; the fork reads each ray’s class as written. |

## Test oracles

Eleven tests define done: nine with an expected answer from Girard, one on the Wo normaliser itself, and a regression on upstream. T2 and T3 are property tests over random stars (QCheck).

| # | Test | Source | Expected |
| --- | --- | --- | --- |
| T1 | Weights of single stars: ⟦フ⟧, ⟦フ,フ⟧, ⟦フ,ヲ⟧, a purely normative star, ⟦p,q,r⟧ | Def. 18 | 1, 0, −1, 0, −1 |
| T2 | Weight under cut, the five cases | Wo §3.2.6 | Never decreases; values match the Def. 18 column |
| T3 | Random correct MLL nets on alethic atoms | Wo §3.2.3, TS IV §3.3 | ϖ(D\_E) + ϖ(E\_D⁻) = 2 in every diagram |
| T4 | Identity proof of p ⊸ p; the only proof of p⅋q⅋r; the designs of (p⅋q⅋r)⊗s | TS IV §3.3 | Visible; invisible (axiom ⟦p,q,r⟧ weighs −1); at least one visible (TS IV: true, though p⅋q⅋r is not) |
| T5 | Designs of フ and of ヲ against their surmois | Wo §3.2.4, §4.1.1 | Both visible |
| T6 | The equivalence ⟦を′(x), ふ(x)⟧ between フ and ヲ | Wo §4.1.1 | Weight −1: invisible |
| T7 | Designs of 0 := !(フ⅋ヲ)⊗ヲ | Wo §4.1.3 | Invisible: !(フ⅋ヲ) weighs −1 |
| T8 | The proof of 2 ≠ 1 | Tenons et mortaises, slide 5 | ⟦フ⟧ + ⟦フ,フ⟧ + ⟦フ,ヲ⟧ = 1 + 0 − 1 = 0: visible |
| T9 | A design of ∀X X built from X⅋ヲ and ヲ | Second-order paper §3, fn. 8 | Passes the ∀ usine (⊥ holds); invisible |
| T10 | Small hand-written constellations, one per row of the table in « Wo-faithful normalisation » | This spec | Trees only; dead diagrams dropped; `closed_component` reported; `sn_not_established` at the bound; one residue per switching; vertices listed per diagram |
| T11 | Upstream tests and examples | engboris/stellogen bf99284 | Unchanged, including `fomll.sg`, which already fails at bf99284 |

## Work plan

The work runs in three phases, 9 to 14 working days in all; the first two end on a test gate. The executor comes first, because the weights are computed on the diagrams it records.

*Diagram: Executor first: the weights are read off the diagrams it records (work plan · 3 phases, 2 gates)*

## Notes for the coding harness

Give the harness this spec and rendered page images, not raw PDF text.

What to hand over:

- Page images (printed page numbers): Wo pp. 5–7 (§2.1.2–2.1.3), 21–25 (§3.1.5–3.2.6), 26 (§4.1.1–4.1.3); TS IV pp. 10–12 (§3.3–3.5); Tenons et mortaises slide 5; the second-order paper pp. 9–10.
- The two `sgen` patches: `sgen-lazy-lookup.patch` (definition lookup) and `sgen-cmdliner-1.2.patch` (build fix).

Rules:

1. Put new code in new modules (for instance `src/eval/wo.ml`, `src/core/weight.ml`); leave `exec`, `==` and `~=` untouched.
2. Keep the search order deterministic, so verdicts and reports are reproducible.
3. Every failure names its reason, the gardien and the switching.
4. Where this spec gives a default for Q1–Q6, use it; ask before choosing otherwise.

Known traps in the Stellogen codebase:

- `==` compares variables with a renaming index that the printer hides, so a result containing a variable never equals source text, even when both print the same.
- `find_with_solution` (src/eval/evaluator.ml) normalises every stored definition on each lookup; apply the lazy-lookup patch before running large files.
- `exec` drops empty stars, keeps stuck ones, and cancels dual rays inside one star.
- `show` breaks long constellations with `...` plus a newline, and prints a one-star, one-ray constellation without its bans.
- Stellogen’s `!X` is a ground guard, not an exponential: never use it for !D.

Do not take the TS II « weights » for these.
