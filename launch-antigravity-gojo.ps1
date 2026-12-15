$ErrorActionPreference = 'SilentlyContinue'

$antigravityExe = 'D:\Antigravity\Antigravity.exe'
$splashHtml     = Join-Path $PSScriptRoot 'gojo-splash-screen.html'
$edgeExe        = 'C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe'
if (-not (Test-Path $edgeExe)) {
    $edgeExe = 'C:\Program Files\Microsoft\Edge\Application\msedge.exe'
}

$splashUrl  = ([System.Uri]::new($splashHtml)).AbsoluteUri + '?managed=1'
$profileDir = Join-Path $env:TEMP 'agy_gojo_splash_profile'
if (-not (Test-Path $profileDir)) {
    New-Item -ItemType Directory -Path $profileDir -Force | Out-Null
}

$sw = [System.Diagnostics.Stopwatch]::StartNew()

# 1) Launch fullscreen Gojo WebGL splash immediately (zero WMI pre-delay)
$edgeArgs = @(
    "--user-data-dir=`"$profileDir`"",
    "--app=`"$splashUrl`"",
    '--start-fullscreen',
    '--autoplay-policy=no-user-gesture-required',
    '--no-first-run',
    '--no-default-browser-check',
    '--disable-features=Translate'
)

$hasSplash = (Test-Path $edgeExe) -and (Test-Path $splashHtml)
if ($hasSplash) {
    Start-Process -FilePath $edgeExe -ArgumentList $edgeArgs | Out-Null
}

# 2) Launch Antigravity in parallel immediately behind the splash (no 4.4s wait!)
if (Test-Path $antigravityExe) {
    if ($hasSplash) { Start-Sleep -Milliseconds 120 }
    Start-Process -FilePath $antigravityExe | Out-Null
}

if (-not $hasSplash) { exit 0 }

# 3) Load lightweight Win32 helper while Edge + Antigravity are already booting in parallel
$win32Code = @'
using System;
using System.Diagnostics;
using System.Runtime.InteropServices;

public static class GojoWin32 {
    private delegate bool EnumWindowsProc(IntPtr hWnd, IntPtr lParam);

    [StructLayout(LayoutKind.Sequential)]
    public struct RECT {
        public int Left;
        public int Top;
        public int Right;
        public int Bottom;
    }

    [DllImport("user32.dll", CharSet = CharSet.Unicode)]
    private static extern IntPtr FindWindow(string lpClassName, string lpWindowName);

    [DllImport("user32.dll")]
    private static extern bool EnumWindows(EnumWindowsProc lpEnumFunc, IntPtr lParam);

    [DllImport("user32.dll")]
    private static extern bool IsWindow(IntPtr hWnd);

    [DllImport("user32.dll")]
    private static extern bool IsWindowVisible(IntPtr hWnd);

    [DllImport("user32.dll")]
    private static extern bool IsIconic(IntPtr hWnd);

    [DllImport("user32.dll")]
    private static extern bool GetWindowRect(IntPtr hWnd, out RECT lpRect);

    [DllImport("user32.dll")]
    private static extern uint GetWindowThreadProcessId(IntPtr hWnd, out uint lpdwProcessId);

    [DllImport("user32.dll")]
    private static extern IntPtr GetForegroundWindow();

    [DllImport("user32.dll")]
    private static extern bool SetForegroundWindow(IntPtr hWnd);

    [DllImport("user32.dll")]
    private static extern bool BringWindowToTop(IntPtr hWnd);

    [DllImport("user32.dll")]
    private static extern bool ShowWindow(IntPtr hWnd, int nCmdShow);

    [DllImport("user32.dll")]
    private static extern bool SetWindowPos(IntPtr hWnd, IntPtr hWndInsertAfter, int X, int Y, int cx, int cy, uint uFlags);

    [DllImport("user32.dll")]
    private static extern bool AttachThreadInput(uint idAttach, uint idAttachTo, bool fAttach);

    [DllImport("kernel32.dll")]
    private static extern uint GetCurrentThreadId();

