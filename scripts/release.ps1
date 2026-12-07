# Release the current feature branch into main with a new version.
# Run through release.cmd from the repo folder.
$ErrorActionPreference = 'Stop'
Set-Location (Split-Path $PSScriptRoot -Parent)
$skillName = 'servicenow-implementation-companion'
$utf8 = New-Object System.Text.UTF8Encoding $false

function Git {
    & git @args
    if ($LASTEXITCODE -ne 0) { throw "git $($args -join ' ') failed" }
}

try {
    $branch = (git rev-parse --abbrev-ref HEAD).Trim()
    if ($branch -eq 'main') { throw 'You are on main. Run release.cmd from the branch you want to release.' }
    if (git status --porcelain) { throw 'You have uncommitted changes. Run sync.cmd first.' }

    Git fetch origin
    $current = (Get-Content VERSION -Raw).Trim()
    $parts = $current.Split('.') | ForEach-Object { [int]$_ }

    Write-Host ""
    Write-Host "Branch: $branch    Current version: $current"
    Write-Host "  1 = PATCH  (fixes, small text changes)"
    Write-Host "  2 = MINOR  (new reference file or feature)"
    Write-Host "  3 = MAJOR  (change to how the skill behaves)"
    switch (Read-Host 'Choose 1, 2 or 3') {
        '1' { $parts[2]++ }
        '2' { $parts[1]++; $parts[2] = 0 }
        '3' { $parts[0]++; $parts[1] = 0; $parts[2] = 0 }
        default { throw 'Cancelled.' }
    }
    $new = "$($parts[0]).$($parts[1]).$($parts[2])"
    if ((Read-Host "Release v$new (from $branch into main)? [y/N]") -ne 'y') { throw 'Cancelled.' }

    # Release notes = commit messages on this branch that are not on main
    $notes = @(git log "origin/main..$branch" --no-merges --pretty=format:'- %s' | Where-Object { $_ -and $_ -notmatch '^- Release v' })
    if ($notes.Count -eq 0) { $notes = @('- Maintenance release') }
    $date = Get-Date -Format 'yyyy-MM-dd'

    # 1. VERSION
    [IO.File]::WriteAllText((Resolve-Path VERSION), "$new`n", $utf8)

    # 2. SKILL.md version line
    $skill = [IO.File]::ReadAllText((Resolve-Path SKILL.md))
    $skill = [regex]::Replace($skill, '(?m)^> \*\*Skill version:\*\* [0-9.]+', "> **Skill version:** $new")
    [IO.File]::WriteAllText((Resolve-Path SKILL.md), $skill, $utf8)

    # 3. CHANGELOG.md - new entry under the marker
    $log = [IO.File]::ReadAllText((Resolve-Path CHANGELOG.md))
    $entry = "<!-- releases -->`n`n## [$new] - $date`n`n" + ($notes -join "`n") + "`n"
    $log = $log.Replace('<!-- releases -->', $entry)
    [IO.File]::WriteAllText((Resolve-Path CHANGELOG.md), $log, $utf8)

    Git add VERSION SKILL.md CHANGELOG.md
    Git commit -m "Release v$new"
    Git push origin $branch

    # 4. Merge into main, tag, push
    Git checkout main
    Git pull --rebase origin main
    Git merge --no-ff $branch -m "Merge $branch for v$new"
    Git tag -a "v$new" -m "Release v$new"
    Git push origin main
    Git push origin "v$new"

    # 5. Build the zip for claude.ai / GitHub Release
    $zip = Join-Path ([Environment]::GetFolderPath('Desktop')) "$skillName-v$new.zip"
    Git archive --format=zip "--prefix=$skillName/" -o $zip "v$new"

    if ((Read-Host "Delete branch $branch (local and GitHub)? [y/N]") -eq 'y') {
        Git branch -d $branch
        Git push origin --delete $branch
    }

    Write-Host ""
    Write-Host "=== Released v$new ===" -ForegroundColor Green
    Write-Host "Zip: $zip"
    Write-Host "Next: on GitHub create a Release from tag v$new and attach the zip;"
    Write-Host "      upload the same zip in claude.ai (Customize > Skills) to update your skill."
}
catch {
    Write-Host ""
    Write-Host "=== Release stopped: $($_.Exception.Message) ===" -ForegroundColor Red
    Write-Host "Copy the messages above and send them to Claude."
}
