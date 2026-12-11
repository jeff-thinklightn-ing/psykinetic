# Builds and publishes a Windows client release.
#   tools\release_client.ps1                 bumps the patch number in version.txt
#   tools\release_client.ps1 -Version 0.2.0  releases exactly that version
#
# Order of work, so a missing tool never leaves a half-done release:
#   1. checks: Godot runs, the Windows export templates are installed, the
#      tree is clean, this commit has origin's main in it, the tag is free
#      on origin too; tools\sound_sync.ps1 copies in the sound takes kept
#      outside the repo, or stops the release (nothing tracked touched yet)
#   2. write version.txt, export the "Windows Client" preset to build\client\,
#      bundle launch.bat, update.ps1, settings.example.cfg, README.txt,
#      version.txt, THIRD_PARTY.md (the credits) and the fonts' OFL texts, zip to build\psykinetic-client-v<version>.zip
#      (a failure here puts version.txt back)
#   3. commit "Release v<version>" and tag it
#   4. with gh: push the commit to main and the tag, create the GitHub
#      release with the notes step 1 chose; without gh: print
#      the manual steps
# The notes (decision 324 amended (1), tools\release_notes.ps1): -NotesFile's
# file when given, else CHANGELOG.md's '## v<version>' section; with neither the
# release stops among its checks, before anything is touched, since the top
# section is '## Unreleased', whose lines are held (v0.1.248 shipped no section).
# A release always lands on main, from main or from any branch or worktree
# (the perf worktree's branch, say): its commit goes to origin's main as a
# fast-forward, so rebase onto origin/main first; a release another session
# pushed meanwhile makes the push fail, not overwrite.
# -Hotfix (Jeff, 2026-10-23: v0.1.170, a client-only fix while main ran a
# protocol ahead of the box): a release from a branch off the last release's
# tag, not from main. It skips the origin/main check, and its commit goes to
# origin's hotfix/<tag> branch, not main; main takes the CHANGELOG section
# and version.txt afterwards, so its next release is numbered past it.
# Nothing in the zip carries a token or address.
param(
	[string]$Version = '',
	[switch]$Hotfix,
	[string]$NotesFile = ''
)
$ErrorActionPreference = 'Stop'

$root = Split-Path $PSScriptRoot -Parent
. (Join-Path $PSScriptRoot '..\tests\godot_log.ps1')  # Its logs in build/logs (decision 664).
Set-Location $root

function Fail($message) {
	Write-Error $message
	exit 1
}

# --- 1. checks ----------------------------------------------------------------
$godot = if ($env:GODOT_PATH) { $env:GODOT_PATH } else { 'godot' }
if ($godot -match '\.exe$' -and $godot -notmatch '_console\.exe$') {
	$console = $godot -replace '\.exe$', '_console.exe'
	if (Test-Path $console) { $godot = $console }
}
if (-not (Get-Command $godot -ErrorAction SilentlyContinue)) {
	Fail "Godot not found at '$godot'. Set GODOT_PATH to the Godot 4.7.2 editor exe."
}
$godotVersion = (& $godot --version 2>$null | Select-Object -Last 1)
if (-not $godotVersion -or $godotVersion -notmatch '^(\d+\.\d+\.\d+\.[a-z0-9]+)') {
	Fail "could not read Godot's version from '$godot' (got '$godotVersion')"
}
$templateDir = Join-Path $env:APPDATA "Godot\export_templates\$($Matches[1])"
$template = Join-Path $templateDir 'windows_release_x86_64.exe'
if (-not (Test-Path $template)) {
	Fail "Windows export template missing: $template. In the editor: Editor > Manage Export Templates > Download."
}

if (git status --porcelain) {
	Fail 'the working tree is not clean; commit or stash first'
}
# Releases land on origin's main (step 4): this commit must have it in it,
# and the tag must be free there too. (git reports on stderr; under 'Stop'
# that would abort, as at the push.)
$ErrorActionPreference = 'Continue'
git fetch -q origin main --tags
if ($LASTEXITCODE -ne 0) { Fail 'git fetch origin failed' }
if (-not $Hotfix) {
	git merge-base --is-ancestor origin/main HEAD
	if ($LASTEXITCODE -ne 0) { Fail 'this commit does not have origin/main in it: rebase onto origin/main first' }
}
$ErrorActionPreference = 'Stop'
$current = (Get-Content version.txt -Raw).Trim()
if ($Version -eq '') {
	$parts = $current.Split('.')
	if ($parts.Count -ne 3) { Fail "version.txt holds '$current', expected x.y.z" }
	$Version = '{0}.{1}.{2}' -f $parts[0], $parts[1], ([int]$parts[2] + 1)
}
if ($Version -notmatch '^\d+\.\d+\.\d+$') { Fail "version must be x.y.z, got '$Version'" }
$tag = "v$Version"
if (git tag -l $tag) { Fail "tag $tag already exists" }
$notes = New-TemporaryFile
& (Join-Path $PSScriptRoot 'release_notes.ps1') -Changelog (Join-Path $root 'CHANGELOG.md') -Tag $tag -OutFile $notes.FullName -NotesFile $NotesFile
if ($LASTEXITCODE -ne 0) {
	Remove-Item $notes -ErrorAction SilentlyContinue
	Fail 'no release notes (above): nothing was touched'
}
Write-Output "Godot $godotVersion, templates in $templateDir, releasing $current -> $Version"

