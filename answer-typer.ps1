param([int]$Speed = 6)

# ============================================================
# 打字机 —— 把剪贴板文字以真实键盘输入打进任意输入框
# 用法：先点进答题框，再点【开始输入】
# ============================================================

$ErrorActionPreference = 'Stop'

# 让坐标按真实像素算，避免高 DPI 下算错位置把窗口推到屏幕外
try {
    if (-not ('DpiFix' -as [type])) {
        Add-Type -TypeDefinition 'using System.Runtime.InteropServices; public static class DpiFix { [DllImport("user32.dll")] public static extern bool SetProcessDPIAware(); }'
    }
    [void][DpiFix]::SetProcessDPIAware()
} catch { }

$cs = @'
using System;
using System.Runtime.InteropServices;
using System.Text;

public class KB
{
    [StructLayout(LayoutKind.Sequential)]
    public struct KEYBDINPUT { public ushort wVk; public ushort wScan; public uint dwFlags; public uint time; public IntPtr dwExtraInfo; }
    [StructLayout(LayoutKind.Explicit, Size = 32)]
    public struct INPUTUNION { [FieldOffset(0)] public KEYBDINPUT ki; }
    [StructLayout(LayoutKind.Sequential)]
    public struct INPUT { public uint type; public INPUTUNION u; }