    [DllImport("user32.dll")]
    private static extern bool PostMessage(IntPtr hWnd, uint Msg, IntPtr wParam, IntPtr lParam);

    [DllImport("user32.dll")]
    private static extern void keybd_event(byte bVk, byte bScan, uint dwFlags, UIntPtr dwExtraInfo);

    private static readonly IntPtr HWND_TOPMOST = new IntPtr(-1);
    private const uint SWP_NOSIZE = 0x0001;
    private const uint SWP_NOMOVE = 0x0002;
    private const uint SWP_SHOWWINDOW = 0x0040;
    private const int SW_RESTORE = 9;
    private const uint WM_CLOSE = 0x0010;
    private const byte VK_F24 = 0x87;
    private const uint KEYEVENTF_KEYUP = 0x0002;

    public static IntPtr FindSplashWindow() {
        return FindWindow(null, "GOJO_ANTIGRAVITY_SPLASH");
    }

    public static bool IsAliveWindow(IntPtr hWnd) {
        return hWnd != IntPtr.Zero && IsWindow(hWnd);
    }

    public static IntPtr FindAntigravityWindow() {
        IntPtr found = IntPtr.Zero;
        EnumWindows(delegate (IntPtr hWnd, IntPtr lParam) {
            if (!IsWindowVisible(hWnd)) return true;
            RECT r;
            if (!GetWindowRect(hWnd, out r)) return true;
            int w = r.Right - r.Left;
            int h = r.Bottom - r.Top;
            if (w < 300 || h < 200) return true;
            uint pid;
            GetWindowThreadProcessId(hWnd, out pid);
            if (pid == 0) return true;
            try {
                Process p = Process.GetProcessById((int)pid);
                if (string.Equals(p.ProcessName, "Antigravity", StringComparison.OrdinalIgnoreCase)) {
                    found = hWnd;
                    return false;
                }
            } catch { }
            return true;
        }, IntPtr.Zero);
        return found;
    }

    private static void ForceForeground(IntPtr hWnd) {
        if (hWnd == IntPtr.Zero || !IsWindow(hWnd)) return;
        IntPtr fg = GetForegroundWindow();
        if (fg == hWnd) return;
        uint curTid = GetCurrentThreadId();
        uint dummy;
        uint fgTid = fg != IntPtr.Zero ? GetWindowThreadProcessId(fg, out dummy) : 0;
        uint targetTid = GetWindowThreadProcessId(hWnd, out dummy);
        if (fgTid != 0 && fgTid != curTid) AttachThreadInput(curTid, fgTid, true);
        if (targetTid != 0 && targetTid != curTid) AttachThreadInput(curTid, targetTid, true);
        BringWindowToTop(hWnd);
        SetForegroundWindow(hWnd);
        if (targetTid != 0 && targetTid != curTid) AttachThreadInput(curTid, targetTid, false);
        if (fgTid != 0 && fgTid != curTid) AttachThreadInput(curTid, fgTid, false);
    }

    public static void PinSplashTopMost(IntPtr hWnd, bool forcePos) {
        if (hWnd == IntPtr.Zero || !IsWindow(hWnd)) return;
        bool needFg = (GetForegroundWindow() != hWnd);
        if (forcePos || needFg) {
            SetWindowPos(hWnd, HWND_TOPMOST, 0, 0, 0, 0, SWP_NOMOVE | SWP_NOSIZE | SWP_SHOWWINDOW);
        }
        if (needFg) {
            ForceForeground(hWnd);
        }
    }

    public static void TriggerFadeOut(IntPtr hWnd) {
        if (hWnd == IntPtr.Zero || !IsWindow(hWnd)) return;
        ForceForeground(hWnd);
        keybd_event(VK_F24, 0, 0, UIntPtr.Zero);
        keybd_event(VK_F24, 0, KEYEVENTF_KEYUP, UIntPtr.Zero);
    }

    public static void CloseWindow(IntPtr hWnd) {
        if (hWnd == IntPtr.Zero || !IsWindow(hWnd)) return;
        PostMessage(hWnd, WM_CLOSE, IntPtr.Zero, IntPtr.Zero);
    }