# Sound takes kept outside the repo (decision 268): every one takes.json lists is copied
# in and checked, or the release stops here, before anything is touched.
$env:GODOT_PATH = $godot
& (Join-Path $PSScriptRoot 'sound_sync.ps1')
if ($LASTEXITCODE -ne 0) { Fail 'sound_sync failed (above): the release would ship placeholders for those sounds' }

# --- 2. build -----------------------------------------------------------------
$out = Join-Path $root 'build\client'
$zip = Join-Path $root "build\psykinetic-client-$tag.zip"
Set-Content version.txt "$Version`n" -Encoding ascii -NoNewline
try {
	if (Test-Path $out) { Remove-Item $out -Recurse -Force }
	New-Item -ItemType Directory -Force $out | Out-Null

	# Godot reports warnings (a file's metadata, say) on stderr; under 'Stop'
	# the first one would end the release. The exit code and the exe decide.
	$ErrorActionPreference = 'Continue'
	# The export is a heavy job (decision 394): it waits at the gate for memory, held while it runs.
	$gate = Join-Path $root 'tools\heavy_job.py'
	$tree = Split-Path $root -Leaf
	& python $gate take $tree godot_export --pid $PID
	if ($LASTEXITCODE -ne 0) { $ErrorActionPreference = 'Stop'; throw 'the heavy-job gate refused the export' }
	try {
		& $godot --log-file (Get-GodotLog 'release_export') --headless --path $root --export-release 'Windows Client' (Join-Path $out 'psykinetic.exe') 2>&1 |
			ForEach-Object { "$_" } | Where-Object { $_ -match 'ERROR|WARNING' } | Write-Output
		$exported = $LASTEXITCODE
	} finally {
		& python $gate release $tree godot_export | Out-Null
	}
	$ErrorActionPreference = 'Stop'
	if ($exported -ne 0 -or -not (Test-Path (Join-Path $out 'psykinetic.exe'))) {
		throw 'export failed'
	}
	foreach ($name in 'launch.bat', 'update.ps1', 'settings.example.cfg', 'README.txt') {
		Copy-Item (Join-Path $root "client\$name") $out
	}
	Copy-Item (Join-Path $root 'version.txt') $out
	# The credits ship with the game: CC BY sounds (decision 361) need their makers named.
	Copy-Item (Join-Path $root 'THIRD_PARTY.md') $out
	# The OFL fonts (decision 401) travel with their licence text.
	Get-ChildItem (Join-Path $root 'art\fonts') -Filter 'OFL-*.txt' | Copy-Item -Destination $out

	# Nothing player-specific goes in the zip.
	if (Test-Path (Join-Path $out 'settings.cfg')) { Remove-Item (Join-Path $out 'settings.cfg') }
	$leak = Get-ChildItem $out -File -Include '*.bat', '*.ps1', '*.cfg', '*.txt', '*.md' -Recurse |
		Select-String -Pattern '^token=(?!paste-the-token-here)' | Select-Object -First 1
	if ($leak) { throw "a token value is in $($leak.Filename); refusing to zip" }

	if (Test-Path $zip) { Remove-Item $zip }
	Compress-Archive -Path (Join-Path $out '*') -DestinationPath $zip
} catch {
	git checkout -- version.txt
	Fail "$($_.Exception.Message); version.txt restored, nothing committed"
}
Write-Output "zipped $zip"

# --- 3. commit and tag --------------------------------------------------------
git add version.txt
git commit -q -m "Release $tag"
git tag $tag
Write-Output "committed and tagged $tag"

# --- 4. release ---------------------------------------------------------------
# The notes step 1 wrote ($notes). A cut keeps '## Unreleased' above '## <tag>',
# so a tree rebasing after it still adds its bullets under Unreleased (decision 324).

if (Get-Command gh -ErrorAction SilentlyContinue) {
	# git and gh report progress on stderr; under 'Stop' that would abort a
	# push that succeeded. Only the exit codes matter here.
	$ErrorActionPreference = 'Continue'
	if ($Hotfix) {
		git push origin "HEAD:refs/heads/hotfix/$tag"
		if ($LASTEXITCODE -ne 0) { Fail "git push origin HEAD:hotfix/$tag failed" }
	} else {
		git push origin HEAD:main
		if ($LASTEXITCODE -ne 0) { Fail 'git push origin HEAD:main failed (main moved on? rebase onto origin/main and release again)' }
	}
	git push origin $tag
	if ($LASTEXITCODE -ne 0) { Fail "git push origin $tag failed" }
	gh release create $tag $zip --title $tag --notes-file $notes
	if ($LASTEXITCODE -ne 0) { Fail 'gh release create failed' }
	$ErrorActionPreference = 'Stop'
	Write-Output "released $tag"
} else {
	Write-Output ''
	Write-Output 'gh is not installed. To publish by hand:'
	Write-Output "  git push origin HEAD:main && git push origin $tag"
	Write-Output "  then on GitHub: Releases > Draft a new release > tag $tag, title $tag,"
	Write-Output "  attach $zip, and paste the notes from $notes"
	# Kept: the line above names it.
	exit 0
}
Remove-Item $notes -ErrorAction SilentlyContinue
exit 0
