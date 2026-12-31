using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.Drawing;
using System.IO;
using System.Management;
using System.Net;
using System.Net.NetworkInformation;
using System.Net.Sockets;
using System.Runtime.InteropServices;
using System.Text;
using System.Text.RegularExpressions;
using System.Threading;
using System.Windows.Forms;

namespace LanVideo
{
    static class Program
    {
        [STAThread]
        static void Main()
        {
            bool first = true;
            using (Mutex mtx = new Mutex(true, "Global\\LanVideoLauncher_SingleInstance", out first))
            {
                if (!first)
                {
                    MessageBox.Show("已经有一个「局域网看视频」在运行了，看右下角托盘。",
                        "局域网看视频", MessageBoxButtons.OK, MessageBoxIcon.Information);
                    return;
                }
                Application.EnableVisualStyles();
                Application.SetCompatibleTextRenderingDefault(false);
                Application.Run(new MainForm());
            }
        }
    }

    // ---- 进程树收割：exe 一死，子进程（pwsh / python 识别）一起死 ----
    static class JobKiller
    {
        [StructLayout(LayoutKind.Sequential)]
        struct JOBOBJECT_BASIC_LIMIT_INFORMATION
        {
            public long PerProcessUserTimeLimit;
            public long PerJobUserTimeLimit;
            public uint LimitFlags;
            public UIntPtr MinimumWorkingSetSize;
            public UIntPtr MaximumWorkingSetSize;
            public uint ActiveProcessLimit;
            public UIntPtr Affinity;
            public uint PriorityClass;
            public uint SchedulingClass;
        }

        [StructLayout(LayoutKind.Sequential)]
        struct IO_COUNTERS
        {
            public ulong ReadOperationCount;
            public ulong WriteOperationCount;
            public ulong OtherOperationCount;
            public ulong ReadTransferCount;
            public ulong WriteTransferCount;
            public ulong OtherTransferCount;
        }

        [StructLayout(LayoutKind.Sequential)]
        struct JOBOBJECT_EXTENDED_LIMIT_INFORMATION
        {
            public JOBOBJECT_BASIC_LIMIT_INFORMATION BasicLimitInformation;
            public IO_COUNTERS IoInfo;
            public UIntPtr ProcessMemoryLimit;
            public UIntPtr JobMemoryLimit;
            public UIntPtr PeakProcessMemoryUsed;
            public UIntPtr PeakJobMemoryUsed;
        }

        [DllImport("kernel32.dll", CharSet = CharSet.Unicode)]
        static extern IntPtr CreateJobObject(IntPtr a, string lpName);

        [DllImport("kernel32.dll")]
        static extern bool SetInformationJobObject(IntPtr hJob, int infoType, IntPtr lpInfo, uint cbInfo);

        [DllImport("kernel32.dll", SetLastError = true)]
        static extern bool AssignProcessToJobObject(IntPtr job, IntPtr process);

        [DllImport("kernel32.dll", SetLastError = true)]
        static extern bool CloseHandle(IntPtr hObject);

        const int JobObjectExtendedLimitInformation = 9;
        const uint JOB_OBJECT_LIMIT_KILL_ON_JOB_CLOSE = 0x2000;

        public static IntPtr Create()
        {
            IntPtr job = CreateJobObject(IntPtr.Zero, null);
            if (job == IntPtr.Zero) return IntPtr.Zero;
            JOBOBJECT_EXTENDED_LIMIT_INFORMATION info = new JOBOBJECT_EXTENDED_LIMIT_INFORMATION();
            info.BasicLimitInformation.LimitFlags = JOB_OBJECT_LIMIT_KILL_ON_JOB_CLOSE;
            int len = Marshal.SizeOf(info);
            IntPtr p = Marshal.AllocHGlobal(len);
            try
            {
                Marshal.StructureToPtr(info, p, false);
                SetInformationJobObject(job, JobObjectExtendedLimitInformation, p, (uint)len);
            }
            finally { Marshal.FreeHGlobal(p); }
            return job;
        }

        public static void Assign(IntPtr job, IntPtr process)
        {
            if (job == IntPtr.Zero || process == IntPtr.Zero) return;
            AssignProcessToJobObject(job, process);
        }

        public static void Close(IntPtr job)
        {
            if (job == IntPtr.Zero) return;
            CloseHandle(job);   // KILL_ON_JOB_CLOSE：句柄一关，树全灭
        }
    }

    class MainForm : Form
    {
        TextBox txtRoot;
        NumericUpDown numPort;
        Button btnStart;
        Button btnPick;
        Label lblState;
        Label lblUrl;
        Label lblHint;
        RichTextBox log;
        NotifyIcon tray;
        CheckBox chkTray;