    public static void FocusAntigravity(IntPtr hWnd) {
        if (hWnd == IntPtr.Zero || !IsWindow(hWnd)) return;
        if (IsIconic(hWnd)) ShowWindow(hWnd, SW_RESTORE);
        ForceForeground(hWnd);
    }
}
'@

Add-Type -TypeDefinition $win32Code -Language CSharp

# 4) Keep splash strictly topmost while Antigravity initializes behind it,
#    then seamlessly hand off as soon as both animation (>=5.4s) & Antigravity UI are ready
$splashHwnd    = [IntPtr]::Zero
$splashShownAt = -1.0
$agyHwnd       = [IntPtr]::Zero
$agyReadyAt    = -1.0
$minAnimSec    = 5.4
$agyPaintGrace = 0.45
$maxHoldSec    = 11.5

while ($sw.Elapsed.TotalSeconds -lt 15.0) {
    $now = $sw.Elapsed.TotalSeconds

    if ($splashHwnd -eq [IntPtr]::Zero) {
        $foundSplash = [GojoWin32]::FindSplashWindow()
        if ($foundSplash -ne [IntPtr]::Zero) {
            $splashHwnd = $foundSplash
            $splashShownAt = $now
            [GojoWin32]::PinSplashTopMost($splashHwnd, $true)
        } elseif ($now -ge 4.0) {
            break
        }
    } else {
        if (-not [GojoWin32]::IsAliveWindow($splashHwnd)) {
            break
        }
        # Only re-assert topmost/focus when Antigravity steals foreground mid-boot
        [GojoWin32]::PinSplashTopMost($splashHwnd, $false)
    }

    if ($agyHwnd -eq [IntPtr]::Zero) {
        $foundAgy = [GojoWin32]::FindAntigravityWindow()
        if ($foundAgy -ne [IntPtr]::Zero) {
            $agyHwnd = $foundAgy
            $agyReadyAt = $now
        }
    }

    if ($splashHwnd -ne [IntPtr]::Zero) {
        $animElapsed = $now - $splashShownAt
        $agySettled  = ($agyHwnd -ne [IntPtr]::Zero) -and (($now - $agyReadyAt) -ge $agyPaintGrace)

        if ($animElapsed -ge $minAnimSec -and ($agySettled -or $animElapsed -ge $maxHoldSec)) {
            [GojoWin32]::TriggerFadeOut($splashHwnd)

            $fadeWait = [System.Diagnostics.Stopwatch]::StartNew()
            while ($fadeWait.ElapsedMilliseconds -lt 580 -and [GojoWin32]::IsAliveWindow($splashHwnd)) {
                Start-Sleep -Milliseconds 35
            }
            if ([GojoWin32]::IsAliveWindow($splashHwnd)) {
                [GojoWin32]::CloseWindow($splashHwnd)
                $closeWait = [System.Diagnostics.Stopwatch]::StartNew()
                while ($closeWait.ElapsedMilliseconds -lt 450 -and [GojoWin32]::IsAliveWindow($splashHwnd)) {
                    Start-Sleep -Milliseconds 35
                }
            }
            break
        }
    }

    Start-Sleep -Milliseconds 50
}

# 5) Snap Antigravity cleanly to foreground with zero delay
if ($agyHwnd -eq [IntPtr]::Zero) {
    $waitAgy = [System.Diagnostics.Stopwatch]::StartNew()
    while ($waitAgy.Elapsed.TotalSeconds -lt 3.0) {
        $agyHwnd = [GojoWin32]::FindAntigravityWindow()
        if ($agyHwnd -ne [IntPtr]::Zero) { break }
        Start-Sleep -Milliseconds 80
    }
}
if ($agyHwnd -ne [IntPtr]::Zero) {
    [GojoWin32]::FocusAntigravity($agyHwnd)
}

# 6) Silent background cleanup of any lingering splash-only Edge helper processes
Start-Sleep -Milliseconds 200
Get-CimInstance Win32_Process -Filter "Name='msedge.exe'" |
    Where-Object { $_.CommandLine -like '*agy_gojo_splash_profile*' } |
    ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue }
