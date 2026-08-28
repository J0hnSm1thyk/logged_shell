param(
    [Parameter(Mandatory = $false, Position = 0)]
    [ValidateSet("powershell", "cmd")]
    [string]$Shell,

    [Parameter(Mandatory = $false, Position = 1)]
    [string]$Command,

    [Parameter(Mandatory = $false)]
    [string]$LogPath = ".\\command-log.jsonl",

    [switch]$Interactive
)

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

function New-LogEntry {
    param(
        [string]$ShellName,
        [string]$CommandText,
        [datetime]$StartedAt,
        [datetime]$EndedAt,
        [int]$ExitCode,
        [string[]]$OutputLines
    )

    $durationMs = [Math]::Round(($EndedAt - $StartedAt).TotalMilliseconds)

    [pscustomobject]@{
        startedAtUtc = $StartedAt.ToUniversalTime().ToString("o")
        endedAtUtc   = $EndedAt.ToUniversalTime().ToString("o")
        durationMs   = $durationMs
        shell        = $ShellName
        command      = $CommandText
        exitCode     = $ExitCode
        output       = ($OutputLines -join "`n")
        host         = $env:COMPUTERNAME
        user         = $env:USERNAME
    }
}

function Resolve-DatedLogPath {
    param(
        [string]$BaseLogPath,
        [datetime]$Now
    )

    $dateSuffix = $Now.ToString("yyyyMMdd")
    $resolvedInput = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($BaseLogPath)

    if (Test-Path -Path $resolvedInput -PathType Container) {
        return (Join-Path -Path $resolvedInput -ChildPath ("command-log-{0}.jsonl" -f $dateSuffix))
    }

    $parent = Split-Path -Path $resolvedInput -Parent
    if (-not $parent) {
        $parent = "."
    }

    $leaf = Split-Path -Path $resolvedInput -Leaf
    $ext = [System.IO.Path]::GetExtension($leaf)
    $nameWithoutExt = [System.IO.Path]::GetFileNameWithoutExtension($leaf)

    if ([string]::IsNullOrWhiteSpace($nameWithoutExt)) {
        $nameWithoutExt = "command-log"
    }
    if ([string]::IsNullOrWhiteSpace($ext)) {
        $ext = ".jsonl"
    }

    $datedName = "{0}-{1}{2}" -f $nameWithoutExt, $dateSuffix, $ext
    return (Join-Path -Path $parent -ChildPath $datedName)
}

function Invoke-LoggedCommand {
    param(
        [ValidateSet("powershell", "cmd")]
        [string]$ShellName,
        [string]$CommandText
    )

    $start = Get-Date

    if ($ShellName -eq "powershell") {
        $invokeOutput = & powershell.exe -NoProfile -Command $CommandText 2>&1
        $exitCode = $LASTEXITCODE
    }
    else {
        $invokeOutput = & cmd.exe /d /c $CommandText 2>&1
        $exitCode = $LASTEXITCODE
    }

    $end = Get-Date

    $outputLines = @()
    foreach ($line in $invokeOutput) {
        $text = [string]$line
        Write-Output $text
        $outputLines += $text
    }

    $entry = New-LogEntry -ShellName $ShellName -CommandText $CommandText -StartedAt $start -EndedAt $end -ExitCode $exitCode -OutputLines $outputLines
    $entryJson = $entry | ConvertTo-Json -Compress

    $actualLogPath = Resolve-DatedLogPath -BaseLogPath $LogPath -Now $start
    $logDir = Split-Path -Path $actualLogPath -Parent
    if ($logDir -and -not (Test-Path -Path $logDir)) {
        New-Item -ItemType Directory -Path $logDir -Force | Out-Null
    }

    if ($PSVersionTable.PSVersion.Major -ge 6) {
        Add-Content -Path $actualLogPath -Value $entryJson -Encoding UTF8NoBOM
    }
    else {
        Add-Content -Path $actualLogPath -Value $entryJson -Encoding UTF8
    }
    return $exitCode
}

if ($Interactive -or (-not $PSBoundParameters.ContainsKey("Shell") -and -not $PSBoundParameters.ContainsKey("Command"))) {
    Write-Host "Interactive logged shell mode. Type 'exit' to quit."
    Write-Host "Supported shells: powershell, cmd"

    while ($true) {
        $pickedShell = Read-Host "shell (powershell/cmd)"
        if ($pickedShell -eq "exit") { break }
        if ($pickedShell -notin @("powershell", "cmd")) {
            Write-Host "Invalid shell. Choose 'powershell' or 'cmd'."
            continue
        }

        $cmdText = Read-Host "command"
        if ($cmdText -eq "exit") { break }
        if ([string]::IsNullOrWhiteSpace($cmdText)) {
            Write-Host "Empty command. Try again."
            continue
        }

        $exitCode = Invoke-LoggedCommand -ShellName $pickedShell -CommandText $cmdText
        Write-Host ("[exitCode] " + $exitCode)
    }

    exit 0
}

if (-not $PSBoundParameters.ContainsKey("Shell") -or -not $PSBoundParameters.ContainsKey("Command")) {
    throw "Non-interactive mode requires both <Shell> and <Command>."
}

$exitCode = Invoke-LoggedCommand -ShellName $Shell -CommandText $Command
exit $exitCode
