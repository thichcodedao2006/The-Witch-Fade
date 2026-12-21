// node --test tools/web_export/shader_warm.test.js
const test = require("node:test");
const assert = require("node:assert");
const zlib = require("node:zlib");
const { install, pack, unpack, warm, warmGently, readPack, boot, progress } = require("./shader_warm.js");

// WebGL giả: chỉ nhớ lệnh nào thật sự chạy
function fakeGL() {
  const calls = [];
  const gl = { calls, VERTEX_SHADER: 1, FRAGMENT_SHADER: 2, COMPILE_STATUS: 3, LINK_STATUS: 4, COMPLETION: 0x91b1, made: [] };
  const real = {
    createShader: (type) => ({ type }), shaderSource: (s, t) => { s.src = t; }, compileShader: (s) => { s.compiled = true; },
    getShaderParameter: (s) => !!s.compiled, getShaderInfoLog: () => "log", deleteShader: () => {},
    createProgram: () => { const p = { shaders: [], n: gl.made.push(0) }; gl.made[p.n - 1] = p; return p; }, attachShader: (p, s) => { p.shaders.push(s); }, detachShader: () => {},
    bindAttribLocation: () => {}, transformFeedbackVaryings: () => {},
    linkProgram: (p) => { assert.ok(p.shaders.length === 2 && p.shaders.every((s) => s.compiled), "link khi shader chưa dịch"); p.linked = true; },
    getProgramParameter: (p, what) => (what === gl.COMPLETION ? !!p.done : !!p.linked),
    getExtension: (name) => (name === "KHR_parallel_shader_compile" && gl.parallel ? { COMPLETION_STATUS_KHR: gl.COMPLETION } : null), getProgramInfoLog: () => "", useProgram: (p) => { gl.current = p; }, deleteProgram: (p) => { p.deleted = true; },
    getUniformLocation: (p, name) => ({ p, name }), getActiveUniform: (p) => p, getUniformBlockIndex: (p) => p, uniformBlockBinding: (p) => p, getAttribLocation: (p) => p,
  };
  for (const [name, f] of Object.entries(real)) gl[name] = (...a) => { calls.push(name); return f(...a); };
  return gl;
}
const prog = (v, f, extra = {}) => ({ s: [[1, v], [2, f]], a: [], v: null, ...extra });
// Đúng thứ tự lệnh của Godot
function godotLink(gl, d) {
  const p = gl.createProgram();
  for (const [type, text] of d.s) {
    const s = gl.createShader(type);
    gl.shaderSource(s, text); gl.compileShader(s);
    assert.ok(gl.getShaderParameter(s, gl.COMPILE_STATUS));
    gl.attachShader(p, s);
  }
  for (const [i, n] of d.a) gl.bindAttribLocation(p, i, n);
  if (d.v) gl.transformFeedbackVaryings(p, ...d.v);
  gl.linkProgram(p);
  assert.ok(gl.getProgramParameter(p, gl.LINK_STATUS));
  return p;
}

test("chương trình đã dịch trước thì không dịch lại, và mọi lệnh sau đó dùng đúng nó", () => {
  const gl = fakeGL(), d = prog("v1", "f1");
  install(gl); warm(gl, [d]);
  const before = gl.calls.filter((c) => c === "linkProgram" || c === "compileShader").length;
  const p = godotLink(gl, d);
  assert.strictEqual(gl.calls.filter((c) => c === "linkProgram" || c === "compileShader").length, before);
  gl.useProgram(p);
  assert.notStrictEqual(gl.current, p);
  assert.ok(gl.current.linked);
  assert.strictEqual(gl.getUniformLocation(p, "x").p, gl.current);
  gl.useProgram(null);
  assert.strictEqual(gl.current, null);
});

test("chương trình lạ: dịch như bình thường và báo lại để ghi vào gói", () => {
  const gl = fakeGL(), missed = [];
  install(gl, (d) => missed.push(d)); warm(gl, [prog("v1", "f1")]);
  const d = prog("v1", "KHÁC", { v: [["out_a"], 5] });
  const p = godotLink(gl, d);
  gl.useProgram(p);
  assert.strictEqual(gl.current, p);
  assert.deepStrictEqual(missed, [d]);
});

test("khác cách gắn thuộc tính hoặc feedback thì không được dùng lẫn", () => {
  const gl = fakeGL(); install(gl); warm(gl, [prog("v", "f")]);
  for (const d of [prog("v", "f", { a: [[0, "pos"]] }), prog("v", "f", { v: [["o"], 1] })]) {
    const p = godotLink(gl, d); gl.useProgram(p); assert.strictEqual(gl.current, p);
  }
});

test("hai chương trình giống hệt đang sống cùng lúc không dùng chung một bản", () => {
  const gl = fakeGL(), d = prog("v", "f"); install(gl); warm(gl, [d]);
  const a = godotLink(gl, d), b = godotLink(gl, d);
  gl.useProgram(a); const qa = gl.current; gl.useProgram(b);
  assert.notStrictEqual(gl.current, qa);
});

