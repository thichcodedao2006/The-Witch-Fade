// Dịch trước shader trong lúc trình duyệt còn đang tải game.
//
// Vì sao cần: mỗi shader cỡ lớn của Godot mất khoảng 1 giây để trình duyệt dịch, và Godot chờ từng cái một, nên lần
// đầu vào map phải đứng hình gần một phút. Trình duyệt dịch được nhiều cái song song, miễn là không ai hỏi kết quả ngay.
// Cách làm: mở sẵn khung vẽ của game, cho dịch hết nguồn shader đã ghi trong shaders.json.gz, rồi khi Godot xin dịch đúng
// nguồn đó thì đưa luôn bản đã xong. Nguồn lạ (đổi shader, máy khác loại) thì dịch như bình thường, chỉ chậm chứ không sai.
// Shader map trước bỏ đi cũng được giữ lại, nên qua cổng rồi quay về không phải dịch lại.
//
// Cập nhật gói sau khi đổi shader: chạy build bằng tools/web_export/serve.py rồi chơi qua các khu; nguồn nào chưa có sẽ
// tự được ghi thêm vào tools/web_export/shaders.json.gz.
(function (root) {
  "use strict";

  // Mỗi mã nguồn dài khoảng 150 KB và lặp lại ở nhiều chương trình: giữ một bản duy nhất, chỗ khác chỉ ghi số thứ tự của nó.
  const texts = new Map(); // mã nguồn → {id, text}
  const intern = (text) => texts.get(text) || texts.set(text, { id: texts.size, text }).get(text);
  const keyOf = (d) => d.s.map(([type, text]) => type + ":" + intern(text).id).join() + JSON.stringify([d.a, d.v]);

  // Tiến độ dịch trước, để màn hình nạp của game chờ dịch xong rồi mới cho chơi (scripts/utils/web_shader_wait.gd).
  // idle: chưa khởi động (không có gì để chờ). loading: đang tải gói. warming: đang dịch. done: xong, hoặc không dịch được.
  // serial: máy không dịch song song được, dịch lần lượt theo khu; khi đó tiến độ chỉ tính shader của khu sắp vào.
  const status = { phase: "idle", total: 0, left: 0, area: null, zone: null, mark: "", gl: null, waitFor: null, downloaded: false, kinds: {} };
  function progress() {
    if (status.phase === "loading") return 0;
    if (status.phase === "serial") {
      const left = status.area ? status.gl.shaderWarmLeft(status.waitFor([status.area])) : 0;
      status.total = Math.max(status.total, left);
      return left ? (status.total - left) / status.total : 1;
    }
    if (status.phase !== "warming" || status.total === 0) return 1;
    return (status.total - status.left) / status.total;
  }

  // Game báo sắp vào khu nào (tên file scene), lúc màn hình nạp đang che.
  function enter(area) {
    Object.assign(status, { area, zone: area === null ? null : area + status.mark });
    if (status.phase === "serial") status.total = 0;
  }

  // Trang báo đã tải xong game: engine sắp khởi động trên cùng luồng này, máy dịch chậm phải nhường cho nó.
  function downloaded(done = true) {
    status.downloaded = done;
  }

  // Vị trí tạm của một uniform, đưa cho Godot khi chương trình chưa dịch.
  class LaterPlace {
    constructor(plan, name) { Object.assign(this, { plan, name }); }
  }

  // Bọc các lệnh WebGL của khung vẽ. onMiss(d, n, khu, vẽ) được gọi khi phải dịch một nguồn chưa có trong gói, khi cần nhiều
  // bản hơn gói đã biết, hoặc khi gói chưa ghi rằng khu đang chơi dùng tới nó. Gói điện thoại chỉ ghi những cái thật sự được vẽ
  // (vẽ = true).
  function install(gl, onMiss) {
    const real = {};
    const pool = new Map(); // khóa nguồn → các chương trình đã dịch, đang rảnh
    const alias = new WeakMap(); // chương trình Godot cầm → chương trình thật
    const shaders = new WeakMap(); // shader → {type, text, compiled}
    // Godot hỏi lại cả trăm thông tin mỗi lần dựng shader, câu nào cũng phải chờ GPU. Chương trình đã dịch xong thì câu trả lời
    // không đổi nữa, nên nhớ lại: chương trình thật → {câu hỏi: trả lời}.
    const facts = new WeakMap();
    const factsOf = (p) => facts.get(p) || facts.set(p, {}).get(p);
    const programs = new WeakMap(); // chương trình → {shaders, a, v, key}
    const known = new Set(); // nguồn nằm trong gói: hoãn dịch, vì thường không cần tới nữa
    const queue = new Map(); // khóa nguồn → {d, left}: chương trình trong gói, còn left bản chưa tới lượt dịch trước
    let queued = 0; // tổng số bản còn trong hàng
    // Nhiều vật liệu chỉ khác cách lọc ảnh sinh ra cùng một shader, nên game có thể giữ cùng lúc vài bản giống hệt.
    const live = new Map(); // khóa nguồn → số bản game đang giữ
    const copies = new Map(); // khóa nguồn → số bản gói cho dịch sẵn (n), hoặc đã báo cần
    const zones = new Map(); // khóa nguồn → các khu đã biết là dùng tới nó
    const zonesOf = (key) => zones.get(key) || zones.set(key, new Set()).get(key);
    let playing = false; // Godot đã xin shader đầu tiên
    // Dùng chung một chương trình cho mọi vật liệu cùng nguồn (khóa nguồn → chương trình thật, giữ tới hết phiên). Được
    // vì Godot đặt lại mọi uniform mỗi khi đổi vật liệu. Chỉ bật trên máy dịch chậm và gói điện thoại: gói máy tính giữ cách cũ.
    let shared = null;
    gl.shaderWarmShare = () => { shared = shared || new Map(); };
    // Godot dựng mỗi vật liệu 5–6 bản shader (có / không có bóng, vẽ hàng loạt, chỉ độ sâu…) mà thường chỉ vẽ tới 1–2 bản: ở hang
    // ong là 64 trên 216. Ở gói điện thoại, bản nào chưa dịch sẵn thì hoãn: ghi lại những gì Godot dặn (program.later), tới lúc
    // được vẽ mới dịch và làm theo. Trình tự của Godot 4.7.2 sau khi dựng: hỏi LINK_STATUS, useProgram (chưa phải để vẽ), hỏi vị
    // trí uniform, uniform1i / uniform1iv cho các ô ảnh, nối các khối, useProgram(0). Từ lần useProgram sau đó là để vẽ.
    // Cần engine đã vá (string_patch.py): hỏi vị trí uniform nào của chương trình hoãn cũng được cấp.
    let settingUp = null; // chương trình Godot đang dặn dò (lần useProgram đầu tiên sau khi dựng: program.fresh)
    const canWait = () => shared && root.gameLazyUniforms === true;
    const onlyDrawn = () => shared !== null || status.mark !== "";
    const drawnIn = new Map(); // khóa nguồn → các khu đã biết là vẽ tới nó
    const noteDrawn = (p) => {
      const i = programs.get(p);
      if (!i || !i.key || status.zone === null || i.drawn === status.zone) return;
      i.drawn = status.zone;
      const known = drawnIn.get(i.key) || drawnIn.set(i.key, new Set()).get(i.key);
      if (known.has(status.zone)) return;
      known.add(status.zone);
      onMiss({ s: i.shaders.map((s) => [shaders.get(s).type, shaders.get(s).text]), a: i.a, v: i.v }, 1, status.zone, true);
    };
    const translate = (p) => {
      const i = programs.get(p), plan = p.later;
      p.later = undefined;
      let ready = shared.get(i.key) || pool.get(i.key)?.pop();
      if (ready) {
        shared.set(i.key, ready);
        alias.set(p, ready);
      } else {
        const waiting = queue.get(i.key); // còn xếp hàng dịch nền: thôi, dịch ở đây rồi
        if (waiting) {
          queued -= waiting.left;
          queue.delete(i.key);
        }
        i.shaders.forEach(compileNow);
        real.linkProgram(p);
        shared.set(i.key, ready = p);
        if (!gl.getProgramParameter(p, gl.LINK_STATUS)) console.error("Shader không dịch được: " + real.getProgramInfoLog(p));
      }
      real.useProgram(ready);
      for (const [set, name, v] of plan.units) real[set](real.getUniformLocation(ready, name), v);
      for (const [name, binding] of plan.bindings) {
        const at = gl.getUniformBlockIndex(p, name);
        if (at !== 0xffffffff) real.uniformBlockBinding(ready, at, binding);
      }
      const places = p.uniformLocsById; // bảng của Emscripten: số Godot cầm → vị trí
      for (const id in places || {}) if (places[id] instanceof LaterPlace) places[id] = real.getUniformLocation(ready, places[id].name);
    };
    const wrap = (name, f) => {
      real[name] = gl[name].bind(gl);
      gl[name] = f;
    };
    const compileNow = (s) => {
      const i = shaders.get(s);
      if (i && !i.compiled) {
        i.compiled = true;
        real.shaderSource(s, i.text); // tới giờ mới gửi: chương trình có bản dịch sẵn thì không bao giờ cần tới mã nguồn
        real.compileShader(s);
      }
    };

    wrap("createShader", (type) => {
      const s = real.createShader(type);
      if (s) shaders.set(s, { type, text: "", compiled: false });
      return s;
    });
    wrap("shaderSource", (s, text) => {
      const i = shaders.get(s);
      if (!i) return real.shaderSource(s, text);
      Object.assign(i, { text: intern(text).text, compiled: false });
      return undefined;
    });
    wrap("compileShader", (s) => {
      const i = shaders.get(s);
      if (!i || !(canWait() || known.has(i.text))) compileNow(s);
    });
    wrap("getShaderParameter", (s, what) => {
      const i = shaders.get(s);
      if (what === gl.COMPILE_STATUS && i && !i.compiled && (canWait() || known.has(i.text))) return true;
      compileNow(s);
      return real.getShaderParameter(s, what);
    });
    wrap("createProgram", () => {
      const p = real.createProgram();
      if (p) programs.set(p, { shaders: [], a: [], v: null, key: "" });
      return p;
    });
    wrap("attachShader", (p, s) => {
      programs.get(p)?.shaders.push(s);
      real.attachShader(p, s);
    });
    wrap("bindAttribLocation", (p, index, name) => {
      programs.get(p)?.a.push([index, name]);
      real.bindAttribLocation(p, index, name);
    });
    wrap("transformFeedbackVaryings", (p, names, mode) => {
      const i = programs.get(p);
      if (i) i.v = [names, mode];
      real.transformFeedbackVaryings(p, names, mode);
    });
    wrap("linkProgram", (p) => {
      const i = programs.get(p);
      if (!i) return real.linkProgram(p);
      const d = { s: i.shaders.map((s) => [shaders.get(s).type, shaders.get(s).text]), a: i.a, v: i.v };
      i.key = keyOf(d);
      live.set(i.key, (live.get(i.key) || 0) + 1);
      playing = true;
      p.fresh = true;
      const fresh = !onlyDrawn() && status.zone !== null && !zonesOf(i.key).has(status.zone);
      if (fresh) zonesOf(i.key).add(status.zone);
      const report = (n) => {
        copies.set(i.key, Math.max(n, copies.get(i.key) || 0));
        if (onMiss) onMiss(d, copies.get(i.key), status.zone);
      };
      const ready = shared?.get(i.key) || pool.get(i.key)?.pop();
      if (ready) {
        shared?.set(i.key, ready);
        if (fresh) report(live.get(i.key));
        alias.set(p, ready);
        return undefined;
      }
      if (canWait()) {
        p.later = { units: [], bindings: [], blocks: [] };
        return undefined;
      }
      i.shaders.forEach(compileNow);
      real.linkProgram(p);
      shared?.set(i.key, p);
      // Còn xếp hàng: Godot cần trước nên tự dịch luôn, bớt một bản khỏi hàng. Cái đó đã có trong gói, không báo thiếu.
      const waiting = queue.get(i.key);
      if (waiting) {
        queued--;
        if (--waiting.left === 0) queue.delete(i.key);
      }
      // Không có sẵn bản nào: báo số bản game đang cần cùng lúc, nếu nhiều hơn gói đã biết (nguồn lạ: 0 bản).
      const need = live.get(i.key);
      if (onMiss && !onlyDrawn() && ((!waiting && need > (copies.get(i.key) || 0)) || fresh)) report(need);
      return undefined;
    });
    wrap("deleteProgram", (p) => {
      const i = p && programs.get(p);
      if (!i || !i.key) return real.deleteProgram(p);
      live.set(i.key, live.get(i.key) - 1);
      if (p.later) return real.deleteProgram(p); // chưa từng được vẽ: không có gì để giữ
      const kept = alias.get(p) || p;
      if (shared?.get(i.key) !== kept) {
        if (!pool.has(i.key)) pool.set(i.key, []);
        pool.get(i.key).push(kept);
      }
      if (alias.has(p)) {
        alias.delete(p);
        real.deleteProgram(p);
      }
      return undefined;
    });
    // Những câu hỏi có trả lời không đổi: hỏi GPU một lần.
    const actual = (p) => (p && alias.get(p)) || p;
    // Chương trình còn hoãn: coi như dịch được, uniform nào cũng có (vá ở string_patch.py), khối nào cũng có.
    const waiting = {
      getProgramParameter: (plan, what) => (what === gl.LINK_STATUS ? true : 0),
      getActiveUniform: () => null,
      getUniformLocation: (plan, name) => new LaterPlace(plan, name),
    };
    const FIXED = [gl.LINK_STATUS, gl.ACTIVE_UNIFORMS, gl.ACTIVE_ATTRIBUTES, gl.ACTIVE_UNIFORM_BLOCKS];
    const remember = (name, fixed = () => true) => {
      if (!gl[name]) return;
      wrap(name, (p, what) => {
        if (p?.later) return waiting[name](p.later, what);
        p = actual(p);
        if (!p || !fixed(what)) return real[name](p, what);
        const known = factsOf(p), q = name + ":" + what;
        if (q in known) return known[q];
        const answer = real[name](p, what);
        if (answer || answer === 0) known[q] = answer; // chưa dịch xong, dịch hỏng thì lần sau hỏi lại
        return answer;
      });
    };
    remember("getProgramParameter", (what) => what !== undefined && FIXED.includes(what));
    remember("getActiveUniform");
    remember("getUniformLocation");
    // Tên các khối của một chương trình → số thứ tự. null: có khối dạng mảng, để GPU trả lời.
    const blocksOf = (p) => {
      const known = factsOf(p);
      if (known.blocks === undefined) {
        const names = Array.from({ length: gl.getProgramParameter(p, gl.ACTIVE_UNIFORM_BLOCKS) }, (_, i) => gl.getActiveUniformBlockName(p, i));
        known.blocks = names.some((n) => n.includes("[")) ? null : Object.fromEntries(names.map((n, i) => [n, i]));
      }
      return known.blocks;
    };
    wrap("getUniformBlockIndex", (p, name) => {
      if (p?.later) return p.later.blocks.push(name) - 1;
      p = actual(p);
      const blocks = p && gl.getActiveUniformBlockName && gl.getProgramParameter(p, gl.LINK_STATUS) ? blocksOf(p) : null;
      return blocks ? blocks[name] ?? 0xffffffff : real.getUniformBlockIndex(p, name); // 0xffffffff: INVALID_INDEX
    });
    // Hỏi sẵn mọi câu Godot sẽ hỏi, lúc màn hình nạp đang che.
    gl.shaderWarmLearn = (p) => {
      if (!gl.getActiveUniformBlockName || !gl.getProgramParameter(p, gl.LINK_STATUS)) return;
      const uniforms = gl.getProgramParameter(p, gl.ACTIVE_UNIFORMS);
      for (let i = 0; i < uniforms; i++) gl.getActiveUniform(p, i);
      blocksOf(p);
    };
    wrap("uniformBlockBinding", (p, at, binding) => {
      if (p?.later) p.later.bindings.push([p.later.blocks[at], binding]);
      else real.uniformBlockBinding(actual(p), at, binding);
    });
    // Ở bước dặn dò Godot chỉ đặt số ô ảnh: một ô (uniform1i) hay cả mảng (uniform1iv, đọc từ bộ nhớ của game nên phải chép lại).
    if (gl.uniform1i) {
      wrap("uniform1i", (place, v) => {
        if (place instanceof LaterPlace) place.plan.units.push(["uniform1i", place.name, v]);
        else real.uniform1i(place, v);
      });
      wrap("uniform1iv", (place, data, from = 0, count = 0) => {
        if (place instanceof LaterPlace) place.plan.units.push(["uniform1iv", place.name, data.slice(from, count ? from + count : undefined)]);
        else if (from || count) real.uniform1iv(place, data, from, count);
        else real.uniform1iv(place, data);
      });
    }
    wrap("useProgram", (p) => {
      if (p && (p.fresh || p === settingUp)) {
        p.fresh = false;
        settingUp = p;
        if (!p.later) real.useProgram(actual(p));
        return;
      }
      settingUp = null;
      if (p) {
        if (p.later) translate(p);
        if (onMiss && onlyDrawn()) noteDrawn(p);
      }
      real.useProgram(actual(p));
    });
    // Các lệnh còn lại nhận chương trình ở tham số đầu: đổi sang bản thật.
    for (const name of ["getProgramInfoLog", "getActiveAttrib", "getAttribLocation", "getActiveUniforms",
      "getActiveUniformBlockParameter", "getActiveUniformBlockName", "getUniformIndices", "getFragDataLocation",
      "getTransformFeedbackVarying", "getUniform", "validateProgram"]) {
      if (gl[name]) {
        wrap(name, (p, ...rest) => {
          if (p?.later) translate(p); // câu hỏi chỉ chương trình đã dịch mới trả lời được
          return real[name](actual(p), ...rest);
        });
      }
    }

    const noteKnown = (key, d) => { if (d.u) drawnIn.set(key, new Set([...(drawnIn.get(key) || []), ...d.u])); };
    gl.shaderWarm = (d) => {
      const p = real.createProgram();
      for (const [type, text] of d.s) {
        known.add(intern(text).text);
        const s = real.createShader(type);
        real.shaderSource(s, text);
        real.compileShader(s);
        real.attachShader(p, s);
        gl.deleteShader(s); // chương trình còn giữ nó tới khi dịch xong
      }
      for (const [index, name] of d.a) real.bindAttribLocation(p, index, name);
      if (d.v) real.transformFeedbackVaryings(p, d.v[0], d.v[1]);
      real.linkProgram(p); // không hỏi kết quả: hỏi là phải chờ
      const key = keyOf(d);
      copies.set(key, Math.max(copies.get(key) || 0, d.n || 1));
      for (const z of d.z || []) zonesOf(key).add(z);
      noteKnown(key, d);
      if (!pool.has(key)) pool.set(key, []);
      pool.get(key).push(p);
      return p;
    };
    gl.shaderWarmQueue = (list) => {
      for (const d of list) {
        const key = keyOf(d);
        if (queue.has(key)) continue;
        queue.set(key, { d, left: d.n || 1 });
        for (const z of d.z || []) zonesOf(key).add(z);
        noteKnown(key, d);
        queued += d.n || 1;
      }
    };
    gl.shaderWarmPending = () => queued > 0;
    gl.shaderWarmPlaying = () => playing;
    // inZones: chỉ tính những khu này, theo thứ tự ưu tiên. Bỏ trống: cả hàng.
    const waitingIn = (zone) => [...queue].filter(([, w]) => zone === null || (w.d.z || []).includes(zone));
    gl.shaderWarmLeft = (inZones) => (inZones ? inZones.flatMap(waitingIn).reduce((n, [, w]) => n + w.left, 0) : queued);
    gl.shaderWarmNext = (inZones = [null]) => {
      for (const zone of inZones) {
        for (const [key, w] of zone === null ? queue : waitingIn(zone)) {
          queued--;
          if (--w.left === 0) queue.delete(key);
          return gl.shaderWarm(w.d);
        }
      }
      return null;
    };
  }

  function warm(gl, list) {
    for (const d of list) for (let k = 0; k < (d.n || 1); k++) gl.shaderWarm(d);
  }

  // Các nguồn giống nhau tới 95%: lưu mỗi dòng một lần. n: số bản game cần cùng lúc (không ghi khi chỉ 1 bản).
  // z: những khu dùng tới (tên file scene, "menu" cho menu chính); chưa biết thì không ghi.
  // u: những khu của gói điện thoại thật sự vẽ tới nó.
  function pack(list) {
    const lines = [], at = new Map(), seen = new Map(), programs = [];
    const id = (line) => {
      if (!at.has(line)) at.set(line, lines.push(line) - 1);
      return at.get(line);
    };
    for (const d of list) {
      const key = keyOf(d), n = d.n || 1;
      if (seen.has(key)) {
        const q = seen.get(key);
        if (n > (q.n || 1)) q.n = n;
        if (d.z) q.z = [...new Set([...(q.z || []), ...d.z])];
        if (d.u) q.u = [...new Set([...(q.u || []), ...d.u])];
        continue;
      }
      const q = { s: d.s.map(([type, text]) => [type, text.split("\n").map(id)]), a: d.a, v: d.v };
      if (n > 1) q.n = n;
      if (d.z) q.z = d.z;
      if (d.u) q.u = d.u;
      seen.set(key, q);
      programs.push(q);
    }
    return { lines, programs };
  }

  function unpack(p) {
    return p.programs.map((d) => ({ s: d.s.map(([type, ids]) => [type, ids.map((i) => p.lines[i]).join("\n")]), a: d.a, v: d.v,
      ...(d.n > 1 ? { n: d.n } : {}), ...(d.z ? { z: d.z } : {}), ...(d.u ? { u: d.u } : {}) }));
  }

  // Đúng các tham số Godot dùng khi mở khung vẽ: lần gọi sau của Godot sẽ nhận lại chính khung này.
  const CONTEXT = { alpha: false, depth: true, stencil: false, antialias: false, premultipliedAlpha: true,
    preserveDrawingBuffer: true, powerPreference: "default", failIfMajorPerformanceCaveat: false };
  // Mỗi lúc chỉ để chừng này chương trình chờ trình duyệt dịch. Gửi cả gói một lúc thì nếu gói game tải xong sớm (mạng
  // rất nhanh), Godot khởi động phải xếp hàng sau hết: đo tại máy, màn hình đầu hiện sau 15 giây thay vì 5,5 giây.
  // Để ít quá thì dịch chậm: với mạng giả tải gói 15 giây, vào rừng mất 18,9 giây khi để 12, còn 13,5 giây khi để 32.
  const LIMIT = 32;
  const POLL_MS = 8;
  const sleep = (ms) => new Promise((r) => setTimeout(r, ms));

  // Máy không dịch song song (điện thoại GPU Mali): mỗi shader khoảng 0,2 giây và phải chờ từng cái, nên chỉ dịch
  //  - lúc trang còn đang tải game: những cái của menu và map đầu;
  //  - lúc màn hình nạp che: những cái của khu sắp vào (enter()).
  // Mỗi lượt tối đa SLICE_MS rồi nhường cho trang vẽ; màn hình nạp chỉ cần nhích thanh tiến độ nên được AREA_SLICE_MS.
  // Lúc đang chơi thì không dịch gì.
  const SLICE_MS = 100, AREA_SLICE_MS = 600, REST_MS = 16, IDLE_MS = 60;
  const FIRST = ["menu", "wood"];
  // Khu kèm dấu "!" (ghi khi chạy thử gói điện thoại) là những shader game thật sự vẽ tới ở khu đó, không kể hiệu ứng ẩn
  // mà bản máy tính làm nóng sẵn. Có danh sách ấy thì chỉ chờ nó; hiệu ứng ẩn để Godot tự dịch khi xuất hiện.
  const needed = (list) => {
    const known = new Set(list.flatMap((d) => d.z || []));
    return (areas) => areas.map((a) => (known.has(a + "!") ? a + "!" : a));
  };
  async function warmSerially(gl, list, { wait, now = () => performance.now(), slice = SLICE_MS, areaSlice = AREA_SLICE_MS, first = FIRST }) {
    gl.shaderWarmShare();
    gl.shaderWarmQueue(list.filter((d) => d.z && d.z.length).map((d) => ({ ...d, n: 1 })));
    Object.assign(status, { phase: "serial", total: 0, gl, waitFor: needed(list) });
    while (gl.shaderWarmPending()) {
      const zones = status.waitFor(status.area ? [status.area] : status.downloaded || gl.shaderWarmPlaying() ? [] : first);
      const start = now();
      let any = false;
      const most = status.area ? areaSlice : slice;
      for (let p; now() - start < most && (p = gl.shaderWarmNext(zones));) {
        gl.getProgramParameter(p, gl.LINK_STATUS); // hỏi là chờ dịch xong, nên mới đo được thời gian
        gl.shaderWarmLearn(p);
        any = true;
      }
      await wait(any ? REST_MS : IDLE_MS);
    }
    status.phase = "done";
  }

  // Gói điện thoại: khu nào đã ghi những shader thật sự được vẽ (u) thì khu đó chỉ dịch trước chúng, không dịch những bản Godot dựng
  // mà không vẽ. Khu chưa ghi thì theo danh sách cũ (z).
  function drawnOnly(list) {
    const recorded = new Set(list.flatMap((d) => d.u || []));
    return list.map((d) => (d.z || d.u ? { ...d, z: [...(d.z || []).filter((z) => !recorded.has(z)), ...(d.u || [])] } : d));
  }

  // Dịch trước cả danh sách, nhỏ giọt. wait(ms) để kiểm thử thay được.
  // drawn: gói điện thoại (khu kèm "!"). Hai gói đặt đồ họa khác nhau nên shader khác nhau; nguồn chưa rõ khu thì gói nào cũng dịch.
  async function warmGently(gl, whole, { limit = LIMIT, wait = sleep, drawn = false, ...serial } = {}) {
    const list = (drawn ? drawnOnly(whole) : whole).filter((d) => (d.z ? d.z.some((z) => z.endsWith("!") === drawn) : !d.u));
    if (drawn) {
      gl.shaderWarmShare();
      for (const d of list) if (d.n > 1) d.n = 1; // dùng chung thì một bản là đủ
    }
    // Có phần mở rộng này thì hỏi "xong chưa" không phải chờ, nên giữ được nhịp trong lúc game vẫn chạy.
    const ext = gl.getExtension("KHR_parallel_shader_compile");
    if (!ext) return warmSerially(gl, list, { wait, ...serial });
    gl.shaderWarmQueue(list);
    Object.assign(status, { phase: "warming", total: gl.shaderWarmLeft(), left: gl.shaderWarmLeft() });
    let busy = [];
    for (;;) {
      busy = busy.filter((p) => !gl.getProgramParameter(p, ext.COMPLETION_STATUS_KHR));
      while (busy.length < limit && gl.shaderWarmPending()) busy.push(gl.shaderWarmNext());
      // Chỉ xong khi hàng chờ hết *và* cái đang dịch cũng xong: Godot cần cái nào còn đang dịch thì vẫn phải chờ.
      status.left = gl.shaderWarmLeft() + busy.length;
      if (status.left === 0) {
        status.phase = "done";
        return;
      }
      await wait(POLL_MS);
    }
  }

  // Đọc gói shader. Máy chủ có thể đã tự giải nén (gửi kèm Content-Encoding: gzip): chỉ giải nén khi còn dấu gzip 1f 8b.
  async function readPack(bytes) {
    let data = new Uint8Array(bytes);
    if (data[0] === 0x1f && data[1] === 0x8b) {
      const stream = new Blob([data]).stream().pipeThrough(new DecompressionStream("gzip"));
      data = new Uint8Array(await new Response(stream).arrayBuffer());
    }
    const whole = JSON.parse(new TextDecoder().decode(data));
    status.kinds = whole.kinds || {};
    return unpack(whole);
  }

  // Kiểu hiệu ứng đã ghi của từng khu (scripts/utils/effect_kinds.gd): game dựng sẵn chúng ở màn hình nạp. Trả về chuỗi JSON.
  function kinds(area, mark = status.mark) {
    return JSON.stringify(status.kinds[area + mark] || []);
  }

  // Chạy thử tại máy thì ghi thêm những gì còn thiếu qua serve.py.
  const isLocal = (host) => /^(localhost|127\.0\.0\.1)$/.test(host);
  const learning = () => isLocal(location.hostname);
  function sendKinds(area, list, { host = location.hostname, mark = status.mark, fetcher = fetch } = {}) {
    if (!isLocal(host)) return;
    fetcher("__kinds", { method: "POST", body: JSON.stringify({ zone: area + mark, kinds: JSON.parse(list) }) }).catch(() => {});
  }

  // drawn: gói điện thoại, không làm nóng hiệu ứng ẩn, nên shader nào được xin cũng là thứ thật sự vẽ tới.
  async function boot(canvas, url, { drawn = false } = {}) {
    const gl = canvas.getContext("webgl2", CONTEXT);
    if (!gl) return;
    if (root.GLCache) root.GLCache.install(gl);
    // Godot bật mọi phần mở rộng trước khi dịch; bật sau thì nguồn đã dịch có thể không hợp lệ.
    for (const e of gl.getSupportedExtensions()) {
      if (!/lose_context|debug/.test(e)) gl.getExtension(e);
    }
    install(gl, learning() ? recorder() : null);
    if (drawn || !gl.getExtension("KHR_parallel_shader_compile")) gl.shaderWarmShare();
    status.mark = drawn ? "!" : "";
    Object.assign(status, { phase: "loading", zone: "menu" + status.mark });
    try {
      await warmGently(gl, await readPack(await (await fetch(url)).arrayBuffer()), { drawn });
    } catch (e) {
      status.phase = "done";
      console.warn("Không dịch trước được shader, game vẫn chạy nhưng vào map lần đầu sẽ lâu:", e);
    }
  }

  // Chạy thử tại máy: gửi nguồn chưa có trong gói cho serve.py ghi lại.
  function recorder() {
    let waiting = [], off = false;
    return (d, n, zone, drawn) => {
      if (off) return;
      if (waiting.push({ ...d, ...(n > 1 ? { n } : {}), ...(zone ? { [drawn ? "u" : "z"]: [zone] } : {}) }) === 1) {
        setTimeout(() => {
          const list = waiting;
          waiting = [];
          fetch("__shaders", { method: "POST", body: JSON.stringify(list) }).then((r) => { off = !r.ok; }, () => { off = true; });
        }, 1000);
      }
    };
  }

  const api = { install, warm, warmGently, readPack, pack, unpack, boot, progress, enter, downloaded, kinds, sendKinds, learning };
  if (typeof module !== "undefined") {
    module.exports = api;
  } else {
    root.ShaderWarm = api;
  }
})(typeof window !== "undefined" ? window : globalThis);
