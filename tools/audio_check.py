#!/usr/bin/env python3
"""소리 확인: 게임을 무비 메이커(--write-movie)로 돌려 실제로 섞여 나온 소리를 잰다.

장면 열하나를 6초씩(매미를 재는 둘은 22초) 녹음한다(소리는 스피커로 나가지 않는다). 처음 2초는 켤 때 커지는 구간이라 빼고 잰다.
- 낮: 음악과 환경음이 섞여 나온다(RMS −27~−17dBFS, 피크 −1dBFS 아래: Master 리미터).
- 가방을 다 엶: World 버스가 먹먹해진다(음량이 5~10dB 작아지고 2kHz 위 에너지가 반 아래로).
- 밤: 낮보다 조용하지만 들린다.
- 도감: 가방을 연 채여도 도감 곡은 먹먹하지 않다(가방을 열었을 때보다 크고 2kHz 위가 산다).
- 셔터: 누른 순간 높은 소리(2kHz 위)가 바로 앞보다 10dB 넘게 커지고, 이어서 '새로 찾았다!' 징글이 울린다.
- 로딩 화면: 움직임이 시작되면 징글이 울린다.
- 계절: 8월 낮에는 매미가 들리고, 한겨울에는 풀벌레도 매미도 없이 조용하지만 들린다. 매미는 울다가 쉬어서(길게는 10초)
  4초씩 재어 큰 쪽 1/4 자리의 값을 6월과 견준다. 참매미 소리가 몰린 4~5kHz가 바로 아래 높이보다 얼마나 두드러지는지를 잰다:
  크기는 바람과 물, 새의 행동 소리에 따라 때마다 크게 달라진다.
달에 따라 환경음이 달라서 다른 장면은 모두 6월로 세운다.
- 설정 화면: 가방 위인데도 먹먹하지 않고, 음악과 환경음을 반으로 두면 낮보다 10dB 작다. 0으로 두면 아무 소리도 없다.

사용법: python3 tools/audio_check.py [녹음을 남길 폴더]
"""
import sys
import tempfile
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

import numpy as np
from scipy.io import wavfile

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / "tools"))   # -I 로 돌리면 이 폴더가 빠진다
import godot_run

SR = 48000        # 무비 메이커가 섞는 값 (editor/movie_writer/mix_rate 기본값)
FPS = 30
SEC = 6
LONG = {"8월": 22, "6월": 22}   # 이 장면만 길게 (초)
SHOOT = 4.0
SCENES = {
    "낮": ["--hour=12", "--nosplash", "--bag=0"],
    "가방": ["--hour=12", "--nosplash", "--bag=1"],
    "밤": ["--hour=0", "--nosplash", "--bag=0"],
    "도감": ["--hour=12", "--nosplash", "--bag=1", "--dex"],
    "셔터": ["--hour=12", "--nosplash", "--prewarm", "--tool=camera", "--at=99", f"--shoot_at={SHOOT}"],
    "로딩": ["--hour=12"],
    "8월": ["--hour=13", "--month=8", "--nosplash", "--bag=0"],
    "6월": ["--hour=13", "--month=6", "--nosplash", "--bag=0"],
    "1월": ["--hour=13", "--month=1", "--nosplash", "--bag=0"],
    "반": ["--hour=12", "--nosplash", "--bag=1", "--settings", "--prefs=music:0.5,ambience:0.5"],
    "끔": ["--hour=12", "--nosplash", "--bag=1", "--settings", "--prefs=music:0,ambience:0"],
}


def record(out_dir: Path, name: str) -> np.ndarray:
    out_dir.mkdir(parents=True, exist_ok=True)
    out = out_dir / f"{name}.avi"   # 그림을 한 장씩 파일로 쓰면 두 배 걸린다
    sec = LONG.get(name, SEC)
    r = godot_run.run(["--rendering-driver", "opengl3", "--resolution", "270x600", "--write-movie", str(out),
                       "--fixed-fps", str(FPS), "--quit-after", str(sec * FPS), "--",
                       "--density=0.65", "--seed=7", "--sound=1", "--fresh", "--drift=none", *SCENES[name],
                       *([] if any(a.startswith("--month=") for a in SCENES[name]) else ["--month=6"])], timeout=600)
    errors = [l for l in r.stdout.splitlines()
              if ("ERROR" in l or "SCRIPT ERROR" in l) and "resources still in use at exit" not in l and "ALSA" not in l]
    if errors:
        raise SystemExit(f"엔진 오류 ({name}): " + errors[0])
    x = avi_sound(out.read_bytes())
    assert len(x) == sec * SR, len(x)
    wavfile.write(out.with_suffix(".wav"), SR, x)
    return x / 32768.0


