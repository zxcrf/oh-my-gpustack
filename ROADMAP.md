# Roadmap

Ordering is strict for M0–M2. M3 can run alongside M2. M4–M5 are demand-driven.
No dates — this is an unfunded side project.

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

The maintainer having no GPU is a **breadth** constraint, not an existence
constraint. An RTX 4090 rents for well under $5 an afternoon. What genuinely
cannot be bought: Ascend 910B, the six presence-only vendors, and a real WSL2
box — those are community-only, which is why they are filed as help-wanted
issues rather than planned work.

## M0 — Harden what exists

**Goal:** the doctor's logic is tested, its output is machine-readable, and CI
would catch a regression in either.

- **Entry:** today's repo.
- **Exit:** unit tests for `vercmp_ge`, the awk parser, and port-listener
  parsing run in CI; `omg doctor --json` exists and CI asserts its shape on
  both ubuntu and macos runners, including the invariant "macOS + worker role
  ⇒ blocking fail".
- **Fails if:** tests mock so much they only test the mocks; or the smoke job's
  `|| true` survives as the only assertion about doctor behavior; or `--json`
  drifts from the human output because nothing checks its shape.

Issues: [#1](../../issues/1), [#2](../../issues/2)

## M1 — Break the zero

**Goal:** one recipe reaches `verified`, produced by the maintainer on rented
hardware, with the process written down as it happens.

- **Entry:** M0 exit, so the run also exercises tested code.
- **Exit:** `nvidia/qwen3-8b-single-rtx4090` is `verified` with real numbers at
  a stated concurrency; a verification runbook exists; every friction point hit
  during the run is fixed or filed.
- **Fails if:** the recipe does not survive contact with a real 4090 and fixing
  it needs more than one further rental session — that means the *authoring
  method* is broken and the other recipes need re-deriving, not just verifying.
  Or the Benchmarks page cannot produce the numbers the schema demands, in
  which case the schema changes **before** strangers are asked to fill it.

Issues: [#6](../../issues/6)

## M2 — Open the funnel

**Goal:** a stranger with hardware can verify a recipe from an issue template
alone; a stranger without hardware can install in one line.

- **Entry:** M1 exit. Never ask strangers to follow a protocol you have not run.
- **Exit:** verification-report template live and linked from `recipe list` and
  the README; the remaining verifications posted as help-wanted issues;
  `curl | bash` bootstrap installing a tagged release; v0.1.0 tagged.
- **Fails if:** it launches before M1; or the bootstrap installs from `main`
  instead of a tag, turning every push into a release; or 60+ days pass with
  zero verification reports — which is a signal that the *recruitment channel*
  is wrong, not that the template needs another rewrite.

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
- **Exit (rolling):** A100 and Ascend recipes verified; a first AMD/ROCm recipe
  exists and is verified; presence-only vendor probes upgraded with
  field-reported driver commands and confirmed `docker info` runtime keywords.
- **Fails if:** unverified recipes are added faster than anything gets verified
  — corpus credibility inverts. Working rule: no new unverified recipe for a
  vendor that already has one waiting. Or coverage is driven by completionism
  rather than by a user actually asking.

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
