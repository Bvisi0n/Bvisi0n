@echo off
setlocal

REM --------------------------------------------------
REM -- Adjust the engine path and project filename. --
REM --------------------------------------------------

set "ENGINE=C:\Program Files\Epic Games\UE_5.7\Engine\Binaries\Win64\UnrealEditor-Cmd.exe"
set "PROJECT=%~dp0MadballsPrototype.uproject"

set "LOGDIR=%~dp0Saved\Logs"
set "LOG=%LOGDIR%\BlueprintValidation.log"

if not exist "%ENGINE%" (
    echo ERROR: Unreal Editor executable not found.
    echo %ENGINE%
    pause
    exit /b 1
)

if not exist "%PROJECT%" (
    echo ERROR: Project file not found. Place this script beside the .uproject file.
    pause
    exit /b 1
)

if not exist "%LOGDIR%" mkdir "%LOGDIR%"

echo Validating project Blueprints... Please wait.
echo Full output: "%LOG%"

REM Run asynchronously and display progress from the captured log.
powershell -NoProfile -Command "$ErrorActionPreference = 'Stop'; $errLog = $env:LOG + '.stderr'; try { $arguments = @(([string][char]34 + $env:PROJECT + [char]34), '-run=CompileAllBlueprints', '-ProjectOnly', '-Unattended', '-stdout', '-FullStdOutLogOutput'); $p = Start-Process -FilePath $env:ENGINE -ArgumentList $arguments -RedirectStandardOutput $env:LOG -RedirectStandardError $errLog -NoNewWindow -PassThru; $watch = [Diagnostics.Stopwatch]::StartNew(); $asset = 'Waiting for asset compilation'; $width = 0; while (-not $p.HasExited) { $lines = @(Get-Content -LiteralPath $env:LOG -Tail 250 -ErrorAction SilentlyContinue); foreach ($line in $lines) { if ($line -match '(?i)\bCompiling\s+(?:Blueprint\s*[:=]?\s*)?(.+)') { $candidate = $Matches[1].Trim(); if ($candidate -match '(/Game/|\.uasset|\bBP_|\bAC_|\bWBP_)') { $asset = $candidate } } }; $status = 'Elapsed: {0:mm\:ss} | {1}' -f $watch.Elapsed, $asset; if ($status.Length -gt 110) { $status = $status.Substring(0,107) + '...' }; $width = [Math]::Max($width,$status.Length); Write-Host -NoNewline ([string][char]13 + $status.PadRight($width)); Start-Sleep -Milliseconds 1000; $p.Refresh() }; $p.WaitForExit(); $result = $p.ExitCode; Write-Host ''; Write-Host ('Finished in {0:mm\:ss}' -f $watch.Elapsed); if (Test-Path -LiteralPath $errLog) { Get-Content -LiteralPath $errLog | Add-Content -LiteralPath $env:LOG; Remove-Item -LiteralPath $errLog }; exit $result } catch { Write-Host ''; Write-Host ('Validation launcher failed: ' + $_.Exception.Message); exit 1 }"

set "RESULT=%ERRORLEVEL%"

echo.
echo ==================== BLUEPRINT DIAGNOSTICS ====================
powershell -NoProfile -Command "$lines = Get-Content -LiteralPath $env:LOG; $issues = @($lines | ForEach-Object { if ($_ -match 'LogBlueprint:\s*(Error|Warning):\s*(.*)') { $level = $Matches[1]; $msg = $Matches[2]; if ($msg -match '\[AssetLog\]\s*(.*?\.uasset):\s*(.*)') { $asset = $Matches[1]; $detail = $Matches[2]; $asset = $asset -replace '^.*?[\\/]Content[\\/]', 'Content/'; $asset = $asset -replace '\\','/'; ('[{0}] {1}' -f $level.ToUpper(), $asset) + [Environment]::NewLine + '  ' + $detail } else { ('[{0}] {1}' -f $level.ToUpper(), $msg) } } } | Select-Object -Unique); if ($issues.Count) { $issues | ForEach-Object { Write-Host $_; Write-Host '' } } else { Write-Host 'No Blueprint errors or warnings found in captured output.' }; $lines | Select-String 'Compiling Completed with|Execution of commandlet took' | ForEach-Object { Write-Host $_.Line }"
echo ===============================================================

if "%RESULT%"=="0" (
    echo Validation succeeded. Exit code: 0
) else (
    echo Validation failed. Exit code: %RESULT%
    echo See full log for any startup or non-Blueprint errors.
)

echo Full log: "%LOG%"
echo.
pause
exit /b %RESULT%
