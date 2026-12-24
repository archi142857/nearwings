#!/usr/bin/env python3
"""Godot를 사용자 화면에 띄우지 않고 돌린다. check.sh, 화면 캡처, 소리 검사가 같이 쓴다.

리눅스: xvfb 가상 화면에서 돌린다.
윈도우: 따로 만든 바탕 화면(CreateDesktop)에서 돌린다. 창이 사용자 화면에 뜨지 않고 포커스를 뺏지 않으며,
  사용자의 마우스가 시험에 끼어들지 않는다. 창 위치를 화면 밖으로 주는 것은 안 된다(Godot가 화면 안으로 끌어온다).
  창이 모니터보다 커도 잘리지 않으려면 테두리가 없어야 하는데 창이 생기기 전에 정해지는 설정이라,
  게임 사본에 override.cfg를 넣고 그 사본을 돌린다(game/은 그대로다).
  이 바탕 화면에는 맞출 모니터가 없어서 수직 동기화를 켜 두면 한 장에 40ms쯤을 그냥 기다린다. 그래서 끈다(게임은 그대로 60fps까지).

사용법: python3 -I tools/godot_run.py <Godot 인자 ...>   (--path는 여기서 붙인다)
"""
import atexit
import os
import shutil
import subprocess
import sys
import tempfile
import threading
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
WINDOWS = os.name == "nt"
VERSION = "4.7.2"
SCREEN = "3200x3200x24"
JOBS = int(os.environ.get("NEARWINGS_JOBS") or (4 if WINDOWS else 1))   # 한꺼번에 띄울 게임 수
OVERRIDE = "[display]\n\nwindow/size/borderless=true\nwindow/size/no_focus=true\n"
_launch = threading.Lock()
_copy_lock = threading.Lock()
_copy: Path | None = None


def godot_path() -> str:
    if os.environ.get("GODOT"):
        return os.environ["GODOT"].replace("_win64_console.exe", "_win64.exe")   # 콘솔판은 게임을 한 번 더 감싸서 띄운다
    tools = os.environ.get("NEARWINGS_TOOLS") or ("/home/claude/tools" if Path("/home/claude").is_dir() else str(Path.home() / "nearwings-tools"))
    return f"{tools}/godot/Godot_v{VERSION}-stable_" + ("win64.exe" if WINDOWS else "linux.x86_64")


def run(args: list[str], timeout: float = 300) -> subprocess.CompletedProcess:
    """게임을 args로 돌리고 끝날 때까지 기다린다. stdout에 표준 출력과 오류가 같이 들어 있다."""
    if not WINDOWS:
        cmd = ["xvfb-run", "-a", "-s", f"-screen 0 {SCREEN}", godot_path(), "--path", str(_copy or ROOT / "game"), *args]
        return subprocess.run(cmd, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, timeout=timeout)
    with tempfile.TemporaryDirectory(prefix="nearwings_") as tmp:
        log = Path(tmp) / "out.log"
        cmd = [godot_path(), "--disable-vsync", "--path", str(_game_copy()), *args]
        try:
            code = _run_on_own_desktop(cmd, log, timeout)
        except subprocess.TimeoutExpired as e:
            e.output = log.read_text(encoding="utf-8", errors="replace")   # 왜 멈췄는지 볼 수 있게
            raise
        return subprocess.CompletedProcess(cmd, code, log.read_text(encoding="utf-8", errors="replace"))


def use_game(folder: Path) -> None:
    """game/ 대신 이 폴더를 돌린다 (tools/apk_selftest.py: APK에서 꺼낸 게임)."""
    global _copy
    if WINDOWS:
        (folder / "override.cfg").write_text(OVERRIDE, encoding="utf-8")
    _copy = folder


def _game_copy() -> Path:
    """override.cfg를 넣은 게임 사본. 이 도구가 도는 동안 하나를 같이 쓰고 끝나면 지운다."""
    global _copy
    with _copy_lock:
        if _copy is None:
            tmp = tempfile.mkdtemp(prefix="nearwings_game_")
            atexit.register(shutil.rmtree, tmp, ignore_errors=True)
            shutil.copytree(ROOT / "game", Path(tmp) / "game")
            (Path(tmp) / "game" / "override.cfg").write_text(OVERRIDE, encoding="utf-8")
            _copy = Path(tmp) / "game"
    return _copy


