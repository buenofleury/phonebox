<#
.SYNOPSIS
  Applies the PC Monitor skin to a PhoneBox working copy, before it is built.

.DESCRIPTION
  The skin never lives in PhoneBox's own files in git: this script changes the working copy only, so a new PhoneBox
  version merges without conflicts. Two kinds of change:
    - skin/files/**   copied over the same path in the repository (icons, manifest, fonts, the skin's stylesheet);
    - skin/edits.json exact text replacements, each with an anchor that must occur exactly 'count' times.
  Running it twice changes nothing the second time. If PhoneBox changed an anchor, it stops and names the edit
  instead of building a half-skinned agent.

  Works in Windows PowerShell 5.1 and PowerShell 7 (Windows and Linux). Keep this file ASCII.

.PARAMETER Check
  Only verify that every anchor and every replaced file is still there (or already skinned). Writes nothing.

.PARAMETER Reset
  Undo the skin in this working copy: restore PhoneBox's files from git and delete the files the skin added.
#>
[CmdletBinding()]
param([switch]$Check, [switch]$Reset)

$ErrorActionPreference = 'Stop'
$skin = $PSScriptRoot
$root = Split-Path -Parent $skin
$filesDir = Join-Path $skin 'files'
$utf8 = New-Object System.Text.UTF8Encoding $false

function Get-RelPath([string]$full) { $full.Substring($filesDir.Length + 1).Replace('\', '/') }
function Test-Tracked([string]$rel) {
  # plain ls-files prints nothing for an untracked path (no stderr, which 5.1 would turn into an error)
  $hit = & git -C $root ls-files -- $rel
  return [bool]$hit
}
function Get-Count([string]$text, [string]$what) {
  if ($what.Length -eq 0) { return 0 }
  $n = 0; $i = 0
  while (($i = $text.IndexOf($what, $i, [System.StringComparison]::Ordinal)) -ge 0) { $n++; $i += $what.Length }
  return $n
}

$skinFiles = @(Get-ChildItem -Path $filesDir -Recurse -File | ForEach-Object { Get-RelPath $_.FullName })
$spec = [System.IO.File]::ReadAllText((Join-Path $skin 'edits.json'), $utf8) | ConvertFrom-Json
$edits = @($spec.edits)

if ($Reset) {
  $restore = @($edits | ForEach-Object { $_.file }) + $skinFiles | Sort-Object -Unique
  foreach ($rel in $restore) {
    if (Test-Tracked $rel) { & git -C $root checkout -- $rel; if ($LASTEXITCODE) { throw "git checkout failed: $rel" } }
    else {
      $p = Join-Path $root $rel
      if (Test-Path -LiteralPath $p) { Remove-Item -LiteralPath $p -Force }
    }
  }
  Write-Host "skin removed: $($restore.Count) files restored or deleted"
  exit 0
}

$problems = New-Object System.Collections.Generic.List[string]

# 1. files copied over the repository: a replaced file must still exist upstream, or PhoneBox renamed it
$copied = 0; $added = 0
foreach ($rel in $skinFiles) {
  $dest = Join-Path $root $rel
  $tracked = Test-Tracked $rel
  if ($tracked) { $copied++ } else { $added++ }
  $dir = Split-Path -Parent $dest
  if (-not (Test-Path -LiteralPath $dir)) { $problems.Add("folder missing for ${rel}: PhoneBox moved it"); continue }
  if (-not $Check) { Copy-Item -LiteralPath (Join-Path $filesDir $rel) -Destination $dest -Force }
}

# 2. anchored text edits, grouped by file so each file is read and written once
$applied = 0; $already = 0
foreach ($group in ($edits | Group-Object -Property file)) {
  $path = Join-Path $root $group.Name
  if (-not (Test-Path -LiteralPath $path)) { $problems.Add("$($group.Name): file not found"); continue }
  $bytes = [System.IO.File]::ReadAllBytes($path)
  $bom = $bytes.Length -ge 3 -and $bytes[0] -eq 0xEF -and $bytes[1] -eq 0xBB -and $bytes[2] -eq 0xBF
  $text = $utf8.GetString($bytes, $(if ($bom) { 3 } else { 0 }), $bytes.Length - $(if ($bom) { 3 } else { 0 }))
  $changed = $false
  # edits.json writes line breaks as \n; a working copy checked out with CRLF (git's autocrlf on Windows) gets them as \r\n
  $crlf = $text.Contains("`r`n")
  foreach ($e in $group.Group) {
    $want = [int]$e.count
    $find = $e.find; $repl = $e.replace
    if ($crlf) { $find = $find.Replace("`r`n", "`n").Replace("`n", "`r`n"); $repl = $repl.Replace("`r`n", "`n").Replace("`n", "`r`n") }
    $nFind = Get-Count $text $find
    $nRepl = Get-Count $text $repl
    $inside = if ($repl.Contains($find)) { $nRepl } else { 0 }
    if ($nRepl -eq $want -and ($nFind - $inside) -eq 0) { $already++; continue }
    if ($nFind -eq $want -and $nRepl -eq 0) {
      $text = $text.Replace($find, $repl); $changed = $true; $applied++; continue
    }
    $problems.Add("$($group.Name) [$($e.why)]: anchor found $nFind time(s), expected $want; skinned text found $nRepl time(s)")
  }
  if ($changed -and -not $Check) {
    $out = $utf8.GetBytes($text)
    if ($bom) { $out = [byte[]](0xEF, 0xBB, 0xBF) + $out }
    [System.IO.File]::WriteAllBytes($path, $out)
  }
}

if ($problems.Count) {
  Write-Host "skin: $($problems.Count) problem(s); nothing should be built from this working copy:"
  $problems | ForEach-Object { Write-Host "  - $_" }
  exit 1
}

$verb = if ($Check) { 'would apply' } else { 'applied' }
Write-Host "skin ok: $copied files replaced, $added files added; edits $verb $applied, already in place $already (of $($edits.Count))"
exit 0
