import 'package:flutter/material.dart';

/// Central configuration for the JobsInKL mobile application.
class AppConfig {
  AppConfig._();

  static const String appName = 'JobsInKL';
  static const String baseUrl = 'https://jobsinkl.com/';
  static const String primaryHost = 'jobsinkl.com';

  static const Color brandNavy = Color(0xFF0B2A5B);
  static const Color brandGreen = Color(0xFF157A3D);
  static const Color brandGold = Color(0xFFD99B26);
  static const Color surfaceBg = Color(0xFFF8FAFC);

  static const Set<String> _inAppHosts = {
    'jobsinkl.com',
    'www.jobsinkl.com',
  };

  static const Set<String> _paymentHosts = {
    'checkout.razorpay.com',
    'api.razorpay.com',
    'razorpay.com',
    'js.stripe.com',
    'checkout.stripe.com',
    'securegw.paytm.in',
    'mercury.phonepe.com',
    'api.cashfree.com',
    'payments.cashfree.com',
    'secure.payu.in',
  };

  /// Returns true if [host] belongs to JobsInKL and should stay inside the WebView.
  static bool isInAppHost(String host) {
    final normalized = host.toLowerCase().trim();
    if (_inAppHosts.contains(normalized)) return true;
    return normalized.endsWith('.$primaryHost');
  }

  /// Returns true if [host] is a trusted payment gateway that should complete inline.
  static bool isPaymentHost(String host) {
    final normalized = host.toLowerCase().trim();
    if (_paymentHosts.contains(normalized)) return true;
    return _paymentHosts.any((p) => normalized.endsWith('.$p'));
  }

  /// Builds the startup CSS/JS injection script. When [isIos] is true,
  /// Pricing, Plan, Payments, and Subscription items are hidden to keep the
  /// iOS build compliant with App Store Review Guideline 3.1.1 without
  /// affecting Android or the live website.
  static String buildAppCssInjectionJs({required bool isIos}) {
    final iosCss = isIos
        ? "a[href*='/pricing' i], a[href*='/checkout' i], "
          "a[href*='/payments' i], a[href*='/subscription' i], "
          ".sidenav-menu a[href*='/plan' i], "
          ".sidenav-menu a[href*='/payment' i], "
          ".jk-drawer a[href*='/pricing' i], "
          ".jk-nav a[href*='/pricing' i] { display: none !important; } "
        : '';

    return '''
    (function() {
      if (!/(^|\\.)jobsinkl\\.com\$/i.test(window.location.hostname || '')) return;
      try { sessionStorage.setItem('jkLite', '1'); } catch (_) {}
      if (document.documentElement) {
        document.documentElement.classList.add('jk-lite');
      }
      var id = 'jk-mobile-app-overrides';
      var css = 'a, button, input, select, label { touch-action: manipulation; } ' +
                '.jk-header, .jk-tabbar, .jk-footer__stat, .jk-drawer { ' +
                  '-webkit-backdrop-filter: none !important; ' +
                  'backdrop-filter: none !important; ' +
                '} ' +
                '.jk-js .jk-reveal { opacity: 1 !important; transform: none !important; transition: none !important; } ' +
                '.wrapper { z-index: auto !important; } ' +
                '.sidenav-menu { z-index: 1060 !important; } ' +
                '.sidenav-menu::before, .sidenav-menu::after, .sidenav-menu .logo::after { pointer-events: none !important; } ' +
                '.sidenav-menu a, .sidenav-menu .side-nav-link { pointer-events: auto !important; } ' +
                '.offcanvas-backdrop, #custom-backdrop { z-index: 1040 !important; } ' +
                "$iosCss" +
                '.jk-footer__grid { display: none !important; } ' +
                '.jk-footer { padding: 28px 0 22px !important; } ' +
                '.jk-footer__stats { margin-bottom: 18px !important; } ' +
                '.jk-footer__bar { ' +
                  'display: flex !important; ' +
                  'flex-direction: column !important; ' +
                  'justify-content: center !important; ' +
                  'align-items: center !important; ' +
                  'text-align: center !important; ' +
                  'gap: 10px !important; ' +
                  'margin-top: 4px !important; ' +
                  'padding: 16px 12px 10px !important; ' +
                  'border-top: 1px solid rgba(255, 240, 182, 0.18) !important; ' +
                  'color: rgba(255, 255, 255, 0.82) !important; ' +
                  'font-size: 12.5px !important; ' +
                  'letter-spacing: 0.02em !important; ' +
                '} ' +
                '.jk-footer__dev { ' +
                  'display: inline-flex !important; ' +
                  'align-items: center !important; ' +
                  'justify-content: center !important; ' +
                  'gap: 8px !important; ' +
                  'color: rgba(255, 255, 255, 0.82) !important; ' +
                  'font-size: 12.5px !important; ' +
                  'text-decoration: none !important; ' +
                '} ' +
                '.jk-footer__devlogo { ' +
                  'display: inline-flex !important; ' +
                  'align-items: center !important; ' +
                  'justify-content: center !important; ' +
                  'padding: 4px 10px !important; ' +
                  'border-radius: 10px !important; ' +
                  'background: #fffdf5 !important; ' +
                  'box-shadow: 0 2px 8px rgba(0, 0, 0, 0.25), 0 0 0 1px rgba(214, 167, 81, 0.55) !important; ' +
                '} ' +
                '.jk-footer__devlogo img { ' +
                  'display: block !important; ' +
                  'height: 28px !important; ' +
                  'width: auto !important; ' +
                  'max-width: 135px !important; ' +
                  'object-fit: contain !important; ' +
                '}';
      if (!document.getElementById(id)) {
        var style = document.createElement('style');
        style.id = id;
        style.type = 'text/css';
        style.appendChild(document.createTextNode(css));
        var parent = document.head || document.documentElement;
        if (parent) parent.appendChild(style);
      }
    })();
  ''';
  }

