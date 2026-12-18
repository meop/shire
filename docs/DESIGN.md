# shire design

What the code does not say: why shire is shaped as it is, what must hold, and what was tried and dropped. Read the
section for the area before changing it.

## Purpose and scope

shire is a library, published to JSR as `@meop/shire`, for projects that serve shell scripts over HTTP. The consumer
owns the server, the commands and their shell templates; shire gives it five things:

- a command tree that parses what a user typed (`cmd.ts`)
- a shell abstraction that renders the same operation as nu, pwsh or zsh (`sh.ts`, `sh/`)
- the request context a client's system sends along with its request (`ctx.ts`)
- a key-value store for what the parse found (`env.ts`, `reg.ts`)
- the shell-side helpers each generated script relies on: the `op*` functions, the system probe, the version check and
  the fetcher (`sh/<shell>/*`)

Nothing in shire listens on a port, authenticates a caller or signs a script. The client runs whatever the URL returns
(`get.*` evaluates it), so the trust is the consumer's server and its transport.

Three shells are first-class and stay in step: a behavior one has, the others have, or the difference is written down
here. The generated scripts run on macOS, Linux and Windows.

## Flow of a request

1. The client's shell loads, in the consumer's bootstrap, `sys` (see System context), which sets `SYS_*` in its
   environment and grows `REQ_URL_SH` into the request URL with one query parameter per property. `vers` then checks the
   shell is new enough against `SH_VERS_MAJOR` and `SH_VERS_MINOR`, and `get` fetches `REQ_URL_SH` and runs what comes
   back.
2. The consumer's handler calls `getCtx(request)`, picks the shell from the request, and calls `process()` on its
   command with the typed words.
3. `CmdBase.process` walks the words, files each into the environment store, and calls `work(shell, context, env)` on
   the command it ended at. A help request, a missing required argument or a word nothing takes ends in `help()`
   instead.
4. `loadShEnv` runs first, whichever way the parse ended: it writes every store entry into the script's environment,
   then the debug print and the trace, so the shell templates read their input from the environment, never from
   arguments.
5. `work` composes the script with `shell.with(...)`; `build()` joins the parts with a blank line between them.

A shell template is a file the consumer loads with `fileLoad`. It is looked up as `sh/<shell>/<name>.<ext>` next to the
consumer's code, or through its `urlResolver`. A missing file is an empty string, not an error, so a command can have
templates for only some shells.

## Keys and values

A key is an array of parts. `joinKey` upper-cases the parts and joins them with `_`; `joinVal` joins the values of a
list with `|`. So `['pack', 'add', 'names']` is `PACK_ADD_NAMES`, and a list value is `a|b|c`. Consequences:

- the outermost command's name is left out of every key (`toFullKey` and the flag keys drop the first scope), so a root
  command's `target` argument is `TARGET`
- a value that holds `|` is split apart by `getSplit`
- a long flag's hyphens are left out of its key, because an environment variable's name cannot have them: `--dry-run`
  sets `DRYRUN`. Every switch sets `1`

The key naming is shared with the shell side: `op.*` reads `GRAYSCALE`, `VERBOSE`, `DRYRUN` and `YES`, which are the
keys `SrvBase`'s switches produce at the root command. Renaming a switch there renames what the helpers read.

## Command parsing

- **A flag belongs to the nearest command that has it** (0.16.0). A command accepts the switches and options of the
  commands above it, so `wut p t -v` is `wut -v p t`. Where a command has a letter of its own, its own wins, so each
  level can give a flag its own meaning. `findFlag` is the one rule; `process` and `resolveCanonicalParts` both use it.
- `resolveCanonicalParts` rewrites a typed line into the canonical form: combined flags expanded (`-abc`), aliases to
  command names, flags to their long form, and a flag moved back behind the command it belongs to. A word nothing
  recognizes, and everything after `--`, is kept as typed, for the command to make of it what it will. Help stays with
  the command it follows.
- **`--` ends argument matching** (0.10.0). Everything after it goes to the `args` key of the command instead of folding
  into the last argument. It exists so a consumer's script command can pass real arguments through to the scripts it
  runs without them being taken for match filters.
- Positional words fill the arguments in order; past the last, further words append to it, as a list.
- A required argument still empty at the end, or an option followed by a flag or nothing, ends in help rather than an
  error.

## Quoting and variables

- `toLiteral` is the low-level quoting and the only place a value is made safe for a shell. `varSetStr`, `varSetArr` and
  `envSetStr` apply it; `varSet` and `envSet` take a value that is already shell code. Passing a raw string to `varSet`
  is how injection and syntax errors get in.
