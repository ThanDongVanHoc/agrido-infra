# Sends provider keys from this computer to the VPS over SSH and turns the AI features on.
# Keys are read from files, travel through SSH only, and are never printed.
#   enable-ai.ps1 -HostName my-vps -KeyDir C:\keys -Root /opt/agrido-infra [-VieNeuUrl https://...]
# KeyDir holds env (with CLOUDFLARE_ACCOUNT_ID), env.groq, env.openrouter and env.cloudflare.
# An optional env.groq-editor gives articles an account of their own, apart from the chatbot.
param(
  [Parameter(Mandatory)] [string] $HostName,
  [Parameter(Mandatory)] [string] $KeyDir,
  [string] $Root = '/opt/agrido-infra',
  [string] $VieNeuUrl = ''
)
$ErrorActionPreference = 'Stop'
if ($Root -notmatch '^/[\w./-]+$') { throw 'Root must be an absolute Linux path.' }
function Read-Key([string] $Name) {
  $path = Join-Path $KeyDir $Name
  if (-not (Test-Path -LiteralPath $path)) { throw "File not found: $path" }
  $value = ([IO.File]::ReadAllText($path)).Trim()
  if (-not $value) { throw "File is empty: $path" }
  $value
}
$account = (Read-Key 'env') -split '\r?\n' |
  Where-Object { $_ -match '^\s*CLOUDFLARE_ACCOUNT_ID\s*=' } |
  Select-Object -First 1
if (-not $account) { throw 'CLOUDFLARE_ACCOUNT_ID is missing from env.' }
$lines = @(
  ''
  'GROQ_API_KEY=' + (Read-Key 'env.groq')
  'OPENROUTER_API_KEY=' + (Read-Key 'env.openrouter')
  'CLOUDFLARE_API_TOKEN=' + (Read-Key 'env.cloudflare')
  'CLOUDFLARE_ACCOUNT_ID=' + ($account -split '=', 2)[1].Trim().Trim('"', "'")
)
if (Test-Path -LiteralPath (Join-Path $KeyDir 'env.groq-editor')) {
  $lines += 'EDITOR_GROQ_API_KEY=' + (Read-Key 'env.groq-editor')
}
if ($VieNeuUrl) {
  $secure = Read-Host 'VieNeu token (paste, or press Enter to skip)' -AsSecureString
  $pointer = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($secure)
  try { $token = [Runtime.InteropServices.Marshal]::PtrToStringBSTR($pointer).Trim() }
  finally { [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($pointer) }
  if ($token) { $lines += "VIENEU_TOKEN=$token", "VIENEU_URL=$VieNeuUrl" }
}
$lines | & ssh -o BatchMode=yes $HostName "sudo bash $Root/scripts/enable-ai.sh"
if ($LASTEXITCODE -ne 0) { throw 'The VPS did not accept the settings. See the message above.' }
