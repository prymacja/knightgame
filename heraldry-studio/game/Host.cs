using System;
using System.IO;
using System.Drawing;
using System.Windows.Forms;
using System.Runtime.InteropServices;
using Microsoft.Web.WebView2.Core;

// The controller is a child of the Godot window. No HTTP listener, shell
// commands from the page, or access to the game's save files.
public static class StudioHost {
    const string Page = "https://studio.example/index.html?game";
    [DllImport("user32.dll")] static extern bool GetClientRect(IntPtr window, out Rectangle bounds);
    [DllImport("user32.dll")] static extern IntPtr SetThreadDpiAwarenessContext(IntPtr context);
    static CoreWebView2Controller controller;
    static string folder;

    static string FileIn(string name) { return Path.Combine(folder, name); }
    static void Publish(string name, string data) {
        string path = FileIn(name);
        File.WriteAllText(path+".tmp", data);
        if (File.Exists(path)) File.Replace(path+".tmp",path,null);
        else File.Move(path+".tmp",path);
    }

    static void Receive(object sender, CoreWebView2WebMessageReceivedEventArgs e) {
        if (e.Source.Split('#')[0] != Page) return;
        var message = e.TryGetWebMessageAsString();
        if (message == "ready") {
            controller.CoreWebView2.PostWebMessageAsJson(File.ReadAllText(FileIn("start.json")));
        } else if (message == "cancel") {
            Publish("cancel","");
        } else if (message.StartsWith("preview:") || message.StartsWith("apply:")) {
            if (message.Length > 2000000) { Publish("error.txt","Project too large"); return; }
            int split = message.IndexOf(':');
            Publish(message.Substring(0,split)+".json",message.Substring(split+1));
        }
    }

    static async void Open(IntPtr window, string root) {
        try {
            CoreWebView2Environment.SetLoaderDllFolderPath(Path.Combine(root,"webview2"));
            var env = await CoreWebView2Environment.CreateAsync(null,Path.GetFullPath(FileIn("../web-data")));
            controller = await env.CreateCoreWebView2ControllerAsync(window);
            // Godot supplies physical client pixels and owns the scale.
            controller.ShouldDetectMonitorScaleChanges=false;
            controller.RasterizationScale=1.0;
            var web = controller.CoreWebView2;
            web.SetVirtualHostNameToFolderMapping("studio.example",Path.GetDirectoryName(root),
                CoreWebView2HostResourceAccessKind.Deny);
            web.Settings.AreHostObjectsAllowed = false;
            web.Settings.IsStatusBarEnabled = false;
            web.Settings.AreBrowserAcceleratorKeysEnabled = false;
            web.NavigationStarting += (s,e) => { if (e.Uri.Split('#')[0]!=Page) e.Cancel=true; };
            web.WebMessageReceived += Receive;
            web.Navigate(Page);
        } catch (Exception e) {
            Publish("error.txt",e.ToString());
            Application.ExitThread();
        }
    }

    public static void Run(IntPtr window, string session, string root) {
        folder=session;
        SetThreadDpiAwarenessContext(new IntPtr(-4));
        var timer = new Timer { Interval=50 };
        bool started=false;
        timer.Tick += async delegate {
            Rectangle bounds;
            if (!GetClientRect(window,out bounds) || !File.Exists(FileIn("start.json"))) {
                if (controller!=null) controller.Close();
                Application.ExitThread();
                return;
            }
            if (!started) { started=true; Open(window,root); }
            if (controller==null) return;
            if (controller.Bounds!=bounds && bounds.Width>0 && bounds.Height>0) {
                controller.Bounds=bounds;
                controller.ZoomFactor=Math.Max(.4,Math.Min(1.6,Math.Min(bounds.Width/1280.0,bounds.Height/720.0)));
                controller.IsVisible=!File.Exists(FileIn("roll"));
            }
            if (File.Exists(FileIn("knight.txt"))) {
                string path=FileIn("knight.txt");
                string data=File.ReadAllText(path);
                File.Delete(path);
                controller.CoreWebView2.PostWebMessageAsString(data);
            }
            if (File.Exists(FileIn("capture"))) {
                File.Delete(FileIn("capture"));
                using(var output=File.Create(FileIn("capture.tmp"))) {
                    await controller.CoreWebView2.CapturePreviewAsync(CoreWebView2CapturePreviewImageFormat.Png, output);
                }
                File.Move(FileIn("capture.tmp"),FileIn("capture.png"));
            }
        };
        timer.Start();
        Application.Run();
        timer.Dispose();
    }
}
