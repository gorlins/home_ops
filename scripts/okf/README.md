# OKF validator

`validate.py` is the reference validator from the
[Open Knowledge Format](https://github.com/open-knowledge-format/open-knowledge-format) project
(`skills/okf-generate/scripts/validate.py`), vendored unchanged. It is licensed under Apache-2.0
(see the header in the file).

- Upstream: `main` as of 2026-11-30, spec v0.3
- sha256: `7f92df7d6a2118a5b7e5c388aa97de48f6ad31b942abc9e2fc7d344830661f49`

To update it, copy the new upstream file over this one and update the date and checksum above.

## Usage

Needs Python 3.9+ and PyYAML.

```bash
python3 scripts/okf/validate.py knowledge/ --strict
```

CI runs the same command on every PR that touches `knowledge/` (`.github/workflows/okf-validate.yaml`).
`--strict` fails the run on warnings as well as errors.
