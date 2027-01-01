// Đổi sheet RGBA thành ảnh xám 8-bit chứa số thứ tự màu, kèm ảnh bảng màu 256 × số hàng, và cắt viền trống của khung.
// Sheet đã cắt mà vẫn quá MaxSide thì xếp lại lưới (thứ tự khung giữ nguyên); một ảnh không chứa hết thì tách làm hai.
// Gọi qua convert.ps1. Viết theo C# 5 để Add-Type của Windows PowerShell 5.1 biên dịch được.
using System;
using System.Collections.Generic;
using System.Drawing;
using System.Drawing.Imaging;
using System.IO;
using System.IO.Compression;
using System.Linq;
using System.Runtime.InteropServices;
using System.Text;
using System.Threading.Tasks;

public class SheetJob
{
    public string Src, Dst, SrcRes, Crop;
    public int Cell, Row, Split;      // Split: khung đầu của ảnh thứ hai khi phải tách, 0 = giữa sheet
    // Kết quả
    public int Width, Height, X0, Y0, W, H;
    public SheetPart[] Parts;         // một phần, lưới như sheet gốc, nếu sheet vừa MaxSide
    public Dictionary<int, long> Colors;
}

// Một ảnh đã đổi: chứa các khung [First, First + Frames) của sheet gốc, xếp thành Cols × Rows ô.
public class SheetPart
{
    public string File;
    public int First, Frames, Cols, Rows;
}

public static class PaletteSheet
{
    // Khoảng 1/4 máy Android không nhận ảnh có cạnh quá 4096: nhân vật thành ô đen hoặc biến mất.
    public static int MaxSide = 4096;

    const int OpaqueAlpha = 128;      // alpha thấp hơn thì coi là trong suốt (shader cũng cắt ở 0.5)
    const int MaxColors = 255;        // ô 0 dành cho trong suốt

    public static string Convert(SheetJob[] jobs, string palettePath, string paletteRes, string layoutPath, int rows, int threads)
    {
        var opt = new ParallelOptions { MaxDegreeOfParallelism = threads };
        Parallel.ForEach(jobs, opt, j => { Measure(j); j.Parts = Arrange(j); });

        var lookup = new Dictionary<int, byte>[rows];
        var palette = new byte[256 * 4 * rows];
        var counts = new int[rows];
        for (int r = 0; r < rows; r++)
        {
            var total = new Dictionary<int, long>();
            foreach (var j in jobs.Where(x => x.Row == r))
                foreach (var kv in j.Colors) { long n; total.TryGetValue(kv.Key, out n); total[kv.Key] = n + kv.Value; }
            counts[r] = total.Count;
            lookup[r] = BuildRow(total, palette, r);
        }

        Directory.CreateDirectory(Path.GetDirectoryName(palettePath));
        WritePng(palettePath, 256, rows, 4, palette);
        Parallel.ForEach(jobs, opt, j => Encode(j, lookup[j.Row]));
        File.WriteAllText(layoutPath, Layout(jobs, paletteRes, counts), new UTF8Encoding(false));

        long before = jobs.Sum(j => (long)j.Width * j.Height * 4);
        long after = jobs.Sum(j => j.Parts.Sum(p => (long)(p.Cols * j.W) * (p.Rows * j.H)));
        return string.Format("{0} sheet: {1:0.0} MB -> {2:0.0} MB; so mau moi hang: {3}",
            jobs.Length, before / 1048576.0, after / 1048576.0, string.Join(", ", counts));
    }

    static int[] Load(string file, out int w, out int h)
    {
        using (var bmp = new Bitmap(file))
        {
            w = bmp.Width; h = bmp.Height;
            var data = bmp.LockBits(new Rectangle(0, 0, w, h), ImageLockMode.ReadOnly, PixelFormat.Format32bppArgb);
            var px = new int[w * h];
            Marshal.Copy(data.Scan0, px, 0, px.Length);
            bmp.UnlockBits(data);
            return px;
        }
    }

