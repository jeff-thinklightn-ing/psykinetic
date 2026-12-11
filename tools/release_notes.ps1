# The release notes for a client release (decision 324 amended (1)), written to -OutFile.
#   -NotesFile given: that file, as it is (it must hold at least one non-blank line).
#   else: CHANGELOG.md's '## <tag>' section, without its heading.
#   else: stop (exit 1). The top section is '## Unreleased', whose lines are held until a
#   cut ships them; publishing it would announce what was held (v0.1.248, 12-10).
# tools\release_client.ps1 calls it among its checks, before anything is touched.
param(
	[Parameter(Mandatory = $true)][string]$Changelog,
	[Parameter(Mandatory = $true)][string]$Tag,
	[Parameter(Mandatory = $true)][string]$OutFile,
	[string]$NotesFile = ''
)
$ErrorActionPreference = 'Stop'

if ($NotesFile -ne '') {
	if (-not (Test-Path -LiteralPath $NotesFile -PathType Leaf)) {
		Write-Output "release notes: -NotesFile '$NotesFile' is not a file"
		exit 1
	}
	if (-not (Get-Content -LiteralPath $NotesFile | Where-Object { $_.Trim() -ne '' })) {
		Write-Output "release notes: -NotesFile '$NotesFile' holds no line"
		exit 1
	}
	Copy-Item -LiteralPath $NotesFile -Destination $OutFile -Force
	Write-Output "release notes: from $NotesFile"
	exit 0
}

$lines = @(Get-Content -LiteralPath $Changelog)
$headings = @($lines | Select-String -Pattern '^## ')
$at = -1
for ($i = 0; $i -lt $headings.Count; $i++) {
	if ($headings[$i].Line -match "^## $([regex]::Escape($Tag))\b") { $at = $i; break }
}
if ($at -lt 0) {
	Write-Output "release notes: CHANGELOG.md has no '## $Tag' section and no -NotesFile was given: the top section is '## Unreleased', held lines, never the notes. Cut the section, or pass -NotesFile <file>."
	exit 1
}
# LineNumber is 1-based: $lines[$start] is the line after the heading, $lines[$end - 2]
# the line before the next heading.
$start = $headings[$at].LineNumber
$end = if ($headings.Count -gt $at + 1) { $headings[$at + 1].LineNumber } else { $null }
if ($end) { $body = if ($end - 2 -ge $start) { $lines[$start..($end - 2)] } else { @() } }
else { $body = if ($lines.Count - 1 -ge $start) { $lines[$start..($lines.Count - 1)] } else { @() } }
if (-not ($body | Where-Object { $_.Trim() -ne '' })) {
	Write-Output "release notes: the '## $Tag' section holds no line; pass -NotesFile <file>"
	exit 1
}
$body | Set-Content $OutFile
Write-Output "release notes: CHANGELOG.md's '## $Tag' section"
exit 0
