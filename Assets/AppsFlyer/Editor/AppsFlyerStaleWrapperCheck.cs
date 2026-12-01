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
    public class AppsFlyerStaleWrapperCheck : IPostGenerateGradleAndroidProject
    {
        public const string Coordinate = "com.appsflyer:unity-wrapper";

        public int callbackOrder => 0;

        public void OnPostGenerateGradleAndroidProject(string path)
        {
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

        private static bool ReferencesWrapper(string gradleFile)
        {
            if (!File.Exists(gradleFile)) return false;
            foreach (string rawLine in File.ReadAllLines(gradleFile))
            {
                string line = rawLine.TrimStart();
                if (line.StartsWith("//")) continue;
                if (line.Contains(Coordinate)) return true;
            }
            return false;
        }
    }
}
