using System.Globalization;
using System.Threading;
using NUnit.Framework;

namespace AppsFlyerSDK.Tests.Editor
{
    // DELIVERY-139830: under comma-decimal cultures (pl-PL) float.TryParse("15.0") failed and
    // the iOS deployment target was lowered to 13.0. Each case runs under several cultures.
    [TestFixture("en-US")]
    [TestFixture("pl-PL")]
    [TestFixture("de-DE")]
    [TestFixture("")] // invariant
    public class AppsFlyerDeploymentTargetTests
    {
        private readonly string _cultureName;
        private CultureInfo _savedCulture;
        private CultureInfo _savedUiCulture;

        public AppsFlyerDeploymentTargetTests(string cultureName)
        {
            _cultureName = cultureName;
        }

        [SetUp]
        public void SetUp()
        {
            _savedCulture = Thread.CurrentThread.CurrentCulture;
            _savedUiCulture = Thread.CurrentThread.CurrentUICulture;
            CultureInfo culture;
            try
            {
                culture = new CultureInfo(_cultureName);
            }
            catch (CultureNotFoundException)
            {
                Assert.Inconclusive(_cultureName + " culture data is not available on this runtime");
                return;
            }
            Thread.CurrentThread.CurrentCulture = culture;
            Thread.CurrentThread.CurrentUICulture = culture;
        }

        [TearDown]
        public void TearDown()
        {
            Thread.CurrentThread.CurrentCulture = _savedCulture;
            Thread.CurrentThread.CurrentUICulture = _savedUiCulture;
        }

        [TestCase("15.0")]
        [TestCase("13.0")]
        [TestCase("13")]
        [TestCase("13.0.1")]
        [TestCase("17.4")]
        [TestCase("26")]
        [TestCase(" 15.0 ")]
        public void AtOrAboveMinimum_IsKept(string current)
        {
            Assert.AreEqual(AppsFlyerDeploymentTarget.Decision.Keep, AppsFlyerDeploymentTarget.Check(current));
        }

        [TestCase("12.0")]
        [TestCase("12.4.1")]
        [TestCase("12")]
        [TestCase("9.0")]
        public void BelowMinimum_IsRaised(string current)
        {
            Assert.AreEqual(AppsFlyerDeploymentTarget.Decision.Raise, AppsFlyerDeploymentTarget.Check(current));
        }

        [TestCase(null)]
        [TestCase("")]
        [TestCase("   ")]
        [TestCase("15,0")]
        [TestCase("$(RECOMMENDED_IPHONEOS_DEPLOYMENT_TARGET)")]
        [TestCase("abc")]
        public void EmptyOrInvalid_IsUnknownAndNotRaised(string current)
        {
            Assert.AreEqual(AppsFlyerDeploymentTarget.Decision.Unknown, AppsFlyerDeploymentTarget.Check(current));
        }

        [Test]
        public void MinimumVersion_IsItselfKept()
        {
            Assert.AreEqual(AppsFlyerDeploymentTarget.Decision.Keep,
                AppsFlyerDeploymentTarget.Check(AppsFlyerDeploymentTarget.MinimumVersion));
        }
    }
}
