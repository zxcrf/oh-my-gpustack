# Recipe format

A recipe records one working GPUStack deployment: which model, on which
hardware, with which backend parameters, and — the part that matters — whether
anyone has actually run it.

Recipes live at `recipes/<vendor>/<name>.yaml`. The `<vendor>` directory is the
accelerator vendor (`nvidia`, `amd`, `ascend`, `hygon`, `metax`, `mthreads`,
`iluvatar`, `cambricon`, `thead`). Files beginning with `_` are ignored by the
browser, which is how `_template.yaml` stays out of listings.

## Parser constraints

Recipes are parsed by `lib/recipe.sh` in awk, so they use a small subset of
YAML rather than the whole language:

- top-level `key: value`
- one level of nesting (`section:` then two-space-indented `key: value`)
- lists of plain strings under a top-level key
- folded and literal block scalars (`>-`, `|`) for prose fields

No anchors, no nested lists, no multi-document files. If you find yourself
wanting them, the recipe is probably trying to do too much.

## Fields

### Identity

| Field | Required | Notes |
| --- | --- | --- |
| `id` | yes | Must match the path under `recipes/`, without `.yaml` |
| `model` | yes | Exactly as the model source spells it, e.g. `Qwen/Qwen3-8B` |
| `source` | yes | `huggingface`, `modelscope`, or `local` |
| `backend` | yes | `vLLM`, `SGLang`, `MindIE`, or `VoxBox` |
| `backend_version` | no | Pin only when a specific version is genuinely required |
| `replicas` | yes | Usually `1`; a recipe describes one deployment shape |
| `gpustack_version` | yes | Which GPUStack versions this was written against |

### `hardware`

| Field | Required | Notes |
| --- | --- | --- |
| `accelerator` | yes | Vendor key, matching the directory |
| `gpu` | yes | The card as its vendor tool reports it |
| `gpu_count` | yes | Cards used by this deployment, not cards in the box |
| `vram_gb` | yes | Total across `gpu_count` cards |
| `driver_min` | no | Minimum driver version you confirmed works |

### `scheduling`

Mirrors the Scheduling section of the deploy form: `mode` (`auto` or `manual`),
`placement` (`binpack` or `spread`), and `worker_selector` (a worker label
expression, or empty).

### `backend_parameters`

A list of flags passed through to the inference backend, one per entry, in the
form the backend expects (`--max-model-len=8192`). These map to the Advanced →
Backend Parameters rows in the UI.

Comment the non-obvious ones in the file itself. A recipe that says
`--gpu-memory-utilization=0.90` teaches nothing; one that explains it is 0.90
rather than 0.95 because consumer cards also drive a display teaches the reader
something they can reuse on hardware this recipe does not cover.

### `verified`

The reason this format exists.

| Field | Notes |
| --- | --- |
| `status` | `unverified` or `verified`. Nothing else. |
| `by` | GitHub handle of whoever ran it |
| `date` | `YYYY-MM-DD` |
| `gpustack_version` | The exact version tested, not a range |
| `throughput_tok_s` | Output tokens/sec **and the concurrency it was measured at** |
| `ttft_ms` | Time to first token |
| `notes` | Anything that would surprise the next person |

`status: verified` means: you ran this exact configuration, on this hardware,
and read the numbers off a benchmark. Not "it looked right". Not "it started
without crashing". GPUStack has a built-in Benchmarks page — use it, and say
which concurrency level your throughput figure came from, because a tokens/sec
number without one is unfalsifiable.

A recipe left honestly at `unverified` is useful. A recipe marked `verified` on
a hunch poisons the whole set, because the status field is the only thing
separating this from a pile of guesses.

## Adding one

```bash
cp recipes/_template.yaml recipes/nvidia/my-model-my-card.yaml
$EDITOR recipes/nvidia/my-model-my-card.yaml
./omg recipe render nvidia/my-model-my-card   # check it parses and reads well
```
