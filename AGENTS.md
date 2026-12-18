# AGENTS.md

A library consumed by other projects (no standalone server): shell-agnostic script generation for nu, pwsh and zsh, a
hierarchical command system, context extraction, and path/env utilities. Read `docs/DESIGN.md` before changing what a
section of it covers; the sections are named below.

## Commands

```bash
deno task check        # type check
deno task format       # apply formatting (modifies files)
deno task format:check # verify formatting without modifying (CI / pre-commit)
deno task lint         # lint
deno task test         # run tests
```

After a change: `deno task format`, then `deno task lint` (fix errors, return to format), then `deno task check` and
`deno task test`. Markdown is formatted with `deno fmt` and checked with `deno fmt --check`.

Tests run each shell: `op_test.ts` and `nu_test.ts` skip a shell that is not installed, so a green run proves only the
shells present. `op_test.ts` needs util-linux's `script` for the typed answers.

Dependencies: `deno outdated` lists updates, `deno update` updates the lockfile within version constraints, and
`deno update --latest` updates `deno.json` and the lockfile to the latest.

## Publishing

Releases follow the `git` skill: the version bump goes in the commit with the change, CI tags and publishes a version
that has no tag yet, a stable version from `main` and a pre-release version only from its `rc-<version>` branch.

The version is `"version"` in `deno.json`. A release is the GPG-signed tag `v<version>`, which CI creates after
`deno publish` puts the version on JSR. The pipeline is `.github/workflows/pipeline.yaml`.

## Gotchas

- `varSetStr` and `envSetStr` take a raw value and quote it; `varSet` and `envSet` take shell code that is already
  quoted. `varSetArr` quotes each element, so pass raw strings. Use `toLiteral` only when embedding a value in another
  shell expression. Read DESIGN.md, Quoting and variables, before touching any quoting.
- A value a child process should see goes in the environment (`envSet`, `loadShEnv`), not in a variable. Read DESIGN.md,
  Environment or variable.
- `fileLoad()` returns an empty string when the file is not found, with no error.
- Every shell behavior lands in all three shells: `sh/nu`, `sh/pwsh` and `sh/zsh` files, and the `NuSh`, `PowerSh` and
  `ZSh` classes. A new `Ctx` property touches `ctx.ts` and all three `sys.*` files.
- A key drops the outermost command's name and joins parts with `_`, upper-cased; a list value joins with `|`. Read
  DESIGN.md, Keys and values.
- Flag resolution lives in one place, `findFlag` in `cmd.ts`, which `process` and `resolveCanonicalParts` both use. Read
  DESIGN.md, Command parsing, before changing either.

### Ctrl-C (quietInterrupt)

A ctrl-c ends a script with exit code 130 and no error output in every shell. nu needs a wrapper at the top of each nu
process: `NuSh.build()` wraps every script, and `opRunCmd` the child nu each command runs in. `opQuietInterrupt` in
`op.nu` is held to `NuSh.quietInterrupt` line for line by `nu_test.ts`; change both together. Code below the wrapper
that rethrows an interrupt uses `opRethrowInterrupt`. Nothing may be added to the wrapper that could run after a late
interrupt. Read DESIGN.md, Ctrl-C, before changing any of this; it holds how nu behaves, from its source.

### Line spacing

`opAsk` prints the one blank line before its question, in every shell, and only when it asks: not under `YES`, and not
with no terminal to answer from. No other op helper prints a blank line.

### Imports

Imports are in 3 groups with a single empty line between, sorted alphabetically by source within each group: built-in
modules (`node:*`), external packages (`@std/*`, `@eemeli/yaml`), then local project files (`./cmd.ts`, `../sh.ts`).
