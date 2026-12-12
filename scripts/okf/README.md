# OKF validator

`validate.sh` runs the reference validator from the
[Open Knowledge Format](https://github.com/open-knowledge-format/open-knowledge-format) project
(`skills/okf-generate/scripts/validate.py`, Apache-2.0) against `knowledge/`.

Upstream doesn't publish the validator as a package or a GitHub Action. (The PyPI package named `okf` is
unrelated.) So the script downloads `validate.py` from the OKF repo at the commit pinned in `OKF_REF`, and
caches it under `~/.cache/okf-validate/<commit>/`. A commit SHA can't change, so a pinned fetch always gets
the same file. Renovate opens a PR when upstream `main` moves (custom `git-refs` manager in `.renovaterc.json5`).

## Usage

The validator needs Python 3.9+ with PyYAML; the repo's uv environment needs 3.12+. `uv sync` installs it into `.venv` from the root `pyproject.toml` and `uv.lock`.

```bash
scripts/okf/validate.sh
```

That runs `validate.py knowledge/ --strict`, where `--strict` fails on warnings as well as errors. Any arguments
you pass replace the defaults, for example `scripts/okf/validate.sh knowledge/ --json`.

CI runs the same script on every PR that touches `knowledge/` (`.github/workflows/okf-validate.yaml`).

## Human verification before merge

`verify.py` enforces and records the owner's sign-off on concepts a PR changes. Why:
`knowledge/decisions/2026-12-11-merge-to-main-counts-as-verification.md`; how: `knowledge/okf/trust.md`.

```bash
uv run scripts/okf/verify.py check                                   # what CI runs: fails on unverified changed concepts
uv run scripts/okf/verify.py stamp --actor gorlins --at <sign-off>   # record the owner's sign-off on this branch
```
