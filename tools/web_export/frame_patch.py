"""Vá nhịp khung hình của gói điện thoại (Godot 4.7.2, bản không đa luồng). build_web.py gọi sau khi xuất.

Giới hạn FPS của Godot (Engine.max_fps) trên web là một vòng lặp hỏi giờ liên tục cho tới lúc đủ 33 ms: trên Samsung A51 chiếm 25%
thời gian CPU chỉ để chờ, máy nóng lên rồi tự giảm tốc. Vá: game đặt gameFpsLimit (scripts/utils/mobile_web.gd), trang bỏ qua những
nhịp màn hình thừa, giữa hai khung máy được nghỉ thật.
"""
import os

from audio_patch import _swap

NEXT = "requestAnimationFrame(func){if(globalThis.requestAnimationFrame){requestAnimationFrame(func)}else{"
# due: lúc được chạy khung kế. Sớm hơn một phần tư nhịp vẫn cho chạy, vì mốc của màn hình không rơi đúng bội của 33,3 ms. Trễ quá một
# nhịp thì tính lại từ bây giờ, không chạy dồn để bù.
PACED = ("requestAnimationFrame(func){const muc=globalThis.gameFpsLimit;if(muc&&globalThis.requestAnimationFrame){const nhip=1e3/muc;"
         "const cho=t=>{const hen=MainLoop.due||t;if(t<hen-nhip/4){requestAnimationFrame(cho);return}"
         "MainLoop.due=t-hen>nhip?t+nhip:hen+nhip;func(t)};requestAnimationFrame(cho)}"
         "else if(globalThis.requestAnimationFrame){requestAnimationFrame(func)}else{")
READY = "globalThis.gameFramePacing=true;var MainLoop={"


def engine(js):
    """mobile.js"""
    js = _swap(js, NEXT, PACED, "nhịp khung hình, frame_patch.py")
    return _swap(js, "var MainLoop={", READY, "nhịp khung hình, frame_patch.py") if READY not in js else js


def patch(build):
    path = os.path.join(build, "mobile.js")
    with open(path, encoding="utf8", newline="") as f:
        text = f.read()
    with open(path, "w", encoding="utf8", newline="") as f:
        f.write(engine(text))
