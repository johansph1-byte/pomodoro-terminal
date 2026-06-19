# ─── Habilitar colores ANSI en Windows PowerShell 5 ─────────────────────────
Add-Type -TypeDefinition @"
using System;
using System.Runtime.InteropServices;
public class VT {
    [DllImport("kernel32.dll")] public static extern IntPtr GetStdHandle(int n);
    [DllImport("kernel32.dll")] public static extern bool GetConsoleMode(IntPtr h, out uint m);
    [DllImport("kernel32.dll")] public static extern bool SetConsoleMode(IntPtr h, uint m);
}
"@ -ErrorAction SilentlyContinue

$h = [VT]::GetStdHandle(-11)
$m = [uint32]0
if ([VT]::GetConsoleMode($h, [ref]$m)) {
    [VT]::SetConsoleMode($h, $m -bor 0x0004) | Out-Null
}

# ─── Constantes ──────────────────────────────────────────────────────────────
$ESC            = [char]27
$G              = "$ESC[92m"   # verde
$Y              = "$ESC[93m"   # amarillo
$B              = "$ESC[94m"   # azul
$C              = "$ESC[96m"   # cian
$BO             = "$ESC[1m"    # negrita
$DM             = "$ESC[2m"    # tenue
$R              = "$ESC[0m"    # reset

$WORK_MIN           = 25
$SHORT_BREAK_MIN    = 5
$LONG_BREAK_MIN     = 15
$SESSIONS_PER_CYCLE = 4
$LOG_FILE           = Join-Path $PSScriptRoot "sessions.json"

# ─── Utilidades ──────────────────────────────────────────────────────────────
function fmtTime($s) { "{0:D2}:{1:D2}" -f [int]($s/60), ($s%60) }

function progressBar($elapsed, $total, $w = 34) {
    if ($total -le 0) { return '░' * $w }
    $f = [int]([Math]::Min($w, [Math]::Floor($w * $elapsed / $total)))
    ('█' * $f) + ('░' * ($w - $f))
}

function loadToday {
    $today = Get-Date -Format "yyyy-MM-dd"
    if (Test-Path $LOG_FILE) {
        try {
            $d = Get-Content $LOG_FILE -Raw | ConvertFrom-Json
            if ($d.date -eq $today) { return [int]$d.count }
        } catch {}
    }
    return 0
}

function saveToday($count) {
    @{ date = (Get-Date -Format "yyyy-MM-dd"); count = $count } |
        ConvertTo-Json | Set-Content $LOG_FILE -Encoding utf8
}

# ─── Dibujo ──────────────────────────────────────────────────────────────────
function drawFrame($phase, $elapsed, $total, $session, $done, $paused) {
    $rem   = $total - $elapsed
    $pct   = if ($total -gt 0) { [int]($elapsed / $total * 100) } else { 0 }
    $pb    = progressBar $elapsed $total
    $tStr  = fmtTime $rem
    $totS  = fmtTime $total

    switch ($phase) {
        'work'        { $lbl = 'TRABAJA';        $ico = '[>]'; $col = $G }
        'short_break' { $lbl = 'DESCANSO CORTO'; $ico = '[~]'; $col = $Y }
        'long_break'  { $lbl = 'DESCANSO LARGO'; $ico = '[Z]'; $col = $B }
    }

    $pauseTag = if ($paused) { "  ${Y}|| PAUSADO${R}" } else { '' }
    $sep      = '  ' + ('─' * 48)

    [Console]::Clear()
    Write-Host ""
    Write-Host "  ${BO}${C}[~]  POMODORO TERMINAL${R}"
    Write-Host $sep
    Write-Host "  Sesión #${session}   |  Hoy: ${G}${BO}${done}${R} completadas${pauseTag}"
    Write-Host ""
    Write-Host "  ${col}${BO}${ico}  ${lbl}${R}"
    Write-Host ""
    Write-Host "  ${col}${pb}${R}  ${BO}${tStr}${R} ${DM}/ ${totS}${R}"
    Write-Host "  ${DM}${pct}% completado${R}"
    Write-Host ""
    Write-Host $sep
    Write-Host "  ${DM}[P] Pausar/Reanudar   [S] Saltar   [Q] Salir${R}"
}

# ─── Fase ────────────────────────────────────────────────────────────────────
function runPhase($phase, $minutes, $session, $done) {
    $total   = $minutes * 60
    $elapsed = 0
    $paused  = $false

    while ($elapsed -lt $total) {
        drawFrame $phase $elapsed $total $session $done $paused

        $deadline = [DateTime]::UtcNow.AddSeconds(1)
        while ([DateTime]::UtcNow -lt $deadline) {
            if ([Console]::KeyAvailable) {
                $k = [Console]::ReadKey($true).KeyChar.ToString().ToLower()
                switch ($k) {
                    'q' { return 'quit' }
                    'p' { $paused = -not $paused }
                    's' { return 'skip' }
                }
            }
            Start-Sleep -Milliseconds 50
        }

        if (-not $paused) { $elapsed++ }
    }
    return 'done'
}

# ─── MAIN ────────────────────────────────────────────────────────────────────
$session   = 1
$doneToday = loadToday

while ($true) {
    $res = runPhase 'work' $WORK_MIN $session $doneToday
    if ($res -eq 'quit') { break }

    if ($res -eq 'done') {
        [Console]::Beep(880, 250); [Console]::Beep(1100, 350)
        $doneToday++
        saveToday $doneToday
    }

    if ($session % $SESSIONS_PER_CYCLE -eq 0) {
        $bPhase = 'long_break'; $bMin = $LONG_BREAK_MIN
    } else {
        $bPhase = 'short_break'; $bMin = $SHORT_BREAK_MIN
    }

    $res = runPhase $bPhase $bMin $session $doneToday
    if ($res -eq 'quit') { break }

    [Console]::Beep(660, 250)
    $session++
}

[Console]::Clear()
Write-Host ""
Write-Host "  ${C}[~]  ¡Hasta luego!${R}"
Write-Host "  Completaste ${G}${BO}${doneToday}${R} sesiones hoy. Buen trabajo."
Write-Host ""
