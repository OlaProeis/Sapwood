# Single-script structure (`Sapwood.ps1`)

Sapwood ships as one production script at the repository root. Later milestones add behavior inside fixed comment-delimited sections so scanning, UI, and export stay in predictable places.

## Launch

```text
pwsh.exe -NoProfile -STA -File .\Sapwood.ps1
```

The same line is documented in a comment at the top of `Sapwood.ps1`. STA is required for the WPF UI path; `Invoke-SapwoodPreflight` verifies apartment state before UI or workers start (see `docs/technical/preflight.md`).

Headless tests omit `-STA`:

```text
pwsh.exe -NoProfile -File .\Sapwood.ps1 -Headless -RootPath <path>
```

See `docs/technical/headless-scan.md`.

## Script parameters

| Parameter | Default | Purpose |
|-----------|---------|---------|
| `-MaxFileRecords` | `2000000` | Hard cap on retained file records during a scan |
| `-MaxWorkingSetMiB` | `1536` | Working-set guard sampled during scan batches |
| `-Headless` | off | Run scan without WPF; emit JSON summary on stdout |
| `-RootPath` | (none) | Scan root; required with `-Headless` or `SAPWOOD_TEST=1` |
| `-SnapshotPath` | (none) | With explicit `-Headless`, write a `.fsnap` after traversal |
| `-KeywordFile` | (none) | With `-Headless`, match a keyword list against scanned names and add a `keywords` block to the JSON |

`-MaxFileRecords` and `-MaxWorkingSetMiB` use `[ValidateRange(1, …)]` so invalid caps fail at bind time.

## Section map (PRD §12)

Sections are marked with `# Section: <name>` headers. Implementation for each area lands under its section only:

1. requirements/preflight
2. constants and data contracts
3. scan-worker scriptblock
4. aggregation
5. queues/cancellation
6. WPF XAML
7. UI construction
8. event handlers
9. keyword search and discovery (names only; no file contents)
10. export
11. shutdown
12. entry point

The entry point is `Invoke-SapwoodEntryPoint`, invoked at the end of the script. It runs headless scan output when `-Headless` or `SAPWOOD_TEST=1`; otherwise preflight and `Invoke-SapwoodGuiEntryPoint` (`Application.Run` on the parsed main window). See `docs/technical/ui-shell-boot.md`.

## Verification (pytest)

Skeleton coverage lives in `tests/test_task01_skeleton.py`: section headers, the launch comment, parameter defaults, and a PowerShell parser check (`ParseFile` with zero errors). From the repo root, `python -m pytest` runs the suite.
