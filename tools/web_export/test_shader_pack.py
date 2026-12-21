"""python tools/web_export/test_shader_pack.py"""
import os
import tempfile
import unittest

import shader_pack


class Pack(unittest.TestCase):
    def test_gop_them_va_doc_lai_y_het(self):
        a = {"s": [[1, "x\n\ny"], [2, "chữ\nz"]], "a": [[0, "p"]], "v": None}
        b = {"s": [[1, "x\n\ny"], [2, "chữ\nkhác"]], "a": [], "v": [["o"], 5]}
        with tempfile.TemporaryDirectory() as d:
            path = os.path.join(d, "s.gz")
            self.assertEqual(shader_pack.load(path), [])
            self.assertEqual(shader_pack.add([a, a], path), 1)
            self.assertEqual(shader_pack.add([a, b], path), 1)
            self.assertEqual(shader_pack.load(path), [a, b])


    def test_so_ban_can_cung_luc(self):
        # Game giữ cùng lúc nhiều bản giống hệt của một shader: gói ghi số bản lớn nhất từng gặp (n), để màn hình
        # nạp dịch sẵn đủ. Không ghi n khi chỉ cần 1 bản.
        a = {"s": [[1, "v"], [2, "f"]], "a": [], "v": None}
        b = {"s": [[1, "v"], [2, "g"]], "a": [], "v": None}
        with tempfile.TemporaryDirectory() as d:
            path = os.path.join(d, "s.gz")
            self.assertEqual(shader_pack.add([a, b], path), 2)
            self.assertEqual(shader_pack.add([dict(a, n=2)], path), 1, "a cần 2 bản: ghi lại")
            self.assertEqual(shader_pack.add([dict(a, n=2), dict(b, n=1)], path), 0, "không có gì mới")
            self.assertEqual(shader_pack.add([dict(a, n=3), dict(a, n=1)], path), 1)
            self.assertEqual(shader_pack.load(path), [dict(a, n=3), b])


if __name__ == "__main__":
    unittest.main()
