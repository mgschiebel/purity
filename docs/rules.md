# purity rules

`purity` checks that a Blood project's **deliverable** is pure Blood. The
deliverable is the application source, the test source (tests are deliverable
source), the Blood package manifests and `package.lock`. Documentation, CI and
infrastructure config are outside the rule; so are declared generated
artifacts.

Run `purity [DIR] [--json]`. Outcomes: `pass` (exit 0), `fail` (exit 1, a rule
was broken), `blocked` (exit 2, the rule could not be evaluated — for example a
git dependency with no lockfile).

## Configuration

`purity.config.blood` in the target repo root. Missing file means defaults.

```blood
Config {
    allow_urls: ["https://github.com/anomalyco/blood.git"]  // replaces the default
    allow_owners: ["https://github.com/mgschiebel/"]        // url prefixes
    allow_ffi: ["ui"]                                       // dep names allowed FFI
    allow_files: ["web/boot.js", "catalog/"]                // non-code deliverable files
    ignore: ["fixtures/"]                                   // path prefixes, not deliverable
}
```

The config file is Blood syntax but not a Blood item, so a repo whose
`package.blood` sits at the repo root must list it under `unloaded`, or
`blood check` refuses it as an unsupported item:

```blood
Package {
    name: "app"
    unloaded: ["purity.config.blood"]
}
```

A workspace root needs nothing: `workspace.blood` does not compile stray files,
so `purity.config.blood` sits beside the members untouched.

## R1 — source purity

Every file in the deliverable is `.blood`. A non-`.blood` file fails unless it
is one of:

- **infrastructure**, matched by basename anywhere or by prefix: `README.md`,
  `LICENSE`, `NOTICE`, `AGENTS.md`, `.gitignore`, `.gitattributes`, `package.lock`,
  `purity.config.blood`; `docs/`, `.github/`, `ci/`, `deploy/`, `k8s/`.
- **ignored** by `Config.ignore` (paths the repo declares not deliverable).

An `ignore` or `allow_files` entry may not hide a workspace member's own source or
tests: if it exempts a `.blood` file inside a member package, R1 fails and names
the entry. Fixture and data trees *outside* the workspace members may still be
whitelisted — that is the supported way to keep generated or sample `.blood`
trees out of the deliverable.
- **a declared non-code deliverable file** in `Config.allow_files`: a path, a
  path suffix, or a directory prefix ending in `/`. This covers a generated
  artifact (the WebAssembly loader bootstrap) and deliverable data (a control
  catalog, golden test bundles).

`.blood/` and `target/` (build output) and `.git/` are always skipped.

## R2 — dependency allowlist

Each dependency declared in a member `package.blood` must be one of:

- `source: .Blood` — an official Blood package at the compiler's release tag.
- no `source` — a workspace member.
- `source: .Path { path }` — a directory that resolves to a workspace member.
- `source: .Git { url, tag | rev }` — a repo whose URL is allowed by
  `Config.allow_urls` or `Config.allow_owners`, pinned to a tag or a 40-hex
  commit. A `branch` dependency fails: branches are not reproducible.

Every `LockedDep.url` in `package.lock` must pass the same URL allowlist, which
catches a transitive dependency that pulled in something unexpected.

## R3 — lockfile policy

- A git dependency declared with no `package.lock` is **blocked**, not a pass.
- Every lock entry needs a 40-hex lowercase `commit`, a
  `hash: "blake3:<64 hex>"`, and an `https://` URL.
- `ref`, when present, is `refs/tags/v…` or a 40-hex commit. `refs/heads/…`
  fails.
- Duplicate lock entry names fail.
- A declared git dependency with no lock entry fails (lockfile drift).

## R4 — FFI boundary

The decided boundary allows FFI only in official `pkg/ui`'s inert native block
(never compiled for wasm) and at the browser JS import boundary. So:

- `ffi: Ffi {}` in one of our own packages fails unless that package name is in
  `Config.allow_ffi`.
- `allow_ffi: true` on a declared dependency, a lock entry, or a workspace
  `Grant` fails unless the target dependency is in `Config.allow_ffi`.
- `allow_callbacks` on a lock entry follows the same rule.
- **Source inventory.** Every deliverable `.blood` file is scanned for the
  constructs that reach outside Blood: `extern` (a native symbol), `@export` and
  `@c_fn` (C-ABI exports), `@objc` (Objective-C interop), `std.os.Libc` (the raw
  C runtime) and `std.ffi` (the unsafe FFI pointers). Each construct is reported
  once per file. A hit fails unless the file's **owning package name** is in
  `Config.allow_ffi` — that is how a browser host (`ui-web`, or a repo's own
  host package) declares its JS import boundary.

The scan is textual but not naive: markers inside `//` comments or string
literals are ignored, and lookalike identifiers (`myextern`, `@exported`) do not
match. It cannot see through macros because Blood has none.

## Fixtures

`fixtures/` holds one real repo tree per case, and `purity_tests.blood` pins
each one:

| fixture | expected |
| --- | --- |
| `clean` | pass, every rule |
| `clean-exempt` | pass; `ignore` covers a fixture tree outside the members |
| `violating/r1-exempt` | R1 fail (exemption hides `.blood` source inside a member) |
| `clean-ws` | pass; `members: ["pkg/*"]` glob and a `.Path` dep on a sibling member |
| `clean-ws-glob` | pass; `members: ["pkg/**"]` reaches `pkg/deep/app` but not `outside/other` |
| `violating/r2-path` | R2 fail (`.Path` dep outside the workspace) |
| `clean-ffi` | pass; `allow_ffi` on `ui` and its own host package, generated bootstrap allowed |
| `violating/r1-source` | R1 fail, everything else pass |
| `violating/r2-url` | R2 fail, everything else pass |
| `violating/r3-lock` | R3 fail (branch ref, short commit, bad hash, duplicate, drift) |
| `violating/r4-ffi` | R4 fail (own `ffi:` block, unpermitted `allow_ffi`) |
| `violating/r4-source` | R4 fail (`extern` and `@export` in source, package not allowlisted) |
| `blocked/no-lock` | R3 blocked, exit 2 |

## Local CI

```sh
ci/check.sh
```

Runs `blood check`, `blood test`, builds the CLI, self-checks this repo, and
asserts the exit status of every fixture. No GitHub Actions: the local run and
its output are the verification artifact.