    static bool Opaque(int v) { return ((v >> 24) & 255) >= OpaqueAlpha; }

    // Lượt 1: đếm màu và tìm khung cắt chung cho mọi khung hình của sheet.
    static void Measure(SheetJob j)
    {
        int w, h, c = j.Cell;
        var px = Load(j.Src, out w, out h);
        if (w % c != 0 || h % c != 0) throw new Exception(j.Src + ": kich thuoc khong chia het cho khung " + c);
        j.Width = w; j.Height = h;
        var hist = new Dictionary<int, long>();
        int x0 = c, y0 = c, x1 = -1, y1 = -1, last = 0; long run = 0;
        for (int y = 0; y < h; y++)
        {
            int cy = y % c;
            for (int x = 0; x < w; x++)
            {
                int v = px[y * w + x];
                if (!Opaque(v)) continue;
                v &= 0xFFFFFF;
                if (v == last) run++;
                else { Add(hist, last, run); last = v; run = 1; }
                int cx = x % c;
                if (cx < x0) x0 = cx; if (cx > x1) x1 = cx;
                if (cy < y0) y0 = cy; if (cy > y1) y1 = cy;
            }
        }
        Add(hist, last, run);
        if (x1 < 0) throw new Exception(j.Src + ": sheet trong");
        j.Colors = hist;

        // Chừa 1 px viền, kích thước khung luôn chẵn để tâm khung không rơi vào nửa điểm ảnh.
        if (j.Crop == "symmetric")
        {
            int half = c / 2;
            j.W = 2 * Math.Min(half, Math.Max(half - x0, x1 + 1 - half) + 1);
            j.H = 2 * Math.Min(half, Math.Max(half - y0, y1 + 1 - half) + 1);
            j.X0 = half - j.W / 2; j.Y0 = half - j.H / 2;
        }
        else if (j.Crop == "box")
        {
            Grow(c, ref x0, ref x1); Grow(c, ref y0, ref y1);
            j.X0 = x0; j.Y0 = y0; j.W = x1 - x0 + 1; j.H = y1 - y0 + 1;
        }
        else throw new Exception("crop phai la symmetric hoac box: " + j.Crop);
    }

    static SheetPart[] Arrange(SheetJob j)
    {
        int cols = j.Width / j.Cell, rows = j.Height / j.Cell, total = cols * rows;
        if (cols * j.W <= MaxSide && rows * j.H <= MaxSide)
            return new[] { new SheetPart { File = j.Dst, Frames = total, Cols = cols, Rows = rows } };
        var one = Pack(j, j.Dst, 0, total);
        if (one != null) return new[] { one };
        int cut = j.Split > 0 ? j.Split : (rows + 1) / 2 * cols;
        string second = Path.Combine(Path.GetDirectoryName(j.Dst), Path.GetFileNameWithoutExtension(j.Dst) + "_2.png");
        var parts = new[] { Pack(j, j.Dst, 0, cut), Pack(j, second, cut, total - cut) };
        if (parts.Contains(null))
            throw new Exception(string.Format("{0}: {1} khung {2}x{3} khong vua hai anh {4} (tach o khung {5})", j.Src, total, j.W, j.H, MaxSide, cut));
        return parts;
    }

    // Lưới chứa đủ số khung mà ít ô thừa nhất, bằng nhau thì vuông nhất. null: một ảnh không chứa hết.
    static SheetPart Pack(SheetJob j, string file, int first, int frames)
    {
        SheetPart best = null; int waste = 0, side = 0;
        for (int c = 1; c <= MaxSide / j.W && frames > 0; c++)
        {
            int r = (frames + c - 1) / c, w = c * r - frames, s = Math.Max(c * j.W, r * j.H);
            if (r * j.H > MaxSide || best != null && (w > waste || w == waste && s >= side)) continue;
            best = new SheetPart { File = file, First = first, Frames = frames, Cols = c, Rows = r }; waste = w; side = s;
        }
        return best;
    }

