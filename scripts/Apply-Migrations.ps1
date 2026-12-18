$ErrorActionPreference = 'Stop'

Write-Host 'This applies the current migration chain to the linked remote Supabase project.'
Write-Host 'Use a fresh development project first; never run it against production without review.'
Write-Host 'Authenticate first with: npx.cmd --yes supabase@latest login'

$projectRef = Read-Host 'Supabase project reference (the subdomain before .supabase.co)'
if ($projectRef -notmatch '^[a-zA-Z0-9-]+$') {
  throw 'Project reference format is invalid.'
}

& npx.cmd --yes supabase@latest link --project-ref $projectRef
if ($LASTEXITCODE -ne 0) {
  throw 'Supabase project linking failed.'
}

& npx.cmd --yes supabase@latest db push --remote
if ($LASTEXITCODE -ne 0) {
  throw 'Supabase migrations did not apply successfully.'
}

Write-Host 'Supabase migrations applied successfully.'