def avi_sound(b: bytes) -> np.ndarray:
    """무비 메이커가 쓴 AVI에서 소리만 꺼낸다. 'movi' 뒤에 그림(00db)과 소리(01wb, 16비트 스테레오)가 한 장씩 번갈아 온다."""
    i, sound = b.index(b"movi") + 4, []
    while b[i:i + 4] in (b"00db", b"01wb"):
        n = int.from_bytes(b[i + 4:i + 8], "little")
        if b[i:i + 4] == b"01wb":
            sound.append(b[i + 8:i + 8 + n])
        i += 8 + n + (n & 1)
    return np.frombuffer(b"".join(sound), "<i2").reshape(-1, 2)


def part(x: np.ndarray, a: float, b: float = SEC) -> np.ndarray:
    return x[int(a * SR):int(b * SR)]


def cicada_level(x: np.ndarray) -> float:
    """매미가 두드러지는 4~5kHz가 바로 아래 높이보다 얼마나 큰지(dB): 4초씩 1초 간격으로 잰 것의 큰 쪽 1/4 자리."""
    four = [part(x, t, t + 4) for t in range(2, len(x) // SR - 3)]
    return float(np.percentile([band(y, 4000, 5000) - band(y, 2500, 3500) for y in four], 75))


def rms(x: np.ndarray) -> float:
    return 20 * np.log10(np.sqrt((x ** 2).mean()) + 1e-12)


def peak(x: np.ndarray) -> float:
    return 20 * np.log10(np.abs(x).max() + 1e-12)


def high(x: np.ndarray) -> float:
    """2kHz 위 에너지의 몫."""
    m = x.mean(axis=1)
    f = np.abs(np.fft.rfft(m * np.hanning(len(m)))) ** 2
    return f[np.fft.rfftfreq(len(m), 1 / SR) > 2000].sum() / max(f.sum(), 1e-30)


def band(x: np.ndarray, lo: float, hi: float = SR) -> float:
    """lo~hi Hz 소리만의 크기 (dB). 셔터처럼 짧고 높은 소리와 매미를 음악과 가른다."""
    f = np.fft.rfft(x.mean(axis=1))
    hz = np.fft.rfftfreq(len(x), 1 / SR)
    f[(hz < lo) | (hz > hi)] = 0
    return rms(np.fft.irfft(f, len(x)))


def main() -> None:
    with tempfile.TemporaryDirectory() as tmp:
        base = Path(sys.argv[1]).resolve() if len(sys.argv) > 1 else Path(tmp)
        with ThreadPoolExecutor(godot_run.JOBS) as pool:
            x = dict(zip(SCENES, pool.map(lambda n: record(base, n), SCENES)))
    for name, y in x.items():
        s = part(y, 2.0)
        print(f"{name}: RMS {rms(s):.1f}dBFS, 피크 {peak(y):.1f}dBFS, 2kHz 위 {high(s) * 100:.2f}%")
    day, bag, night, dex, half, off = (rms(part(x[n], 2.0)) for n in ("낮", "가방", "밤", "도감", "반", "끔"))
    before = part(x["셔터"], SHOOT - 0.5, SHOOT - 0.1)
    shutter = band(part(x["셔터"], SHOOT, SHOOT + 0.2), 2000) - band(before, 2000)
    jingle = rms(part(x["셔터"], SHOOT + 0.3, SHOOT + 1.3)) - rms(before)
    launch = rms(part(x["로딩"], 0.0, 1.0))
    cicada = cicada_level(x["8월"]) - cicada_level(x["6월"])
    winter = rms(part(x["1월"], 2.0))
    print(f"가방을 열면 {bag - day:+.1f}dB, 셔터(2kHz 위) {shutter:+.1f}dB, '새로 찾았다!' {jingle:+.1f}dB, 로딩 징글 {launch:.1f}dBFS, 8월 매미(4~5kHz) {cicada:+.1f}dB")
    checks = {
        "낮에 음악과 환경음이 섞여 나온다": -27.0 <= day <= -17.0,
        "피크는 리미터 아래": all(peak(y) <= -0.9 for y in x.values()),
        "가방을 열면 먹먹해진다": -10.0 <= bag - day <= -5.0 and high(part(x["가방"], 2.0)) < high(part(x["낮"], 2.0)) * 0.5,
        "밤에도 들린다": -36.0 <= night < day,
        "도감 곡은 먹먹하지 않다": dex > bag and high(part(x["도감"], 2.0)) > high(part(x["가방"], 2.0)),
        "셔터 소리가 난다": shutter > 10.0,
        "'새로 찾았다!' 징글이 난다": jingle > 2.0,
        "로딩 화면에서 징글이 난다": launch > -35.0,
        "8월 낮에는 매미가 들린다": cicada > 1.7,
        "한겨울 낮에도 들린다": -30.0 <= winter <= -17.0,
        "설정에서 반으로 두면 10dB 작고 먹먹하지 않다": -12.0 <= half - day <= -8.0 and high(part(x["반"], 2.0)) > high(part(x["가방"], 2.0)),
        "설정에서 0으로 두면 조용하다": off < -70.0,
    }
    for what, ok in checks.items():
        print(("ok " if ok else "!! ") + "소리 확인: " + what)
    sys.exit(0 if all(checks.values()) else 1)


if __name__ == "__main__":
    main()
