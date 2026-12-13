import 'dart:ui_web' as ui_web;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:like/src/services/app_cache_manager.dart';
import 'package:web/web.dart' as web;

/// # LikeCacheImage
///
/// Web/WASM implementation of [LikeCacheImage] using Flutter's `Image.network`,
/// `ResizeImage` DPR-aware downsampling, `borderRadius` clipping, and
/// [preload] / [evict] helpers without `dart:io` dependencies.
class LikeCacheImage extends StatelessWidget {
  final String imageUrl;
  final String? cacheKey;
  final Object? cacheManager;
  final BoxFit? fit;
  final Alignment alignment;
  final ImageRepeat repeat;
  final bool matchTextDirection;
  final double? width;
  final double? height;
  final double scale;
  final Map<String, String>? httpHeaders;
  final Widget Function(BuildContext, String)? placeholder;
  final Widget Function(BuildContext, String, dynamic)?
  progressIndicatorBuilder;
  final Widget Function(BuildContext, String, dynamic)? errorWidget;
  final ValueChanged<Object>? errorListener;
  final Widget Function(BuildContext, ImageProvider)? imageBuilder;
  final int? memCacheWidth;
  final int? memCacheHeight;
  final int? maxWidthDiskCache;
  final int? maxHeightDiskCache;
  final Duration? placeholderFadeInDuration;
  final Duration fadeInDuration;
  final Curve fadeInCurve;
  final Duration? fadeOutDuration;
  final Curve fadeOutCurve;
  final bool normalizeUrl;
  final bool ignoreQueryParams;
  final Color? color;
  final BlendMode? colorBlendMode;
  final FilterQuality filterQuality;
  final BorderRadiusGeometry? borderRadius;
  final String? semanticLabel;
  final bool useOldImageOnUrlChange;

  @visibleForTesting
  static bool? debugIsWebOverride;

  static final Set<String> _registeredViewTypes = <String>{};

  static String _toCssObjectFit(BoxFit? fit) => switch (fit) {
        BoxFit.cover => 'cover',
        BoxFit.contain => 'contain',
        BoxFit.fill => 'fill',
        BoxFit.fitWidth => 'scale-down',
        BoxFit.fitHeight => 'scale-down',
        BoxFit.none => 'none',
        BoxFit.scaleDown => 'scale-down',
        null => 'contain',
      };

  const LikeCacheImage({
    super.key,
    required this.imageUrl,
    this.cacheKey,
    this.cacheManager,
    this.httpHeaders,
    this.imageBuilder,
    this.placeholder,
    this.progressIndicatorBuilder,
    this.errorWidget,
    this.errorListener,
    this.placeholderFadeInDuration,
    this.fadeOutDuration = const Duration(milliseconds: 1000),
    this.fadeOutCurve = Curves.easeOut,
    this.fadeInDuration = const Duration(milliseconds: 500),
    this.fadeInCurve = Curves.easeIn,
    this.width,
    this.height,
    this.fit = BoxFit.cover,
    this.alignment = Alignment.center,
    this.repeat = ImageRepeat.noRepeat,
    this.matchTextDirection = false,
    this.useOldImageOnUrlChange = false,
    this.color,
    this.filterQuality = FilterQuality.medium,
    this.colorBlendMode,
    this.memCacheWidth,
    this.memCacheHeight,
    this.maxWidthDiskCache,
    this.maxHeightDiskCache,
    this.scale = 1.0,
    this.normalizeUrl = true,
    this.ignoreQueryParams = false,
    this.borderRadius,
    this.semanticLabel,
  }) : assert(
         placeholder == null || progressIndicatorBuilder == null,
         'Cannot provide both placeholder and progressIndicatorBuilder.',
       );

  /// Pre-warms Flutter's in-memory [ImageCache] for [imageUrl].
  static Future<void> preload(
    BuildContext context,
    String imageUrl, {
    double? width,
    double? height,
    int? memCacheWidth,
    int? memCacheHeight,
    Map<String, String>? httpHeaders,
    String? cacheKey,
    Object? cacheManager,
    bool normalizeUrl = true,
    bool ignoreQueryParams = false,
    double scale = 1.0,
  }) async {
    if (imageUrl.trim().isEmpty) return;
    final dpr = MediaQuery.maybeDevicePixelRatioOf(context) ?? 1.0;
    final (cacheW, cacheH) = _resolveMemCacheBounds(
      dpr: dpr,
      width: width,
      height: height,
      memCacheWidth: memCacheWidth,
      memCacheHeight: memCacheHeight,
    );
    final baseProvider = NetworkImage(
      imageUrl,
      headers: httpHeaders,
      scale: scale,
    );
    final provider = ResizeImage.resizeIfNeeded(cacheW, cacheH, baseProvider);
    await precacheImage(provider, context);
  }

  /// Evicts [imageUrl] from Flutter's in-memory [ImageCache].
  static Future<void> evict(
    String imageUrl, {
    Map<String, String>? httpHeaders,
    String? cacheKey,
    Object? cacheManager,
    bool normalizeUrl = true,
    bool ignoreQueryParams = false,
    double scale = 1.0,
  }) async {
    if (imageUrl.trim().isEmpty) return;
    await NetworkImage(imageUrl, headers: httpHeaders, scale: scale).evict();
  }

