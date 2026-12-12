#!/usr/bin/env pwsh
# Installs or updates pike on Windows: downloads the latest release for this
# machine, checks it against the release's checksums, and writes a `pike.cmd`
# shim onto the chosen directory.
#
#   powershell -c "irm https://github.com/voidwarriorchan/pike/releases/latest/download/install.ps1 | iex"
#
# `pike update` runs this same script from the latest release.
#
#   PIKE_RELEASE_URL    where the release's files are (a mirror, or a directory as file://)
#   PIKE_INSTALL_DIR    where versions are kept; default %LOCALAPPDATA%\pike
#   PIKE_BIN_DIR        where the pike.cmd shim goes; default %LOCALAPPDATA%\pike\bin
#   PIKE_INSTALL_FORCE  set to 1 to install again over the same version
Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"
$ProgressPreference = "SilentlyContinue"
try {
  [Net.ServicePointManager]::SecurityProtocol =
    [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
} catch {
  # An older PowerShell that already negotiates TLS 1.2 needs nothing here.
}

$ReleaseUrl =
  if ($env:PIKE_RELEASE_URL) {
    $env:PIKE_RELEASE_URL.TrimEnd("/")
  } else {
    "https://github.com/voidwarriorchan/pike/releases/latest/download"
  }
$LocalAppData = [Environment]::GetFolderPath("LocalApplicationData")
$SystemRoot =
  if ($env:SystemRoot) {
    $env:SystemRoot
  } else {
    "C:\Windows"
  }
$InstallDir =
  if ($env:PIKE_INSTALL_DIR) {
    $env:PIKE_INSTALL_DIR
  } else {
    Join-Path $LocalAppData "pike"
  }
$BinDir =
  if ($env:PIKE_BIN_DIR) {
    $env:PIKE_BIN_DIR
  } else {
    Join-Path $InstallDir "bin"
  }
$Force = $env:PIKE_INSTALL_FORCE -eq "1"
$InstallDir = [System.IO.Path]::GetFullPath($InstallDir)
$BinDir = [System.IO.Path]::GetFullPath($BinDir)

function Fail([string]$Message) {
  [Console]::Error.WriteLine("pike install: $Message")
  exit 1
}

function Fetch([string]$Url, [string]$Path) {
  if ($Url.StartsWith("file://")) {
    $local = ([Uri]$Url).LocalPath
    if (-not (Test-Path -LiteralPath $local -PathType Leaf)) {
      Fail "could not read $Url"
    }
    Copy-Item -LiteralPath $local -Destination $Path -Force
    return
  }
  try {
    Invoke-WebRequest -UseBasicParsing -Uri $Url -OutFile $Path
  } catch {
    $curl = Join-Path $SystemRoot "System32\curl.exe"
    if (-not (Test-Path -LiteralPath $curl -PathType Leaf)) {
      $curl = "curl.exe"
    }
    & $curl -fsSL $Url -o $Path
    if ($LASTEXITCODE -ne 0) {
      Fail "could not download $Url"
    }
  }
}

$Architecture = $env:PROCESSOR_ARCHITEW6432
if (-not $Architecture) {
  $Architecture = $env:PROCESSOR_ARCHITECTURE
}
switch ($Architecture) {
  "AMD64" { $Arch = "x64" }
  "ARM64" { $Arch = "arm64" }
  default { Fail "no build for $Architecture; the architectures are x64 and arm64" }
}
$Archive = "pike-win32-$Arch.tar.gz"

$Work = Join-Path ([System.IO.Path]::GetTempPath()) "pike-install-$PID"
Remove-Item -Recurse -Force -ErrorAction SilentlyContinue $Work
New-Item -ItemType Directory -Force -Path $Work | Out-Null
try {
  $VersionFile = Join-Path $Work "VERSION"
  Fetch "$ReleaseUrl/VERSION" $VersionFile
  $Version = (Get-Content -Raw -LiteralPath $VersionFile).Trim()
  if ($Version -notmatch "^[0-9A-Za-z.+-]+$") {
    Fail "$ReleaseUrl/VERSION does not hold a version"
  }

  $VersionsDir = Join-Path $InstallDir "versions"
  $Target = Join-Path $VersionsDir $Version
  $Executable = Join-Path $Target "pike.exe"
  if ((Test-Path -LiteralPath $Executable -PathType Leaf) -and (-not $Force)) {
    Write-Host "pike $Version is already installed."
  } else {
    Write-Host "Downloading pike $Version for win32-$Arch..."
    $ArchivePath = Join-Path $Work $Archive
    Fetch "$ReleaseUrl/$Archive" $ArchivePath
    $SumsPath = Join-Path $Work "SHA256SUMS"
    Fetch "$ReleaseUrl/SHA256SUMS" $SumsPath
    $Expected = $null
    foreach ($Line in Get-Content -LiteralPath $SumsPath) {
      $Parts = $Line -split "\s+"
      if (($Parts.Count -ge 2) -and ($Parts[1] -eq $Archive)) {
        $Expected = $Parts[0]
        break
      }
    }
    if (-not $Expected) {
      Fail "SHA256SUMS does not list $Archive"
    }
    $Actual = (Get-FileHash -LiteralPath $ArchivePath -Algorithm SHA256).Hash.ToLowerInvariant()
    if ($Expected.ToLowerInvariant() -ne $Actual) {
      Fail "$Archive does not match its checksum (expected $Expected, got $Actual)"
    }
    $Tar = Join-Path $SystemRoot "System32\tar.exe"
    if (-not (Test-Path -LiteralPath $Tar -PathType Leaf)) {
      Fail "Windows 10 version 1803 or later is required (tar.exe is missing)"
    }
    & $Tar -xzf $ArchivePath -C $Work
    if ($LASTEXITCODE -ne 0) {
      Fail "could not unpack $Archive"
    }
    $Unpacked = Join-Path $Work "pike"
    if (-not (Test-Path -LiteralPath (Join-Path $Unpacked "pike.exe") -PathType Leaf)) {
      Fail "$Archive holds no pike.exe"
    }
    New-Item -ItemType Directory -Force -Path $VersionsDir | Out-Null
    $Staged = Join-Path $VersionsDir ".$Version.$PID"
    Remove-Item -Recurse -Force -ErrorAction SilentlyContinue $Staged
    Move-Item -LiteralPath $Unpacked -Destination $Staged
    if (Test-Path -LiteralPath $Target) {
      # A running executable may keep its own version directory; move it
      # aside and put the new one where it was.
      $Aside = Join-Path $VersionsDir ".$Version.$PID.old"
      Remove-Item -Recurse -Force -ErrorAction SilentlyContinue $Aside
      Move-Item -LiteralPath $Target -Destination $Aside
      Move-Item -LiteralPath $Staged -Destination $Target
      Remove-Item -Recurse -Force -ErrorAction SilentlyContinue $Aside
    } else {
      Move-Item -LiteralPath $Staged -Destination $Target
    }
  }

  # A session of the version the shim named until now still reads its assets,
  # so that one stays; anything older goes.
  $ShimEncoding = [System.Text.Encoding]::GetEncoding(
    [System.Globalization.CultureInfo]::CurrentCulture.TextInfo.OEMCodePage
  )
  $Previous = $null
  $Shim = Join-Path $BinDir "pike.cmd"
  if (Test-Path -LiteralPath $Shim -PathType Leaf) {
    $Text = [System.IO.File]::ReadAllText($Shim, $ShimEncoding)
    $Match = [regex]::Match($Text, "versions\\([^\\]+)\\pike\.exe")
    if ($Match.Success) {
      $Before = $Match.Groups[1].Value
      $Candidate = Join-Path $VersionsDir $Before
      if ($Before -match "^[0-9][0-9A-Za-z.+-]*$" -and
          $Text -eq "@ECHO off`r`n`"$Candidate\pike.exe`" %*`r`n") {
        $Previous = $Candidate
      }
    }
  }
  foreach ($Kept in Get-ChildItem -LiteralPath $VersionsDir -Directory -ErrorAction SilentlyContinue) {
    if ($Target -eq $Previous) { break }
    if (($Kept.FullName -ne $Target) -and ($Kept.FullName -ne $Previous)) {
      Remove-Item -Recurse -Force -ErrorAction SilentlyContinue $Kept.FullName
    }
  }

  New-Item -ItemType Directory -Force -Path $BinDir | Out-Null
  $ShimContent = "@ECHO off`r`n`"$Target\pike.exe`" %*`r`n"
  [System.IO.File]::WriteAllText($Shim, $ShimContent, $ShimEncoding)
  # Bind rollback to both the retained executable and this exact OEM shim.
  if ($Previous -ne $Target) {
    $Record = Join-Path $Target "rollback.txt"
    Remove-Item -LiteralPath $Record -Force -ErrorAction SilentlyContinue
    if ($Previous -and (Test-Path -LiteralPath (Join-Path $Previous "pike.exe") -PathType Leaf)) {
      $PriorHash = (Get-FileHash -LiteralPath (Join-Path $Previous "pike.exe") -Algorithm SHA256).Hash.ToLowerInvariant()
      $ShimHash = (Get-FileHash -LiteralPath $Shim -Algorithm SHA256).Hash.ToLowerInvariant()
      [System.IO.File]::WriteAllText($Record, "$Before $PriorHash $ShimHash", [System.Text.Encoding]::ASCII)
    }
  }

  Write-Host "pike $Version is installed: $Shim"
  $PathEntries = $env:PATH -split ";"
  if ($PathEntries -notcontains $BinDir) {
    Write-Host "Add $BinDir to your PATH to run it as ``pike``."
  }
} finally {
  Remove-Item -Recurse -Force -ErrorAction SilentlyContinue $Work
}
