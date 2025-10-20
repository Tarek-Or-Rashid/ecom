import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:ovoride/api/api_response.dart';
import 'package:ovoride/api/api_urls.dart';
import '../models/product.dart';

String _extractErrorMessage(Map<String, dynamic> jsonResponse) {
  if (jsonResponse['errors'] is Map) {
    final errorsMap = jsonResponse['errors'] as Map;
    if (errorsMap.containsKey('name') &&
        errorsMap['name'] is List &&
        errorsMap['name'].isNotEmpty) {
      return errorsMap['name'].first.toString();
    }
    if (errorsMap.containsKey('price') &&
        errorsMap['price'] is List &&
        errorsMap['price'].isNotEmpty) {
      return errorsMap['price'].first.toString();
    }
    if (errorsMap.isNotEmpty) {
      return errorsMap.values
          .map(
            (e) =>
                e is List && e.isNotEmpty ? e.first.toString() : e.toString(),
          )
          .join(', ');
    }
  }

  if (jsonResponse['message'] is String) {
    return jsonResponse['message'];
  } else if (jsonResponse['message'] is List &&
      jsonResponse['message'].isNotEmpty) {
    return (jsonResponse['message'] as List).first.toString();
  }

  return 'An unknown error occurred.';
}

class ProductService {
  Future<Map<String, String>> _headers(String token) async {
    return {
      'Content-Type': 'application/json',
      'Accept': 'application/json',
      'Authorization': 'Bearer $token',
    };
  }

  Future<ApiResponse<List<Product>>> getProducts(String token) async {
    if (token.isEmpty) {
      return ApiResponse(error: 'No token provided for getProducts');
    }
    try {
      final response = await http.get(
        Uri.parse(APIUrls.product),
        headers: await _headers(token),
      );
      
      print('Response Status: ${response.statusCode}');
      print('Response Body: ${response.body}');
      
      final jsonResponse = _safeDecode(response.body);

      if (response.statusCode == 200) {
        // Try multiple parsing strategies to handle different API response formats
        List<dynamic> list = [];
        
        // Strategy 1: Check if response has 'data' key with nested 'data'
        if (jsonResponse['data'] is Map && jsonResponse['data']['data'] is List) {
          list = jsonResponse['data']['data'] as List<dynamic>;
          print('Strategy 1: Found nested data.data array with ${list.length} items');
        }
        // Strategy 2: Check if 'data' is directly a list
        else if (jsonResponse['data'] is List) {
          list = jsonResponse['data'] as List<dynamic>;
          print('Strategy 2: Found data array with ${list.length} items');
        }
        // Strategy 3: Check if root is a list
        else if (jsonResponse is List) {
          list = jsonResponse as List<dynamic>;
          print('Strategy 3: Found root array with ${list.length} items');
        }
        // Strategy 4: Check for 'products' key
        else if (jsonResponse['products'] is List) {
          list = jsonResponse['products'] as List<dynamic>;
          print('Strategy 4: Found products array with ${list.length} items');
        }
        else {
          print('No valid list found in response. Response keys: ${jsonResponse.keys}');
        }
        
        final products = list
            .map((e) {
              try {
                return Product.fromJson(Map<String, dynamic>.from(e));
              } catch (parseError) {
                print('Error parsing product: $parseError');
                print('Product data: $e');
                return null;
              }
            })
            .whereType<Product>() // Remove nulls
            .toList();
            
        print('Successfully parsed ${products.length} products');
        return ApiResponse(data: products);
      } else {
        final errorMsg = jsonResponse['message'] ?? 'Failed to load products';
        print('Error response: $errorMsg');
        return ApiResponse(error: errorMsg);
      }
    } catch (e, stackTrace) {
      print('Exception in getProducts: $e');
      print('Stack trace: $stackTrace');
      return ApiResponse(error: 'Error fetching products: $e');
    }
  }