        Process proc;
        IntPtr job = IntPtr.Zero;
        bool stopping = false;
        string appDir;
        string ps1;
        List<string> urls = new List<string>();
        int lastPort = 8080;
        string settingsPath;
        int probeGen = 0;
        int asrGen = 0;
        ListBox lbAsr;
        Button btnAsrCancel;
        Label lblAsr;
        List<string> asrIds = new List<string>();
        List<string> asrRels = new List<string>();
        List<string> asrStates = new List<string>();
        bool autoResumed = false;
        float uiScale = 1f;

        public MainForm()
        {
            appDir = AppDomain.CurrentDomain.BaseDirectory.TrimEnd('\\');
            ps1 = Path.Combine(appDir, "lan-video.ps1");
            settingsPath = Path.Combine(
                Environment.GetFolderPath(Environment.SpecialFolder.ApplicationData),
                "LanVideo", "settings.ini");

            Text = "局域网看视频";
            AutoScaleDimensions = new SizeF(96F, 96F);
            AutoScaleMode = AutoScaleMode.None;
            using (Graphics gg = CreateGraphics()) { uiScale = gg.DpiX / 96f; }
            if (uiScale < 1f) uiScale = 1f;
            if (uiScale > 2f) uiScale = 2f;
            ClientSize = new Size((int)Math.Round(560 * uiScale), (int)Math.Round(652 * uiScale));
            MinimumSize = new Size((int)Math.Round(520 * uiScale), (int)Math.Round(600 * uiScale));
            StartPosition = FormStartPosition.CenterScreen;
            BackColor = Color.FromArgb(18, 18, 22);
            ForeColor = Color.FromArgb(232, 232, 238);
            Font = new Font("Microsoft YaHei UI", 9F);
            MaximizeBox = false;

            Label title = new Label();
            title.Text = "局域网看视频";
            title.Font = new Font("Microsoft YaHei UI", 13F, FontStyle.Bold);
            title.ForeColor = Color.FromArgb(240, 240, 246);
            B(title, 18, 14, 300, 28);
            Controls.Add(title);

            Label sub = new Label();
            sub.Text = "电脑里的视频，手机浏览器直接看；不装 App、不联网上传。";
            sub.ForeColor = Color.FromArgb(130, 132, 140);
            B(sub, 18, 40, 520, 20);
            Controls.Add(sub);

            Label l1 = new Label();
            l1.Text = "共享文件夹";
            l1.ForeColor = Color.FromArgb(150, 152, 160);
            B(l1, 18, 74, 110, 20);
            Controls.Add(l1);

            txtRoot = new TextBox();
            B(txtRoot, 18, 96, 440, 26);
            txtRoot.BackColor = Color.FromArgb(28, 28, 34);
            txtRoot.ForeColor = Color.FromArgb(230, 230, 236);
            txtRoot.BorderStyle = BorderStyle.FixedSingle;
            Controls.Add(txtRoot);

            btnPick = new Button();
            btnPick.Text = "选择…";
            B(btnPick, 468, 95, 74, 28);
            btnPick.FlatStyle = FlatStyle.Flat;
            btnPick.FlatAppearance.BorderColor = Color.FromArgb(60, 60, 70);
            btnPick.BackColor = Color.FromArgb(32, 32, 40);
            btnPick.ForeColor = Color.FromArgb(226, 226, 232);
            btnPick.Click += new EventHandler(btnPick_Click);
            Controls.Add(btnPick);

            Label l2 = new Label();
            l2.Text = "端口";
            l2.ForeColor = Color.FromArgb(150, 152, 160);
            B(l2, 18, 134, 40, 20);
            Controls.Add(l2);

            numPort = new NumericUpDown();
            B(numPort, 62, 132, 80, 24);
            numPort.Minimum = 1024;
            numPort.Maximum = 65500;
            numPort.Value = 8080;
            numPort.BackColor = Color.FromArgb(28, 28, 34);
            numPort.ForeColor = Color.FromArgb(230, 230, 236);
            numPort.BorderStyle = BorderStyle.FixedSingle;
            Controls.Add(numPort);

            chkTray = new CheckBox();
            chkTray.Text = "最小化时缩到托盘继续服务";
            chkTray.ForeColor = Color.FromArgb(160, 162, 170);
            B(chkTray, 160, 132, 250, 22);
            chkTray.Checked = true;
            Controls.Add(chkTray);

            btnStart = new Button();
            btnStart.Text = "启动服务";
            B(btnStart, 410, 128, 132, 32);
            btnStart.FlatStyle = FlatStyle.Flat;
            btnStart.FlatAppearance.BorderSize = 0;
            btnStart.BackColor = Color.FromArgb(124, 108, 255);
            btnStart.ForeColor = Color.White;
            btnStart.Font = new Font("Microsoft YaHei UI", 9.5F, FontStyle.Bold);
            btnStart.Click += new EventHandler(btnStart_Click);
            Controls.Add(btnStart);

            lblUrl = new Label();
            lblUrl.Text = "还没启动";
            lblUrl.Font = new Font("Consolas", 12F, FontStyle.Bold);
            lblUrl.ForeColor = Color.FromArgb(120, 120, 130);
            B(lblUrl, 18, 172, 524, 26);
            Controls.Add(lblUrl);

            lblHint = new Label();
            lblHint.Text = "手机和电脑连同一个 WiFi，用 Safari 打开上面的地址。";
            lblHint.ForeColor = Color.FromArgb(120, 122, 130);
            B(lblHint, 18, 200, 524, 20);
            Controls.Add(lblHint);

            lblState = new Label();
            lblState.Text = "● 已停止";
            lblState.ForeColor = Color.FromArgb(150, 152, 160);
            B(lblState, 18, 224, 300, 20);
            Controls.Add(lblState);

            log = new RichTextBox();
            B(log, 18, 250, 524, 200);
            log.BackColor = Color.FromArgb(12, 12, 16);
            log.ForeColor = Color.FromArgb(150, 152, 160);
            log.BorderStyle = BorderStyle.None;
            log.Font = new Font("Consolas", 8.5F);
            log.ReadOnly = true;
            log.ScrollBars = RichTextBoxScrollBars.Vertical;
            log.Anchor = AnchorStyles.Top | AnchorStyles.Bottom | AnchorStyles.Left | AnchorStyles.Right;
            Controls.Add(log);

            lblAsr = new Label();
            lblAsr.Text = "识别任务";
            lblAsr.ForeColor = Color.FromArgb(150, 152, 160);
            B(lblAsr, 18, 460, 372, 20);
            Controls.Add(lblAsr);

            btnAsrCancel = new Button();
            btnAsrCancel.Text = "取消选中的识别";
            btnAsrCancel.FlatStyle = FlatStyle.Flat;
            btnAsrCancel.FlatAppearance.BorderColor = Color.FromArgb(96, 62, 72);
            btnAsrCancel.BackColor = Color.FromArgb(44, 30, 36);
            btnAsrCancel.ForeColor = Color.FromArgb(255, 172, 172);
            btnAsrCancel.Enabled = false;
            B(btnAsrCancel, 402, 455, 140, 28);
            btnAsrCancel.Click += new EventHandler(btnAsrCancel_Click);
            Controls.Add(btnAsrCancel);

            lbAsr = new ListBox();
            B(lbAsr, 18, 488, 524, 120);
            lbAsr.BackColor = Color.FromArgb(24, 24, 30);
            lbAsr.ForeColor = Color.FromArgb(222, 222, 230);
            lbAsr.BorderStyle = BorderStyle.None;
            lbAsr.Font = new Font("Microsoft YaHei UI", 9F);
            lbAsr.Anchor = AnchorStyles.Top | AnchorStyles.Bottom | AnchorStyles.Left | AnchorStyles.Right;
            lbAsr.SelectedIndexChanged += new EventHandler(lbAsr_SelectedIndexChanged);
            Controls.Add(lbAsr);

            tray = new NotifyIcon();
            tray.Icon = SystemIcons.Application;
            tray.Text = "局域网看视频";
            tray.Visible = false;
            ContextMenuStrip menu = new ContextMenuStrip();
            menu.Items.Add("打开面板", null, new EventHandler(delegate { ShowFromTray(); }));
            menu.Items.Add("停止服务", null, new EventHandler(delegate { StopServer("手动停止"); }));
            menu.Items.Add(new ToolStripSeparator());
            menu.Items.Add("退出", null, new EventHandler(delegate { Close(); }));
            tray.ContextMenuStrip = menu;
            tray.DoubleClick += new EventHandler(delegate { ShowFromTray(); });

            FormClosing += new FormClosingEventHandler(MainForm_FormClosing);
            Resize += new EventHandler(MainForm_Resize);
            Load += new EventHandler(MainForm_Load);
        }

