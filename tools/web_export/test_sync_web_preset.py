"""python tools/web_export/test_sync_web_preset.py"""
import json
import struct
import sys
import unittest

import sync_web_preset as sync

D = sync.STAG_FX_DIR


class StagFx(unittest.TestCase):
    def test_bo_hieu_ung_khong_doan_code_nao_goi(self):
        files = {D + n for n in ("MH-HOLE_p2.png", "MH-HOLE_p2_frames.tres", "MH-ART-HOLE_p2.png", "MH-SLEEP.png")}
        self.assertEqual(sync.unused_stag_fx(files, ['StagFx.make("ART-HOLE", phase, px)']),
                         {D + "MH-HOLE_p2.png", D + "MH-HOLE_p2_frames.tres", D + "MH-SLEEP.png"})

    def test_giu_ten_ghep_luc_chay_va_duong_dan_day_du(self):
        files = {D + n for n in ("MH-ART-SHATTER-DL_p2.png", "MH-LEAF_p1_frames.tres", "MH-SPIKEFALL_p3.png", "vfx_mh.json")}
        code = ['StagFx.spawn(w, "ART-SHATTER-" + tag, 1)', 'const L := "%sMH-LEAF_p1_frames.tres"' % D, 'fx_base = "SPIKEFALL"']
        self.assertEqual(sync.unused_stag_fx(files, code), set())

    def test_ten_trong_chu_thich_khong_tinh(self):
        self.assertEqual(sync.unused_stag_fx({D + "MH-NOVA_p1.png"}, ['## trước đây là "NOVA"\nvar a = 1']), {D + "MH-NOVA_p1.png"})


def glb(doc):
    """File .glb tối thiểu: phần JSON (đệm cho chia hết 4), không cần phần dữ liệu nhị phân."""
    body = json.dumps(doc).encode()
    body += b" " * (-len(body) % 4)
    return b"glTF" + struct.pack("<II", 2, 20 + len(body)) + struct.pack("<I", len(body)) + b"JSON" + body


class AnhCuaMoHinh(unittest.TestCase):
    # Bản web từng thiếu ảnh tường thành (ảnh nhúng không tên) và ảnh nhà làng, hoa, nấm (.gltf trỏ ra file ngoài).
    def test_anh_nhung_khong_ten_godot_dat_theo_so_thu_tu(self):
        res = "res://k/TWF_Castle_Wall_Double.glb"
        got = sync.model_images(res, glb({"images": [{"bufferView": 2, "mimeType": "image/png"}]}))
        self.assertIn("res://k/TWF_Castle_Wall_Double_0.png", got)

    def test_anh_nhung_co_ten(self):
        got = sync.model_images("res://k/Cay.glb", glb({"images": [{"bufferView": 1, "name": "La"}]}))
        self.assertIn("res://k/Cay_La.png", got)

    def test_gltf_tro_ra_file_anh_ngoai(self):
        doc = {"images": [{"uri": "T_Brick_Normal.png"}, {"uri": "../chung/Hoa%20Do.png"}], "buffers": [{"uri": "Nha.bin"}]}
        got = sync.model_images("res://a/b/Nha.gltf", json.dumps(doc).encode())
        self.assertEqual(got, {"res://a/b/T_Brick_Normal.png", "res://a/chung/Hoa Do.png"})

    def test_anh_chi_tiet_nha_lang_co_y_bo_ngoai(self):
        for res in sync.LEFT_OUT:
            self.assertTrue(sync.excluded(res, []))
        self.assertFalse(sync.excluded("res://assets/meshes/village/TheWitchFade_LauDai_NhaCua/02_VillageKit_Medieval/glTF/T_Brick_BaseColor.png", []))

    def test_anh_bo_ngoai_duoc_ghi_vao_bo_loc_loai_tru_cua_godot(self):
        # Vật liệu trong scene thường (vd. lâu đài gộp) kéo ảnh theo khi xuất; chỉ exclude_filter mới chặn được.
        got = sync.with_left_out("*.fbx, docs/*")
        self.assertTrue(got.startswith("*.fbx, docs/*, "))
        for res in sync.LEFT_OUT:
            self.assertIn(res[6:], got.split(", "))
        self.assertEqual(sync.with_left_out(got), got)


if __name__ == "__main__":
    unittest.main()
