import 'package:flutter/foundation.dart';

class ApiUrls {
  // LAN defaults apply only to debug; production builds require explicit HTTPS.
  static const String localDebugHost = '192.168.1.6';
  static const int localDebugPort = 8000;
  static const String baseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: kDebugMode ? 'http://192.168.1.6:8000/api' : 'https://api.example.invalid/api',
  );
  static const String domainbaseUrl = String.fromEnvironment(
    'APP_BASE_URL',
    defaultValue: kDebugMode ? 'http://192.168.1.6:8000' : 'https://api.example.invalid',
  );

  // Explicit opt-in for disposable Google test accounts on the trusted LAN.
  // Never transmit Google identity tokens over HTTP from a profile/release build.
  static const bool allowLocalGoogleHttp = kDebugMode &&
      bool.fromEnvironment('ALLOW_LOCAL_GOOGLE_HTTP', defaultValue: false);

  static bool isLocalDebugHttp(Uri uri) => kDebugMode &&
      uri.scheme == 'http' && uri.host == localDebugHost &&
      uri.port == localDebugPort && uri.userInfo.isEmpty &&
      !uri.authority.contains('@');

  static bool isSecureHttps(Uri uri) => uri.scheme == 'https' &&
      uri.host.isNotEmpty && uri.userInfo.isEmpty && !uri.authority.contains('@');

  static bool allowsMedia(Uri uri) => isSecureHttps(uri) || isLocalDebugHttp(uri);

  static bool allowsGoogleTransport(Uri uri) => isSecureHttps(uri) ||
      (allowLocalGoogleHttp && isLocalDebugHttp(uri));

  // Explicit local debug opt-in. Never surface QA login in release/profile
  // or when pointing a development build at a remote production API.
  static bool get qaLoginEnabled => kDebugMode &&
      const bool.fromEnvironment('SPOT365_QA_LOGIN', defaultValue: false) &&
      isLocalDebugHttp(Uri.parse(baseUrl));

  static void validateReleaseConfiguration() {
    if (!kReleaseMode) return;
    for (final value in [baseUrl, domainbaseUrl]) {
      final uri = Uri.tryParse(value);
      if (uri == null || !isSecureHttps(uri) || uri.host.endsWith('.invalid')) {
        throw StateError('Production HTTPS API_BASE_URL and APP_BASE_URL are required.');
      }
    }
  }

  static const String updateProfile = '$baseUrl/update-profile';
  static const String updatePassword = '$baseUrl/update-password';
  static const String chatmessagelist = '$baseUrl/chat/history';
  static const String chatuserenquiry = '$baseUrl/chat/getenquiry';
  static const String conversations = '$baseUrl/conversations';
  static const String deviceTokens = '$baseUrl/device-tokens';
  static const String chatsendmsg = '$baseUrl/chat/send';
  static const String authuser = '$baseUrl/authuser';
  static const String mywishlist = '$baseUrl/getmywishlist';
  static const String credits = '$baseUrl/credits';
  static const String creditHistory = '$baseUrl/credits/history';
  static const String ads = '$baseUrl/ads';

  static const String login = '$baseUrl/login';
  static const String googleMobileConfig = '$baseUrl/auth/google/mobile-config';
  static const String googleMobileLogin = '$baseUrl/auth/google/mobile';
  static const String googleWebLogin = '$baseUrl/auth/google/web-id-token';
  static const String register = '$baseUrl/register';
  static const String logout = '$baseUrl/logout';
  static const String forgotPassword = '$baseUrl/forgot-password';

  static const String creatgroup = '$baseUrl/creatgroupus';
  static const String deletegroup = '$baseUrl/deleteGroup';
  static const String checkmembership = '$baseUrl/groups/check-membership';
  static const String addmembership = '$baseUrl/groups/join';
  static const String groupsearch = '$baseUrl/groupssearch';
  static const String leavegroups = '$baseUrl/leavegroups';
  static const String getMyGroups = '$baseUrl/getMyGroups';

  static const String storeProperty = '$baseUrl/property/add';
  static const String getProperty = '$baseUrl/propertieslist';
  static const String deleteProperty = '$baseUrl/property/delete';
  static const String propertyDetails = '$baseUrl/properties';
  static const String updateProperty = '$baseUrl/properties/update';
  static const String addPropertyImage = '$baseUrl/properties/add-images';
  static const String removePropertyImage = '$baseUrl/properties/remove-image';

  // Kept for compatibility with legacy callers that are not part of the current backend.
  static const String profile = '$baseUrl/profile';
  static const String grouplist = '$baseUrl/chat-groups';
  static const String propertyList = '$baseUrl/property/list';
  static const String addProperty = '$baseUrl/property/add';
  static const String invoiceList = '$baseUrl/invoices';
  static const String invoiceDetails = '$baseUrl/invoices/details';
  static const String createInvoice = '$baseUrl/invoices/create';
  static const String users = '$baseUrl/users';
  static const String userDetails = '$baseUrl/users/details';
  static const String updateUser = '$baseUrl/users/update';
}
