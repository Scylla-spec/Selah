$ErrorActionPreference = 'Stop'

$projectUrl = Read-Host 'Supabase Project URL'
$publishableKey = Read-Host 'Supabase publishable key (not service_role)'

if ($projectUrl -notmatch '^https://') {
  throw 'Project URL must start with https://'
}

if ([string]::IsNullOrWhiteSpace($publishableKey)) {
  throw 'A publishable key is required.'
}

$config = @{
  SUPABASE_URL = $projectUrl.Trim()
  SUPABASE_PUBLISHABLE_KEY = $publishableKey.Trim()
} | ConvertTo-Json

$configDirectory = Join-Path (Split-Path $PSScriptRoot -Parent) 'config'
New-Item -ItemType Directory -Force -Path $configDirectory | Out-Null
$configPath = Join-Path $configDirectory 'dev.json'
[System.IO.File]::WriteAllText(
  $configPath,
  $config,
  [System.Text.UTF8Encoding]::new($false)
)

Write-Host 'Local Supabase configuration saved to config/dev.json (git-ignored).'