test("rời map rồi quay lại: bản đã xóa được giữ và dùng lại, kể cả bản không có trong gói", () => {
  const gl = fakeGL(), d = prog("v", "f"), e = prog("v", "lạ"); install(gl); warm(gl, [d]);
  for (const x of [d, e]) {
    const a = godotLink(gl, x); gl.useProgram(a); const q = gl.current; gl.deleteProgram(a);
    assert.ok(!q.deleted);
    const links = gl.calls.filter((c) => c === "linkProgram").length;
    gl.useProgram(godotLink(gl, x));
    assert.strictEqual(gl.current, q);
    assert.strictEqual(gl.calls.filter((c) => c === "linkProgram").length, links);
  }
});

test("gói nguồn shader: nén dòng trùng rồi mở ra y hệt, bỏ chương trình trùng", () => {
  const list = [prog("a\nb\nc", "x\n\ny"), prog("a\nb\nc", "x\n\nz", { a: [[1, "p"]] }), prog("a\nb\nc", "x\n\ny")];
  const p = JSON.parse(JSON.stringify(pack(list)));
  assert.strictEqual(p.lines.length, 7);
  assert.deepStrictEqual(unpack(p), list.slice(0, 2));
});

// Dịch trước nhỏ giọt: mỗi lúc chỉ vài chương trình chờ trình duyệt, để Godot khởi động không phải xếp hàng sau cả gói.
const linked = (gl) => gl.calls.filter((c) => c === "linkProgram").length;
const settle = async () => { for (let i = 0; i < 5; i++) await null; };
function stepper() {
  const waits = [];
  return { wait: () => new Promise((r) => waits.push(r)), step: async () => { const w = waits.shift(); if (w) w(); await settle(); } };
}

test("dịch trước nhỏ giọt: chỉ gửi thêm khi chương trình trước đã dịch xong", async () => {
  const gl = fakeGL(); gl.parallel = true; install(gl);
  const t = stepper(), list = [1, 2, 3, 4, 5].map((n) => prog("v" + n, "f" + n));
  const done = warmGently(gl, list, { limit: 2, wait: t.wait });
  await settle();
  assert.strictEqual(linked(gl), 2);
  await t.step();
  assert.strictEqual(linked(gl), 2, "chưa cái nào xong thì không gửi thêm");
  gl.made[0].done = gl.made[1].done = true;
  await t.step();
  assert.strictEqual(linked(gl), 4, "hai cái xong thì gửi thêm đúng hai");
  gl.made.forEach((p) => { p.done = true; });
  await t.step();
  gl.made.forEach((p) => { p.done = true; }); // cái thứ năm vừa gửi cũng phải dịch xong thì mới coi là xong
  await t.step();
  await done;
  assert.strictEqual(linked(gl), 5);
  const p = godotLink(gl, list[4]); gl.useProgram(p);
  assert.strictEqual(gl.current, gl.made[4], "cái gửi sau cùng vẫn được dùng lại");
});

test("chương trình còn xếp hàng mà Godot xin trước: dịch ngay, bỏ khỏi hàng, không báo thiếu", async () => {
  const gl = fakeGL(), missed = []; gl.parallel = true; install(gl, (d) => missed.push(d));
  const t = stepper(), list = [prog("a", "1"), prog("b", "2"), prog("c", "3")];
  const done = warmGently(gl, list, { limit: 1, wait: t.wait });
  await settle();
  const p = godotLink(gl, list[2]);
  gl.useProgram(p);
  assert.strictEqual(gl.current, p);
  assert.deepStrictEqual(missed, []);
  gl.made.forEach((q) => { q.done = true; });
  await t.step();
  gl.made.forEach((q) => { q.done = true; }); // b vừa gửi cũng phải dịch xong
  await t.step();
  await done;
  assert.strictEqual(linked(gl), 3, "a, b dịch trước + c do Godot dịch; c không bị dịch lần hai");
});

test("trình duyệt không hỏi được 'xong chưa' mà không phải chờ: không dịch trước, Godot tự dịch như khi không có gói", async () => {
  // Không biết cái nào xong thì không giữ được nhịp: gửi cả gói là màn hình đầu phải chờ dịch hết.
  const gl = fakeGL(); install(gl);
  const list = Array.from({ length: 20 }, (_, n) => prog("v" + n, "f"));
  await warmGently(gl, list, { wait: () => Promise.resolve() });
  assert.strictEqual(linked(gl), 0);
  const p = godotLink(gl, list[3]); gl.useProgram(p);
  assert.strictEqual(gl.current, p);
  assert.strictEqual(linked(gl), 1);
});

test("gói shader: đọc được cả khi máy chủ đã tự giải nén (gửi kèm Content-Encoding: gzip)", async () => {
  const list = [prog("a\nb", "c"), prog("a\nb", "d", { a: [[0, "pos"]] })];
  const json = Buffer.from(JSON.stringify(pack(list)));
  assert.deepStrictEqual(await readPack(zlib.gzipSync(json)), list);
  assert.deepStrictEqual(await readPack(json), list);
});

