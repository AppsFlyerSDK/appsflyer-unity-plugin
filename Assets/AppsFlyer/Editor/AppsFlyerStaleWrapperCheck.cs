// Not guarded by UNITY_ANDROID, for the same reason as AppsFlyerGradlePropertiesProcessor:
// IPostGenerateGradleAndroidProject lives in UnityEditor.CoreModule and Unity calls it only for Android builds.
using System.Collections.Generic;
using System.IO;
using UnityEditor.Android;
using UnityEditor.Build;

namespace AppsFlyerSDK
{
    // From 7.1.0 the Unity bridge (com.appsflyer.unity.*) ships as Java source in
    // Assets/AppsFlyer/Plugins/Android. An old com.appsflyer:unity-wrapper AAR contains the same
    // classes, so Gradle would fail later with a long "Duplicate class com.appsflyer.unity..." error.
    // This check fails the build early and says what to remove.
    public class AppsFlyerStaleWrapperCheck : IPostGenerateGradleAndroidProject
    {
        private const string Coordinate = "com.appsflyer:unity-wrapper";

        public int callbackOrder => 0;

        public void OnPostGenerateGradleAndroidProject(string path)
        {
            // path points to the unityLibrary module.
            string root = Path.GetFullPath(Path.Combine(path, ".."));
            var problems = new List<string>();

            foreach (string gradleFile in new[]
            {
                Path.Combine(path, "build.gradle"),
                Path.Combine(root, "build.gradle"),
                Path.Combine(root, "launcher", "build.gradle"),
            })
            {
                if (ReferencesWrapper(gradleFile))
                    problems.Add(gradleFile + " declares " + Coordinate);
            }

            string libs = Path.Combine(path, "libs");
            if (Directory.Exists(libs))
            {
                foreach (string aar in Directory.GetFiles(libs, "*unity-wrapper*.aar"))
                    problems.Add(aar + " is a unity-wrapper AAR");
            }

            if (problems.Count == 0) return;

            throw new BuildFailedException(
                "[AppsFlyer] The AppsFlyer Unity bridge now ships as source in Assets/AppsFlyer/Plugins/Android. " +
                "Remove com.appsflyer:unity-wrapper from your project (Assets/Plugins/Android/mainTemplate.gradle, " +
                "custom *Dependencies.xml files, or unity-wrapper*.aar files in Assets/Plugins/Android), then run " +
                "Assets > External Dependency Manager > Android Resolver > Force Resolve.\nFound:\n- " +
                string.Join("\n- ", problems));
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
