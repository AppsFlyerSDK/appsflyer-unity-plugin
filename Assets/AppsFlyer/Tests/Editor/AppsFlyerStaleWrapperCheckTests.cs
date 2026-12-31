using System.IO;
using NUnit.Framework;
using UnityEditor.Build;

namespace AppsFlyerSDK.Tests.Editor
{
    // Runs AppsFlyerStaleWrapperCheck against a fake generated Gradle project
    // (<root>/unityLibrary, <root>/launcher), so no Android build is needed.
    public class AppsFlyerStaleWrapperCheckTests
    {
        private string _root;
        private string _unityLibrary;

        [SetUp]
        public void SetUp()
        {
            _root = Path.Combine(Path.GetTempPath(), "af-stale-wrapper-" + System.Guid.NewGuid().ToString("N"));
            _unityLibrary = Path.Combine(_root, "unityLibrary");
            Directory.CreateDirectory(Path.Combine(_unityLibrary, "libs"));
            Directory.CreateDirectory(Path.Combine(_root, "launcher"));
            File.WriteAllText(Path.Combine(_unityLibrary, "build.gradle"),
                "dependencies {\n    implementation 'com.appsflyer:af-android-plugin-bridge:7.0.13'\n}\n");
            File.WriteAllText(Path.Combine(_root, "launcher", "build.gradle"), "dependencies {\n}\n");
            // Unity copies Assets/AppsFlyer/Plugins/Android/AppsFlyerUnityBridge.aar here and references it by name.
            File.WriteAllText(BridgeAar, "");
            File.AppendAllText(Path.Combine(_unityLibrary, "build.gradle"),
                "dependencies {\n    implementation(name: 'AppsFlyerUnityBridge', ext:'aar')\n}\n");
        }

        private string BridgeAar => Path.Combine(_unityLibrary, "libs", "AppsFlyerUnityBridge.aar");

        [TearDown]
        public void TearDown()
        {
            if (Directory.Exists(_root)) Directory.Delete(_root, true);
        }

        [Test]
        public void CleanProject_PassesAndDoesNotThrow()
        {
            Assert.That(AppsFlyerStaleWrapperCheck.FindStaleWrapper(_unityLibrary), Is.Empty);
            Assert.DoesNotThrow(() => new AppsFlyerStaleWrapperCheck().OnPostGenerateGradleAndroidProject(_unityLibrary));
        }

        [Test]
        public void WrapperInUnityLibraryGradle_FailsBuildWithClearMessage()
        {
            File.AppendAllText(Path.Combine(_unityLibrary, "build.gradle"),
                "dependencies {\n    implementation 'com.appsflyer:unity-wrapper:7.0.16'\n}\n");

            var ex = Assert.Throws<BuildFailedException>(
                () => new AppsFlyerStaleWrapperCheck().OnPostGenerateGradleAndroidProject(_unityLibrary));
            StringAssert.Contains("[AppsFlyer]", ex.Message);
            StringAssert.Contains("Remove com.appsflyer:unity-wrapper", ex.Message);
            StringAssert.Contains("build.gradle declares com.appsflyer:unity-wrapper", ex.Message);
        }

        [Test]
        public void WrapperInLauncherGradle_IsFound()
        {
            File.WriteAllText(Path.Combine(_root, "launcher", "build.gradle"),
                "implementation \"com.appsflyer:unity-wrapper:7.0.16\"\n");
            Assert.That(AppsFlyerStaleWrapperCheck.FindStaleWrapper(_unityLibrary), Has.Count.EqualTo(1));
        }

        [Test]
        public void WrapperInRootGradle_IsFound()
        {
            File.WriteAllText(Path.Combine(_root, "build.gradle"),
                "allprojects {\n    dependencies { implementation 'com.appsflyer:unity-wrapper:7.0.16' }\n}\n");
            var problems = AppsFlyerStaleWrapperCheck.FindStaleWrapper(_unityLibrary);
            Assert.That(problems, Has.Count.EqualTo(1));
            StringAssert.Contains(Path.Combine(_root, "build.gradle"), problems[0]);
        }

        [Test]
        public void WrapperAarInLibs_IsFound()
        {
            File.WriteAllText(Path.Combine(_unityLibrary, "libs", "com.appsflyer.unity-wrapper-7.0.16.aar"), "");
            var problems = AppsFlyerStaleWrapperCheck.FindStaleWrapper(_unityLibrary);
            Assert.That(problems, Has.Count.EqualTo(1));
            StringAssert.Contains("is a unity-wrapper AAR", problems[0]);
        }

        [Test]
        public void BridgeAar_IsNotTakenForTheOldWrapper()
        {
            Assert.That(AppsFlyerStaleWrapperCheck.HasBridgeAar(_unityLibrary), Is.True);
            Assert.That(AppsFlyerStaleWrapperCheck.FindStaleWrapper(_unityLibrary), Is.Empty);
        }

        [Test]
        public void MissingBridgeAar_FailsBuildWithClearMessage()
        {
            File.Delete(BridgeAar);
            var ex = Assert.Throws<BuildFailedException>(
                () => new AppsFlyerStaleWrapperCheck().OnPostGenerateGradleAndroidProject(_unityLibrary));
            StringAssert.Contains("AppsFlyerUnityBridge.aar is missing", ex.Message);
        }

        [Test]
        public void TrailingAndBlockComments_AreIgnored()
        {
            File.AppendAllText(Path.Combine(_unityLibrary, "build.gradle"),
                "    implementation 'com.appsflyer:af-android-sdk:7.0.4' // was com.appsflyer:unity-wrapper:7.0.16\n" +
                "    /* implementation 'com.appsflyer:unity-wrapper:7.0.16'\n       removed in 7.0.43 */\n" +
                "    implementation 'x:y:1' /* com.appsflyer:unity-wrapper */\n");
            Assert.That(AppsFlyerStaleWrapperCheck.FindStaleWrapper(_unityLibrary), Is.Empty);
        }

        [Test]
        public void WrapperAfterUrlOnSameLine_IsFound()
        {
            // "//" inside a quoted URL is not a comment, so the declaration after it still counts.
            File.AppendAllText(Path.Combine(_unityLibrary, "build.gradle"),
                "repositories { maven { url 'https://repo.example.com/' } }; dependencies { implementation 'com.appsflyer:unity-wrapper:7.0.16' }\n");
            Assert.That(AppsFlyerStaleWrapperCheck.FindStaleWrapper(_unityLibrary), Has.Count.EqualTo(1));
        }

        [Test]
        public void CommentedOutWrapper_IsIgnored()
        {
            File.AppendAllText(Path.Combine(_unityLibrary, "build.gradle"),
                "    // implementation 'com.appsflyer:unity-wrapper:7.0.16' // removed in 7.0.43\n");
            Assert.That(AppsFlyerStaleWrapperCheck.FindStaleWrapper(_unityLibrary), Is.Empty);
        }
    }
}
