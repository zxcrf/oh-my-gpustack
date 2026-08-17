# Roadmap

M0 comes first. After that, ordering is looser than it should be — see the
constraint note below. No dates: this is an unfunded side project, and
"unfunded" is meant literally.

Each milestone states what would make it **fail**, not only what makes it done.
A milestone you cannot fail is a wish, and this project's central risk is
precisely the kind that hides behind optimistic planning.

## The problem this roadmap has to solve

Two products share this repo, and they have opposite economics.

The **doctor** delivers value to a stranger on first run with zero community.
It encodes real traps — Docker Desktop on a worker, missing NTP, the 21-port
inventory, driver floors — that GPUStack itself only fails on much later, in
more confusing ways.

The **recipe corpus** delivers *negative* value until the first `verified`
recipe lands. Three unverified recipes are reformatted vLLM documentation
wearing a warning label.

That is a cold-start deadlock, and it is easy to misdiagnose as a hardware
problem: no verified recipes → no reason for GPU owners to show up → no
verifications. Breaking that loop is M1's entire job, and everything before it
exists to make M1 worth doing.

## The constraint, stated plainly

The maintainer has no GPU, no hardware budget, and is not running outreach in
Chinese-language channels. Each of those closes a door, and it is worth being
explicit about which:

- **No hardware, no budget** means the project cannot produce a single verified
  recipe by its own hand. Cloud rental would have cost a few dollars and was
  considered and declined. So the first verified recipe depends entirely on a
  volunteer, and the deadlock above has no internal break.
