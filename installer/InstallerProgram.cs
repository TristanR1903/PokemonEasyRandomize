using System;
using System.Windows.Forms;

internal static class InstallerProgram
{
    [STAThread]
    private static void Main(string[] args)
    {
        Application.EnableVisualStyles();
        Application.SetCompatibleTextRenderingDefault(false);

        if (args.Length > 0 && String.Equals(args[0], "--update", StringComparison.OrdinalIgnoreCase))
        {
            try
            {
                InstallerForm.RunSilentUpdate(args);
            }
            catch (Exception ex)
            {
                MessageBox.Show(
                    "Das Update konnte nicht installiert werden:\r\n" + ex.Message,
                    "Pokémon Easy Randomize",
                    MessageBoxButtons.OK,
                    MessageBoxIcon.Error);
                Environment.ExitCode = 1;
            }
            return;
        }

        // Older app versions start the installer without arguments. Detect
        // that update flow from the still-running app and keep it silent too.
        try
        {
            if (InstallerForm.TryRunLegacySilentUpdate()) return;
        }
        catch (Exception ex)
        {
            MessageBox.Show(
                "Das Update konnte nicht installiert werden:\r\n" + ex.Message,
                "Pokémon Easy Randomize",
                MessageBoxButtons.OK,
                MessageBoxIcon.Error);
            Environment.ExitCode = 1;
            return;
        }

        Application.Run(new InstallerForm());
    }
}
