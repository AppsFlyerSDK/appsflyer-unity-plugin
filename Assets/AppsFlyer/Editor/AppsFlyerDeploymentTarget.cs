using System;

namespace AppsFlyerSDK
{
    // Decides whether an Xcode IPHONEOS_DEPLOYMENT_TARGET value must be raised to the
    // AppsFlyer minimum. Kept outside #if UNITY_IOS so editor tests run on any build target.
    // System.Version parsing does not depend on the machine's culture (DELIVERY-139830:
    // float.TryParse("15.0") fails under pl-PL and the target was lowered to 13.0).
    internal static class AppsFlyerDeploymentTarget
    {
        // AppsFlyerRPC requires iOS 13.0+.
        public const string MinimumVersion = "13.0";

        private static readonly Version Minimum = new Version(13, 0);

        public enum Decision
        {
            Keep,      // Valid and at or above the minimum: leave it.
            Raise,     // Valid and below the minimum: set MinimumVersion.
            Unknown    // Empty or not a version: leave it, the caller logs a warning.
        }

        public static Decision Check(string current)
        {
            Version version;
            if (!TryParse(current, out version)) return Decision.Unknown;
            return version < Minimum ? Decision.Raise : Decision.Keep;
        }

        // Accepts "15", "15.0" and "12.4.1".
        public static bool TryParse(string value, out Version version)
        {
            version = null;
            if (string.IsNullOrEmpty(value)) return false;

            string trimmed = value.Trim();
            if (trimmed.IndexOf('.') < 0) trimmed += ".0";

            Version parsed;
            if (!Version.TryParse(trimmed, out parsed)) return false;

            version = parsed;
            return true;
        }
    }
}