    static void Add(Dictionary<int, long> hist, int color, long n)
    {
        if (n == 0) return;
        long old; hist.TryGetValue(color, out old); hist[color] = old + n;
    }

    static void Grow(int c, ref int a, ref int b)
    {
        a = Math.Max(0, a - 1); b = Math.Min(c - 1, b + 1);
        if ((b - a + 1) % 2 == 1) { if (b < c - 1) b++; else a--; }
    }

    // Tối đa 255 màu thì giữ nguyên. Nhiều hơn: giữ 255 màu chiếm nhiều điểm ảnh nhất, màu còn lại về màu gần nhất.
    static Dictionary<int, byte> BuildRow(Dictionary<int, long> total, byte[] palette, int row)
    {
        var order = total.OrderByDescending(k => k.Value).ThenBy(k => k.Key).Select(k => k.Key).ToArray();
        int n = Math.Min(MaxColors, order.Length);
        var map = new Dictionary<int, byte>(order.Length);
        for (int i = 0; i < n; i++)
        {
            int o = (row * 256 + i + 1) * 4, v = order[i];
            palette[o] = (byte)(v >> 16); palette[o + 1] = (byte)(v >> 8); palette[o + 2] = (byte)v; palette[o + 3] = 255;
            map[v] = (byte)(i + 1);
        }
        for (int k = n; k < order.Length; k++)
        {
            int v = order[k], best = 0; double bd = double.MaxValue;
            for (int i = 0; i < n; i++)
            {
                int p = order[i], dr = ((v >> 16) & 255) - ((p >> 16) & 255), dg = ((v >> 8) & 255) - ((p >> 8) & 255), db = (v & 255) - (p & 255);
                double d = dr * dr * 0.30 + dg * dg * 0.59 + db * db * 0.11;
                if (d < bd) { bd = d; best = i; }
            }
            map[v] = (byte)(best + 1);
        }
        return map;
    }

    // Lượt 2: ghi ảnh số thứ tự màu đã cắt viền.
    static void Encode(SheetJob j, Dictionary<int, byte> map)
    {
        int w, h, c = j.Cell;
        var px = Load(j.Src, out w, out h);
        int cols = w / c;
        Directory.CreateDirectory(Path.GetDirectoryName(j.Dst));
        foreach (var part in j.Parts)
        {
            int nw = part.Cols * j.W, nh = part.Rows * j.H;
            var idx = new byte[nw * nh];
            int last = -1; byte lastIdx = 0;
            for (int f = 0; f < part.Frames; f++)
            {
                int gx = (part.First + f) % cols, gy = (part.First + f) / cols, px0 = f % part.Cols * j.W, py0 = f / part.Cols * j.H;
                for (int y = 0; y < j.H; y++)
                {
                    int s = (gy * c + j.Y0 + y) * w + gx * c + j.X0, d = (py0 + y) * nw + px0;
                    for (int x = 0; x < j.W; x++)
                    {
                        int v = px[s + x];
                        if (!Opaque(v)) continue;
                        v &= 0xFFFFFF;
                        if (v != last) { last = v; lastIdx = map[v]; }
                        idx[d + x] = lastIdx;
                    }
                }
            }
            WritePng(part.File, nw, nh, 1, idx);
        }
    }

    static string Layout(SheetJob[] jobs, string paletteRes, int[] counts)
    {
        var sb = new StringBuilder("{\n");
        sb.AppendFormat("  \"_palette\": {{ \"path\": \"{0}\", \"colors\": [{1}] }}", paletteRes, string.Join(", ", counts));
        foreach (var j in jobs)
        {
            int dx = j.X0 + j.W / 2 - j.Cell / 2, dy = -(j.Y0 + j.H / 2 - j.Cell / 2);
            sb.AppendFormat(",\n  \"{0}\": {{ \"src\": \"{1}\", \"row\": {2}, \"src_cell\": [{3}, {3}], \"cell\": [{4}, {5}], \"origin\": [{6}, {7}], \"offset_delta\": [{8}, {9}]{10} }}",
                Path.GetFileName(j.Dst), j.SrcRes, j.Row, j.Cell, j.W, j.H, j.X0, j.Y0, dx, dy, Grid(j));
        }
        return sb.Append("\n}\n").ToString();
    }

