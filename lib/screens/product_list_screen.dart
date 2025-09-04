import 'dart:async';
import 'dart:math';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import '../models/product.dart';
import '../services/api_service.dart';

class ProductListScreen extends StatefulWidget {
  const ProductListScreen({super.key});

  @override
  State<ProductListScreen> createState() => _ProductListScreenState();
}

class _ProductListScreenState extends State<ProductListScreen> {
  //instantiate the api service
  final ApiService _apiService = ApiService();
  //this handles the initial loading of categories and products
  late Future<void> _dataLoadingFuture;
  List<Product> _productsWithUpdates = [];
  StreamController<List<Product>>? _priceUpdateStreamController;
  Timer? _priceFluctuationTimer;
  final Random _random = Random();
  DateTime? _lastRefreshTime;
  bool _isGridView = true;

  List<String> _categories = ["All"];
  String _selectedCategory = "All";
  bool _categoriesLoaded = false;

  //Switch between grid and list view
  final GlobalKey _gridViewKey = GlobalKey();
  final GlobalKey _listViewKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    _priceUpdateStreamController = StreamController<List<Product>>.broadcast();
    _dataLoadingFuture = _fetchCategoriesAndInitialProducts();
  }

  Future<void> _fetchCategoriesAndInitialProducts() async {
    try {
      if (!mounted) return;
      // Reseting selected category to "All" for a full refresh experience.
      if (_categoriesLoaded && _selectedCategory != "All") {
        setState(() {
          _selectedCategory = "All";
        });
      } else if (!_categoriesLoaded) {
         // Ensuring "All" is selected if categories haven't been loaded yet or are being reloaded.
        setState(() {
          if (!_categoriesLoaded) { 
             _categories = ["All"];
          }
          _selectedCategory = "All"; 
        });
      }
      final fetchedCategories = await _apiService.fetchCategories();
      if (mounted) {
        _categories = ["All", ...fetchedCategories];
        _categoriesLoaded = true;
      }
    } catch (error) {
      if (mounted) {
        print("Error fetching categories: $error");
        _categories = ["All"]; 
        _categoriesLoaded = true; 
      }
    }
    await _fetchAndInitializeProducts(isFullRefresh: true);
  }

  Future<void> _fetchAndInitializeProducts({bool isFullRefresh = false}) async {
    try {
      if (mounted && !isFullRefresh) {
        // Clearing existing products and stop timer if it's a category change, not a full refresh
        setState(() {
          _productsWithUpdates = []; 
          _lastRefreshTime = null;
        });
        _priceUpdateStreamController?.add([]);
        _priceFluctuationTimer?.cancel();
      }

      final List<Product> products;
      if (_selectedCategory == "All") {
        products = await _apiService.fetchProducts();
      } else { //if a category is selected
        products = await _apiService.fetchProductsByCategory(_selectedCategory);
      }

      if (mounted) {
        _priceFluctuationTimer?.cancel(); // Cancel any existing timer
        _productsWithUpdates = List.from(products); //update product list with new prices
        _lastRefreshTime = DateTime.now(); //get a timestamp of the refresh
        
        // Ensuring stream controller is initialized if it's null (e.g. after an error or restart)
        _priceUpdateStreamController ??= StreamController<List<Product>>.broadcast();
        _priceUpdateStreamController?.add(List.from(_productsWithUpdates)); // Adding new list to stream
        if (_productsWithUpdates.isNotEmpty) {
          _startPriceFluctuations();
        }
        setState(() {}); // Updating UI for timestamp and potentially other elements
      }
    } catch (error) {
        print("Error fetching products for category '$_selectedCategory': $error");
    }
  }

  Future<void> _onRefresh() async {
    await _fetchCategoriesAndInitialProducts();
  }

  void _onCategorySelected(String category) async {
    if (_selectedCategory == category && _productsWithUpdates.isNotEmpty && _lastRefreshTime != null) return;

    setState(() {
      _selectedCategory = category;
    });
    await _fetchAndInitializeProducts(); // Letting it handle clearing products and timer
  }

  void _startPriceFluctuations() {
    _priceFluctuationTimer?.cancel(); // Cancel any existing timer
    _priceFluctuationTimer = Timer.periodic(const Duration(seconds: 5), (_) {
      _updatePrices();
    });
  }

  void _updatePrices() {
    if (_productsWithUpdates.isEmpty || !mounted) return;

    final updatedList = _productsWithUpdates.map((product) {
      final double changePercent = (_random.nextDouble() * 0.2) - 0.1; // -10% to +10%
      final double newPrice = product.originalPrice * (1 + changePercent);
      
      PriceChange status;
      // Using a small epsilon for float comparison
      if ((newPrice - product.currentPrice).abs() < 0.01) {
        status = PriceChange.none;
      } else if (newPrice > product.currentPrice) {
        status = PriceChange.up;
      } else {
        status = PriceChange.down;
      }
      
      product.currentPrice = newPrice;
      product.priceChangeStatus = status;
      return product;
    }).toList();

    _productsWithUpdates = List.from(updatedList); // Updating the main list
    _priceUpdateStreamController?.add(List.from(_productsWithUpdates)); // Add a new list to the stream
  }

  Widget _buildPriceIndicator(Product product) {
    switch (product.priceChangeStatus) {
      case PriceChange.up:
        return const Icon(Icons.arrow_upward, color: Colors.green, size: 16);
      case PriceChange.down:
        return const Icon(Icons.arrow_downward, color: Colors.red, size: 16);
      case PriceChange.none:
      default:
        return const SizedBox(width: 16, height: 16); // Adding a placeholder to maintain alignment
    }
  }

  Widget _buildProductItem(Product product, BuildContext context) {
    String imageUrl = product.image;

    // API Bug fix: Conditionally replace .jpg with t.png if a specific category is selected and URL ends with .jpg
    if (_selectedCategory != "All" && imageUrl.toLowerCase().endsWith(".jpg")) {
      imageUrl = "${imageUrl.substring(0, imageUrl.length - 4)}t.png";
    }

    final formattedPrice = '\$${product.currentPrice.toStringAsFixed(2)}';

    return Card(
      margin: const EdgeInsets.all(8.0),
      child: Padding(
        padding: const EdgeInsets.all(8.0),
        child: !_isGridView 
            ? // List View Row Layout
            Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 100, // Fixed width for image in list view
                    height: 100, // Fixed height for image in list view
                    child: Center(
                      child: (imageUrl.isNotEmpty)
                          ? CachedNetworkImage(
                              imageUrl: imageUrl,
                              fit: BoxFit.contain,
                              placeholder: (context, url) => const Center(child: CircularProgressIndicator()),
                              errorWidget: (context, url, error) {
                                print("ERROR: CachedNetworkImage failed for ${product.title}: $error, URL: $url");
                                return const Icon(Icons.error, size: 50);
                              },
                            )
                          : const SizedBox(
                              child: Center(child: Icon(Icons.image_not_supported, size: 50, color: Colors.grey)),
                            ),
                    ),
                  ),
                  const SizedBox(width: 12.0),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.start,
                      children: [
                        Text(
                          product.title,
                          style: Theme.of(context).textTheme.titleSmall,
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 8.0),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              formattedPrice,
                              style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
                            ),
                            const SizedBox(width: 4.0),
                            _buildPriceIndicator(product),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              )
            : // Grid View Layout
            Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: (imageUrl.isNotEmpty)
                        ? CachedNetworkImage(
                            imageUrl: imageUrl,
                            placeholder: (context, url) => const Center(child: CircularProgressIndicator()),
                          )
                        : const SizedBox(
                            height: 120,
                            width: double.infinity,
                            child: Center(child: Icon(Icons.image_not_supported, size: 50, color: Colors.grey)),
                          ),
                  ),
                  const SizedBox(height: 8.0),
                  Text(
                    product.title,
                    style: Theme.of(context).textTheme.titleSmall,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 4.0),
                  Row(
                    children: [
                      Text(
                        formattedPrice,
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(width: 4.0),
                      _buildPriceIndicator(product),
                    ],
                  ),
                ],
              ),
      ),
    );
  }

  Widget _buildCategoryChips() {
    if (_categories.isEmpty) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8.0),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: _categories.map((category) {
            return Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4.0),
              child: ChoiceChip(
                label: Text(category),
                selected: _selectedCategory == category,
                onSelected: (selected) {
                  if (selected) {
                    _onCategorySelected(category);
                  }
                },
                selectedColor: Theme.of(context).chipTheme.selectedColor ?? Theme.of(context).colorScheme.primary,
                labelStyle: TextStyle(
                  color: _selectedCategory == category ? 
                         (Theme.of(context).chipTheme.secondaryLabelStyle?.color ?? Theme.of(context).colorScheme.onPrimary) : 
                         (Theme.of(context).chipTheme.labelStyle?.color) // Use default chip label style color
                ),
              ),
            );
          }).toList(),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Panda Deals Catalog'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _onRefresh,
            tooltip: 'Refresh',
          ),
          IconButton(
            icon: Icon(_isGridView ? Icons.view_list : Icons.grid_view),
            onPressed: () {
              if (mounted) {
                setState(() {
                  _isGridView = !_isGridView;
                });
              }
            },
            tooltip: _isGridView ? 'List view' : 'Grid view',
          ),
        ],
      ),
      body: FutureBuilder<void>(
        future: _dataLoadingFuture,
        builder: (context, initialSnapshot) {
          // Initial loading state for categories
          if (initialSnapshot.connectionState == ConnectionState.waiting && !_categoriesLoaded) {
             return const Center(child: CircularProgressIndicator());
          }
          // Error state for initial category load
          if (initialSnapshot.hasError && !_categoriesLoaded) { 
            return Center(child: Text('Error loading initial data: ${initialSnapshot.error}\nPull to refresh.'));
          }

          return Column(
            children: [
              _buildCategoryChips(),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 4.0),
                child: Text(
                  _lastRefreshTime == null && _selectedCategory == "All" && initialSnapshot.connectionState != ConnectionState.waiting
                      ? 'Pull to refresh or select a category.'
                      : _lastRefreshTime == null && _productsWithUpdates.isEmpty
                          ? 'Loading products for $_selectedCategory...'
                          : 'Last updated: ${_lastRefreshTime!.toLocal().hour}:${_lastRefreshTime!.toLocal().minute.toString().padLeft(2, '0')}:${_lastRefreshTime!.toLocal().second.toString().padLeft(2, '0')}',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
              Expanded(
                child: RefreshIndicator(
                  onRefresh: _onRefresh,
                  child: StreamBuilder<List<Product>>(
                    stream: _priceUpdateStreamController!.stream,
                    initialData: _productsWithUpdates.isNotEmpty ? _productsWithUpdates : null, // Provide initial data if available
                    builder: (context, streamSnapshot) {

                      if (initialSnapshot.connectionState == ConnectionState.waiting && 
                          !streamSnapshot.hasData && 
                          _productsWithUpdates.isEmpty) {
                        return const Center(child: CircularProgressIndicator());
                      }
                      
                      final productsToDisplay = streamSnapshot.data ?? _productsWithUpdates;

                      if (productsToDisplay.isEmpty) {
                        if ((initialSnapshot.connectionState != ConnectionState.waiting || _categoriesLoaded) && _lastRefreshTime != null) {
                           return Center(child: Text('No products found for $_selectedCategory.\nTry "All" or pull to refresh.')); // Not const
                        } else if (initialSnapshot.connectionState == ConnectionState.waiting || _priceUpdateStreamController?.hasListener == false ){
                          // This case might be hit if future is still waiting AND stream isn't actively listened to or ready.
                          return const Center(child: CircularProgressIndicator());
                        } else {
                           // Fallback for loading products for a newly selected category before _lastRefreshTime is updated for it
                           return Center(child: Text('Loading products for $_selectedCategory...'));
                        }
                      }

                      if (_isGridView) {
                        return GridView.builder(
                          key: _gridViewKey, // Use the GlobalKey
                          itemCount: productsToDisplay.length,
                          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 2,
                            childAspectRatio: 1, // make grid cells have the same width and height
                            mainAxisSpacing: 4.0,
                            crossAxisSpacing: 4.0,
                          ),
                          padding: const EdgeInsets.all(4.0),
                          itemBuilder: (context, index) {
                            final product = productsToDisplay[index];
                            return _buildProductItem(product, context);
                          },
                        );
                      } else {
                        return ListView.builder(
                          key: _listViewKey, // Use the GlobalKey
                          itemCount: productsToDisplay.length,
                          itemBuilder: (context, index) {
                            final product = productsToDisplay[index];
                            return _buildProductItem(product, context);
                          },
                        );
                      }
                    },
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  @override
  void dispose() {
    _priceFluctuationTimer?.cancel();
    _priceUpdateStreamController?.close();
    super.dispose();
  }
}
