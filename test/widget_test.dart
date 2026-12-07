import 'package:flutter_test/flutter_test.dart';
import 'package:jobsinkl/config/app_config.dart';

void main() {
  test('AppConfig routes JobsInKL and payment domains in-app', () {
    expect(AppConfig.isInAppHost('jobsinkl.com'), isTrue);
    expect(AppConfig.isInAppHost('www.jobsinkl.com'), isTrue);
    expect(AppConfig.isInAppHost('sub.jobsinkl.com'), isTrue);
    expect(AppConfig.isInAppHost('google.com'), isFalse);

    expect(AppConfig.isPaymentHost('checkout.razorpay.com'), isTrue);
    expect(AppConfig.isPaymentHost('example.com'), isFalse);

    final androidJs = AppConfig.buildAppCssInjectionJs(isIos: false);
    final iosJs = AppConfig.buildAppCssInjectionJs(isIos: true);

    expect(androidJs, contains('.jk-footer__grid'));
    expect(androidJs, contains('.jk-footer__devlogo'));
    expect(androidJs, contains('jk-lite'));
    expect(androidJs, contains('.sidenav-menu'));
    expect(androidJs, isNot(contains('/pricing')));

    expect(iosJs, contains('/pricing'));
    expect(AppConfig.iosHidePricingDomJs, contains('subscription'));
    expect(AppConfig.isIosRestrictedPath(Uri.parse('https://jobsinkl.com/pricing')), isTrue);
    expect(AppConfig.isIosRestrictedPath(Uri.parse('https://jobsinkl.com/jobs')), isFalse);

    expect(AppConfig.sessionBridgeJs, contains('jkOnLoginSubmit'));
    expect(AppConfig.authStatusCheckJs, contains('isLoggedIn'));
  });
}