        // 按系统缩放比例摆放控件，125% / 150% 屏上不会挤在一起
        void B(Control c, int x, int y, int w, int h)
        {
            c.SetBounds(
                (int)Math.Round(x * uiScale),
                (int)Math.Round(y * uiScale),
                (int)Math.Round(w * uiScale),
                (int)Math.Round(h * uiScale));
        }

        void MainForm_Load(object sender, EventArgs e)
        {
            LoadSettings();
            Write("准备就绪。点「启动服务」开始。");
            if (!File.Exists(ps1))
            {
                Write("");
                Write(" [!] 找不到 lan-video.ps1，请把这个 exe 放在它旁边（同一个文件夹）。");
                btnStart.Enabled = false;
                lblState.Text = "● 缺少 lan-video.ps1";
                lblState.ForeColor = Color.FromArgb(220, 120, 120);
                return;
            }
            // 打开就直接起服务，省得每次再点一下
            if (Directory.Exists(txtRoot.Text.Trim())) StartServer();
        }

        void LoadSettings()
        {
            string root = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.UserProfile), "Videos");
            int port = 8080;
            bool trayOn = true;
            try
            {
                if (File.Exists(settingsPath))
                {
                    foreach (string line in File.ReadAllLines(settingsPath, Encoding.UTF8))
                    {
                        int p = line.IndexOf('=');
                        if (p <= 0) continue;
                        string k = line.Substring(0, p).Trim();
                        string v = line.Substring(p + 1).Trim();
                        if (k == "root" && v.Length > 0) root = v;
                        else if (k == "port") { int t; if (int.TryParse(v, out t)) port = t; }
                        else if (k == "tray") trayOn = (v != "0");
                    }
                }
            }
            catch { }
            txtRoot.Text = root;
            if (port >= numPort.Minimum && port <= numPort.Maximum) numPort.Value = port;
            chkTray.Checked = trayOn;
            lastPort = (int)numPort.Value;
        }

        void SaveSettings()
        {
            try
            {
                Directory.CreateDirectory(Path.GetDirectoryName(settingsPath));
                File.WriteAllLines(settingsPath, new string[] {
                    "root=" + txtRoot.Text.Trim(),
                    "port=" + ((int)numPort.Value),
                    "tray=" + (chkTray.Checked ? "1" : "0")
                }, Encoding.UTF8);
            }
            catch { }
        }

        void btnPick_Click(object sender, EventArgs e)
        {
            if (proc != null) { MessageBox.Show("先停止服务再换文件夹。"); return; }
            using (FolderBrowserDialog dlg = new FolderBrowserDialog())
            {
                dlg.Description = "选一个装视频的文件夹（手机就能浏览这一整个文件夹）";
                dlg.ShowNewFolderButton = false;
                string cur = txtRoot.Text.Trim();
                if (Directory.Exists(cur)) dlg.SelectedPath = cur;
                if (dlg.ShowDialog() == DialogResult.OK)
                {
                    txtRoot.Text = dlg.SelectedPath;
                    SaveSettings();
                }
            }
        }

        void btnStart_Click(object sender, EventArgs e)
        {
            if (proc != null) StopServer("手动停止");
            else StartServer();
        }

        void StartServer()
        {
            string root = txtRoot.Text.Trim();
            if (root.Length == 0 || !Directory.Exists(root))
            {
                MessageBox.Show("这个文件夹不存在，重新选一个。", "局域网看视频");
                return;
            }
            string exe = FindPwsh();
            if (exe == null)
            {
                MessageBox.Show("找不到 PowerShell（pwsh / powershell 都没有）。", "局域网看视频");
                return;
            }

            urls.Clear();
            log.Clear();
            Write("启动中…");

            // 端口上如果还挂着上次没关掉的老服务，先收掉，免得抢不到 8080
            if (PortOpen((int)numPort.Value))
            {
                Write(" · 端口 " + ((int)numPort.Value) + " 上还有老服务在跑，先关掉它…");
                KillStrayServers();
                Thread.Sleep(600);
            }

            EnsurePs1Bom(ps1);
            ProcessStartInfo psi = new ProcessStartInfo();
            psi.FileName = exe;
            psi.Arguments = "-NoProfile -ExecutionPolicy Bypass -File \"" + ps1 + "\" -Root \"" + root + "\" -Port " + ((int)numPort.Value);
            psi.WorkingDirectory = appDir;
            psi.UseShellExecute = false;
            psi.CreateNoWindow = true;
            psi.RedirectStandardOutput = true;
            psi.RedirectStandardError = true;
            try { psi.StandardOutputEncoding = Encoding.UTF8; } catch { }
            try { psi.StandardErrorEncoding = Encoding.UTF8; } catch { }

            try
            {
                proc = new Process();
                proc.StartInfo = psi;
                proc.EnableRaisingEvents = true;
                proc.OutputDataReceived += new DataReceivedEventHandler(OnOut);
                proc.ErrorDataReceived += new DataReceivedEventHandler(OnErr);
                proc.Exited += new EventHandler(OnExited);
                proc.Start();

                job = JobKiller.Create();
                JobKiller.Assign(job, proc.Handle);   // 关键：进程树绑到 job 上

                proc.BeginOutputReadLine();
                proc.BeginErrorReadLine();

                btnStart.Text = "停止服务";
                btnStart.BackColor = Color.FromArgb(200, 70, 90);
                btnPick.Enabled = false;
                numPort.Enabled = false;
                lblState.Text = "● 正在启动…";
                lblState.ForeColor = Color.FromArgb(230, 190, 100);
                lblUrl.Text = "…";
                SaveSettings();

                // 不靠解析日志判断：后台线程直接探端口，稳
                probeGen = probeGen + 1;
                asrGen = asrGen + 1;
                autoResumed = false;
                int bp = (int)numPort.Value;
                int gen = probeGen;
                Thread th = new Thread(new ThreadStart(delegate { ProbeLoop(bp, gen); }));
                th.IsBackground = true;
                th.Start();
            }
            catch (Exception ex)
            {
                Write(" [!] 启动失败：" + ex.Message);
                Cleanup();
                lblState.Text = "● 启动失败";
                lblState.ForeColor = Color.FromArgb(220, 120, 120);
            }
        }

        // ps1 必须带 UTF-8 BOM：本机没有 pwsh 7 时用 Windows PowerShell 5.1 跑，
        // 无 BOM 的 UTF-8 会被按 GBK 读，中文字符会把引号吞掉，报"字符串缺少终止符"
        static void EnsurePs1Bom(string path)
        {
            try
            {
                byte[] b = File.ReadAllBytes(path);
                if (b.Length >= 3 && b[0] == 0xEF && b[1] == 0xBB && b[2] == 0xBF) return;
                byte[] nb = new byte[b.Length + 3];
                nb[0] = 0xEF; nb[1] = 0xBB; nb[2] = 0xBF;
                Buffer.BlockCopy(b, 0, nb, 3, b.Length);
                File.WriteAllBytes(path, nb);
            }
            catch { }
        }
        void KillStrayServers()
        {
            try
            {
                List<int> kill = new List<int>();
                using (ManagementObjectSearcher se = new ManagementObjectSearcher("SELECT ProcessId, CommandLine FROM Win32_Process"))
                {
                    foreach (ManagementBaseObject mo in se.Get())
                    {
                        object cl = mo["CommandLine"];
                        if (cl == null) continue;
                        if (cl.ToString().IndexOf("lan-video.ps1", StringComparison.OrdinalIgnoreCase) < 0) continue;
                        try { kill.Add(Convert.ToInt32(mo["ProcessId"])); } catch { }
                    }
                }
                foreach (int pid in kill) { try { Process.GetProcessById(pid).Kill(); } catch { } }
                if (kill.Count > 0) Write(" · 关掉了 " + kill.Count + " 个残留的旧服务进程");
            }
            catch (Exception ex) { Write(" · 清理旧服务失败：" + ex.Message); }
        }

        string FindPwsh()
        {
            string[] cands = new string[] {
                Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.ProgramFiles), "PowerShell\\7\\pwsh.exe"),
                Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData), "Microsoft\\WindowsApps\\pwsh.exe"),
                Path.Combine(Environment.SystemDirectory, "WindowsPowerShell\\v1.0\\powershell.exe")
            };
            foreach (string c in cands) if (File.Exists(c)) return c;
            // 兜底：PATH 里找
            string path = Environment.GetEnvironmentVariable("PATH") ?? "";
            foreach (string d in path.Split(';'))
            {
                if (d.Trim().Length == 0) continue;
                try
                {
                    string a = Path.Combine(d.Trim(), "pwsh.exe");
                    if (File.Exists(a)) return a;
                }
                catch { }
            }
            return null;
        }

        void OnOut(object sender, DataReceivedEventArgs e)
        {
            if (e.Data != null) HandleLine(e.Data);
        }

        void OnErr(object sender, DataReceivedEventArgs e)
        {
            if (e.Data != null) HandleLine(e.Data);
        }

        void HandleLine(string line)
        {
            if (InvokeRequired) { BeginInvoke(new Action<string>(HandleLine), line); return; }
            Write(line);
            if (line.IndexOf("启动失败", StringComparison.Ordinal) >= 0)
            {
                lblState.Text = "● 端口附近都起不来（权限或端口问题）";
                lblState.ForeColor = Color.FromArgb(220, 120, 120);
            }
        }

        void ProbeLoop(int basePort, int gen)
        {
            for (int k = 0; k < 26; k++)
            {
                Thread.Sleep(700);
                if (gen != probeGen) return;
                if (proc == null) return;
                int found = -1;
                for (int i = 0; i < 12; i++)
                {
                    if (PortOpen(basePort + i)) { found = basePort + i; break; }
                }
                if (found > 0)
                {
                    int f = found;
                    try { BeginInvoke(new Action(delegate { OnServerUp(f, basePort); })); } catch { }
                    return;
                }
            }
            try { BeginInvoke(new Action(delegate { OnServerFail(); })); } catch { }
        }

        void OnServerUp(int found, int basePort)
        {
            lastPort = found;
            ShowUrlsFor(found);
            lblState.Text = "● 正在运行";
            lblState.ForeColor = Color.FromArgb(120, 220, 150);
            if (found != basePort) Write(" · 端口 " + basePort + " 被占，自动换到了 " + found);
            Write(" · 手机打开上面的地址就能用了。");

            // 盯着识别任务：进度、还剩多久、能取消
            asrGen = asrGen + 1;
            int ag = asrGen;
            Thread ta = new Thread(new ThreadStart(delegate { AsrWatchLoop(ag); }));
            ta.IsBackground = true;
            ta.Start();
        }

        void AsrWatchLoop(int gen)
        {
            while (true)
            {
                if (gen != asrGen) return;
                if (proc == null) return;
                string txt = null;
                int port = lastPort > 0 ? lastPort : (int)numPort.Value;
                try
                {
                    HttpWebRequest rq = (HttpWebRequest)WebRequest.Create("http://127.0.0.1:" + port + "/asr/tasks.txt");
                    rq.Timeout = 3000;
                    rq.ReadWriteTimeout = 3000;
                    rq.Proxy = null;
                    using (HttpWebResponse rs = (HttpWebResponse)rq.GetResponse())
                    using (StreamReader sr = new StreamReader(rs.GetResponseStream(), Encoding.UTF8))
                    {
                        txt = sr.ReadToEnd();
                    }
                }
                catch { }
                if (txt != null)
                {
                    string t2 = txt;
                    try { BeginInvoke(new Action(delegate { ApplyAsrTasks(t2); })); } catch { }
                    if (!autoResumed)
                    {
                        autoResumed = true;
                        try { AutoResumeFrom(t2, port, gen); } catch { }
                    }
                }
                Thread.Sleep(3000);
            }
        }

        string EtaText(int sec)
        {
            if (sec < 60) return sec + " 秒";
            int m = sec / 60;
            if (m < 60) return m + " 分钟";
            return (m / 60) + " 小时 " + (m % 60) + " 分";
        }

        void ApplyAsrTasks(string txt)
        {
            if (txt == null) return;
            List<string> lines = new List<string>();
            List<string> ids = new List<string>();
            List<string> rels = new List<string>();
            List<string> sts = new List<string>();
            int runCnt = 0, pauseCnt = 0;
            foreach (string row in txt.Replace("\r", "").Split('\n'))
            {
                string r = row.Trim();
                if (r.Length == 0 || r.StartsWith("running=")) continue;
                string[] p = r.Split('|');
                if (p.Length < 6) continue;
                string state = p[1];
                if (state != "running" && state != "paused") continue;
                int pct = 0; int.TryParse(p[2], out pct);
                int ln = 0; int.TryParse(p[3], out ln);
                int eta = 0; int.TryParse(p[4], out eta);
                string rel = p.Length > 6 ? p[6] : "";
                string st;
                if (state == "running")
                {
                    st = "识别中 " + pct + "%";
                    if (ln > 0) st += " · 已出 " + ln + " 句";
                    if (eta > 0) st += " · 还要 " + EtaText(eta);
                    runCnt++;
                }
                else
                {
                    st = "已暂停 · 已完成 " + pct + "%";
                    if (ln > 0) st += " · 已出 " + ln + " 句";
                    pauseCnt++;
                }
                lines.Add(st + "   —   " + p[5]);
                ids.Add(p[0]);
                rels.Add(rel);
                sts.Add(state);
            }
            int sel = lbAsr.SelectedIndex;
            asrIds = ids;
            asrRels = rels;
            asrStates = sts;
            lbAsr.BeginUpdate();
            lbAsr.Items.Clear();
            foreach (string l in lines) lbAsr.Items.Add(l);
            lbAsr.EndUpdate();
            if (lbAsr.Items.Count > 0)
            {
                if (sel < 0 || sel >= lbAsr.Items.Count) sel = 0;
                lbAsr.SelectedIndex = sel;
            }
            btnAsrCancel.Enabled = lbAsr.Items.Count > 0;
            if (lbAsr.Items.Count == 0)
            {
                lblAsr.Text = "识别任务（没有在识别的）";
            }
            else if (pauseCnt == 0)
            {
                lblAsr.Text = "识别任务（" + runCnt + " 个在跑）";
            }
            else if (runCnt == 0)
            {
                lblAsr.Text = "识别任务（" + pauseCnt + " 个已暂停，可接着跑）";
            }
            else
            {
                lblAsr.Text = "识别任务（" + runCnt + " 个在跑 · " + pauseCnt + " 个已暂停）";
            }
            UpdateAsrButton();
        }

        void lbAsr_SelectedIndexChanged(object sender, EventArgs e)
        {
            UpdateAsrButton();
        }

        void UpdateAsrButton()
        {
            int i = lbAsr.SelectedIndex;
            bool paused = (i >= 0 && i < asrStates.Count && asrStates[i] == "paused");
            btnAsrCancel.Text = paused ? "继续选中的识别" : "暂停选中的识别";
            btnAsrCancel.ForeColor = paused ? Color.FromArgb(150, 225, 170) : Color.FromArgb(255, 172, 172);
            btnAsrCancel.FlatAppearance.BorderColor = paused ? Color.FromArgb(58, 96, 70) : Color.FromArgb(96, 62, 72);
            btnAsrCancel.BackColor = paused ? Color.FromArgb(30, 44, 34) : Color.FromArgb(44, 30, 36);
        }

        // 打开就接着上次没识别完的（断点缓存在，跑起来就续上）
        void AutoResumeFrom(string txt, int port, int gen)
        {
            foreach (string row in txt.Replace("\r", "").Split('\n'))
            {
                string r = row.Trim();
                if (r.Length == 0 || r.StartsWith("running=")) continue;
                string[] p = r.Split('|');
                if (p.Length < 7) continue;
                if (p[1] != "paused") continue;
                string rel = p[6];
                if (rel.Length == 0) continue;
                if (gen != asrGen) return;
                string res = "";
                try
                {
                    HttpWebRequest rq = (HttpWebRequest)WebRequest.Create("http://127.0.0.1:" + port + "/asr/start?p=" + Uri.EscapeDataString(rel) + "&lang=auto");
                    rq.Timeout = 8000;
                    rq.ReadWriteTimeout = 8000;
                    rq.Proxy = null;
                    using (HttpWebResponse rs = (HttpWebResponse)rq.GetResponse())
                    using (StreamReader sr = new StreamReader(rs.GetResponseStream(), Encoding.UTF8))
                    {
                        res = sr.ReadToEnd();
                    }
                }
                catch (Exception ex) { res = "失败：" + ex.Message; }
                string r2 = res;
                string nm = p[5];
                try { BeginInvoke(new Action(delegate { Write(" · 接着上次的识别继续跑：" + nm + " → " + r2); })); } catch { }
            }
        }

        void btnAsrCancel_Click(object sender, EventArgs e)
        {
            int i = lbAsr.SelectedIndex;
            if (i < 0 || i >= asrIds.Count) { Write(" · 先在下面的列表里选中一个识别任务"); return; }
            string id = asrIds[i];
            int port = lastPort > 0 ? lastPort : (int)numPort.Value;
            if (i < asrStates.Count && asrStates[i] == "paused")
            {
                string rel = i < asrRels.Count ? asrRels[i] : "";
                if (rel.Length == 0) { Write(" · 这个任务没记下视频路径，去手机页面上点「继续」"); return; }
                Write(" · 正在接着上次的进度继续识别…");
                ThreadPool.QueueUserWorkItem(delegate
                {
                    string res = "";
                    try
                    {
                        HttpWebRequest rq = (HttpWebRequest)WebRequest.Create("http://127.0.0.1:" + port + "/asr/start?p=" + Uri.EscapeDataString(rel) + "&lang=auto");
                        rq.Timeout = 8000;
                        rq.ReadWriteTimeout = 8000;
                        rq.Proxy = null;
                        using (HttpWebResponse rs = (HttpWebResponse)rq.GetResponse())
                        using (StreamReader sr = new StreamReader(rs.GetResponseStream(), Encoding.UTF8))
                        {
                            res = sr.ReadToEnd();
                        }
                    }
                    catch (Exception ex) { res = "失败：" + ex.Message; }
                    string r2 = res;
                    try { BeginInvoke(new Action(delegate { Write(" · 继续结果：" + r2); })); } catch { }
                });
                return;
            }
            Write(" · 正在暂停识别任务…");
            ThreadPool.QueueUserWorkItem(delegate
            {
                string res = "";
                try
                {
                    HttpWebRequest rq = (HttpWebRequest)WebRequest.Create("http://127.0.0.1:" + port + "/asr/cancel?id=" + Uri.EscapeDataString(id));
                    rq.Timeout = 8000;
                    rq.ReadWriteTimeout = 8000;
                    rq.Proxy = null;
                    using (HttpWebResponse rs = (HttpWebResponse)rq.GetResponse())
                    using (StreamReader sr = new StreamReader(rs.GetResponseStream(), Encoding.UTF8))
                    {
                        res = sr.ReadToEnd();
                    }
                }
                catch (Exception ex) { res = "失败：" + ex.Message; }
                string r2 = res;
                try { BeginInvoke(new Action(delegate { Write(" · 取消结果：" + r2); })); } catch { }
            });
        }

        void OnServerFail()
        {
            lblState.Text = "● 起不来（端口被占或缺少权限），看日志或换个端口";
            lblState.ForeColor = Color.FromArgb(220, 120, 120);
        }

        bool PortOpen(int port)
        {
            try
            {
                using (TcpClient c = new TcpClient())
                {
                    IAsyncResult ar = c.BeginConnect("127.0.0.1", port, null, null);
                    if (!ar.AsyncWaitHandle.WaitOne(500)) return false;
                    c.EndConnect(ar);
                    return true;
                }
            }
            catch { return false; }
        }

        void ShowUrlsFor(int port)
        {
            urls.Clear();
            List<string> ips = AllIPv4();
            foreach (string ip in ips) urls.Add("http://" + ip + ":" + port);
            if (urls.Count == 0) urls.Add("http://127.0.0.1:" + port);
            lblUrl.Text = string.Join("    ", urls.ToArray());
            lblUrl.ForeColor = Color.FromArgb(150, 130, 255);
            lblHint.Text = "手机和电脑连同一个 WiFi，用 Safari 打开上面的地址（打不开就试试另一个）。";
            foreach (string u in urls) Write(" · 地址：" + u);
        }

        List<string> AllIPv4()
        {
            List<string> wifi = new List<string>();
            List<string> other = new List<string>();
            try
            {
                foreach (NetworkInterface ni in NetworkInterface.GetAllNetworkInterfaces())
                {
                    if (ni.OperationalStatus != OperationalStatus.Up) continue;
                    if (ni.NetworkInterfaceType == NetworkInterfaceType.Loopback) continue;
                    foreach (UnicastIPAddressInformation ip in ni.GetIPProperties().UnicastAddresses)
                    {
                        if (ip.Address.AddressFamily != AddressFamily.InterNetwork) continue;
                        string s = ip.Address.ToString();
                        if (s.StartsWith("127.") || s.StartsWith("169.254.")) continue;
                        if (ni.NetworkInterfaceType == NetworkInterfaceType.Wireless80211) wifi.Add(s);
                        else other.Add(s);
                    }
                }
            }
            catch { }
            wifi.AddRange(other);
            return wifi;
        }

        void ShowUrls()
        {
            if (urls.Count > 0) lblUrl.Text = string.Join("    ", urls.ToArray());
        }

        void Write(string s)
        {
            if (InvokeRequired) { BeginInvoke(new Action<string>(Write), s); return; }
            log.AppendText(s + Environment.NewLine);
            log.SelectionStart = log.TextLength;
            log.ScrollToCaret();
        }

        void OnExited(object sender, EventArgs e)
        {
            if (InvokeRequired) { BeginInvoke(new Action<object, EventArgs>(OnExited), sender, e); return; }
            probeGen = probeGen + 1;
            bool wasStopping = stopping;
            StopServerSilent();
            if (!wasStopping)
            {
                lblState.Text = "● 服务已退出（端口被占或报错，看上面的日志）";
                lblState.ForeColor = Color.FromArgb(220, 120, 120);
            }
            else
            {
                lblState.Text = "● 已停止";
                lblState.ForeColor = Color.FromArgb(150, 152, 160);
            }
        }

        void StopServer(string why)
        {
            if (proc == null) return;
            stopping = true;
            Write("");
            Write(" · 正在停止服务（" + why + "）…");
            StopServerSilent();
            stopping = false;
            Write(" · 已停止，后台没有留下任何进程。");
            lblState.Text = "● 已停止";
            lblState.ForeColor = Color.FromArgb(150, 152, 160);
        }

        void StopServerSilent()
        {
            try
            {
                probeGen = probeGen + 1;
                asrGen = asrGen + 1;
                if (proc != null && !proc.HasExited)
                {
                    try { proc.Kill(); } catch { }
                }
            }
            catch { }
            finally
            {
                JobKiller.Close(job);      // 树灭（含开始识别时起的 python）
                job = IntPtr.Zero;
                if (proc != null) { try { proc.Dispose(); } catch { } proc = null; }
                btnStart.Text = "启动服务";
                btnStart.BackColor = Color.FromArgb(124, 108, 255);
                btnPick.Enabled = true;
                numPort.Enabled = true;
                if (lbAsr != null) { lbAsr.Items.Clear(); asrIds = new List<string>(); asrRels = new List<string>(); asrStates = new List<string>(); btnAsrCancel.Enabled = false; lblAsr.Text = "识别任务（没有在识别的）"; }
                lblUrl.Text = "还没启动";
                lblUrl.ForeColor = Color.FromArgb(120, 120, 130);
            }
        }

        void Cleanup() { StopServerSilent(); }

        void ShowFromTray()
        {
            Show();
            WindowState = FormWindowState.Normal;
            Activate();
            tray.Visible = false;
        }

        void MainForm_Resize(object sender, EventArgs e)
        {
            if (WindowState == FormWindowState.Minimized && chkTray.Checked && proc != null)
            {
                Hide();
                tray.Visible = true;
                tray.BalloonTipTitle = "还在服务中";
                tray.BalloonTipText = "双击托盘图标回到面板；右键可停止或退出。";
                try { tray.ShowBalloonTip(1500); } catch { }
            }
        }

        void MainForm_FormClosing(object sender, FormClosingEventArgs e)
        {
            SaveSettings();
            if (proc != null)
            {
                StopServerSilent();
            }
            JobKiller.Close(job);
            tray.Visible = false;
            tray.Dispose();
        }
    }
}