test("tiến độ dịch trước: tăng dần, và chỉ báo xong khi mọi chương trình đang dịch đã dịch xong", async () => {
  // Màn hình nạp của game chờ tới khi báo 1: báo sớm (hàng chờ hết nhưng còn cái đang dịch) là vào game vẫn khựng.
  const gl = fakeGL(); gl.parallel = true; install(gl);
  const t = stepper(), list = [1, 2, 3, 4].map((n) => prog("v" + n, "f" + n));
  let finished = false;
  const done = warmGently(gl, list, { limit: 2, wait: t.wait }).then(() => { finished = true; });
  await settle();
  assert.strictEqual(progress(), 0);
  gl.made[0].done = true;
  await t.step();
  assert.strictEqual(progress(), 0.25);
  gl.made.forEach((p) => { p.done = true; });
  await t.step();
  assert.strictEqual(progress(), 0.75, "hàng chờ đã hết nhưng cái gửi sau cùng còn đang dịch");
  assert.strictEqual(finished, false);
  gl.made[3].done = true;
  await t.step();
  await done;
  assert.strictEqual(progress(), 1);
});

test("tiến độ khi khởi động: 0 lúc gói còn đang tải; 1 khi không dịch trước được (không có phần mở rộng, gói hỏng)", async () => {
  global.location = { hostname: "example.com" };
  const canvasOf = (gl) => ({ getContext: () => gl });
  const glOf = (parallel) => { const gl = fakeGL(); gl.parallel = parallel; gl.getSupportedExtensions = () => []; return gl; };
  const list = [prog("a", "1")];
  let release;
  global.fetch = () => new Promise((r) => { release = r; });
  const booting = boot(canvasOf(glOf(false)), "shaders.json.gz");
  await settle();
  assert.strictEqual(progress(), 0, "gói chưa tải xong: game phải chờ");
  release({ arrayBuffer: async () => Buffer.from(JSON.stringify(pack(list))) });
  await booting;
  assert.strictEqual(progress(), 1, "không hỏi được 'xong chưa': không dịch trước, không bắt game chờ");

  global.fetch = () => Promise.reject(new Error("mạng hỏng"));
  const warn = console.warn; console.warn = () => {};
  await boot(canvasOf(glOf(true)), "shaders.json.gz");
  console.warn = warn;
  assert.strictEqual(progress(), 1, "không tải được gói: không bắt game chờ");
});

test("game cần cùng lúc nhiều bản giống hệt: báo số bản đang cần để ghi vào gói", () => {
  // Nhiều vật liệu chỉ khác cách lọc ảnh sinh ra cùng một shader; game giữ 2–3 bản cùng lúc. Gói chỉ có 1 bản thì bản
  // thứ hai phải dịch ngay giữa lúc chơi (đo trên Chrome: 1,2 giây mỗi bản).
  const gl = fakeGL(), missed = [], d = prog("v", "f"); install(gl, (x, n) => missed.push([x, n])); warm(gl, [d]);
  const a = godotLink(gl, d);
  assert.deepStrictEqual(missed, [], "bản thứ nhất có sẵn");
  godotLink(gl, d);
  assert.deepStrictEqual(missed, [[d, 2]], "bản thứ hai: báo cần 2 bản");
  gl.deleteProgram(a); godotLink(gl, d);
  assert.strictEqual(missed.length, 1, "vẫn chỉ 2 bản cùng lúc (một bản vừa trả lại): không báo thêm");
});

test("gói ghi n bản: dịch sẵn đủ n bản, game cần cùng lúc n bản không phải dịch thêm", () => {
  const gl = fakeGL(), missed = [], d = prog("v", "f"); install(gl, (x, n) => missed.push([x, n]));
  warm(gl, [{ ...d, n: 3 }]);
  const before = linked(gl);
  assert.strictEqual(before, 3);
  const ps = [godotLink(gl, d), godotLink(gl, d), godotLink(gl, d)];
  assert.strictEqual(linked(gl), before, "không dịch thêm bản nào");
  const real = ps.map((p) => { gl.useProgram(p); return gl.current; });
  assert.strictEqual(new Set(real).size, 3, "mỗi bản game cầm là một chương trình riêng");
  assert.deepStrictEqual(missed, []);
});

test("dịch trước nhỏ giọt với n bản: tiến độ tính theo số bản", async () => {
  const gl = fakeGL(); gl.parallel = true; install(gl);
  const t = stepper();
  const done = warmGently(gl, [{ ...prog("a", "1"), n: 2 }, prog("b", "2")], { limit: 8, wait: t.wait });
  await settle();
  assert.strictEqual(linked(gl), 3);
  assert.strictEqual(progress(), 0);
  gl.made.forEach((p) => { p.done = true; });
  await t.step();
  await done;
  assert.strictEqual(progress(), 1);
});

test("gói nguồn shader: giữ số bản n (bỏ khi chỉ 1 bản), trùng thì lấy n lớn nhất", () => {
  const d = prog("a", "x"), e = prog("b", "y");
  const p = JSON.parse(JSON.stringify(pack([{ ...d, n: 2 }, e, { ...d, n: 3 }, { ...e, n: 1 }])));
  assert.deepStrictEqual(unpack(p), [{ ...d, n: 3 }, e]);
});