  static (int?, int?) _resolveMemCacheBounds({
    required double dpr,
    required double? width,
    required double? height,
    required int? memCacheWidth,
    required int? memCacheHeight,
  }) {
    final resolvedW =
        memCacheWidth ??
        (width != null && width.isFinite ? (width * dpr).round() : null);
    final resolvedH =
        memCacheHeight ??
        (height != null && height.isFinite ? (height * dpr).round() : null);
    return (
      resolvedW != null && resolvedW > 0 ? resolvedW : null,
      resolvedH != null && resolvedH > 0 ? resolvedH : null,
    );
  }

  Widget _applyBorderRadius(Widget child) {
    if (borderRadius == null) return child;
    return ClipRRect(borderRadius: borderRadius!, child: child);
  }

  Widget _buildFallbackError(BuildContext context, dynamic error) {
    final content =
        errorWidget?.call(context, imageUrl, error) ??
        const Center(child: Icon(Icons.error_outline));
    return _applyBorderRadius(
      SizedBox(width: width, height: height, child: content),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (imageUrl.trim().isEmpty) {
      errorListener?.call('Empty URL');
      return _buildFallbackError(context, 'Empty URL');
    }

    // Preserve URL normalization helper usage parity.
    if (cacheKey == null && normalizeUrl) {
      AppCacheUtils.normalizeUrl(
        imageUrl,
        ignoreQueryParams: ignoreQueryParams,
      );
    }

    final dpr = MediaQuery.maybeDevicePixelRatioOf(context) ?? 1.0;
    final (validCacheWidth, validCacheHeight) = _resolveMemCacheBounds(
      dpr: dpr,
      width: width,
      height: height,
      memCacheWidth: memCacheWidth,
      memCacheHeight: memCacheHeight,
    );

    if (imageBuilder == null && httpHeaders == null) {
      final fitName = fit?.name ?? 'contain';
      final altText = semanticLabel ?? 'Image';
      final viewType =
          'like-html-img-${Object.hash(imageUrl, fitName, altText)}';
      if (_registeredViewTypes.add(viewType)) {
        ui_web.platformViewRegistry.registerViewFactory(viewType, (int _) {
          final img = web.HTMLImageElement()
            ..src = imageUrl
            ..alt = altText
            ..loading = 'lazy'
            ..decoding = 'async'
            ..style.width = '100%'
            ..style.height = '100%'
            ..style.objectFit = _toCssObjectFit(fit)
            ..style.display = 'block';
          if (kIsWasm) {
            img.crossOrigin = 'anonymous';
          }
          return img;
        });
      }
      return _applyBorderRadius(
        SizedBox(
          width: width,
          height: height,
          child: HtmlElementView(viewType: viewType),
        ),
      );
    }

    if (imageBuilder != null) {
      final provider = ResizeImage.resizeIfNeeded(
        validCacheWidth,
        validCacheHeight,
        NetworkImage(imageUrl, headers: httpHeaders, scale: scale),
      );
      return _applyBorderRadius(
        Image(
          image: provider,
          fit: fit,
          alignment: alignment,
          repeat: repeat,
          matchTextDirection: matchTextDirection,
          width: width,
          height: height,
          color: color,
          colorBlendMode: colorBlendMode,
          filterQuality: filterQuality,
          semanticLabel: semanticLabel,
          gaplessPlayback: useOldImageOnUrlChange,
          frameBuilder: (context, child, frame, wasSynchronouslyLoaded) {
            if (frame == null && !wasSynchronouslyLoaded) {
              return placeholder?.call(context, imageUrl) ??
                  const SizedBox.shrink();
            }
            return imageBuilder!(context, provider);
          },
          errorBuilder: errorWidget != null || errorListener != null
              ? (context, error, stackTrace) {
                  errorListener?.call(error);
                  return errorWidget?.call(context, imageUrl, error) ??
                      const SizedBox.shrink();
                }
              : null,
        ),
      );
    }

    return _applyBorderRadius(
      Image.network(
        imageUrl,
        headers: httpHeaders,
        scale: scale,
        fit: fit,
        alignment: alignment,
        repeat: repeat,
        matchTextDirection: matchTextDirection,
        width: width,
        height: height,
        cacheWidth: validCacheWidth,
        cacheHeight: validCacheHeight,
        color: color,
        colorBlendMode: colorBlendMode,
        filterQuality: filterQuality,
        semanticLabel: semanticLabel,
        gaplessPlayback: useOldImageOnUrlChange,
        errorBuilder: errorWidget != null || errorListener != null
            ? (context, error, stackTrace) {
                errorListener?.call(error);
                return errorWidget?.call(context, imageUrl, error) ??
                    const SizedBox.shrink();
              }
            : null,
        loadingBuilder: placeholder != null
            ? (context, child, loadingProgress) {
                if (loadingProgress == null) return child;
                return placeholder!(context, imageUrl);
              }
            : null,
      ),
    );
  }
}