  /// Hides Pricing, Plan, Payments, and Subscription section headers in the DOM
  /// on iOS builds (covering elements matched by label text as well as href).
  static const String iosHidePricingDomJs = r'''
    (function() {
      if (!/(^|\.)jobsinkl\.com$/i.test(window.location.hostname || '')) return;
      function hidePricingItems() {
        var links = document.querySelectorAll('a');
        for (var i = 0; i < links.length; i++) {
          var a = links[i];
          var href = (a.getAttribute('href') || '').toLowerCase();
          var text = (a.textContent || '').replace(/\s+/g, ' ').trim().toLowerCase();
          var isPricingLink = /\/(pricing|checkout|payments?|subscription|plans?)(\/|\?|$)/i.test(href) ||
                              text === 'pricing' ||
                              (a.closest('.sidenav-menu') && (text === 'plan' || text === 'plans' || text === 'payments' || text === 'upgrade' || text === 'buy plan'));
          if (isPricingLink) {
            var li = a.closest('.side-nav-item, li');
            if (li) {
              li.style.setProperty('display', 'none', 'important');
            } else {
              a.style.setProperty('display', 'none', 'important');
            }
          }
        }
        var titles = document.querySelectorAll('.sidenav-menu .side-nav-title, .sidenav-menu .menu-title');
        for (var j = 0; j < titles.length; j++) {
          var t = (titles[j].textContent || '').replace(/\s+/g, ' ').trim().toLowerCase();
          if (t === 'subscription' || t === 'subscriptions' || t === 'plan & billing') {
            titles[j].style.setProperty('display', 'none', 'important');
          }
        }
      }
      hidePricingItems();
    })();
  ''';

  /// Returns true if [uri] points to a pricing/plan/payment page that should
  /// stay hidden on iOS.
  static bool isIosRestrictedPath(Uri uri) {
    final p = uri.path.toLowerCase();
    return p == '/pricing' ||
        p.startsWith('/pricing/') ||
        p == '/checkout' ||
        p.startsWith('/checkout/') ||
        p.contains('/payment') ||
        p.contains('/subscription') ||
        p.endsWith('/plan') ||
        p.endsWith('/plans');
  }