def _run_on_own_desktop(cmd: list[str], log: Path, timeout: float) -> int:
    import ctypes
    import msvcrt
    from ctypes import wintypes as w

    class StartupInfo(ctypes.Structure):
        _fields_ = [("cb", w.DWORD), ("lpReserved", w.LPWSTR), ("lpDesktop", w.LPWSTR), ("lpTitle", w.LPWSTR),
                    ("dwX", w.DWORD), ("dwY", w.DWORD), ("dwXSize", w.DWORD), ("dwYSize", w.DWORD),
                    ("dwXCountChars", w.DWORD), ("dwYCountChars", w.DWORD), ("dwFillAttribute", w.DWORD), ("dwFlags", w.DWORD),
                    ("wShowWindow", w.WORD), ("cbReserved2", w.WORD), ("lpReserved2", ctypes.c_void_p),
                    ("hStdInput", w.HANDLE), ("hStdOutput", w.HANDLE), ("hStdError", w.HANDLE)]

    class ProcessInfo(ctypes.Structure):
        _fields_ = [("hProcess", w.HANDLE), ("hThread", w.HANDLE), ("dwProcessId", w.DWORD), ("dwThreadId", w.DWORD)]

    user32 = ctypes.WinDLL("user32", use_last_error=True)
    kernel32 = ctypes.WinDLL("kernel32", use_last_error=True)
    user32.CreateDesktopW.argtypes = [w.LPCWSTR, w.LPCWSTR, ctypes.c_void_p, w.DWORD, w.DWORD, ctypes.c_void_p]
    user32.CreateDesktopW.restype = w.HANDLE
    user32.CloseDesktop.argtypes = [w.HANDLE]
    kernel32.CreateProcessW.argtypes = [w.LPCWSTR, w.LPWSTR, ctypes.c_void_p, ctypes.c_void_p, w.BOOL, w.DWORD,
                                        ctypes.c_void_p, w.LPCWSTR, ctypes.POINTER(StartupInfo), ctypes.POINTER(ProcessInfo)]
    kernel32.WaitForSingleObject.argtypes = [w.HANDLE, w.DWORD]
    kernel32.WaitForSingleObject.restype = w.DWORD
    kernel32.GetExitCodeProcess.argtypes = [w.HANDLE, ctypes.POINTER(w.DWORD)]
    kernel32.TerminateProcess.argtypes = [w.HANDLE, w.UINT]
    kernel32.CloseHandle.argtypes = [w.HANDLE]

    GENERIC_ALL, STARTF_USESTDHANDLES, CREATE_NO_WINDOW, WAIT_TIMEOUT = 0x10000000, 0x100, 0x08000000, 0x102
    name = f"nearwings_{os.getpid()}_{log.parent.name}"
    desktop = user32.CreateDesktopW(name, None, None, 0, GENERIC_ALL, None)
    if not desktop:
        raise ctypes.WinError(ctypes.get_last_error())
    try:
        with open(log, "wb") as out, open(os.devnull, "rb") as nul:
            si = StartupInfo(cb=ctypes.sizeof(StartupInfo), lpDesktop=name, dwFlags=STARTF_USESTDHANDLES,
                             hStdInput=msvcrt.get_osfhandle(nul.fileno()),
                             hStdOutput=msvcrt.get_osfhandle(out.fileno()), hStdError=msvcrt.get_osfhandle(out.fileno()))
            pi = ProcessInfo()
            line = ctypes.create_unicode_buffer(subprocess.list2cmdline(cmd))
            with _launch:   # 여럿을 같이 띄울 때 남의 기록 파일을 물려받으면 임시 폴더를 지우지 못한다
                for f in (out, nul):
                    os.set_inheritable(f.fileno(), True)
                ok = kernel32.CreateProcessW(None, line, None, None, True, CREATE_NO_WINDOW, None, None, ctypes.byref(si), ctypes.byref(pi))
                err = ctypes.get_last_error()
                for f in (out, nul):
                    os.set_inheritable(f.fileno(), False)
            if not ok:
                raise ctypes.WinError(err)
            try:
                if kernel32.WaitForSingleObject(pi.hProcess, int(timeout * 1000)) == WAIT_TIMEOUT:
                    kernel32.TerminateProcess(pi.hProcess, 1)
                    kernel32.WaitForSingleObject(pi.hProcess, 5000)
                    raise subprocess.TimeoutExpired(cmd, timeout)
                code = w.DWORD()
                kernel32.GetExitCodeProcess(pi.hProcess, ctypes.byref(code))
                return code.value
            finally:
                kernel32.CloseHandle(pi.hThread)
                kernel32.CloseHandle(pi.hProcess)
    finally:
        user32.CloseDesktop(desktop)


def main() -> None:
    try:
        r = run(sys.argv[1:], timeout=float(os.environ.get("NEARWINGS_TIMEOUT", "300")))
    except subprocess.TimeoutExpired as e:
        print(e.output or "", end="")
        sys.exit(f"{e.timeout:.0f}초 안에 끝나지 않았다")
    print(r.stdout, end="")
    sys.exit(r.returncode)


if __name__ == "__main__":
    main()
