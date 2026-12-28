# purity

Checks that a Blood project deliverable is pure Blood: only `.blood` application
and test source, dependencies only official Blood packages or our own pure-Blood
repos via `blood pkg add`, a pinned lockfile, and FFI only where the decided
boundary allows it.

Status: pre-alpha, part of the pure-Blood Skaldsaga ecosystem. See the Skaldsaga
handoff for the refactor plan.

## Use

```sh
blood build purity.main -o .blood/purity
.blood/purity path/to/repo          # human report, exit 0 pass / 1 fail / 2 blocked
.blood/purity path/to/repo --json   # machine report
```

Rules R1–R4, the `purity.config.blood` allowlist and the fixtures are described
in [docs/rules.md](docs/rules.md).

## Local CI

```sh
ci/check.sh
```

`blood check`, `blood test`, `blood lint`, build, a self-check of this repo and
every fixture's expected exit status. There is no remote CI; this run is the verification
artifact.

## Layout

- `purity/` — the checker package (`purity.main` is the CLI).
- `fixtures/` — one real repo tree per rule case, pinned by the tests.
- `docs/rules.md` — the rule spec.

`purity` itself has no dependencies: it reads manifests and lockfiles with its
own tolerant literal reader, so the purity check does not depend on trusting the
toolchain it is checking.

License: MIT (see LICENSE).
