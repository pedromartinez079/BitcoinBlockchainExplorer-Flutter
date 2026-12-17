import 'dart:convert';

import 'package:http/http.dart' as http;

final baseURL = 'https://blockchain.info/';

Future<Map<String, dynamic>> fetchFromBlockchainInfo(String url) async {
  final headers = {'Content-Type': 'application/json'};
  final response = await http.get(
    Uri.parse('$baseURL$url'),
    headers: headers,
  );
  if (response.statusCode == 200) {
    return {'data' : response.body} as Map<String, dynamic>;
  } else {
    Map<String, dynamic> errorResponse = {
      'code': response.statusCode,
      'phrase': response.reasonPhrase,
      'body': jsonDecode(response.body),
    };
    return {'error' : errorResponse} as Map<String, dynamic>;        
  }
}

Future<Map<String, dynamic>> fetchFromURL(String url) async {
  final headers = {'Content-Type': 'application/json'};
  final response = await http.get(
    Uri.parse(url),
    headers: headers,
  );
  if (response.statusCode == 200) {
    return {'data' : response.body} as Map<String, dynamic>;
  } else {
    throw Exception({
      "source": "URL", 
      "code": response.statusCode, 
      "reason": response.reasonPhrase,
      "request": response.request,
    });    
  }
}