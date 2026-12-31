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

  const keyOf = (d) => JSON.stringify([d.s, d.a, d.v]);

  // Tiến độ dịch trước, để màn hình nạp của game chờ dịch xong rồi mới cho chơi (scripts/utils/web_shader_wait.gd).
  // idle: chưa khởi động (không có gì để chờ). loading: đang tải gói. warming: đang dịch. done: xong, hoặc không dịch được.
  // serial: máy không dịch song song được, dịch lần lượt theo khu; khi đó tiến độ chỉ tính shader của khu sắp vào.
  const status = { phase: "idle", total: 0, left: 0, area: null, zone: null, mark: "", gl: null, waitFor: null, downloaded: false };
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

  // Bọc các lệnh WebGL của khung vẽ. onMiss(d, n, khu) được gọi khi phải dịch một nguồn chưa có trong gói, khi cần nhiều
  // bản hơn gói đã biết, hoặc khi gói chưa ghi rằng khu đang chơi dùng tới nó.
  function install(gl, onMiss) {
    const real = {};
    const pool = new Map(); // khóa nguồn → các chương trình đã dịch, đang rảnh
    const alias = new WeakMap(); // chương trình Godot cầm → chương trình thật
    const shaders = new WeakMap(); // shader → {type, text, compiled}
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
    // vì Godot đặt lại mọi uniform mỗi khi đổi vật liệu. Chỉ bật trên máy dịch chậm: máy tính giữ cách cũ.
    let shared = null;
    gl.shaderWarmShare = () => { shared = shared || new Map(); };
    const wrap = (name, f) => {
      real[name] = gl[name].bind(gl);
      gl[name] = f;
    };
    const compileNow = (s) => {
      const i = shaders.get(s);
      if (i && !i.compiled) {
        i.compiled = true;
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
      if (i) Object.assign(i, { text, compiled: false });
      real.shaderSource(s, text);
    });
    wrap("compileShader", (s) => {
      const i = shaders.get(s);
      if (!i || !known.has(i.text)) compileNow(s);
    });
    wrap("getShaderParameter", (s, what) => {
      const i = shaders.get(s);
      if (what === gl.COMPILE_STATUS && i && !i.compiled && known.has(i.text)) return true;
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
      const fresh = status.zone !== null && !zonesOf(i.key).has(status.zone);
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
      if (onMiss && ((!waiting && need > (copies.get(i.key) || 0)) || fresh)) report(need);
      return undefined;
    });
    wrap("deleteProgram", (p) => {
      const i = p && programs.get(p);
      if (!i || !i.key) return real.deleteProgram(p);
      live.set(i.key, live.get(i.key) - 1);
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
    // Các lệnh còn lại nhận chương trình ở tham số đầu: đổi sang bản thật.
    for (const name of ["useProgram", "getProgramParameter", "getProgramInfoLog", "getUniformLocation", "getActiveUniform",
      "getActiveAttrib", "getAttribLocation", "getUniformBlockIndex", "uniformBlockBinding", "getActiveUniforms",
      "getActiveUniformBlockParameter", "getActiveUniformBlockName", "getUniformIndices", "getFragDataLocation",
      "getTransformFeedbackVarying", "getUniform", "validateProgram"]) {
      if (gl[name]) wrap(name, (p, ...rest) => real[name]((p && alias.get(p)) || p, ...rest));
    }

    gl.shaderWarm = (d) => {
      const p = real.createProgram();
      for (const [type, text] of d.s) {
        known.add(text);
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
        continue;
      }
      const q = { s: d.s.map(([type, text]) => [type, text.split("\n").map(id)]), a: d.a, v: d.v };
      if (n > 1) q.n = n;
      if (d.z) q.z = d.z;
      seen.set(key, q);
      programs.push(q);
    }
    return { lines, programs };
  }

  function unpack(p) {
    return p.programs.map((d) => ({ s: d.s.map(([type, ids]) => [type, ids.map((i) => p.lines[i]).join("\n")]), a: d.a, v: d.v,
      ...(d.n > 1 ? { n: d.n } : {}), ...(d.z ? { z: d.z } : {}) }));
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
        any = true;
      }
      await wait(any ? REST_MS : IDLE_MS);
    }
    status.phase = "done";
  }

  // Dịch trước cả danh sách, nhỏ giọt. wait(ms) để kiểm thử thay được.
  // drawn: gói điện thoại (khu kèm "!"). Hai gói đặt đồ họa khác nhau nên shader khác nhau; nguồn chưa rõ khu thì gói nào cũng dịch.
  async function warmGently(gl, whole, { limit = LIMIT, wait = sleep, drawn = false, ...serial } = {}) {
    const list = whole.filter((d) => !d.z || d.z.some((z) => z.endsWith("!") === drawn));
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
    return unpack(JSON.parse(new TextDecoder().decode(data)));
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
    install(gl, /^(localhost|127\.0\.0\.1)$/.test(location.hostname) ? recorder() : null);
    if (!gl.getExtension("KHR_parallel_shader_compile")) gl.shaderWarmShare();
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
    return (d, n, zone) => {
      if (off) return;
      if (waiting.push({ ...d, ...(n > 1 ? { n } : {}), ...(zone ? { z: [zone] } : {}) }) === 1) {
        setTimeout(() => {
          const list = waiting;
          waiting = [];
          fetch("__shaders", { method: "POST", body: JSON.stringify(list) }).then((r) => { off = !r.ok; }, () => { off = true; });
        }, 1000);
      }
    };
  }

  const api = { install, warm, warmGently, readPack, pack, unpack, boot, progress, enter, downloaded };
  if (typeof module !== "undefined") {
    module.exports = api;
  } else {
    root.ShaderWarm = api;
  }
})(typeof window !== "undefined" ? window : globalThis);
