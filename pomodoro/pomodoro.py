import sys
import time
import os
import msvcrt
import json
from datetime import date

GREEN  = '\033[92m'
YELLOW = '\033[93m'
BLUE   = '\033[94m'
CYAN   = '\033[96m'
BOLD   = '\033[1m'
DIM    = '\033[2m'
RESET  = '\033[0m'

WORK_MIN        = 25
SHORT_BREAK_MIN = 5
LONG_BREAK_MIN  = 15
SESSIONS_PER_CYCLE = 4

LOG_FILE = os.path.join(os.path.dirname(__file__), 'sessions.json')


def enable_ansi():
    os.system('color')


def clear():
    os.system('cls')


def get_key():
    if msvcrt.kbhit():
        return msvcrt.getwch().lower()
    return None


def bar(elapsed, total, width=32):
    filled = int(width * elapsed / total) if total else 0
    return '█' * filled + '░' * (width - filled)


def fmt(seconds):
    return f"{seconds // 60:02d}:{seconds % 60:02d}"


def load_today():
    today = str(date.today())
    if os.path.exists(LOG_FILE):
        try:
            with open(LOG_FILE) as f:
                data = json.load(f)
            if data.get('date') == today:
                return data.get('count', 0)
        except Exception:
            pass
    return 0


def save_today(count):
    with open(LOG_FILE, 'w') as f:
        json.dump({'date': str(date.today()), 'count': count}, f)


PHASES = {
    'work':        ('TRABAJA',         '💪', GREEN),
    'short_break': ('DESCANSO CORTO',  '☕', YELLOW),
    'long_break':  ('DESCANSO LARGO',  '🌿', BLUE),
}


def draw(phase, elapsed, total, session_num, done_today, paused):
    clear()
    remaining   = total - elapsed
    label, icon, color = PHASES[phase]
    pct         = int(elapsed / total * 100) if total else 0
    pause_tag   = f"  {YELLOW}◼ PAUSADO{RESET}" if paused else ""

    w = 46
    sep = f"  {'─' * w}"

    print()
    print(f"  {BOLD}{CYAN}🍅  POMODORO TERMINAL{RESET}")
    print(sep)
    print(f"  Sesión  #{session_num:<3}  •  Hoy: {GREEN}{BOLD}{done_today}{RESET} completadas{pause_tag}")
    print()
    print(f"  {color}{BOLD}{icon}  {label}{RESET}")
    print()
    print(f"  {color}{bar(elapsed, total)}{RESET}  {BOLD}{fmt(remaining)}{RESET} {DIM}/ {fmt(total)}{RESET}")
    print(f"  {DIM}{pct}% completado{RESET}")
    print()
    print(sep)
    print(f"  {DIM}[P] Pausar/Reanudar   [S] Saltar   [Q] Salir{RESET}")


def run_phase(phase, minutes, session_num, done_today):
    total   = minutes * 60
    elapsed = 0
    paused  = False

    while elapsed < total:
        key = get_key()
        if key == 'q':
            return 'quit'
        if key == 'p':
            paused = not paused
        if key == 's':
            return 'skip'

        draw(phase, elapsed, total, session_num, done_today, paused)

        if paused:
            time.sleep(0.15)
        else:
            time.sleep(1)
            elapsed += 1

    return 'done'


def beep():
    print('\a', end='', flush=True)


def show_end(done_today):
    clear()
    print()
    print(f"  {CYAN}🍅  ¡Hasta luego!{RESET}")
    print(f"  Completaste {GREEN}{BOLD}{done_today}{RESET} sesiones hoy. Buen trabajo.")
    print()


def main():
    enable_ansi()

    session_num = 1
    done_today  = load_today()

    while True:
        # ── trabajo ──────────────────────────────────────────
        result = run_phase('work', WORK_MIN, session_num, done_today)
        if result == 'quit':
            break

        if result == 'done':
            beep()
            done_today += 1
            save_today(done_today)

        # ── descanso ─────────────────────────────────────────
        if session_num % SESSIONS_PER_CYCLE == 0:
            break_phase    = 'long_break'
            break_duration = LONG_BREAK_MIN
        else:
            break_phase    = 'short_break'
            break_duration = SHORT_BREAK_MIN

        result = run_phase(break_phase, break_duration, session_num, done_today)
        if result == 'quit':
            break

        beep()
        session_num += 1

    show_end(done_today)


if __name__ == '__main__':
    main()
