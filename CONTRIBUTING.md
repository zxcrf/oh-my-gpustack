# Contributing

Two kinds of contribution are especially wanted, and they are not equally easy
to come by.

## Verified recipes

This is the valuable one. Anybody can reason about what parameters *should*
work; almost nobody writes down what actually did.

If you run a configuration on real hardware:

1. Copy `recipes/_template.yaml` to `recipes/<vendor>/<name>.yaml`.
2. Fill in the hardware and backend parameters you really used — including the
   ones you had to change from the obvious defaults, which are the interesting
   ones.
3. Benchmark it. GPUStack has a built-in Benchmarks page; use it.
4. Fill in `verified:` with `status: verified`, your handle, the date, the
   exact GPUStack version, and throughput **with the concurrency level it was
   measured at**.
5. Comment the non-obvious parameter choices in the file itself.

Check it renders before opening the PR:

```bash
./omg recipe render <vendor>/<name>
```

Field reference: [docs/recipe-format.md](docs/recipe-format.md).

### The one hard rule

`status: verified` means you ran it and read the numbers off a benchmark. It
does not mean the values look sensible, and it does not mean the container
started without crashing.

An honest `unverified` recipe is a useful contribution and will be merged.
A `verified` recipe that was not verified is worse than no recipe, because the
status field is the only thing separating this repository from a pile of
guesses. Recipes that claim verification without numbers will be sent back.

## Checks

If GPUStack failed on your machine in a way `omg doctor` did not predict, that
is a missing check and a good issue — please include the doctor output and what
the actual failure looked like.

New checks should:

- **cite their source.** Every threshold in `lib/checks.sh` traces back to
  GPUStack's documentation. If a check encodes folklore instead, say so in a
  comment rather than dressing it up as a requirement.
- **never modify the host.** `doctor` is read-only. Fixes are printed as
  commands for the operator to run, not applied.
- **distinguish blocking from advisory.** `fail` means GPUStack will not work.
  `warn` means it will work but you should know something. Inflating warnings
  into failures trains people to ignore the output.
- **degrade gracefully.** Missing tools produce a warning explaining what could
  not be checked, not a crash and not a false pass.

## Style

Shell, targeting bash 3.2 so the scripts run on stock macOS: no associative
arrays, no `${var^^}`, no `mapfile`. Keep `shellcheck -x` clean:

```bash
shellcheck -x omg lib/*.sh
```

Comments should explain *why* a value or an approach was chosen. The code
already says what it does.

## Scope

This is a companion to GPUStack, not a replacement for any part of it. Cluster
management, model deployment and monitoring belong to GPUStack's own UI and
API; reimplementing them here would only create a second thing to keep in sync
with an upstream that moves quickly.
