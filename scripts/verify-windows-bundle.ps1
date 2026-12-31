# Verifies that the Windows release bundle contains all core binaries, every
# Flutter native asset declared in NativeAssetsManifest.json, and that every
# bundled DLL can actually be loaded by the Windows dynamic loader.

param(
  [string]$BundleDir = "build\windows\x64\runner\Release"
)

$ErrorActionPreference = "Stop"

if (-not (Test-Path $BundleDir)) {
  throw "Missing Windows release bundle directory: $BundleDir"
}

$bundleFullPath = (Resolve-Path $BundleDir).Path
$failed = $false

$requiredFiles = @(
  "intiface_central.exe",
  "flutter_windows.dll",
  "rust_lib_intiface_central.dll",
  "data\app.so",
  "data\icudtl.dat",
  "data\flutter_assets\NativeAssetsManifest.json"
)

foreach ($rel in $requiredFiles) {
  $full = Join-Path $bundleFullPath $rel
  if (Test-Path $full) {
    Write-Host "ok: bundle contains $rel"
  } else {
    Write-Error "FAIL: bundle is missing required file $rel" -ErrorAction Continue
    $failed = $true
  }
}

$manifestPath = Join-Path $bundleFullPath "data\flutter_assets\NativeAssetsManifest.json"
if (Test-Path $manifestPath) {
  $manifest = Get-Content -Raw $manifestPath | ConvertFrom-Json
  $nativeAssets = $manifest.'native-assets'
  if ($null -ne $nativeAssets) {
    foreach ($targetProp in $nativeAssets.PSObject.Properties) {
      foreach ($assetProp in $targetProp.Value.PSObject.Properties) {
        $entry = $assetProp.Value
        if ($entry.Count -ge 2 -and $entry[0] -eq "relative") {
          $assetRel = $entry[1] -replace '/', '\'
          $assetPath = Join-Path $bundleFullPath $assetRel
          if (Test-Path $assetPath) {
            Write-Host "ok: native asset $($assetProp.Name) -> $assetRel"
          } else {
            Write-Error "FAIL: missing native asset $($assetProp.Name) ($assetRel) declared in NativeAssetsManifest.json" -ErrorAction Continue
            $failed = $true
          }
        }
      }
    }
  }
}

# Verify that the Windows loader can load every bundled DLL (catches missing
# transitive runtime dependencies, bad architectures, and corrupt binaries).
Add-Type -TypeDefinition @"
using System;
using System.Runtime.InteropServices;

public static class NativeDllLoader {
  public const uint LOAD_WITH_ALTERED_SEARCH_PATH = 0x00000008;

  [DllImport("kernel32.dll", SetLastError = true, CharSet = CharSet.Unicode)]
  public static extern IntPtr LoadLibraryExW(string lpFileName, IntPtr hFile, uint dwFlags);

  [DllImport("kernel32.dll", SetLastError = true)]
  public static extern bool FreeLibrary(IntPtr hModule);
}
"@

# dartjni.dll links against jvm.dll (only used on Android/JVM hosts) and is
# never loaded at runtime by the Windows desktop app.
$skipLoad = @("dartjni.dll")

$dlls = Get-ChildItem $bundleFullPath -Filter "*.dll" -File
foreach ($dll in $dlls) {
  if ($skipLoad -contains $dll.Name) {
    Write-Host "skip: $($dll.Name) (requires JVM, unused on Windows desktop)"
    continue
  }
  $handle = [NativeDllLoader]::LoadLibraryExW(
    $dll.FullName,
    [IntPtr]::Zero,
    [NativeDllLoader]::LOAD_WITH_ALTERED_SEARCH_PATH
  )
  if ($handle -eq [IntPtr]::Zero) {
    $err = [Runtime.InteropServices.Marshal]::GetLastWin32Error()
    Write-Error "FAIL: LoadLibraryExW failed for $($dll.Name) (Win32 error $err)" -ErrorAction Continue
    $failed = $true
  } else {
    Write-Host "ok: loaded $($dll.Name)"
    [void][NativeDllLoader]::FreeLibrary($handle)
  }
}

if ($failed) {
  exit 1
}

Write-Host "Windows bundle verification passed."
