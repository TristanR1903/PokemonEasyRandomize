using System;
using System.Diagnostics;
using System.IO;
using System.IO.Compression;
using System.Reflection;
using System.Runtime.InteropServices;
using System.Windows.Forms;

internal sealed class InstallerForm : Form
{
    private readonly TextBox folder;
    private readonly CheckBox desktopShortcut;
    private readonly CheckBox startMenuShortcut;
    private readonly Button install;
    private readonly Label status;
    private readonly string appName = "PokemonEasyRandomize";
    private const string AppExecutable = "PokemonEasyRandomize.exe";

    internal InstallerForm()
    {
        Text = "Pokémon Easy Randomize – Installation";
        Width = 590;
        Height = 360;
        MinimumSize = new System.Drawing.Size(590, 360);
        StartPosition = FormStartPosition.CenterScreen;
        FormBorderStyle = FormBorderStyle.FixedDialog;
        MaximizeBox = false;

        var title = new Label();
        title.Text = "Pokémon Easy Randomize installieren";
        title.Font = new System.Drawing.Font("Segoe UI", 17, System.Drawing.FontStyle.Bold);
        title.SetBounds(24, 20, 520, 38);
        Controls.Add(title);

        var description = new Label();
        description.Text = "Die App wird lokal auf diesem PC installiert. Beim ersten Start erklärt ein Setup-Assistent die benötigten Programme und die Bedienung. ROMs und Spielstände sind nicht im Installer enthalten.";
        description.Font = new System.Drawing.Font("Segoe UI", 9);
        description.SetBounds(26, 67, 520, 55);
        Controls.Add(description);

        var folderLabel = new Label();
        folderLabel.Text = "Installationsordner";
        folderLabel.SetBounds(26, 137, 500, 20);
        Controls.Add(folderLabel);

        folder = new TextBox();
        folder.Text = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData), "Programs", appName);
        folder.SetBounds(26, 160, 425, 27);
        Controls.Add(folder);

        var browse = new Button();
        browse.Text = "Durchsuchen …";
        browse.SetBounds(460, 159, 92, 29);
        browse.Click += delegate {
            using (var dialog = new FolderBrowserDialog())
            {
                dialog.Description = "Installationsordner auswählen";
                dialog.SelectedPath = Directory.Exists(folder.Text) ? folder.Text : Path.GetDirectoryName(folder.Text);
                if (dialog.ShowDialog(this) == DialogResult.OK) folder.Text = dialog.SelectedPath;
            }
        };
        Controls.Add(browse);

        desktopShortcut = new CheckBox();
        desktopShortcut.Text = "Verknüpfung auf dem Desktop erstellen";
        desktopShortcut.Checked = false;
        desktopShortcut.SetBounds(26, 199, 500, 24);
        Controls.Add(desktopShortcut);

        startMenuShortcut = new CheckBox();
        startMenuShortcut.Text = "Verknüpfung im Startmenü erstellen";
        startMenuShortcut.Checked = false;
        startMenuShortcut.SetBounds(26, 226, 500, 24);
        Controls.Add(startMenuShortcut);

        status = new Label();
        status.Text = "";
        status.SetBounds(26, 256, 520, 24);
        Controls.Add(status);

        install = new Button();
        install.Text = "Installieren";
        install.Font = new System.Drawing.Font("Segoe UI", 9, System.Drawing.FontStyle.Bold);
        install.SetBounds(410, 286, 142, 34);
        install.Click += InstallClicked;
        Controls.Add(install);
        AcceptButton = install;
    }

    internal static void RunSilentUpdate(string[] args)
    {
        if (args.Length != 5 ||
            !String.Equals(args[1], "--install-dir", StringComparison.OrdinalIgnoreCase) ||
            !String.Equals(args[3], "--wait-pid", StringComparison.OrdinalIgnoreCase))
            throw new ArgumentException("Ungültige Update-Parameter.");

        int processId;
        if (!Int32.TryParse(args[4], out processId) || processId <= 0)
            throw new ArgumentException("Die laufende Programm-ID ist ungültig.");

        InstallUpdate(args[2], processId);
    }

    internal static bool TryRunLegacySilentUpdate()
    {
        // The currently published app starts the installer without arguments.
        // Give that app a moment to begin closing, then infer its install path.
        for (int attempt = 0; attempt < 40; attempt++)
        {
            Process[] processes = Process.GetProcessesByName("PokemonEasyRandomize");
            if (processes.Length > 1)
            {
                foreach (Process process in processes) process.Dispose();
                return false;
            }
            if (processes.Length == 1)
            {
                using (Process process = processes[0])
                {
                    try
                    {
                        string executable = process.MainModule.FileName;
                        if (!String.Equals(Path.GetFileName(executable), AppExecutable, StringComparison.OrdinalIgnoreCase))
                            return false;
                        InstallUpdate(Path.GetDirectoryName(executable), process.Id);
                        return true;
                    }
                    catch (InvalidOperationException)
                    {
                        if (!process.HasExited) throw;
                    }
                }
            }
            System.Threading.Thread.Sleep(100);
        }
        return false;
    }

    private static void InstallUpdate(string installDirectory, int processId)
    {
        string destination = Path.GetFullPath(installDirectory);
        string executable = Path.Combine(destination, AppExecutable);
        if (!File.Exists(executable))
            throw new FileNotFoundException("Die bestehende Installation wurde nicht gefunden.", executable);

        WaitForApplicationToExit(processId, executable);
        ExtractPayload(destination);
        if (!File.Exists(executable))
            throw new FileNotFoundException("Die Programmdatei fehlt nach dem Update.", executable);

        Process.Start(new ProcessStartInfo
        {
            FileName = executable,
            WorkingDirectory = destination,
            UseShellExecute = true
        });
    }

    private static void WaitForApplicationToExit(int processId, string expectedExecutable)
    {
        Process process;
        try
        {
            process = Process.GetProcessById(processId);
        }
        catch (ArgumentException)
        {
            return;
        }

        using (process)
        {
            if (process.HasExited) return;
            string runningExecutable = process.MainModule.FileName;
            if (!String.Equals(Path.GetFullPath(runningExecutable), Path.GetFullPath(expectedExecutable), StringComparison.OrdinalIgnoreCase))
                throw new InvalidOperationException("Der laufende Prozess gehört nicht zur erkannten Installation.");
            if (!process.WaitForExit(60000))
                throw new TimeoutException("Die laufende App wurde nicht rechtzeitig geschlossen.");
        }
    }

    private static void ExtractPayload(string destination)
    {
        using (Stream payload = Assembly.GetExecutingAssembly().GetManifestResourceStream("Payload.zip"))
        {
            if (payload == null) throw new InvalidOperationException("Installationsdateien fehlen im Paket.");
            using (var archive = new ZipArchive(payload, ZipArchiveMode.Read))
            {
                foreach (ZipArchiveEntry entry in archive.Entries)
                {
                    string target = Path.GetFullPath(Path.Combine(destination, entry.FullName));
                    if (!target.StartsWith(destination.TrimEnd(Path.DirectorySeparatorChar) + Path.DirectorySeparatorChar, StringComparison.OrdinalIgnoreCase))
                        throw new InvalidDataException("Ungültiger Dateiname im Installationspaket.");
                    if (entry.FullName.EndsWith("/", StringComparison.Ordinal) || entry.FullName.EndsWith("\\", StringComparison.Ordinal))
                    {
                        Directory.CreateDirectory(target);
                        continue;
                    }
                    string parent = Path.GetDirectoryName(target);
                    if (!Directory.Exists(parent)) Directory.CreateDirectory(parent);
                    entry.ExtractToFile(target, true);
                }
            }
        }
    }

    private void InstallClicked(object sender, EventArgs args)
    {
        string destination = Path.GetFullPath(folder.Text.Trim());
        if (String.IsNullOrWhiteSpace(folder.Text))
        {
            MessageBox.Show(this, "Bitte einen Installationsordner auswählen.", appName, MessageBoxButtons.OK, MessageBoxIcon.Warning);
            return;
        }
        install.Enabled = false;
        status.Text = "Dateien werden installiert …";
        Cursor = Cursors.WaitCursor;
        try
        {
            Directory.CreateDirectory(destination);
            ExtractPayload(destination);

            string executable = Path.Combine(destination, AppExecutable);
            if (!File.Exists(executable)) throw new FileNotFoundException("Die Programmdatei fehlt nach dem Entpacken.", executable);
            if (startMenuShortcut.Checked)
                CreateShortcut(Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.StartMenu), "Programs", appName + ".lnk"), executable);
            if (desktopShortcut.Checked)
                CreateShortcut(Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.DesktopDirectory), appName + ".lnk"), executable);

            status.Text = "Installation abgeschlossen.";
            var answer = MessageBox.Show(this, "Installation abgeschlossen. Soll Pokémon Easy Randomize jetzt gestartet werden?", appName, MessageBoxButtons.YesNo, MessageBoxIcon.Information);
            if (answer == DialogResult.Yes) System.Diagnostics.Process.Start(executable);
            Close();
        }
        catch (Exception ex)
        {
            Cursor = Cursors.Default;
            install.Enabled = true;
            status.Text = "Installation fehlgeschlagen.";
            MessageBox.Show(this, "Die Installation konnte nicht abgeschlossen werden:\r\n" + ex.Message, appName, MessageBoxButtons.OK, MessageBoxIcon.Error);
        }
        finally
        {
            Cursor = Cursors.Default;
        }
    }

    private static void CreateShortcut(string path, string executable)
    {
        Directory.CreateDirectory(Path.GetDirectoryName(path));
        Type shellType = Type.GetTypeFromProgID("WScript.Shell");
        if (shellType == null) throw new InvalidOperationException("Windows-Verknüpfungen konnten nicht erstellt werden.");
        object shell = Activator.CreateInstance(shellType);
        object shortcut = shellType.InvokeMember("CreateShortcut", BindingFlags.InvokeMethod, null, shell, new object[] { path });
        Type shortcutType = shortcut.GetType();
        shortcutType.InvokeMember("TargetPath", BindingFlags.SetProperty, null, shortcut, new object[] { executable });
        shortcutType.InvokeMember("WorkingDirectory", BindingFlags.SetProperty, null, shortcut, new object[] { Path.GetDirectoryName(executable) });
        shortcutType.InvokeMember("Description", BindingFlags.SetProperty, null, shortcut, new object[] { "Pokémon Randomizer Launcher" });
        shortcutType.InvokeMember("Save", BindingFlags.InvokeMethod, null, shortcut, null);
        if (Marshal.IsComObject(shortcut)) Marshal.ReleaseComObject(shortcut);
        if (Marshal.IsComObject(shell)) Marshal.ReleaseComObject(shell);
    }
}
