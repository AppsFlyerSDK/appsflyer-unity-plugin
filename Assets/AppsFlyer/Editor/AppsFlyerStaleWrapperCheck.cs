// Not guarded by UNITY_ANDROID, for the same reason as AppsFlyerGradlePropertiesProcessor:
// IPostGenerateGradleAndroidProject lives in UnityEditor.CoreModule and Unity calls it only for Android builds.
using System.Collections.Generic;
using System.IO;
using UnityEditor.Android;
using UnityEditor.Build;

namespace AppsFlyerSDK
{
    // From 7.0.43 the Unity bridge (com.appsflyer.unity.*) ships inside the package as
    // Assets/AppsFlyer/Plugins/Android/AppsFlyerUnityBridge.aar. An old com.appsflyer:unity-wrapper AAR contains the same
    // classes, so Gradle would fail later with a long "Duplicate class com.appsflyer.unity..." error.
    // This check fails the build early and says what to remove.
    // It also fails the build if the bridge AAR is missing from the generated project: without it the app builds,
    // but every AppsFlyer call on Android does nothing.
    public class AppsFlyerStaleWrapperCheck : IPostGenerateGradleAndroidProject
    {
        public const string Coordinate = "com.appsflyer:unity-wrapper";
        public const string BridgeAarName = "AppsFlyerUnityBridge";

        public int callbackOrder => 0;

        public void OnPostGenerateGradleAndroidProject(string path)
        {
            if (!HasBridgeAar(path))
                throw new BuildFailedException(
                    "[AppsFlyer] " + BridgeAarName + ".aar is missing from the generated Gradle project (" +
                    Path.Combine(path, "libs") + "). Without it, AppsFlyer does nothing on Android. Re-import the AppsFlyer " +
                    "package, or check that Assets/AppsFlyer/Plugins/Android/" + BridgeAarName + ".aar exists and is enabled for Android.");

            List<string> problems = FindStaleWrapper(path);
            if (problems.Count == 0) return;

            throw new BuildFailedException(
                "[AppsFlyer] The AppsFlyer Unity bridge now ships in the package as Assets/AppsFlyer/Plugins/Android/AppsFlyerUnityBridge.aar. " +
                "Remove com.appsflyer:unity-wrapper from your project (Assets/Plugins/Android/mainTemplate.gradle, " +
                "custom *Dependencies.xml files, or unity-wrapper*.aar files in Assets/Plugins/Android), then run " +
                "Assets > External Dependency Manager > Android Resolver > Force Resolve.\nFound:\n- " +
                string.Join("\n- ", problems));
        }

        // unityLibraryPath is the generated unityLibrary module (the path Unity passes to the callback).
        // Public so the EditMode tests can run it against a fake Gradle project.
        public static List<string> FindStaleWrapper(string unityLibraryPath)
        {
            string root = Path.GetFullPath(Path.Combine(unityLibraryPath, ".."));
            var problems = new List<string>();

            foreach (string gradleFile in new[]
            {
                Path.Combine(unityLibraryPath, "build.gradle"),
                Path.Combine(root, "build.gradle"),
                Path.Combine(root, "launcher", "build.gradle"),
            })
            {
                if (ReferencesWrapper(gradleFile))
                    problems.Add(gradleFile + " declares " + Coordinate);
            }

            string libs = Path.Combine(unityLibraryPath, "libs");
            if (Directory.Exists(libs))
            {
                foreach (string aar in Directory.GetFiles(libs, "*unity-wrapper*.aar"))
                    problems.Add(aar + " is a unity-wrapper AAR");
            }

            return problems;
        }

        // Unity copies every Android plugin AAR into unityLibrary/libs, keeping its file name.
        public static bool HasBridgeAar(string unityLibraryPath)
        {
            string libs = Path.Combine(unityLibraryPath, "libs");
            return Directory.Exists(libs) && Directory.GetFiles(libs, BridgeAarName + "*.aar").Length > 0;
        }

        private static bool ReferencesWrapper(string gradleFile)
        {
            return File.Exists(gradleFile) && StripComments(File.ReadAllText(gradleFile)).Contains(Coordinate);
        }

        // Removes // and /* */ comments, but not inside '...' or "..." strings (a repository URL contains "//").
        public static string StripComments(string text)
        {
            var result = new System.Text.StringBuilder(text.Length);
            char quote = '\0';
            for (int i = 0; i < text.Length; i++)
            {
                char c = text[i];
                char next = i + 1 < text.Length ? text[i + 1] : '\0';
                if (quote != '\0')
                {
                    result.Append(c);
                    if (c == '\\' && next != '\0') { result.Append(next); i++; }
                    else if (c == quote) quote = '\0';
                }
                else if (c == '/' && next == '/')
                {
                    while (i < text.Length && text[i] != '\n') i++;
                    result.Append('\n');
                }
                else if (c == '/' && next == '*')
                {
                    int end = text.IndexOf("*/", i + 2, System.StringComparison.Ordinal);
                    i = end < 0 ? text.Length : end + 1;
                    result.Append(' ');
                }
                else
                {
                    if (c == '\'' || c == '"') quote = c;
                    result.Append(c);
                }
            }
            return result.ToString();
        }
    }
}