- nu's `toLiteral` uses a raw string of adaptive depth (`r#'...'#`, `r##'...'##`), deep enough that no `'#` run in the
  value ends it. The depth also clears a leading run of `#` (0.10.1): nu misreads `r#'#...` as an unclosed delimiter,
  and any script with a shebang starts that way.
- zsh's `toLiteral` leaves backslashes alone, since zsh reads single quotes as they are. It doubled them until 0.11.0.
- `trace()` is empty in nu, which has no equivalent.

### Environment or variable

A value a child process should see is an environment value, set and read through the environment in every shell:
`$env.X` in nu, `$env:X` in pwsh, `export X` in zsh. That covers the switches (`loadShEnv`), the `SYS_*` context and
`REQ_URL_SH`. A value only the script that sets it reads is a variable: `SH_VERS_*`, and every array, since neither
pwsh's nor zsh's environment holds a list. In nu the two are the same, since nu keeps its globals in `$env`.

This was decided in 0.13.0. pwsh had kept the switches, `SYS_*` and `REQ_URL_SH` in plain variables, which no process it
starts can see, so a pwsh script a consumer spawned saw none of them unless the consumer copied each one back in.

## Ctrl-C

A ctrl-c ends a script with exit code 130 and no error output in every shell. zsh and pwsh do that on their own, so
their `quietInterrupt` returns the script unchanged. nu raises it as an error, which it prints on the way out and which
any `try` catches, so each nu process gets one wrapper at its top: `NuSh.build()` wraps every script, and `opRunCmd` the
child nu each command runs in (`opQuietInterrupt` in `op.nu`, held to `NuSh.quietInterrupt` line for line by
`nu_test.ts`). Its catch exits 130 for a ctrl-c (`opInterrupted`) and raises anything else again, to be reported as
before. Nothing else is needed: code below that rethrows an interrupt (`opRethrowInterrupt`) lets it reach the top.

How nu behaves, from its source (0.116):

- the ctrl-c handler sets one interrupt flag per process, from a thread of its own (the `ctrlc` crate's
  `set_handler_inner`), so nu can see a command the ctrl-c stopped exit before its own flag is set. a script's children
  share its process group, so every nu in a chain gets one (`crates/nu-system/src/foreground.rs`)
- the flag is checked only at a jump or a return (`crates/nu-protocol/src/ir/mod.rs`, `check_interrupt`) and inside
  commands that wait or write, and raised there as `Interrupted`. `exit` is not a check
- a `catch` or `finally` clears it only when the error it handles is `Interrupted`, or on unix `TerminatedBySignal`
  (`crates/nu-engine/src/eval_ir.rs`, `reset_signals_if_interrupted`)
- a caught error carries `exit_code` for a command's failure: its code, or minus the signal for a signal death

So a ctrl-c can be raised late, anywhere, including inside the wrapper's own catch. That is why the wrapper has an outer
catch with nothing in it but the same exit: wherever the interrupt lands, it is caught, and `exit` cannot be
interrupted. Cleanup that has to run however a command ended (`get.nu`'s removal of the fetched script) runs as
`try { X } catch { |e| X; $e }` and raises what it caught afterwards: the interrupt fires once, so if it cuts the first
attempt short, the second completes. The wrapper prints no newline after `^C`; that would be code a late interrupt could
cut short, and zsh's `PROMPT_SP` starts the prompt on a fresh line already.

The path to this design, from the history:

- 0.11.0 wrapped scripts in a handler that guessed where nu raises a pending ctrl-c. 0.11.1 rebuilt it on nu's source,
  with an `opSettle` step (`try { do { } }`, whose return is a check inside a try that clears the flag) ahead of the
  handler.
- 0.11.2 dropped the settle, the newline and a nesting marker. Code that tries to run after a ctrl-c cannot be made
  safe, so the wrapper runs as little as possible; the outer catch covers an interrupt that lands during the inner one.
  A late interrupt had been caught and printed by 0.11.1's handler (seen on windows with scoop).

Before changing any of this, change the four pieces together: `NuSh.quietInterrupt`, `opQuietInterrupt`,
`opInterrupted`, and the nu source facts above if a newer nu differs. The tests send a real SIGINT to nu (`nu_test.ts`).

## Output and questions

- `opAsk` is the one yes/no question in every shell's op file (0.12.0; every script had hand-rolled its own, and nu's
  took anything but `n` as yes, so a typed no or a typo went ahead). Empty, `y` or `yes` in any case is yes; anything
  else is no. `YES` answers yes without asking. The prompt is `[[y]/n]`, the brackets marking what an empty answer
  picks.
- With no terminal to answer from (cron, a pipe, a redirect) it prints why and answers no (0.14.0). An empty read there
  is nobody's answer: it had been yes in zsh, an i/o error in nu and a null method call in pwsh. `YES` is how a script
  says yes.
