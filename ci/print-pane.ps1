# print-pane.ps1 <out.json>: what Ghostty's terminal pane shows, taken from the window itself (PrintWindow with
# PW_RENDERFULLCONTENT, as Grab in test-windows.ps1), not from the screen: windows-11-arm's setup screen stays on top of
# everything there. Writes {"width","height","data"}: RGBA rows, top first, as the test pipe's screenshot does.
param([Parameter(Mandatory)] [string] $Out)
Add-Type -TypeDefinition @'
using System; using System.Runtime.InteropServices;
public static class P {
	[StructLayout(LayoutKind.Sequential)] public struct RECT { public int L, T, R, B; }
	[StructLayout(LayoutKind.Sequential)] public struct BIH {
		public int biSize, biWidth, biHeight; public short biPlanes, biBitCount;
		public int biCompression, biSizeImage, biXPelsPerMeter, biYPelsPerMeter, biClrUsed, biClrImportant; }
	[DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern IntPtr FindWindowW(string cls, string name);
	[DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern IntPtr FindWindowExW(IntPtr parent, IntPtr after, string cls, string name);
	[DllImport("user32.dll")] static extern bool GetWindowRect(IntPtr h, out RECT r);
	[DllImport("user32.dll")] static extern IntPtr GetDC(IntPtr h);
	[DllImport("user32.dll")] static extern int ReleaseDC(IntPtr h, IntPtr dc);
	[DllImport("user32.dll")] static extern bool PrintWindow(IntPtr h, IntPtr dc, uint flags);
	[DllImport("gdi32.dll")] static extern IntPtr CreateCompatibleDC(IntPtr dc);
	[DllImport("gdi32.dll")] static extern bool DeleteDC(IntPtr dc);
	[DllImport("gdi32.dll")] static extern IntPtr SelectObject(IntPtr dc, IntPtr o);
	[DllImport("gdi32.dll")] static extern bool DeleteObject(IntPtr o);
	[DllImport("gdi32.dll")] static extern IntPtr CreateDIBSection(IntPtr dc, ref BIH bi, uint usage, out IntPtr bits, IntPtr sec, uint off);
	public static string Pane() {
		IntPtr top = FindWindowW("GhosttyWindow", null);
		if (top == IntPtr.Zero) throw new Exception("no Ghostty window");
		IntPtr pane = FindWindowExW(top, IntPtr.Zero, "GhosttyTerminal", null);
		if (pane == IntPtr.Zero) throw new Exception("no terminal pane");
		RECT t, p; GetWindowRect(top, out t); GetWindowRect(pane, out p);
		int w = t.R - t.L, h = t.B - t.T, pw = p.R - p.L, ph = p.B - p.T, x0 = p.L - t.L, y0 = p.T - t.T;
		IntPtr sdc = GetDC(IntPtr.Zero), mdc = CreateCompatibleDC(sdc);
		var bi = new BIH { biSize = 40, biWidth = w, biHeight = -h, biPlanes = 1, biBitCount = 32 };
		IntPtr bits; IntPtr dib = CreateDIBSection(mdc, ref bi, 0, out bits, IntPtr.Zero, 0);
		IntPtr old = SelectObject(mdc, dib);
		PrintWindow(top, mdc, 2);
		var px = new byte[w * h * 4]; Marshal.Copy(bits, px, 0, px.Length);
		SelectObject(mdc, old); DeleteObject(dib); DeleteDC(mdc); ReleaseDC(IntPtr.Zero, sdc);
		var o = new byte[pw * ph * 4];
		for (int y = 0; y < ph; y++) for (int x = 0; x < pw; x++) {
			if (y + y0 < 0 || y + y0 >= h || x + x0 < 0 || x + x0 >= w) continue;
			int s = ((y + y0) * w + x + x0) * 4, d = (y * pw + x) * 4;
			o[d] = px[s + 2]; o[d + 1] = px[s + 1]; o[d + 2] = px[s]; o[d + 3] = 255;
		}
		return "{\"width\":" + pw + ",\"height\":" + ph + ",\"data\":\"" + Convert.ToBase64String(o) + "\"}";
	}
}
'@
[System.IO.File]::WriteAllText($Out, [P]::Pane())
