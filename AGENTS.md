# Notes for coding agents

The conventions, the cells and the development workflow are in `README.md`; read it first. This
file holds only what it does not say.

## Commits and releases

- Commit messages are [conventional commits](https://www.conventionalcommits.org/), which a hook
  checks. release-please turns the subjects of `feat:` and `fix:` commits into the entries of
  `CHANGELOG.md`, so write them for a user of the cells: what changed for them, such as
  `feat: add chl_rob, a reorder buffer`, not how.
- Mark a commit breaking, `feat!:` or a `BREAKING CHANGE:` footer, only when it changes a released
  cell's ports, parameters, defaults or behaviour. A change to something not yet released is not
  breaking; it would only show up as such in the next release's notes.
- Never edit `CHANGELOG.md` or `.release-please-manifest.json` by hand: release-please writes them
  in its release pull request, and that pull request is where its entries are fixed.

## Verilator assertion pitfalls

Verilator 5.054, as astli runs it, evaluates concurrent assertions, and `$error` stops the run,
but:

- `$assertoff(0, some.instance)` ignores the scope and turns off every assertion in the run. A
  bench that breaks the valid/ready rule on purpose must do so after every parallel bench is done
  with its part that keeps to it (see `tb_chl_stream_fork`), or be a test of its own (as
  `tb_chl_stream_arbiter_equiv` is).
- `$stable` and `$past` give false failures inside a generate loop, and `$past` of a struct member
  breaks the generated C++. `` `CHL_ASSERT_STREAM `` keeps its own registered copy for that reason;
  do the same rather than use the sampled-value functions.
- `$stable` on unpacked types and size-changing casts of unpacked structs are rejected; the
  streaming operator `{>>{x}}` into a packed vector works.
- A bench's own `$fatal` prints as "Assertion failed" too. To check that a cell's assertion fires,
  mute the bench's checks, or match the assertion's `assert_` label in the output, as
  `astli_should_fail = "assert_..."` does.
