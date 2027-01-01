"""Vá cách gói điện thoại đọc chuỗi và tra uniform của game (Godot 4.7.2). build_web.py gọi sau khi xuất.

Godot gửi mã nguồn shader dài khoảng 150 KB cho trình duyệt, và phần nối tìm chỗ hết chuỗi bằng cách dò từng byte trong JavaScript.
Trên Samsung A51 việc dò này chiếm 1/6 thời gian dựng shader. Trình duyệt có sẵn lệnh dò nhanh hơn nhiều (indexOf).

shader_warm.js hoãn dịch những shader chưa được vẽ (program.later). Lúc đó chưa biết shader có uniform nào, nên hỏi uniform nào cũng cấp
một số; tới lúc dịch, uniform không có thật thành null và GPU bỏ qua.
"""
import os

from audio_patch import _swap

SCAN = "if(ignoreNul)return maxIdx;while(heapOrArray[idx]"
FAST = ("if(ignoreNul)return maxIdx;if(maxBytesToRead===undefined&&heapOrArray.indexOf)"
        "{var het=heapOrArray.indexOf(0,idx);if(het>=0)return het}while(heapOrArray[idx]")


def engine(js):
    """mobile.js"""
    return _swap(js, SCAN, FAST, "đọc chuỗi, string_patch.py")


ASK = "if(program=GL.programs[program]){webglPrepareUniformLocationsBeforeFirstUse(program);"
ASK_LATER = ("if(program=GL.programs[program]){if(program.later){const co=program.uniformSizeAndIdsByName[name];if(co)return co[1];"
             "const so=program.uniformIdCounter++;program.uniformLocsById=program.uniformLocsById||{};"
             "program.uniformArrayNamesById=program.uniformArrayNamesById||{};program.uniformSizeAndIdsByName[name]=[1,so];"
             "program.uniformArrayNamesById[so]=name;program.uniformLocsById[so]=GLctx.getUniformLocation(program,name);return so}"
             "webglPrepareUniformLocationsBeforeFirstUse(program);")
START = "var webglPrepareUniformLocationsBeforeFirstUse="
READY = "globalThis.gameLazyUniforms=true;" + START


def uniforms(js):
    """mobile.js"""
    js = _swap(js, ASK, ASK_LATER, "tra uniform, string_patch.py")
    return js if READY in js else _swap(js, START, READY, "tra uniform, string_patch.py")


def patch(build):
    path = os.path.join(build, "mobile.js")
    with open(path, encoding="utf8", newline="") as f:
        text = f.read()
    with open(path, "w", encoding="utf8", newline="") as f:
        f.write(uniforms(engine(text)))
