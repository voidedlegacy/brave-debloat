<#
.SYNOPSIS
  Strip Brave's extras and harden its privacy settings using Brave's
  official enterprise policies (Windows).

.EXAMPLE
  # From an elevated (Run as Administrator) PowerShell:
  .\debloat-brave.ps1 -Action apply
  .\debloat-brave.ps1 -Action revert
  .\debloat-brave.ps1 -Action apply -DryRun
#>
[CmdletBinding()]
param(
  [Parameter(Mandatory)][ValidateSet('apply', 'revert', 'show')][string]$Action,
  [string]$Policies = (Join-Path $PSScriptRoot 'policies\brave-policies.json'),
  [switch]$DryRun
)
$ErrorActionPreference = 'Stop'
$RegPath = 'HKLM:\SOFTWARE\Policies\BraveSoftware\Brave'

if (-not (Test-Path $Policies)) { throw "Policy file not found: $Policies" }
$json = Get-Content -Raw $Policies | ConvertFrom-Json

if ($Action -eq 'show') { $json | ConvertTo-Json -Depth 5; return }

$isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).
  IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
if (-not $isAdmin -and -not $DryRun) { throw 'Run this from an elevated PowerShell (Run as Administrator).' }

function Do-Step([string]$Desc, [scriptblock]$Block) {
  if ($DryRun) { Write-Host "[dry-run] $Desc" } else { & $Block }
}

if ($Action -eq 'apply') {
  Do-Step "create $RegPath" { New-Item -Path $RegPath -Force | Out-Null }
  foreach ($p in $json.PSObject.Properties) {
    $name = $p.Name; $value = $p.Value
    if ($value -is [bool]) {
      $v = [int]$value
      Do-Step "$name = $v (DWORD)" { New-ItemProperty -Path $RegPath -Name $name -Value $v -PropertyType DWord -Force | Out-Null }
    } elseif ($value -is [int] -or $value -is [long]) {
      Do-Step "$name = $value (DWORD)" { New-ItemProperty -Path $RegPath -Name $name -Value ([int]$value) -PropertyType DWord -Force | Out-Null }
    } elseif ($value -is [string]) {
      Do-Step "$name = '$value' (String)" { New-ItemProperty -Path $RegPath -Name $name -Value $value -PropertyType String -Force | Out-Null }
    } elseif ($value -is [array]) {
      $sub = Join-Path $RegPath $name
      Do-Step "$name = list of $($value.Count)" {
        if (Test-Path $sub) { Remove-Item $sub -Recurse -Force }
        New-Item -Path $sub -Force | Out-Null
        for ($i = 0; $i -lt $value.Count; $i++) {
          New-ItemProperty -Path $sub -Name ($i + 1) -Value ([string]$value[$i]) -PropertyType String -Force | Out-Null
        }
      }
    } else {
      Write-Warning "Skipping ${name}: unsupported value type"
    }
  }
  Write-Host "==> Applied $(@($json.PSObject.Properties).Count) policies to $RegPath"
}

if ($Action -eq 'revert') {
  foreach ($p in $json.PSObject.Properties) {
    $name = $p.Name
    Do-Step "remove $name" {
      Remove-ItemProperty -Path $RegPath -Name $name -ErrorAction SilentlyContinue
      $sub = Join-Path $RegPath $name
      if (Test-Path $sub) { Remove-Item $sub -Recurse -Force }
    }
  }
  Write-Host "==> Removed this script's policies from $RegPath"
}

if (-not $DryRun) {
  Write-Host '==> Fully quit and reopen Brave, then check brave://policy'
}
