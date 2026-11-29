# CSV export formatting (PRD §11)

Core CSV write helpers live in the **export** section of `Sapwood.ps1`. They are independent of the save dialog and UI snapshot assembly (task 38+). Callers pass row data and optional metadata; **`Write-CsvFile`** emits the on-disk bytes.

## Encoding and line endings

**`Write-CsvFile -Path -Rows`** writes:

- **UTF-8 with BOM** (`EF BB BF`) via `[System.Text.UTF8Encoding]::new($true)` so Excel detects Unicode paths correctly.
- **CRLF** (`\r\n`) between every line, including comment preamble and data rows.

## Cell formatting

**`Format-CsvCell`** prepares one field value for a CSV row:

1. **Formula-safe prefix (export only):** If the first character is `=`, `+`, `-`, `@`, tab, or carriage return, prefix the cell with a single `'` (internal paths and models are unchanged). Detection is **`Test-SapwoodCsvCellNeedsFormulaPrefix`**.
2. **RFC-style quoting:** Wrap the cell in double quotes when it contains comma, double quote, CR, or LF; internal `"` become `""`.

**`Format-SapwoodCsvRowLine -Cells`** joins formatted cells with commas and appends CRLF.

## Timestamps

**`Format-SapwoodCsvTimestampFromUtcTicks -TimestampUtcTicks`** converts UTC `DateTime` ticks to **ISO 8601 with local offset** (`yyyy-MM-ddTHH:mm:ss.fffffffzzz`, e.g. `2024-06-01T14:00:00.0000000+02:00`). Invalid or non-positive ticks return an empty string.

## Metadata preamble

**`Write-CsvFile`** accepts optional **`-CommentLines`** (strings, auto-prefixed with `#` when missing) and **`-Metadata`** (hashtable). When `-Metadata` is set, **`New-SapwoodCsvExportMetadataCommentLines`** appends standard `# Key: value` comment lines before data rows:

| Key | Comment line |
|-----|----------------|
| (always) | `# Sapwood CSV export` |
| `AllocationCapabilityStatus` or runtime default | `# AllocationCapability: …` via **`Get-AllocationCapability`** when omitted |
| `IsPartialResults` or derived from `ScanState` | `# PartialResults: true/false` |
| `IsIssuesSampleTruncated` | `# IssuesSampleTruncated: …` when present |
| (always) | `# AccountingPolicy: …` from **`Get-SapwoodCsvAccountingPolicyExportText`** |
| `ScanId`, `RootPath`, `ExportScope` | Optional `# …` lines when provided |
| `ExtensionsScopeLabel` | `# ExtensionsScope: …` when Extensions CSV export supplies the tab scope label |
| `ScanIdentity` | `# ScanIdentity: DOMAIN\user` when UI snapshot captured identity (see `docs/technical/scan-identity.md`) |
| `ScanStartedUtcTicks`, `ScanFinishedUtcTicks` | `# ScanStartedUtc:` / `# ScanFinishedUtc:` (ISO 8601) when worker ticks are positive |
| `ScanState` | `# ScanState: …` via **`Format-SapwoodScanStateExportLabel`** |
| `ExportTimestampUtcTicks` | `# ExportedAt: …` (ISO 8601) when ticks are valid |

Partial scan states (`Cancelling`, `CancelledPartial`, `FailedPartial`) set **`PartialResults: true`** when `IsPartialResults` is omitted but `ScanState` is supplied (**`Test-SapwoodScanStateIndicatesPartialResults`**).

Optional **`-MetadataRows`** writes additional two-column (or wider) CSV rows between the comment block and **`-Rows`**, each through the same cell formatter.

## Tests

**`tests/CsvFormat.Tests.ps1`** (Pester): BOM bytes, CRLF-only newlines, Unicode round-trip, `'=cmd` formula prefix, comma/quote escaping, and metadata comment lines.