- **No Chinese-language outreach** means the Ascend and domestic-accelerator
  issues ([#9](../../issues/9), [#10](../../issues/10)) are long shots. GPUStack's
  user base skews heavily toward mainland China, and those chips barely exist
  outside it. Both issues are written bilingually and cost nothing to leave
  open, but they should not be counted on.
- **Reachable anyway:** the 24 GB consumer NVIDIA tier ([#6](../../issues/6)),
  A100 ([#8](../../issues/8)), AMD ([#13](../../issues/13)) and WSL2
  ([#11](../../issues/11)) all have English-speaking owners. These are where a
  first verification realistically comes from.

One consequence deserves naming because it is a genuine quality regression:
the plan was to run the verification protocol ourselves before asking strangers
to follow it. That is no longer possible. The protocol will go live untested,
and the first volunteer will be debugging it as much as using it. M2 is written
to account for that.

A second consequence is easy to miss: the doctor's own accelerator detection —
driver-version parsing, container-toolkit checks — has never run against real
hardware either. That was going to be a free side effect of the first
verification run. It now needs its own answer, which is why
[#14](../../issues/14) builds tests from publicly-posted tool output instead.

## M0 — Harden what exists

**Goal:** the doctor's logic is tested, its output is machine-readable, and CI
would catch a regression in either.

- **Entry:** today's repo.
- **Exit:** unit tests for `vercmp_ge`, the awk parser, and port-listener
  parsing run in CI; the accelerator probes are exercised against fixtures
  built from publicly-posted tool output; `omg doctor --json` exists and CI
  asserts its shape on both ubuntu and macos runners, including the invariant
  "macOS + worker role ⇒ blocking fail".
- **Fails if:** tests mock so much they only test the mocks; or the smoke job's
  `|| true` survives as the only assertion about doctor behavior; or `--json`
  drifts from the human output because nothing checks its shape.

This milestone carries more weight than originally planned. With no hardware
access, fixture-based testing is the only correctness evidence the doctor will
have for a long time.

Issues: [#1](../../issues/1), [#2](../../issues/2), [#14](../../issues/14)

## M1 — Break the zero

**Goal:** one recipe reaches `verified`. Any recipe, from anyone.

- **Entry:** M2's funnel, inverting the intended order — the protocol cannot be
  rehearsed in-house, so it ships and gets debugged in contact with its first
  user.
- **Exit:** one recipe carries real numbers at a stated concurrency, and the
  friction the volunteer hit is fixed rather than just thanked for.
- **Owner:** none. This milestone has no internal path and cannot be scheduled.
  It completes when a volunteer appears, or it does not complete.
- **Fails if:** it stays open indefinitely — which is the expected case, not
  the surprising one. The honest read: **if no verification arrives, the recipe
  corpus is not a viable product and the project is a preflight doctor that
  happens to ship three example configs.** That is a perfectly good thing to be,
  but the README should say so rather than promising a corpus with no engine.

Issues: [#6](../../issues/6) (most reachable — consumer 24 GB cards),
[#8](../../issues/8), [#13](../../issues/13)

## M2 — Open the funnel

**Goal:** a stranger with hardware can verify a recipe from an issue template
alone; a stranger without hardware can install in one line.

- **Entry:** M0 exit. This now runs *before* any verification exists, because
  the funnel is the only mechanism that can produce one.
- **Exit:** verification-report template live and linked from `recipe list` and
  the README; `curl | bash` bootstrap installing a tagged release; v0.1.0 tagged.
- **Fails if:** the bootstrap installs from `main` instead of a tag, turning
  every push into a release; or the template is written as though it had been
  tested — it has not, and it should invite corrections rather than assume
  correctness; or 60+ days pass with zero reports, which given the closed
  recruitment channels is information about reach, not about the template.

Issues: [#7](../../issues/7), [#4](../../issues/4), [#5](../../issues/5)

## M3 — Upstream détente and drift watch

**Goal:** the project knows where it stands with GPUStack, and learns about
upstream requirement changes from CI instead of from bug reports.

- **Entry:** can start alongside M2. The introduction post lands best after M1,
  when there is one verified recipe to show.
- **Exit:** introduction posted and the stance recorded in the README, even if
  the answer is silence; a scheduled job maps every hardcoded fact to its
  upstream source file and opens an issue when that source changes.
- **Fails if:** upstream objects to the name and no rename plan is ready; or the
  drift job alerts on every upstream docs commit until the alerts are ignored,
  which is worse than having no watch at all.

Issues: [#12](../../issues/12), [#3](../../issues/3)

## M4 — Breadth on demand

**Goal:** verified coverage beyond one consumer NVIDIA card, in the order real
users show up.

- **Entry:** M2 funnel live.
- **Exit (rolling):** A100 and AMD recipes verified; presence-only vendor probes
  upgraded with field-reported driver commands and confirmed `docker info`
  runtime keywords.
- **Fails if:** unverified recipes are added faster than anything gets verified
  — corpus credibility inverts. Working rule: no new unverified recipe for a
  vendor that already has one waiting. Or coverage is driven by completionism
  rather than by a user actually asking.

Ascend ([#9](../../issues/9)) and the domestic-accelerator field reports
([#10](../../issues/10)) sit outside the reachable set: they need Chinese-language
channels this project is not using. They stay open because they cost nothing and
a passer-by may answer them, but nothing here should be planned around them.

Issues: [#8](../../issues/8), [#9](../../issues/9), [#10](../../issues/10),
[#11](../../issues/11), [#13](../../issues/13)

## M5 — Fleet features (deferred until pulled)

**Goal:** `--json` consumers in CI and fleet use; possibly `omg apply <recipe>`
driven by the live OpenAPI spec the server publishes.

- **Entry:** at least one external user asks. The decision not to hardcode a
  guessed REST schema was correct and stands.
- **Exit:** defined when pulled.
- **Fails if:** built speculatively. This is the milestone most likely to be
  fun and least likely to matter, which is exactly why it is last.

## Positions this roadmap takes

**The doctor is the product for now; recipes are the moat.** If the corpus
dies, the doctor remains a useful, finishable utility. If the doctor dies, the
recipes are a YAML dialect nobody parses. But finished tools do not grow
communities, and recipes are the only part that compounds with contributors.
So: harden the doctor, use it to funnel people toward recipes, and treat
verified recipes as the growth metric rather than the near-term work queue.

**The verified/unverified gate stays binary.** Zero contributors is the wrong
moment to soften an honesty standard — that lowers the bar before anyone has
tried to clear it. What actually suppresses contribution is the *cost* of
passing the gate, not the gate: authoring YAML in a custom format. So the fix
is the funnel (verification arrives as an issue; the maintainer does the YAML),
not a third "community-reported" tier. A middle status is where honesty goes to
die.

**Independent, but talking to upstream immediately.** Seeking adoption into the
GPUStack org now would mean negotiating from zero. Staying silent is worse: the
project's name contains upstream's trademark and every threshold here is
transcribed from their docs. An objection is cheapest to hear while renaming is
still cheap. Revisit org adoption only if upstream raises it, and only from a
double-digit verified corpus.
