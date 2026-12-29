param(
    [switch]$CodeOnly
)

$ErrorActionPreference = 'Stop'
$repoRoot = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path

Push-Location $repoRoot
try {
    Write-Host '==> [1/3] Running flutter analyze...' -ForegroundColor Cyan
    & flutter analyze
    if ($LASTEXITCODE -ne 0) {
        Write-Error "flutter analyze failed with exit code $LASTEXITCODE."
        exit $LASTEXITCODE
    }

    Write-Host '==> [2/3] Scanning lib/ and test/ for forbidden // TODO...' -ForegroundColor Cyan
    $dartFiles = @()
    foreach ($dir in @('lib', 'test')) {
        if (Test-Path $dir) {
            $dartFiles += Get-ChildItem -Path $dir -Filter '*.dart' -Recurse -File
        }
    }

    $todoMatches = @()
    foreach ($file in $dartFiles) {
        $matches = Select-String -Path $file.FullName -Pattern '//\s*TODO\b'
        if ($matches) {
            $todoMatches += $matches
        }
    }

    if ($todoMatches.Count -gt 0) {
        Write-Host 'Forbidden // TODO comments found:' -ForegroundColor Red
        foreach ($m in $todoMatches) {
            $relPath = $m.Path.Substring($repoRoot.Length + 1) -replace '\\', '/'
            Write-Host "  ${relPath}:$($m.LineNumber): $($m.Line.Trim())" -ForegroundColor Red
        }
        exit 1
    }

    if ($CodeOnly) {
        Write-Host '==> [3/3] Running flutter test (CodeOnly mode, skipping test/data_integrity_test.dart)...' -ForegroundColor Cyan
        $testFiles = @(
            if (Test-Path 'test') {
                Get-ChildItem -Path 'test' -Filter '*_test.dart' -Recurse -File |
                    ForEach-Object {
                        $_.FullName.Substring($repoRoot.Length + 1) -replace '\\', '/'
                    } |
                    Where-Object { $_ -ne 'test/data_integrity_test.dart' }
            }
        )

        if ($testFiles.Count -eq 0) {
            Write-Error 'No test files found to run in CodeOnly mode.'
            exit 1
        }

        Write-Host "Running: flutter test $($testFiles -join ' ')" -ForegroundColor DarkGray
        & flutter test $testFiles
        if ($LASTEXITCODE -ne 0) {
            Write-Error "flutter test failed with exit code $LASTEXITCODE."
            exit $LASTEXITCODE
        }
    }
    else {
        Write-Host '==> [3/3] Checking 8 JSON data files and running full flutter test...' -ForegroundColor Cyan
        $requiredJsonFiles = @(
            'assets/data/stats_progression.json',
            'assets/data/nodes.json',
            'assets/data/quests.json',
            'assets/data/npcs.json',
            'assets/data/items.json',
            'assets/data/recipes.json',
            'assets/data/enemies.json',
            'assets/data/world_map.json'
        )

        $missingFiles = @()
        foreach ($jsonFile in $requiredJsonFiles) {
            if (-not (Test-Path $jsonFile)) {
                $missingFiles += $jsonFile
            }
        }

        if ($missingFiles.Count -gt 0) {
            Write-Host 'Missing required JSON files in assets/data/:' -ForegroundColor Red
            foreach ($missing in $missingFiles) {
                Write-Host "  - $missing" -ForegroundColor Red
            }
            exit 1
        }

        if (-not (Test-Path 'test/data_integrity_test.dart')) {
            Write-Error 'Missing required test/data_integrity_test.dart for full verification.'
            exit 1
        }

        & flutter test
        if ($LASTEXITCODE -ne 0) {
            Write-Error "flutter test failed with exit code $LASTEXITCODE."
            exit $LASTEXITCODE
        }
    }

    Write-Host 'Verification passed!' -ForegroundColor Green
    exit 0
}
finally {
    Pop-Location
}
