import 'dart:convert';

import 'package:ridebookingapp/core/constants/api_constants.dart';
import 'package:ridebookingapp/core/network/api_client.dart';

class RideSession {
  RideSession._();

  static final RideSession instance = RideSession._();

  final ApiClient api = ApiClient(ApiConstants.gatewayBaseUrl);
  int? userId;
  String? name;
  String? email;
  String? role;

  bool get isAuthenticated => api.accessToken != null && userId != null;

  void signIn(Map<String, dynamic> response) {
    final user = response['user'] as Map<String, dynamic>;
    api.accessToken = response['access_token'] as String;
    userId = user['id'] as int;
    name = user['name'] as String;
    email = user['email'] as String;
    role = user['role'] as String;
  }

  Future<void> signOut() async {
    api.accessToken = null;
    userId = null;
    name = null;
    email = null;
    role = null;
  }

  static Map<String, dynamic> decodeObject(String body) =>
      jsonDecode(body) as Map<String, dynamic>;

  static List<dynamic> decodeList(String body) => jsonDecode(body) as List<dynamic>;
}
