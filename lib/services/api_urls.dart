class ApiUrls {
  // Override at build/run time with:
  // --dart-define=API_BASE_URL=https://api.example.com/api
  // --dart-define=APP_BASE_URL=https://api.example.com
  static const String baseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'https://api.example.invalid/api',
  );

  static const String domainbaseUrl = String.fromEnvironment(
    'APP_BASE_URL',
    defaultValue: 'https://api.example.invalid',
  );
  static void validateReleaseConfiguration() { const release = bool.fromEnvironment('dart.vm.product'); if (release && (!baseUrl.startsWith('https://') || baseUrl.contains('example.invalid'))) { throw StateError('A production HTTPS API_BASE_URL is required for release builds.'); } }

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
