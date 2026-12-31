// Đứng giữa game và GPU của trình duyệt, bỏ những lệnh thừa mà Godot và Emscripten gửi lại ở mỗi khung hình. Hình vẽ ra y hệt.
//
// 1. Trả lời hộ hai câu hỏi lặp lại mỗi khung. Hỏi GPU là phải chờ nó làm xong mọi việc đang dở, nên CPU và GPU phải làm nối
//    đuôi nhau thay vì song song. Đo trên Samsung A51 ở Mộc Quốc: 38% thời gian mỗi khung là đứng chờ hai câu này.
//     - getParameter(SCISSOR_TEST): Emscripten hỏi mỗi lần đẩy khung hình ra trang.
//     - checkFramebufferStatus(): Godot hỏi mỗi khung. Nhớ khung đệm đã ổn, tới khi có ảnh được gắn lại, đổi cỡ hay xóa.
// 2. Bỏ lệnh đặt lại đúng giá trị đang có (gắn cùng ảnh, cùng bộ đệm, cùng uniform…). Ở xóm giao thương mỗi khung có khoảng
//    7.000 lệnh như vậy; mỗi lệnh phải qua trình duyệt, tiến trình GPU rồi tới driver.
// Trạng thái nào chưa rõ thì gửi lệnh như bình thường. gl_cache.test.js so từng lệnh vẽ với một GPU giả không lọc.
(function (root) {
  "use strict";
  const SCISSOR_TEST = 0x0c11, FRAMEBUFFER = 0x8d40, READ_FRAMEBUFFER = 0x8ca8, DRAW_FRAMEBUFFER = 0x8ca9, COMPLETE = 0x8cd5;
  const ELEMENT_ARRAY_BUFFER = 0x8893, ARRAY_BUFFER = 0x8892, TRANSFORM_FEEDBACK_BUFFER = 0x8c8e;
  const UNKNOWN = {}; // chưa biết đang gắn gì: không trùng với thứ gì, nên lệnh đầu tiên luôn được gửi

  function install(gl) {
    // Hàm thật, gọi thẳng với gl. Bỏ qua tên mà khung vẽ này không có.
    const wrap = (name, make) => {
      const real = gl[name];
      if (real) gl[name] = make(real);
    };

    // ---- Bật / tắt và các thiết lập đơn giản: nhớ lần đặt gần nhất
    const caps = new Map(), last = {};
    for (const [name, on] of [["enable", true], ["disable", false]]) {
      wrap(name, (real) => (cap) => {
        if (caps.get(cap) === on) return;
        caps.set(cap, on);
        real.call(gl, cap);
      });
    }
    wrap("getParameter", (real) => (name) => (name === SCISSOR_TEST ? caps.get(name) === true : real.call(gl, name)));
    for (const name of ["depthMask", "depthFunc", "cullFace", "frontFace", "blendFunc", "blendFuncSeparate", "blendEquation",
      "blendEquationSeparate", "colorMask", "viewport", "scissor"]) {
      wrap(name, (real) => {
        const group = name.startsWith("blendFunc") ? "f" : name.startsWith("blendEquation") ? "e" : name;
        return (...v) => {
          const old = last[group];
          if (old && old.name === name && v.every((x, i) => old.v[i] === x)) return;
          last[group] = { name, v };
          real.apply(gl, v);
        };
      });
    }

    // ---- Khung đệm
    let draw = UNKNOWN, read = UNKNOWN;
    let good = new WeakSet(); // những khung đệm đã biết là ổn
    const bound = (target) => (target === READ_FRAMEBUFFER ? read : draw);
    wrap("bindFramebuffer", (real) => (target, framebuffer) => {
      const toDraw = target !== READ_FRAMEBUFFER, toRead = target !== DRAW_FRAMEBUFFER;
      if ((!toDraw || draw === framebuffer) && (!toRead || read === framebuffer)) return;
      if (toDraw) draw = framebuffer;
      if (toRead) read = framebuffer;
      real.call(gl, target, framebuffer);
    });
    wrap("deleteFramebuffer", (real) => (framebuffer) => {
      draw = read = UNKNOWN;
      real.call(gl, framebuffer);
    });
    wrap("checkFramebufferStatus", (real) => (target) => {
      const framebuffer = bound(target), known = framebuffer && framebuffer !== UNKNOWN;
      if (known && good.has(framebuffer)) return COMPLETE;
      const status = real.call(gl, target);
      if (known && status === COMPLETE) good.add(framebuffer);
      return status;
    });
    for (const name of ["framebufferTexture2D", "framebufferTextureLayer", "framebufferRenderbuffer"]) {
      wrap(name, (real) => (target, ...rest) => {
        const framebuffer = bound(target);
        if (framebuffer === UNKNOWN) good = new WeakSet();
        else if (framebuffer) good.delete(framebuffer);
        return real.call(gl, target, ...rest);
      });
    }
    // Ảnh đổi cỡ hay bị xóa có thể đang gắn ở bất kỳ khung đệm nào: quên hết. Lúc chơi các lệnh này hiếm khi được gọi.
    for (const name of ["texImage2D", "texImage3D", "texStorage2D", "texStorage3D", "compressedTexImage2D", "compressedTexImage3D",
      "copyTexImage2D", "renderbufferStorage", "renderbufferStorageMultisample", "deleteRenderbuffer"]) {
      wrap(name, (real) => (...args) => {
        good = new WeakSet();
        return real.apply(gl, args);
      });
    }

    // ---- Ảnh: mỗi ô (unit) có một ảnh cho mỗi loại
    let unit = UNKNOWN;
    const textures = new Map(); // ô → loại → ảnh
    wrap("activeTexture", (real) => (u) => {
      if (unit === u) return;
      unit = u;
      real.call(gl, u);
    });
    wrap("bindTexture", (real) => (target, texture) => {
      if (unit !== UNKNOWN) {
        let slot = textures.get(unit);
        if (!slot) textures.set(unit, slot = new Map());
        if (slot.has(target) && slot.get(target) === texture) return;
        slot.set(target, texture);
      }
      real.call(gl, target, texture);
    });
    wrap("deleteTexture", (real) => (texture) => {
      good = new WeakSet();
      textures.clear();
      return real.call(gl, texture);
    });

    // ---- Bộ đệm và mô tả đỉnh. ELEMENT_ARRAY_BUFFER thuộc về từng VAO, TRANSFORM_FEEDBACK_BUFFER thuộc về từng lượt
    // tính hạt, nên hai loại này luôn gửi.
    let buffers = new Map(), array = UNKNOWN; // array: bộ đệm đang gắn ở ARRAY_BUFFER, thứ vertexAttribPointer dùng tới
    wrap("bindBuffer", (real) => (target, buffer) => {
      if (target === ARRAY_BUFFER) {
        if (array === buffer) return;
        array = buffer;
      } else if (target !== ELEMENT_ARRAY_BUFFER && target !== TRANSFORM_FEEDBACK_BUFFER) {
        if (buffers.has(target) && buffers.get(target) === buffer) return;
        buffers.set(target, buffer);
      }
      real.call(gl, target, buffer);
    });
    for (const name of ["bindBufferBase", "bindBufferRange"]) {
      wrap(name, (real) => (target, index, buffer, offset, size) => { // hai lệnh này gắn luôn cả chỗ gắn chung
        buffers.set(target, buffer);
        if (name === "bindBufferBase") real.call(gl, target, index, buffer);
        else real.call(gl, target, index, buffer, offset, size);
      });
    }
    const fresh = () => ({ on: [], divisor: [], pointer: [] });
    let vao = UNKNOWN, attributes = fresh(), layouts = new WeakMap(), standard = fresh();
    wrap("bindVertexArray", (real) => (array_object) => {
      const next = array_object || null;
      if (vao === next) return;
      vao = next;
      if (next === null) attributes = standard;
      else {
        attributes = layouts.get(next);
        if (!attributes) layouts.set(next, attributes = fresh());
      }
      real.call(gl, array_object);
    });
    const forget = () => { // không chắc còn đúng: coi như chưa biết gì về mọi mô tả đỉnh
      vao = UNKNOWN;
      layouts = new WeakMap();
      standard = fresh();
      attributes = fresh();
    };
    wrap("deleteVertexArray", (real) => (array_object) => { forget(); real.call(gl, array_object); });
    wrap("deleteBuffer", (real) => (buffer) => {
      forget();
      array = UNKNOWN;
      buffers = new Map();
      real.call(gl, buffer);
    });
    for (const [name, on] of [["enableVertexAttribArray", true], ["disableVertexAttribArray", false]]) {
      wrap(name, (real) => (i) => {
        if (attributes.on[i] === on) return;
        attributes.on[i] = on;
        real.call(gl, i);
      });
    }
    wrap("vertexAttribDivisor", (real) => (i, divisor) => {
      if (attributes.divisor[i] === divisor) return;
      attributes.divisor[i] = divisor;
      real.call(gl, i, divisor);
    });
    wrap("vertexAttribPointer", (real) => (i, size, type, normalized, stride, offset) => {
      const p = attributes.pointer[i];
      if (p && array !== UNKNOWN && p.array === array && p.size === size && p.type === type && p.normalized === normalized && p.stride === stride
        && p.offset === offset) return;
      attributes.pointer[i] = { array, size, type, normalized, stride, offset };
      real.call(gl, i, size, type, normalized, stride, offset);
    });
    wrap("vertexAttribIPointer", (real) => (i, size, type, stride, offset) => {
      attributes.pointer[i] = null;
      real.call(gl, i, size, type, stride, offset);
    });

    // ---- Chương trình và uniform. Giá trị nằm trong chương trình, giữ tới lần dịch lại; nhớ ngay trên đối tượng vị trí.
    let program = UNKNOWN;
    wrap("useProgram", (real) => (p) => {
      if (program === p) return;
      program = p;
      real.call(gl, p);
    });
    const places = new WeakMap(); // chương trình → tên → vị trí. Cùng một uniform thì luôn trả về cùng một đối tượng.
    wrap("getUniformLocation", (real) => (p, name) => {
      let known = p && places.get(p);
      if (p && !known) places.set(p, known = new Map());
      if (known && known.has(name)) return known.get(name);
      const place = real.call(gl, p, name);
      if (known && place) known.set(name, place);
      return place;
    });
    wrap("linkProgram", (real) => (p) => { // dịch lại thì mọi uniform về 0
      const known = p && places.get(p);
      if (known) {
        for (const place of known.values()) place.$value = null;
        places.delete(p);
      }
      real.call(gl, p);
    });
    wrap("deleteProgram", (real) => (p) => { program = UNKNOWN; real.call(gl, p); });
    for (const name of ["uniform1i", "uniform1ui", "uniform1f"]) {
      wrap(name, (real) => (place, a) => {
        if (!place) return; // WebGL bỏ qua vị trí null
        const old = place.$value;
        if (old && old.length === 1 && old[0] === a) return;
        place.$value = [a];
        real.call(gl, place, a);
      });
    }
    for (const [name, size] of [["uniform2f", 2], ["uniform3f", 3], ["uniform4f", 4], ["uniform2i", 2], ["uniform3i", 3], ["uniform4i", 4],
      ["uniform2ui", 2], ["uniform3ui", 3], ["uniform4ui", 4]]) {
      wrap(name, (real) => (place, ...v) => {
        if (!place) return;
        const old = place.$value;
        if (old && old.length === size && v.every((x, i) => old[i] === x)) return;
        place.$value = v;
        real.call(gl, place, ...v);
      });
    }
    for (const name of ["uniform1fv", "uniform2fv", "uniform3fv", "uniform4fv", "uniform1iv", "uniform2iv", "uniform3iv", "uniform4iv",
      "uniform1uiv", "uniform2uiv", "uniform3uiv", "uniform4uiv"]) {
      wrap(name, (real) => (place, data, offset = 0, length = 0) => {
        if (!place) return;
        const count = length || data.length - offset;
        let old = place.$value;
        if (count > 8) old = place.$value = null; // mảng dài: so còn tốn hơn gửi
        else if (old && old.length === count) {
          let i = 0;
          while (i < count && old[i] === data[offset + i]) i++;
          if (i === count) return;
          for (; i < count; i++) old[i] = data[offset + i];
        } else place.$value = Array.from(data.subarray ? data.subarray(offset, offset + count) : data.slice(offset, offset + count));
        if (offset || length) real.call(gl, place, data, offset, length);
        else real.call(gl, place, data);
      });
    }
  }

  if (typeof module !== "undefined") {
    module.exports = { install };
  } else {
    root.GLCache = { install };
  }
})(typeof window !== "undefined" ? window : globalThis);
