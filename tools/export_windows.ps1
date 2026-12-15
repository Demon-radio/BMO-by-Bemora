# Requires: Godot 4.3 + matching Windows export templates installed.
# Usage (from this folder or the project root): .\tools\export_windows.ps1
param(
  [string]$CodeSigningThumbprint = "",
  [string]$TimestampServer = "http://timestamp.digicert.com"
)
$ErrorActionPreference = "Stop"
$projectDir = Split-Path -Parent $PSScriptRoot
$parentDir = Split-Path -Parent $projectDir
$appVersion = (Get-Content -LiteralPath (Join-Path $projectDir "VERSION") -Raw).Trim()
if ($appVersion -notmatch '^\d+\.\d+\.\d+(?:[-+][0-9A-Za-z.-]+)?$') {
  throw "VERSION must contain a semantic version such as 1.0.0; found '$appVersion'."
}
$presetContents = Get-Content -LiteralPath (Join-Path $projectDir "export_presets.cfg") -Raw
foreach ($setting in @("application/file_version", "application/product_version")) {
  $expectedSetting = $setting + '="' + $appVersion + '"'
  if ($presetContents -notmatch [regex]::Escape($expectedSetting)) {
    throw "VERSION '$appVersion' does not match '$setting' in export_presets.cfg."
  }
}
$preset = "Windows Desktop"
$outDir = Join-Path $parentDir "BMO-by-Bemora-Release"
$outExe = Join-Path $outDir "BMO-by-Bemora.exe"
$outPck = Join-Path $outDir "BMO-by-Bemora.pck"
$outReadme = Join-Path $outDir "README.txt"
$outSums = Join-Path $outDir "SHA256SUMS.txt"
$outZip = Join-Path $parentDir "BMO-by-Bemora-Windows-x64.zip"
$outZipHash = "$outZip.sha256"
$runId = [guid]::NewGuid().ToString("N")
$stageDir = Join-Path $parentDir ".BMO-by-Bemora-Release.staging-$runId"
$stageExe = Join-Path $stageDir "BMO-by-Bemora.exe"
$stagePck = Join-Path $stageDir "BMO-by-Bemora.pck"
$stageReadme = Join-Path $stageDir "README.txt"
$stageSums = Join-Path $stageDir "SHA256SUMS.txt"
$stageZip = Join-Path $parentDir ".BMO-by-Bemora-Windows-x64.staging-$runId.zip"
$stageZipHash = "$stageZip.sha256"
$backupDir = Join-Path $parentDir ".BMO-by-Bemora-Release.backup-$runId"
$godotCommand = Get-Command godot -ErrorAction SilentlyContinue
$godot = if ($godotCommand) { $godotCommand.Source } else { $null }
if (-not $godot) {
  $candidates = @(
    "C:\Program Files\Godot\Godot_v4.3-stable_win64.exe",
    "C:\Program Files (x86)\Godot\Godot_v4.3-stable_win64.exe"
  )
  foreach ($candidate in $candidates) {
    if (Test-Path -LiteralPath $candidate) {
      $godot = $candidate
      break
    }
  }
}
if (-not $godot) {
  throw "Godot 4.3 was not found. Install Godot 4.3 and add it to PATH, then re-run."
}
$engineVersion = (& $godot --version 2>&1 | Select-Object -First 1).ToString().Trim()
if ($LASTEXITCODE -ne 0) {
  throw "Could not read the Godot version from '$godot'."
}
if ($engineVersion -notmatch '^4\.3(?:\.|$)') {
  throw "This project release is pinned to Godot 4.3; found '$engineVersion'. Install Godot 4.3 and matching export templates."
}
New-Item -ItemType Directory -Force -Path $stageDir | Out-Null
New-Item -ItemType Directory -Force -Path $outDir | Out-Null
New-Item -ItemType Directory -Force -Path $backupDir | Out-Null
$destinations = @(
  @{ Source = $stageExe; Destination = $outExe },
  @{ Source = $stagePck; Destination = $outPck },
  @{ Source = $stageReadme; Destination = $outReadme },
  @{ Source = $stageSums; Destination = $outSums },
  @{ Source = $stageZip; Destination = $outZip },
  @{ Source = $stageZipHash; Destination = $outZipHash }
)
$backedUp = @()
$installed = @()
$committed = $false
try {
  Write-Host "Exporting '$preset' with Godot $engineVersion ..."
  & $godot --headless --path $projectDir --export-release $preset $stageExe
  $exportExitCode = $LASTEXITCODE
  if ($exportExitCode -ne 0) {
    throw "Godot export failed with exit code $exportExitCode. Check that the Godot 4.3 export templates are installed."
  }
  foreach ($artifact in @($stageExe, $stagePck)) {
    if (-not (Test-Path -LiteralPath $artifact -PathType Leaf)) {
      throw "Export completed without the required artifact: $artifact"
    }
    if ((Get-Item -LiteralPath $artifact).Length -le 0) {
      throw "Export produced an empty artifact: $artifact"
    }
  }
  if ($CodeSigningThumbprint) {
    $thumbprint = $CodeSigningThumbprint -replace '\s', ''
    $certificatePath = "Cert:\CurrentUser\My\$thumbprint"
    $certificate = Get-Item -LiteralPath $certificatePath -ErrorAction SilentlyContinue
    if (-not $certificate) {
      throw "Code-signing certificate '$thumbprint' was not found in CurrentUser\My."
    }
    if (-not $certificate.HasPrivateKey) {
      throw "Code-signing certificate '$thumbprint' does not have an accessible private key."
    }
    $codeSigningOid = "1.3.6.1.5.5.7.3.3"
    $hasCodeSigningUsage = $certificate.EnhancedKeyUsageList |
      Where-Object { $_.ObjectId.Value -eq $codeSigningOid }
    if (-not $hasCodeSigningUsage) {
      throw "Certificate '$thumbprint' is not authorized for code signing."
    }
    $signature = Set-AuthenticodeSignature -FilePath $stageExe -Certificate $certificate `
      -TimestampServer $TimestampServer
    if ($signature.Status -ne "Valid") {
      throw "Authenticode signing failed: $($signature.StatusMessage)"
    }
    $verifiedSignature = Get-AuthenticodeSignature -FilePath $stageExe
    if ($verifiedSignature.Status -ne "Valid") {
      throw "Signed executable failed verification: $($verifiedSignature.StatusMessage)"
    }
  }
  @"
BMO by Bemora — Windows x64 — version $appVersion

Install: extract this archive to a folder and run BMO-by-Bemora.exe.
The .pck file must remain beside the executable.

Controls
- Right-click BMO: open controls and settings.
- Left-click: pick up or put down.
- Shift + left-click: pet.
- Use Help & About in the menu for the full quick guide.

Preferences are saved locally on this device. Include only audio recordings
whose distribution is covered by the applicable license. See SHA256SUMS.txt
to verify the executable and data package.
"@ | Set-Content -LiteralPath $stageReadme -Encoding UTF8
  $hashLines = Get-FileHash -Algorithm SHA256 -LiteralPath $stageExe, $stagePck, $stageReadme |
    ForEach-Object { "{0}  {1}" -f $_.Hash.ToLowerInvariant(), [IO.Path]::GetFileName($_.Path) }
  $hashLines | Set-Content -LiteralPath $stageSums -Encoding ASCII
  Compress-Archive -Path (Join-Path $stageDir "*") -DestinationPath $stageZip -CompressionLevel Optimal
  if (-not (Test-Path -LiteralPath $stageZip -PathType Leaf) -or (Get-Item -LiteralPath $stageZip).Length -le 0) {
    throw "Release ZIP could not be created or is empty."
  }
  $zipHash = Get-FileHash -Algorithm SHA256 -LiteralPath $stageZip
  ("{0}  {1}" -f $zipHash.Hash.ToLowerInvariant(), [IO.Path]::GetFileName($outZip)) |
    Set-Content -LiteralPath $stageZipHash -Encoding ASCII

  # Back up only the known product artifacts. Other files in the output folder stay untouched.
  foreach ($item in $destinations) {
    $destination = $item.Destination
    if (Test-Path -LiteralPath $destination -PathType Leaf) {
      $backupPath = Join-Path $backupDir ([IO.Path]::GetFileName($destination))
      Move-Item -LiteralPath $destination -Destination $backupPath
      $backedUp += $item
    }
  }
  foreach ($item in $destinations) {
    Move-Item -LiteralPath $item.Source -Destination $item.Destination
    $installed += $item.Destination
  }
  $committed = $true
  Write-Host "Verified release package:"
  Get-Item -LiteralPath $outExe, $outPck, $outReadme, $outSums, $outZip, $outZipHash |
    Format-Table Name, Length -AutoSize
  Write-Host "Output folder: $outDir"
  Write-Host "Archive: $outZip"
}
catch {
  foreach ($path in $installed) {
    if (Test-Path -LiteralPath $path -PathType Leaf) {
      Remove-Item -LiteralPath $path -Force
    }
  }
  foreach ($item in $backedUp) {
    $backupPath = Join-Path $backupDir ([IO.Path]::GetFileName($item.Destination))
    if (Test-Path -LiteralPath $backupPath -PathType Leaf) {
      Move-Item -LiteralPath $backupPath -Destination $item.Destination -Force
    }
  }
  throw
}
finally {
  if (Test-Path -LiteralPath $stageDir) {
    Remove-Item -LiteralPath $stageDir -Recurse -Force
  }
  if (Test-Path -LiteralPath $stageZip) {
    Remove-Item -LiteralPath $stageZip -Force
  }
  if (Test-Path -LiteralPath $stageZipHash) {
    Remove-Item -LiteralPath $stageZipHash -Force
  }
  if ($committed -and (Test-Path -LiteralPath $backupDir)) {
    Remove-Item -LiteralPath $backupDir -Recurse -Force
  }
  elseif (-not (Get-ChildItem -LiteralPath $backupDir -Force -ErrorAction SilentlyContinue | Select-Object -First 1)) {
    Remove-Item -LiteralPath $backupDir -Force -ErrorAction SilentlyContinue
  }
}