    [DllImport("user32.dll", SetLastError = true)]
    static extern uint SendInput(uint n, INPUT[] p, int cb);
    [DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow();
    [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
    [DllImport("user32.dll")] static extern uint GetWindowThreadProcessId(IntPtr h, out uint pid);
    [DllImport("user32.dll")] static extern bool AttachThreadInput(uint a, uint b, bool f);
    [DllImport("kernel32.dll")] static extern uint GetCurrentThreadId();
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern int GetWindowTextW(IntPtr h, StringBuilder s, int n);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern int GetClassNameW(IntPtr h, StringBuilder s, int n);

    public static string ClassName(IntPtr h)
    {
        if (h == IntPtr.Zero) return "";
        StringBuilder sb = new StringBuilder(256);
        GetClassNameW(h, sb, 256);
        return sb.ToString();
    }

    // 桌面 / 任务栏 不是合法目标，避免字打飞到桌面上
    public static bool Usable(IntPtr h)
    {
        if (h == IntPtr.Zero) return false;
        string cls = ClassName(h);
        if (cls == "Progman" || cls == "WorkerW" || cls == "Shell_TrayWnd" || cls == "Shell_SecondaryTrayWnd") return false;
        if (Title(h).Length == 0) return false;
        return true;
    }

    public static void Char(char c)
    {
        INPUT[] a = new INPUT[2];
        a[0].type = 1; a[0].u.ki.wVk = 0; a[0].u.ki.wScan = (ushort)c; a[0].u.ki.dwFlags = 4;
        a[1] = a[0]; a[1].u.ki.dwFlags = 6;
        SendInput(2, a, Marshal.SizeOf(typeof(INPUT)));
    }

    public static void Enter()
    {
        INPUT[] a = new INPUT[2];
        a[0].type = 1; a[0].u.ki.wVk = 13; a[0].u.ki.dwFlags = 0;
        a[1] = a[0]; a[1].u.ki.dwFlags = 2;
        SendInput(2, a, Marshal.SizeOf(typeof(INPUT)));
    }

    public static void Force(IntPtr h)
    {
        if (h == IntPtr.Zero) return;
        IntPtr fg = GetForegroundWindow();
        uint pid;
        uint tf = GetWindowThreadProcessId(fg, out pid);
        uint tc = GetCurrentThreadId();
        bool at = false;
        if (tf != 0 && tf != tc) { try { at = AttachThreadInput(tc, tf, true); } catch { } }
        SetForegroundWindow(h);
        if (at) { try { AttachThreadInput(tc, tf, false); } catch { } }
    }

    public static string Title(IntPtr h)
    {
        if (h == IntPtr.Zero) return "";
        StringBuilder sb = new StringBuilder(256);
        GetWindowTextW(h, sb, 256);
        return sb.ToString();
    }
}
'@

$logPath = Join-Path $PSScriptRoot 'answer-typer-error.txt'
$posFile = Join-Path $PSScriptRoot 'answer-typer-position.txt'

function Get-DefaultLocation {
    param($f)
    $wa = [System.Windows.Forms.Screen]::PrimaryScreen.WorkingArea
    return (New-Object System.Drawing.Point(
        ($wa.Right - $f.Width - 24),
        ($wa.Bottom - $f.Height - 24)))
}

function Test-LocationOk {
    param($pt, $f)
    $vs = [System.Windows.Forms.SystemInformation]::VirtualScreen
    $need = 120
    $needY = 80
    if ($pt.X -lt ($vs.Left - $f.Width + $need)) { return $false }
    if ($pt.X -gt ($vs.Right - $need)) { return $false }
    if ($pt.Y -lt ($vs.Top - 10)) { return $false }
    if ($pt.Y -gt ($vs.Bottom - $needY)) { return $false }
    return $true
}

try {
    Add-Type -AssemblyName System.Windows.Forms
    Add-Type -AssemblyName System.Drawing
    Add-Type -Language CSharp -TypeDefinition $cs

    $script:prevWin = [KB]::GetForegroundWindow()

    $form = New-Object System.Windows.Forms.Form
    $form.Text = '打字机'
    $form.ClientSize = New-Object System.Drawing.Size(500, 300)
    $form.FormBorderStyle = 'FixedDialog'
    $form.MaximizeBox = $false
    $form.MinimizeBox = $true
    $form.StartPosition = 'Manual'
    $form.TopMost = $true
    $form.BackColor = [System.Drawing.Color]::White

    # 位置：默认右下角；上次拖到哪儿就回哪儿
    $startPt = Get-DefaultLocation $form
    if (Test-Path $posFile) {
        try {
            $raw = ([System.IO.File]::ReadAllText($posFile, [Text.Encoding]::UTF8)).Trim() -split ','
            if ($raw.Count -eq 2) {
                $saved = New-Object System.Drawing.Point([int]$raw[0], [int]$raw[1])
                if (Test-LocationOk $saved $form) { $startPt = $saved }
            }
        } catch { }
    }
    $form.Location = $startPt
    $script:startPt = $startPt

    $hint = New-Object System.Windows.Forms.Label
    $hint.Text = '① 光标先点进答题框  ② 再点下面的按钮'
    $hint.Font = New-Object System.Drawing.Font('Microsoft YaHei', 12, [System.Drawing.FontStyle]::Bold)
    $hint.SetBounds(18, 14, 465, 30)
    $form.Controls.Add($hint)

    $clipInfo = New-Object System.Windows.Forms.Label
    $clipInfo.Font = New-Object System.Drawing.Font('Microsoft YaHei', 9.5)
    $clipInfo.SetBounds(18, 48, 465, 46)
    $form.Controls.Add($clipInfo)

    $go = New-Object System.Windows.Forms.Button
    $go.Text = '开始输入'
    $go.Font = New-Object System.Drawing.Font('Microsoft YaHei', 14, [System.Drawing.FontStyle]::Bold)
    $go.SetBounds(18, 100, 300, 56)
    $form.Controls.Add($go)

    $refresh = New-Object System.Windows.Forms.Button
    $refresh.Text = '重新读取剪贴板'
    $refresh.Font = New-Object System.Drawing.Font('Microsoft YaHei', 9)
    $refresh.SetBounds(330, 100, 153, 56)
    $form.Controls.Add($refresh)

    $clean = New-Object System.Windows.Forms.CheckBox
    $clean.Text = '自动清洗 Markdown 符号（** ✳ # ` 等）'
    $clean.Font = New-Object System.Drawing.Font('Microsoft YaHei', 9.5)
    $clean.SetBounds(18, 158, 465, 26)
    $clean.Checked = $true
    $form.Controls.Add($clean)

    $status = New-Object System.Windows.Forms.Label
    $status.Font = New-Object System.Drawing.Font('Microsoft YaHei', 9.5)
    $status.ForeColor = [System.Drawing.Color]::FromArgb(0, 110, 200)
    $status.SetBounds(18, 192, 465, 58)
    $form.Controls.Add($status)

    $target = New-Object System.Windows.Forms.Label
    $target.Font = New-Object System.Drawing.Font('Microsoft YaHei', 9)
    $target.ForeColor = [System.Drawing.Color]::FromArgb(120, 120, 120)
    $target.SetBounds(18, 256, 388, 26)
    $target.AutoEllipsis = $true
    $target.Text = '目标窗口：(还没记录)'
    $form.Controls.Add($target)

    $btnHome = New-Object System.Windows.Forms.Button
    $btnHome.Text = '归位'
    $btnHome.Font = New-Object System.Drawing.Font('Microsoft YaHei', 9)
    $btnHome.SetBounds(412, 252, 70, 28)
    $form.Controls.Add($btnHome)

    function Get-ClipSafe {
        try { return (Get-Clipboard -Raw) } catch { return $null }
    }

    function ConvertTo-PlainText {
        param([string]$raw)
        if ([string]::IsNullOrEmpty($raw)) { return $raw }
        $s = $raw -replace "`r`n", "`n" -replace "`r", "`n"

        # 表格分隔行（|---|---|）整行丢弃
        $s = [regex]::Replace($s, '(?m)^[ \t]*\|?[ \t:\-]*-[ \t:\|\-]*$', '')
        # 标题符号  ## 标题
        $s = [regex]::Replace($s, '(?m)^[ \t]{0,3}#{1,6}[ \t]+', '')
        # 引用符号  > 引用
        $s = [regex]::Replace($s, '(?m)^[ \t]{0,3}>+[ \t]?', '')
        # 列表符号（保留缩进）  - 项  * 项  + 项
        $s = [regex]::Replace($s, '(?m)^([ \t]*)[-*+][ \t]+', '$1')
        # 图片与链接  [文字](url)  ![图](url)
        $s = [regex]::Replace($s, '!\[([^\]]*)\]\([^)]*\)', '$1')
        $s = [regex]::Replace($s, '\[([^\]]+)\]\([^)]*\)', '$1')
        # 粗体 / 删除线 / 行内代码
        $s = $s.Replace('**', '').Replace('__', '').Replace('~~', '').Replace('`', '')
        # 单星号/下划线斜体（两侧不能是字母数字，避免误伤 2*3*4、snake_case）
        $s = [regex]::Replace($s, '(?<![\w*])\*([^*\n]+?)\*(?![\w*])', '$1')
        $s = [regex]::Replace($s, '(?<![\w_])_([^_\n]+?)_(?![\w_])', '$1')
        # 表格数据行：去掉两端竖线，中间竖线换成空格
        $lines = $s -split "`n"
        for ($i = 0; $i -lt $lines.Count; $i++) {
            if ($lines[$i] -match '^[ \t]*\|.*\|[ \t]*$') {
                $row = $lines[$i].Trim().Trim('|')
                $row = ($row -replace '\|', ' ') -replace '[ \t]{2,}', ' '
                $lines[$i] = $row.Trim()
            }
        }
        $s = $lines -join "`n"
        # 装饰性符号
        $s = [regex]::Replace($s, '[\u2733\u2731\u2732\u273B\u273C\u2728\u2705\u2747]', '')
        # 零宽字符
        $s = [regex]::Replace($s, '[\u200B-\u200D\uFEFF]', '')
        # 连续空行压成一行
        $s = [regex]::Replace($s, "`n{3,}", "`n`n")
        return $s.Trim()
    }
    function Update-ClipInfo {
        $t = Get-ClipSafe
        if ($null -eq $t) { $script:clipInfo.Text = '读不到剪贴板。'; return }
        $s = $t.Trim()
        if ($s.Length -eq 0) { $script:clipInfo.Text = '剪贴板是空的。先复制答案（Ctrl+C）。'; return }
        $body = $t
        if ($clean.Checked) { $body = ConvertTo-PlainText $t }
        $head = $body.Trim()
        if ($head.Length -eq 0) { $script:clipInfo.Text = '清洗后一个字都不剩，检查一下剪贴板内容。'; return }
        if ($head.Length -gt 40) { $head = $head.Substring(0, 40) + [char]0x2026 }
        $head = $head -replace "`r?`n", ' '
        if ($clean.Checked) {
            $script:clipInfo.Text = ("剪贴板 " + $t.Trim().Length + " 字 → 清洗后 " + $body.Trim().Length + " 字：`r`n" + $head)
        } else {
            $script:clipInfo.Text = ("剪贴板里已有 " + $t.Trim().Length + " 个字符：`r`n" + $head)
        }
    }

    Update-ClipInfo

    $refresh.Add_Click({ Update-ClipInfo; $script:status.Text = '已重新读取剪贴板。' })
    $clean.Add_CheckedChanged({ Update-ClipInfo })

    $btnHome.Add_Click({
        $form.Location = Get-DefaultLocation $form
        try {
            [System.IO.File]::WriteAllText($posFile, ($form.Location.X.ToString() + ',' + $form.Location.Y.ToString()), (New-Object System.Text.UTF8Encoding($false)))
        } catch { }
        $status.Text = '已移到右下角。位置会被记住。'
    })

    $timer = New-Object System.Windows.Forms.Timer
    $timer.Interval = 150
    $timer.Add_Tick({
        $fg = [KB]::GetForegroundWindow()
        if ($fg -ne [IntPtr]::Zero -and $fg -ne $form.Handle -and [KB]::Usable($fg)) {
            $script:prevWin = $fg
            $target.Text = '目标窗口：' + [KB]::Title($fg)
        }
    })

    $go.Add_Click({
       $status.Text = '已点击，准备输入…'
       [System.Windows.Forms.Application]::DoEvents()
       try {
        $t = Get-ClipSafe
        if ($null -eq $t -or $t.Trim().Length -eq 0) { $status.Text = '剪贴板是空的，先复制答案（Ctrl+C）。'; return }
        if ($prevWin -eq [IntPtr]::Zero -or -not [KB]::Usable($prevWin)) { $status.Text = '还没记住目标窗口：先把光标点进答题框（等半秒），再点开始。'; return }

        if ($clean.Checked) { $t = ConvertTo-PlainText $t }
        $text = ($t -replace "`r`n", "`n" -replace "`r", "`n").TrimEnd([char]10)
        if ($text.Trim().Length -eq 0) { $status.Text = '清洗后没有可输入的内容。'; return }
        $go.Enabled = $false
        $refresh.Enabled = $false

        [KB]::Force($prevWin)
        Start-Sleep -Milliseconds 320
        if ([KB]::GetForegroundWindow() -ne $prevWin) {
            [KB]::Force($prevWin)
            Start-Sleep -Milliseconds 400
        }
        if ([KB]::GetForegroundWindow() -ne $prevWin) {
            $status.Text = "没能把焦点还给目标窗口。`r`n请先点一下答题框，再点【开始输入】。"
            $go.Enabled = $true
            $refresh.Enabled = $true
            return
        }

        $status.Text = '输入中，别动键盘鼠标…'
        [System.Windows.Forms.Application]::DoEvents()

        $n = 0
        $total = $text.Length
        foreach ($ch in $text.ToCharArray()) {
            if ($ch -eq [char]10) { [KB]::Enter() } else { [KB]::Char($ch) }
            $n++
            Start-Sleep -Milliseconds $Speed
            if (($n % 60) -eq 0) {
                $status.Text = "输入中 $n / $total…"
                [System.Windows.Forms.Application]::DoEvents()
            }
        }
        Start-Sleep -Milliseconds 200

        $go.Enabled = $true
        $refresh.Enabled = $true
        $status.Text = "完成：已输入 $n 个字符。`r`n可以接着答下一题：点进答题框，再点开始输入。"
       }
       catch {
           $go.Enabled = $true
           $refresh.Enabled = $true
           $status.Text = "出错了：" + $_.Exception.Message
           try { [System.IO.File]::WriteAllText($logPath, ($_.Exception.Message + "`r`n`r`n" + $_.ScriptStackTrace), (New-Object System.Text.UTF8Encoding($true))) } catch { }
       }
    })

    $form.Add_Shown({
        $timer.Start()
        # 窗口尺寸在缩放下可能被重算，落位放到这里再确认一次
        $form.Location = $script:startPt
        if ([KB]::Usable($prevWin)) { [KB]::Force($prevWin) }
    })

    $form.Add_FormClosing({
        $timer.Stop()
        try {
            if ($form.WindowState -eq [System.Windows.Forms.FormWindowState]::Normal) {
                [System.IO.File]::WriteAllText($posFile, ($form.Location.X.ToString() + ',' + $form.Location.Y.ToString()), (New-Object System.Text.UTF8Encoding($false)))
            }
        } catch { }
    })

    [System.Windows.Forms.Application]::Run($form)
}
catch {
    $msg = $_.Exception.Message + "`r`n`r`n" + $_.ScriptStackTrace
    try { [System.IO.File]::WriteAllText($logPath, $msg, (New-Object System.Text.UTF8Encoding($true))) } catch { }
    try {
        [System.Windows.Forms.MessageBox]::Show($msg, '打字机出错了', 'OK', 'Error') | Out-Null
    } catch {
        Write-Host $msg
        Read-Host '按回车退出'
    }
}