    // Chỉ sheet phải xếp lại mới có khóa "grid": lưới gốc, và mỗi ảnh chứa những khung nào, lưới bao nhiêu.
    static string Grid(SheetJob j)
    {
        int cols = j.Width / j.Cell, rows = j.Height / j.Cell;
        if (j.Parts.Length == 1 && j.Parts[0].Cols == cols && j.Parts[0].Rows == rows) return "";
        return string.Format(", \"grid\": {{ \"src\": [{0}, {1}], \"parts\": [{2}] }}", cols, rows, string.Join(", ", j.Parts.Select(p =>
            string.Format("{{ \"file\": \"{0}\", \"first\": {1}, \"frames\": {2}, \"hframes\": {3}, \"vframes\": {4} }}",
                Path.GetFileName(p.File), p.First, p.Frames, p.Cols, p.Rows))));
    }

    // PNG 8-bit: 1 kênh (xám) hoặc 4 kênh (RGBA). System.Drawing không ghi được PNG xám.
    static void WritePng(string file, int w, int h, int channels, byte[] data)
    {
        using (var fs = File.Create(file))
        {
            fs.Write(new byte[] { 137, 80, 78, 71, 13, 10, 26, 10 }, 0, 8);
            var head = new byte[13];
            Put(head, 0, (uint)w); Put(head, 4, (uint)h);
            head[8] = 8; head[9] = (byte)(channels == 1 ? 0 : 6);
            Chunk(fs, "IHDR", head);
            int stride = w * channels;
            uint a = 1, b = 0;
            using (var ms = new MemoryStream())
            {
                ms.WriteByte(0x78); ms.WriteByte(0x9C);
                using (var z = new DeflateStream(ms, CompressionLevel.Optimal, true))
                {
                    var line = new byte[stride + 1];
                    for (int y = 0; y < h; y++)
                    {
                        Buffer.BlockCopy(data, y * stride, line, 1, stride);
                        z.Write(line, 0, line.Length);
                        for (int i = 0; i < line.Length; i++) { a += line[i]; if (a >= 65521) a -= 65521; b += a; if (b >= 65521) b -= 65521; }
                    }
                }
                var sum = new byte[4]; Put(sum, 0, (b << 16) | a); ms.Write(sum, 0, 4);
                Chunk(fs, "IDAT", ms.ToArray());
            }
            Chunk(fs, "IEND", new byte[0]);
        }
    }

    static uint[] crcTable;

    static void Chunk(Stream s, string type, byte[] data)
    {
        if (crcTable == null)
        {
            var t = new uint[256];
            for (uint n = 0; n < 256; n++) { uint k = n; for (int i = 0; i < 8; i++) k = (k & 1) != 0 ? 0xEDB88320u ^ (k >> 1) : k >> 1; t[n] = k; }
            crcTable = t;
        }
        var buf = new byte[4];
        Put(buf, 0, (uint)data.Length); s.Write(buf, 0, 4);
        var name = Encoding.ASCII.GetBytes(type);
        s.Write(name, 0, 4); s.Write(data, 0, data.Length);
        uint c = 0xFFFFFFFF;
        foreach (byte x in name) c = crcTable[(c ^ x) & 255] ^ (c >> 8);
        foreach (byte x in data) c = crcTable[(c ^ x) & 255] ^ (c >> 8);
        Put(buf, 0, c ^ 0xFFFFFFFF); s.Write(buf, 0, 4);
    }

    static void Put(byte[] b, int o, uint v) { b[o] = (byte)(v >> 24); b[o + 1] = (byte)(v >> 16); b[o + 2] = (byte)(v >> 8); b[o + 3] = (byte)v; }
}
