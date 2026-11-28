import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../models/product_model.dart';
import '../utils/constants.dart';

class ProductImage extends StatelessWidget {
  const ProductImage({
    super.key,
    required this.product,
    this.fit = BoxFit.cover,
    this.width,
    this.height,
  });

  final ProductModel product;
  final BoxFit fit;
  final double? width;
  final double? height;

  static String? _defaultImageFor(ProductModel product) {
    final String listing = '${product.name} ${product.category}'.toLowerCase();
    if (RegExp(r'\b(groundnuts?|gnuts?|peanuts?)\b').hasMatch(listing)) {
      return 'assets/product_defaults/groundnuts.png';
    }
    if (RegExp(r'\b(beans?|bean)\b').hasMatch(listing)) {
      return 'assets/product_defaults/beans.png';
    }
    if (RegExp(r'\b(maize|corn)\b').hasMatch(listing)) {
      return 'assets/product_defaults/maize.png';
    }
    if (RegExp(r'\bcassava\b').hasMatch(listing)) {
      return 'assets/product_defaults/cassava.png';
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final String? imageUrl = product.imageUrl?.trim();
    if (imageUrl != null && imageUrl.isNotEmpty) {
      return LayoutBuilder(
        builder: (BuildContext context, BoxConstraints constraints) {
          final double pixelRatio = MediaQuery.devicePixelRatioOf(context);
          final double? targetWidth = width != null && width!.isFinite
              ? width
              : constraints.hasBoundedWidth
              ? constraints.maxWidth
              : null;
          final double? targetHeight = height != null && height!.isFinite
              ? height
              : constraints.hasBoundedHeight
              ? constraints.maxHeight
              : null;
          final int? cacheWidth = _cacheDimension(targetWidth, pixelRatio);
          final int? cacheHeight = _cacheDimension(targetHeight, pixelRatio);
          return CachedNetworkImage(
            imageUrl: imageUrl,
            width: width,
            height: height,
            fit: fit,
            memCacheWidth: cacheWidth,
            memCacheHeight: cacheHeight,
            maxWidthDiskCache: cacheWidth,
            maxHeightDiskCache: cacheHeight,
            placeholder: (_, __) => _buildFallback(),
            errorWidget: (_, __, ___) => _buildFallback(),
          );
        },
      );
    }
    return _buildFallback();
  }

  int? _cacheDimension(double? logicalSize, double pixelRatio) {
    if (logicalSize == null || !logicalSize.isFinite || logicalSize <= 0) {
      return null;
    }
    return (logicalSize * pixelRatio).ceil().clamp(1, 2048).toInt();
  }

  Widget _buildFallback() {
    final String? assetPath = _defaultImageFor(product);
    if (assetPath != null) {
      return Image.asset(
        assetPath,
        width: width,
        height: height,
        fit: fit,
        errorBuilder: (_, __, ___) => _buildGenericFallback(),
      );
    }
    return _buildGenericFallback();
  }

  Widget _buildGenericFallback() {
    final String category = product.category.trim().toLowerCase();
    final IconData icon;
    final Color color;
    switch (category) {
      case 'livestock':
        icon = Icons.pets;
        color = AppColors.goldenYellow;
        break;
      case 'supplies':
        icon = Icons.medication_outlined;
        color = AppColors.primaryGreen;
        break;
      case 'services':
        icon = Icons.handyman;
        color = AppColors.darkGreen;
        break;
      case 'tools':
        icon = Icons.build;
        color = AppColors.primaryGreen;
        break;
      case 'jobs':
        icon = Icons.work;
        color = AppColors.deepForestGreen;
        break;
      default:
        icon = Icons.grass;
        color = AppColors.brightHarvestGreen;
    }

    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: <Color>[color.withValues(alpha: 0.25), AppColors.lightGreen],
        ),
      ),
      alignment: Alignment.center,
      child: Icon(icon, size: 50, color: color),
    );
  }
}
