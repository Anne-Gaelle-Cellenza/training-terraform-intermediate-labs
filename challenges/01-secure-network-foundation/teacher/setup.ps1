<#
.SYNOPSIS
  Teacher setup for the "Secure network foundation" capstone.

.DESCRIPTION
  Creates, idempotently, the shared storage used for the learners' Terraform state, and registers
  the resource providers the lab needs. Learners create everything else themselves with Terraform.

.PARAMETER Prefix
  Short lowercase prefix used in names (2-8 letters or digits). Default: snf

.PARAMETER Location
  Azure region for the state storage. Default: francecentral

.PARAMETER SubscriptionId
  Subscription id. Default: the current az subscription.

.PARAMETER DryRun
  Print the az commands that would create something, change nothing.
#>
[CmdletBinding()]
param(
  [ValidatePattern('^[a-z0-9]{2,8}$')]
  [string]$Prefix = 'snf',
  [string]$Location = 'francecentral',
  [string]$SubscriptionId = '',
  [switch]$DryRun
)

$ErrorActionPreference = 'Stop'

# Run an az command, or only print it in dry-run mode. Fails on a non-zero exit code.
# These helpers deliberately have no param block: with one, PowerShell would treat tokens such as -o as its own
# common parameters (-OutVariable) instead of passing them on to az.
function Invoke-Az {
  if ($DryRun) { Write-Host "[dry-run] az $($args -join ' ')"; return }
  & az @args
  if ($LASTEXITCODE -ne 0) { throw "az $($args -join ' ') failed with exit code $LASTEXITCODE" }
}

# Run an az command and return its output as a trimmed string (always executed, read-only calls only).
function Get-Az {
  $out = & az @args
  if ($LASTEXITCODE -ne 0) { throw "az $($args -join ' ') failed with exit code $LASTEXITCODE" }
  return ("$out").Trim()
}

try { $null = Get-Az account show --query id -o tsv } catch { throw "Not logged in or az unavailable (run 'az login' first). Details: $($_.Exception.Message)" }
if (-not $SubscriptionId) { $SubscriptionId = Get-Az account show --query id -o tsv }
$SubscriptionId = $SubscriptionId.ToLower()

# Deterministic names: running the script again targets the same resources.
$sha = [System.Security.Cryptography.SHA1]::Create()
$bytes = $sha.ComputeHash([System.Text.Encoding]::UTF8.GetBytes($SubscriptionId))
$hash = (($bytes | ForEach-Object { $_.ToString('x2') }) -join '').Substring(0, 6)

$rg = "rg-$Prefix-tfstate"
$sa = "st${Prefix}tf${hash}"
$container = 'tfstate'

Write-Host "Subscription : $SubscriptionId"
Write-Host "Region       : $Location"
Write-Host "State group  : $rg"
Write-Host "State storage: $sa"
if ($DryRun) { Write-Host '(dry run: nothing will be created)' }
Write-Host ''

Write-Host '== Resource providers'
foreach ($ns in 'Microsoft.Network', 'Microsoft.Storage', 'Microsoft.Compute') {
  $state = Get-Az provider show --namespace $ns --subscription $SubscriptionId --query registrationState -o tsv
  if ($state -eq 'Registered') {
    Write-Host "${ns}: already registered"
  } else {
    # --wait: registration is asynchronous, and creating a resource before it finishes fails.
    try { Invoke-Az provider register --namespace $ns --subscription $SubscriptionId --wait -o none }
    catch { throw "Could not register $ns ($state). Ask a subscription owner to register it, then run this script again. Details: $($_.Exception.Message)" }
    if ($DryRun) { Write-Host "${ns}: would be registered (currently $state)" } else { Write-Host "${ns}: registered (was $state)" }
  }
}

Write-Host '== Resource group'
$rgExists = (Get-Az group exists --name $rg --subscription $SubscriptionId) -eq 'true'
if ($rgExists) {
  Write-Host "$rg already exists"
} else {
  Invoke-Az group create --name $rg --location $Location --subscription $SubscriptionId `
    --tags usage=terraform-training managed-by=teacher-setup -o none
}

Write-Host '== Storage account'
$existing = '0'
if ($rgExists) {
  $existing = Get-Az storage account list --resource-group $rg --subscription $SubscriptionId --query "length([?name=='$sa'])" -o tsv
}
if ($existing -eq '1') {
  Write-Host "$sa already exists"
} else {
  Invoke-Az storage account create --name $sa --resource-group $rg --location $Location `
    --subscription $SubscriptionId --sku Standard_LRS --kind StorageV2 `
    --min-tls-version TLS1_2 --allow-blob-public-access false --https-only true `
    --tags usage=terraform-training managed-by=teacher-setup -o none
}
# Keep recoverable copies of the state files (re-applied on every run, harmless).
Invoke-Az storage account blob-service-properties update --account-name $sa --resource-group $rg `
  --subscription $SubscriptionId --enable-versioning true `
  --enable-delete-retention true --delete-retention-days 7 `
  --enable-container-delete-retention true --container-delete-retention-days 7 -o none

Write-Host '== Container'
Invoke-Az storage container create --name $container --account-name $sa --auth-mode key `
  --subscription $SubscriptionId -o none

Write-Host @"

Done. Give learners these values for configuration/<env>/backend.hcl
(each learner needs their own key, for example <initials>-dev.tfstate):

  resource_group_name  = "$rg"
  storage_account_name = "$sa"
  container_name       = "$container"
  key                  = "<initials>-<env>.tfstate"

Learners also need Contributor on the subscription (or on a group you pre-create) and access to the storage account.
"@