  Future<ApiResponse<Product>> createProduct(
    String token,
    String name,
    String price,
    int categoryId,
  ) async {
    if (token.isEmpty) {
      return ApiResponse(error: 'No token provided for createProduct');
    }
    try {
      print('Creating product: name=$name, price=$price, category_id=$categoryId');
      
      final response = await http.post(
        Uri.parse(APIUrls.productCreate),
        headers: await _headers(token),
        body: jsonEncode({
          'name': name,
          'price': price,
          'category_id': categoryId,
        }),
      );
      
      print('Create Response Status: ${response.statusCode}');
      print('Create Response Body: ${response.body}');
      
      final jsonResponse = _safeDecode(response.body);

      // CRITICAL: Check for error status FIRST before checking success
      if (jsonResponse['status'] == 'error' || 
          jsonResponse['remark'] == 'exception') {
        final error = _extractErrorMessage(jsonResponse);
        print('Create product error: $error');
        return ApiResponse(error: error);
      }

      if (response.statusCode == 200 || response.statusCode == 201) {
        // Handle different response formats
        dynamic productData;
        
        if (jsonResponse['data'] is Map) {
          productData = jsonResponse['data'];
        } else if (jsonResponse['product'] is Map) {
          productData = jsonResponse['product'];
        } else {
          productData = jsonResponse;
        }
        
        print('Product created successfully');
        return ApiResponse(
          data: Product.fromJson(Map<String, dynamic>.from(productData)),
        );
      } else {
        final error = _extractErrorMessage(jsonResponse);
        print('Create product error: $error');
        return ApiResponse(error: error);
      }
    } catch (e, stackTrace) {
      print('Exception in createProduct: $e');
      print('Stack trace: $stackTrace');
      return ApiResponse(error: 'Error creating product: $e');
    }
  }

  Future<ApiResponse<Product>> updateProduct(
    String token,
    int id,
    String name,
    String price,
    int categoryId,
  ) async {
    if (token.isEmpty) {
      return ApiResponse(error: 'No token provided for updateProduct');
    }
    try {
      print('Updating product $id: name=$name, price=$price, category_id=$categoryId');
      
      final url = APIUrls.productUpdateOrDelete.replaceAll('{id}', '$id');
      final response = await http.put(
        Uri.parse(url),
        headers: await _headers(token),
        body: jsonEncode({
          'name': name,
          'price': price,
          'category_id': categoryId,
        }),
      );
      
      print('Update Response Status: ${response.statusCode}');
      print('Update Response Body: ${response.body}');
      
      final jsonResponse = _safeDecode(response.body);

      // CRITICAL: Check for error status FIRST before checking success
      if (jsonResponse['status'] == 'error' || 
          jsonResponse['remark'] == 'exception') {
        final error = _extractErrorMessage(jsonResponse);
        print('Update product error: $error');
        return ApiResponse(error: error);
      }

      if (response.statusCode == 200) {
        // Handle different response formats
        dynamic productData;
        
        if (jsonResponse['data'] is Map) {
          productData = jsonResponse['data'];
        } else if (jsonResponse['product'] is Map) {
          productData = jsonResponse['product'];
        } else {
          productData = jsonResponse;
        }
        
        print('Product updated successfully');
        return ApiResponse(
          data: Product.fromJson(Map<String, dynamic>.from(productData)),
        );
      } else {
        final error = _extractErrorMessage(jsonResponse);
        print('Update product error: $error');
        return ApiResponse(error: error);
      }
    } catch (e, stackTrace) {
      print('Exception in updateProduct: $e');
      print('Stack trace: $stackTrace');
      return ApiResponse(error: 'Error updating product: $e');
    }
  }

  Future<ApiResponse<void>> deleteProduct(String token, int id) async {
    if (token.isEmpty) {
      return ApiResponse(error: 'No token provided for deleteProduct');
    }
    try {
      print('Deleting product $id');
      
      final url = APIUrls.productUpdateOrDelete.replaceAll('{id}', '$id');
      final response = await http.delete(
        Uri.parse(url),
        headers: await _headers(token),
      );
      
      print('Delete Response Status: ${response.statusCode}');
      print('Delete Response Body: ${response.body}');
      
      final jsonResponse = _safeDecode(response.body);

      if (response.statusCode == 200 || response.statusCode == 204) {
        print('Product deleted successfully');
        return ApiResponse(data: null);
      } else {
        final error = _extractErrorMessage(jsonResponse);
        print('Delete product error: $error');
        return ApiResponse(error: error);
      }
    } catch (e, stackTrace) {
      print('Exception in deleteProduct: $e');
      print('Stack trace: $stackTrace');
      return ApiResponse(error: 'Error deleting product: $e');
    }
  }

  Map<String, dynamic> _safeDecode(String body) {
    try {
      if (body.trim().isEmpty) return {};
      final decoded = jsonDecode(body);
      if (decoded is Map<String, dynamic>) {
        return decoded;
      }
      // If it's a list at root level, wrap it
      if (decoded is List) {
        return {'data': decoded};
      }
      return {};
    } catch (e) {
      print('JSON decode error: $e');
      print('Body was: $body');
      return {'message': 'Invalid JSON response from server'};
    }
  }
}