- Line spacing: a blank line means a flow has moved to its next step. `opAsk` prints the one blank line before its
  question, in every shell, only when it asks (not under `YES`, not without a terminal). No other op helper prints a
  blank line; the output the answer lets through follows right below the answer.
- Errors always print. `opPrintVerbose` writes to stderr only under `-v`, for what a tool does on its own behind the
  scenes. A `verbose` switch replaced the earlier `succinct` one, so quiet is the default and detail is asked for.
- `-n`, `--dry-run` shows what would run without running it; the `opMaybe*` helpers skip their command under `DRYRUN`.
  It was named `--dry-run` in 0.17.0 as the common long name for that.
- `opPrintCmd` ends its line in every shell, including for a command of one word (0.12.1).
- `op_test.ts` types answers at a terminal that util-linux's `script` gives each shell, once the prompt is up: written
  early, an answer was lost to a race, and nu's `input` reads only from a terminal. A shell that is not installed skips
  its tests, so a green run on a machine without all three has not covered all three.

## Where the shells differ

- **nu has no eval.** pwsh and zsh evaluate the fetched script in process. nu hands it to a child nu, so `opRunCmd` and
  `get.nu` run `$nu.current-exe`, the running nu rather than whichever `nu` the PATH finds. `get.nu` passes the script
  by file, not as a `-c` argument (0.10.1): a command line is capped, and Windows stops at 32767 characters, which a
  consumer's real 43k-character script exceeded (os error 206). The temp file is removed either way, and a failure in it
  still propagates, with its exit code passed on rather than reported twice.
- `execArgs` returns a shell's invocation flags only, never the binary name or path (0.9.0, replacing the static
  `execStr`), so a caller can target the bare shell or an explicit binary the same way for all three.
- pwsh's `sudo` runs the command as it is when the session is already elevated, since Windows' sudo will not run from an
  ssh login, where an administrator is elevated already, and every op script's sudo failed there. Elsewhere it is the
  system's own.
- `opRunCmd` is `eval` in zsh and `Invoke-Expression` in pwsh: a command line is one string of shell code.
- The version check compares the version the script needs in each shell's own way. nu and pwsh compare major and minor
  separately, so a newer major with a lower minor fails the check; zsh compares them as a version.

## System context

The probes in `sys.*` set `SYS_*` in the environment and append the value to `REQ_URL_SH`; `getCtx` reads the same names
back, in camel case (`sysOsLike`), into `Ctx` as raw strings, and `withCtx` fills `{SYS_OS_LIKE}`-style placeholders in
a line from it. A property a client cannot determine is left out of the URL, so it is `undefined` in `Ctx`; `withCtx`
fills it with an empty string, without quoting. A new property touches `Ctx`, `getCtx` and all three `sys.*` files.

Decisions behind the values:

- `SYS_CPU_ARCH` is `aarch64` or `x86_64` whatever the system calls it (`arm64`, `amd64`); `SYS_OS_PLAT` is `darwin`,
  `linux` or `windows` (nu and pwsh said `winnt` until 0.10.2, which zsh's uname-derived names did not match).
- `SYS_OS_LIKE` is the id and its `ID_LIKE` joined with `_`, so a filter can match any ancestor. `sys_gpu` is joined the
  same way.
- The cpu maker is read by vendor (`AuthenticAMD`, `GenuineIntel`, `Apple`; else `arm` on aarch64), in every shell, not
  by brand name: a vm's cpu has a vendor but a blank model name. On Windows it comes from `PROCESSOR_IDENTIFIER`, since
  `Get-WmiObject` costs about 2 seconds on every request in pwsh 7, which loads it from Windows PowerShell.
- `SYS_GPU` lists every gpu maker, joined as `SYS_OS_LIKE` is. On Linux that is each PCI display device a vm does not
  hold, with a driver yet or not: a gpu with no driver is the one whose driver is to be installed, so going by the gpus
  a graphics driver holds left it out. A device `vfio-pci` or `pci-stub` holds for a vm is not counted. A soc's gpu is
  not on PCI and is found by its driver: `msm_dpu`, `msm_mdp` or `adreno`, never `msm` alone, which matched none.
  Windows lists adapters by PCI vendor id, the Adreno as `VEN_QCOM`. A vm's own gpu is named for what it is, `virtio`,
  `vmware` or `qemu`, since the host's gpu behind it is not visible from inside. An integrated and a discrete gpu both
  count, whichever is primary.
- nu leaves empty `os-release` fields out of the URL rather than sending them empty.

## Known limits

- Values cannot hold `|` (list separator) and keys are upper-cased, so two keys differing only in case collide.
- `Ctx` comes from the client's query string. A client can say anything; nothing in shire checks it.
- The ctrl-c design rests on nu 0.116's source. A different nu can break `nu_test.ts` and, with it, the wrapper.