  /// Attaches login form capture and logout detection listeners on jobsinkl.com
  /// so sessions survive app restarts and server-side 2-hour timeouts.
  static const String sessionBridgeJs = r'''
    (function() {
      if (!/(^|\.)jobsinkl\.com$/i.test(window.location.hostname || '')) return;
      if (window.__jkSessionBridgeAttached) return;
      window.__jkSessionBridgeAttached = true;

      document.addEventListener('click', function(e) {
        var target = e.target;
        if (!target || !target.closest) return;

        var submitBtn = target.closest('button[type="submit"], button:not([type]), input[type="submit"]');
        if (submitBtn && submitBtn.form) {
          submitBtn.form.__jkLastSubmitBtn = submitBtn;
        }

        var logoutLink = target.closest('a[href*="logout" i]');
        if (logoutLink && window.flutter_inappwebview && window.flutter_inappwebview.callHandler) {
          window.flutter_inappwebview.callHandler('jkOnLogout');
        }
      }, true);

      document.addEventListener('submit', function(e) {
        var form = e.target;
        if (!form || form.tagName !== 'FORM') return;
        var method = (form.getAttribute('method') || 'get').toLowerCase();
        if (method !== 'post') return;

        var rawAction = form.getAttribute('action') || window.location.href;
        var actionUrl = '';
        try {
          actionUrl = new URL(rawAction, window.location.href).href;
        } catch (_) {
          actionUrl = window.location.href;
        }
        var lowerAction = actionUrl.toLowerCase();
        var lowerPath = (window.location.pathname || '').toLowerCase();
        var isLoginForm = (/\/login(\/|$)/i.test(lowerAction) || /(^|\/)(login|recruiter_login|team_login|partners\/login)(\/|$)/i.test(lowerPath)) &&
                          !/(register|forgot|forget|reset|otp|logout)/i.test(lowerAction);
        if (!isLoginForm) return;

        var fields = {};
        var els = form.elements;
        for (var i = 0; i < els.length; i++) {
          var el = els[i];
          if (!el.name || el.disabled) continue;
          var type = (el.type || '').toLowerCase();
          if (type === 'submit' || type === 'button' || type === 'reset' || type === 'file') continue;
          if ((type === 'checkbox' || type === 'radio') && !el.checked) continue;
          fields[el.name] = el.value || '';
        }

        var btn = form.__jkLastSubmitBtn || form.querySelector('button[type="submit"][name], button:not([type])[name], input[type="submit"][name]');
        if (btn && btn.name) {
          fields[btn.name] = btn.value || '1';
        }

        if (window.flutter_inappwebview && window.flutter_inappwebview.callHandler) {
          window.flutter_inappwebview.callHandler('jkOnLoginSubmit', {
            actionUrl: actionUrl,
            fields: fields
          });
        }
      }, true);
    })();
  ''';

  /// Evaluates whether the current jobsinkl.com page is authenticated.
  static const String authStatusCheckJs = r'''
    (function() {
      if (!/(^|\.)jobsinkl\.com$/i.test(window.location.hostname || '')) {
        return { ignore: true };
      }
      var path = (window.location.pathname || '').toLowerCase();
      var isLogoutPage = /\/logout(\/|$)/.test(path);
      var isLoginPage = /^\/?(home\/)?(login|recruiter_login|team_login|partners\/login|partner_login|admin\/login|admin_login)(\/|$)/.test(path);
      var isRegisterOrReset = /^\/?(home\/)?(register|recruiter_register|partners\/register|partner_register|forgot_password|forget_password|otp)(\/|$)/.test(path);
      var hasLogoutLink = !!document.querySelector('a[href*="logout" i]');
      var hasGuestLoginTab = !!document.querySelector('a[data-jk-tab="account"][href*="/login" i]');
      var isPortalPath = /^\/?(user|company|employer|partner|partners|employee|admin)(\/|$)/.test(path) && !isLoginPage && !isRegisterOrReset;
      var isLoggedIn = !isLogoutPage && !isLoginPage && !isRegisterOrReset && (hasLogoutLink || isPortalPath || !hasGuestLoginTab);
      return {
        ignore: false,
        isLoggedIn: isLoggedIn,
        isLoginPage: isLoginPage,
        isRegisterOrReset: isRegisterOrReset,
        isLogoutPage: isLogoutPage
      };
    })();
  ''';
}

