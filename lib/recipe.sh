#!/usr/bin/env bash
# recipe.sh — the recipe browser.
#
# Recipes are a deliberately small, flat subset of YAML: top-level scalars,
# one level of nesting, and lists of plain strings. That keeps them readable
# by hand and parseable without a YAML dependency. The schema lives in
# docs/recipe-format.md.

OMG_RECIPE_DIR="${OMG_RECIPE_DIR:-$OMG_ROOT/recipes}"

# _rget <file> <key|section.key> — prints the scalar value, or nothing.
# Handles plain scalars, quoted scalars, and folded/literal blocks (`>-`, `|`),
# which the recipes use for multi-line notes.
_rget() {
  local file="$1" want="$2"
  awk -v want="$want" '
    function trim(s) { gsub(/^[ \t]+|[ \t]+$/, "", s); return s }
    function indent(s) { match(s, /^[ ]*/); return RLENGTH }
    function unquote(s) {
      if (s ~ /^".*"$/ || s ~ /^'"'"'.*'"'"'$/) s = substr(s, 2, length(s) - 2)
      return s
    }
    function emit() { print trim(block); exit }

    # Collecting the body of a folded/literal block scalar.
    collecting {
      if (trim($0) != "" && indent($0) <= key_indent) emit()
      block = block " " trim($0)
      next
    }

    /^[[:space:]]*#/ { next }
    /^[[:space:]]*$/ { next }

    # "key:" / "key: value", at any depth. Depth 0 opens a new section.
    /^[[:space:]]*[^[:space:]#-][^:]*:/ {
      ind = indent($0)
      key = trim(substr($0, 1, index($0, ":") - 1))
      val = trim(substr($0, index($0, ":") + 1))
      if (ind == 0) { section = key; full = key } else { full = section "." key }

      if (full != want) next
      if (val ~ /^[|>][-+]?$/) { collecting = 1; key_indent = ind; block = ""; next }
      if (val != "") { print unquote(val); exit }
      next
    }

    END { if (collecting) print trim(block) }
  ' "$file"
}

# _rlist <file> <section> — prints one list item per line.
_rlist() {
  local file="$1" want="$2"
  awk -v want="$want" '
    function trim(s) { gsub(/^[ \t]+|[ \t]+$/, "", s); return s }
    function unquote(s) {
      if (s ~ /^".*"$/ || s ~ /^'"'"'.*'"'"'$/) s = substr(s, 2, length(s) - 2)
      return s
    }
    /^[[:space:]]*#/ { next }
    /^[^[:space:]-][^:]*:/ {
      section = trim(substr($0, 1, index($0, ":") - 1))
      next
    }
    /^[[:space:]]+-[[:space:]]*/ {
      if (section == want) {
        item = $0
        sub(/^[[:space:]]*-[[:space:]]*/, "", item)
        print unquote(trim(item))
      }
    }
  ' "$file"
}

# _recipe_path <id> — resolves "vendor/name" to a file, or dies.
_recipe_path() {
  local id="$1"
  [ -n "$id" ] || die "recipe id required (try 'omg recipe list')"
  local p="$OMG_RECIPE_DIR/${id}.yaml"
  [ -f "$p" ] || die "no such recipe: $id  (try 'omg recipe list')"
  printf '%s' "$p"
}

recipe_list() {
  [ -d "$OMG_RECIPE_DIR" ] || die "recipe directory not found: $OMG_RECIPE_DIR"

  printf '%s%-42s %-10s %-11s %s%s\n' "$C_BOLD" 'ID' 'BACKEND' 'STATUS' 'HARDWARE' "$C_RESET"

  local f id backend status hw
  # `find | sort` keeps ordering stable across platforms.
  while IFS= read -r f; do
    [ -n "$f" ] || continue
    case "$(basename "$f")" in _*) continue ;; esac
    id="${f#"$OMG_RECIPE_DIR"/}"; id="${id%.yaml}"
    backend="$(_rget "$f" backend)"
    status="$(_rget "$f" verified.status)"
    hw="$(_rget "$f" hardware.gpu)"
    local color="$C_YELLOW"
    [ "$status" = verified ] && color="$C_GREEN"
    printf '%-42s %-10s %s%-11s%s %s\n' "$id" "${backend:-?}" "$color" "${status:-?}" "$C_RESET" "${hw:-?}"
  done <<EOF
$(find "$OMG_RECIPE_DIR" -name '*.yaml' -type f 2>/dev/null | sort)
EOF

  printf '\n%sunverified = the parameters are a documented starting point, not measured on real hardware.%s\n' \
    "$C_DIM" "$C_RESET"
  printf '%sRun it, then send a PR with your numbers — see CONTRIBUTING.md.%s\n' "$C_DIM" "$C_RESET"
}

recipe_show() {
  local p; p="$(_recipe_path "${1:-}")" || exit 1
  cat "$p"
}

recipe_render() {
  local p; p="$(_recipe_path "${1:-}")" || exit 1

  local id model source backend replicas status
  id="$(_rget "$p" id)"
  model="$(_rget "$p" model)"
  source="$(_rget "$p" source)"
  backend="$(_rget "$p" backend)"
  replicas="$(_rget "$p" replicas)"
  status="$(_rget "$p" verified.status)"

  printf '%s%s%s\n' "$C_BOLD" "$id" "$C_RESET"
  if [ "$status" != verified ]; then
    printf '%s▲ UNVERIFIED — these values have not been measured on real hardware.%s\n' \
      "$C_YELLOW" "$C_RESET"
  fi

  printf '\n%sIn the GPUStack UI: Models → Deployments → Deploy Model → %s%s\n' \
    "$C_DIM" "${source:-Hugging Face}" "$C_RESET"
  printf '\n  %-22s %s\n' 'Model' "${model:-?}"
  printf '  %-22s %s\n' 'Backend' "${backend:-?}"
  printf '  %-22s %s\n' 'Replicas' "${replicas:-1}"

  local mode placement selector
  mode="$(_rget "$p" scheduling.mode)"
  placement="$(_rget "$p" scheduling.placement)"
  selector="$(_rget "$p" scheduling.worker_selector)"
  if [ -n "$mode$placement$selector" ]; then
    printf '\n%sScheduling section:%s\n' "$C_DIM" "$C_RESET"
    [ -n "$mode" ]      && printf '  %-22s %s\n' 'Schedule Mode' "$mode"
    [ -n "$placement" ] && printf '  %-22s %s\n' 'Placement Strategy' "$placement"
    [ -n "$selector" ]  && printf '  %-22s %s\n' 'Worker Selector' "$selector"
  fi

  local params
  params="$(_rlist "$p" backend_parameters)"
  if [ -n "$params" ]; then
    printf '\n%sAdvanced → Backend Parameters (one per row):%s\n' "$C_DIM" "$C_RESET"
    printf '%s\n' "$params" | sed 's/^/  /'
  fi

  local notes
  notes="$(_rget "$p" verified.notes)"
  [ -n "$notes" ] && printf '\n%snotes: %s%s\n' "$C_DIM" "$notes" "$C_RESET"

  printf '\n%sWhy these values: see the recipe body — omg recipe show %s%s\n' \
    "$C_DIM" "$id" "$C_RESET"
}
