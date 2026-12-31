// Một trang itch, hai gói: trang này chọn gói máy tính (index.*) hay gói điện thoại (mobile.*) trước khi nạp engine.
// Ép bằng tay để thử: thêm ?ban=mobile hoặc ?ban=pc vào địa chỉ.
// build_web.py --mobile gắn file này vào index.html; bản xuất chỉ có gói máy tính thì không dùng tới.
(function (root) {
  "use strict";

  // Màn hình điện thoại có 3 điểm ảnh cho mỗi điểm CSS: vẽ đủ thì GPU phải vẽ gấp 4 lần so với 1,5.
  // Phải hạ ở đây: scaling_3d_scale của Godot trên bản web lại làm chậm thêm 32–49%.
  const MAX_DPR = 1.5;
  const MARK = "twf_dang_choi";

  // coarse: con trỏ chính là ngón tay. Laptop có màn cảm ứng thì con trỏ chính vẫn là chuột.
  function choose({ touchPoints, coarse, query }) {
    const forced = new URLSearchParams(query).get("ban");
    if (forced === "mobile" || forced === "pc") return forced;
    return touchPoints > 0 && coarse ? "mobile" : "pc";
  }

  const capDpr = (dpr, kind) => (kind === "mobile" ? Math.min(dpr, MAX_DPR) : dpr);

  const config = (kind, pc, mobile) => (kind === "mobile" && mobile ? mobile : pc);

  // Đánh dấu đang chơi. Trang tự đóng thì xóa dấu; tab bị trình duyệt tắt vì hết bộ nhớ thì dấu còn lại.
  function session(storage) {
    const safe = (f, other) => { try { return f(); } catch { return other; } };
    return {
      died: () => safe(() => storage.getItem(MARK) !== null, false),
      begin: () => safe(() => storage.setItem(MARK, "1")),
      end: () => safe(() => storage.removeItem(MARK)),
    };
  }

  // Lớp phủ kín trang: tiêu đề, giải thích và một nút.
  function overlay(title, text, button, onClick) {
    const box = document.createElement("div");
    box.id = "twf-notice";
    box.style.cssText = "position:fixed;inset:0;z-index:10;display:flex;flex-direction:column;align-items:center;justify-content:center;"
      + "gap:14px;padding:24px;box-sizing:border-box;background:#17120d;color:#f0e4cc;font:16px/1.5 system-ui,sans-serif;text-align:center";
    const h = document.createElement("strong"), p = document.createElement("div"), b = document.createElement("button");
    h.style.fontSize = "20px"; h.textContent = title; p.style.maxWidth = "34em"; p.textContent = text; b.textContent = button;
    b.style.cssText = "min-height:48px;padding:0 28px;border:1px solid #b08b4f;border-radius:8px;background:#3a2a18;color:inherit;font:inherit";
    b.addEventListener("click", () => { box.remove(); onClick(); });
    box.append(h, p, b);
    document.body.append(box);
  }

  // Chạy trong <head>. Trả về {kind, script, ready, watch}: ready xong thì mới được dựng khung vẽ và khởi động game.
  function boot(hasMobile) {
    const kind = hasMobile
      ? choose({ touchPoints: navigator.maxTouchPoints, coarse: matchMedia("(pointer: coarse)").matches, query: location.search })
      : "pc";
    if (kind !== "mobile") return { kind, script: "index.js", ready: Promise.resolve(), watch() {} };
    const real = Object.getOwnPropertyDescriptor(root, "devicePixelRatio");
    Object.defineProperty(root, "devicePixelRatio", { configurable: true, get: () => capDpr(real.get.call(root), kind) });

    let storage = null;
    try { storage = root.sessionStorage; } catch { /* bị chặn: chỉ mất phần nhắc sau khi sập */ }
    const play = session(storage), died = play.died();
    root.addEventListener("pagehide", play.end);
    root.addEventListener("pageshow", (e) => { if (e.persisted) play.begin(); });
    const ready = !died ? Promise.resolve() : new Promise((go) => {
      root.addEventListener("DOMContentLoaded", () => overlay("Lần trước game bị tắt giữa chừng",
        "Có thể điện thoại thiếu bộ nhớ. Hãy đóng bớt ứng dụng và thẻ khác rồi chơi lại.", "Chơi lại", go));
    });
    ready.then(play.begin);
    return {
      kind, script: "mobile.js", ready,
      // GPU hết bộ nhớ thì trình duyệt thu lại khung vẽ, game không vẽ tiếp được. Chặn hộp thoại tiếng Anh của Godot.
      watch(canvas) {
        canvas.addEventListener("webglcontextlost", (e) => {
          e.stopImmediatePropagation();
          e.preventDefault();
          overlay("Máy không đủ bộ nhớ đồ họa",
            "Trình duyệt đã dừng phần vẽ của game. Hãy đóng bớt ứng dụng khác rồi tải lại; phần đã lưu không mất.",
            "Tải lại", () => { play.end(); location.reload(); });
        });
      },
    };
  }

  const api = { choose, config, capDpr, session, boot, MAX_DPR };
  if (typeof module !== "undefined") {
    module.exports = api;
  } else {
    root.PickBuild = api;
  }
})(typeof window !== "undefined" ? window : globalThis);
