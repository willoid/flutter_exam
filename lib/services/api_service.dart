import 'dart:convert';
import 'package:http/http.dart' as http;
import '../models/product.dart';

class ApiService {
  final String baseUrl = 'https://fakestoreapi.com';

  //Get All the Data
  Future<List<Product>> fetchProducts() async {
    try {
      final response = await http.get(Uri.parse('$baseUrl/products'));

      if (response.statusCode == 200) {
        List<dynamic> body = jsonDecode(response.body);
        List<Product> products = body.map((dynamic item) => Product.fromJson(item)).toList();
        return products;
      } else {
        throw Exception('Failed to load products (status code: ${response.statusCode})');
      }
    } catch (e) {
      throw Exception('Failed to execute fetchProducts: $e');
    }
  }

  //Get the data only from a specific category
  Future<List<Product>> fetchProductsByCategory(String categoryName) async {
    try {
      final response = await http.get(Uri.parse('$baseUrl/products/category/$categoryName'));

      if (response.statusCode == 200) {
        List<dynamic> body = jsonDecode(response.body);
        List<Product> products = body.map((dynamic item) => Product.fromJson(item)).toList();
        return products;
      } else {
        throw Exception('Failed to load products for category $categoryName (status code: ${response.statusCode})');
      }
    } catch (e) {
      throw Exception('Failed to execute fetchProductsByCategory for $categoryName: $e');
    }
  }

  //Get the categories list
  Future<List<String>> fetchCategories() async {
    try {
      final response = await http.get(Uri.parse('$baseUrl/products/categories'));

      if (response.statusCode == 200) {
        List<dynamic> body = jsonDecode(response.body);
        List<String> categories = body.map((dynamic item) => item.toString()).toList();
        return categories;
      } else {
        throw Exception('Failed to load categories (status code: ${response.statusCode})');
      }
    } catch (e) {
      throw Exception('Failed to execute fetchCategories: $e');
    }
  }
}
