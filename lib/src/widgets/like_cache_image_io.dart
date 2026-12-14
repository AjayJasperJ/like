import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:like/src/core/like_constants.dart';
import 'package:like/src/services/app_cache_manager_io.dart';
import 'package:like/src/services/app_cache_utils.dart';

/// Minimal progress snapshot for [LikeCacheImage.progressIndicatorBuilder].
class DownloadProgress {
  final String originalUrl;
  final int? totalSize;
  final int downloaded;
  const DownloadProgress(this.originalUrl, this.totalSize, this.downloaded);
}

/// # LikeCacheImage
///
/// A universal, performance-tuned network image widget designed to load,
/// downsample, render, and persistently cache images across Native and Web.
///
/// Supports the full [CachedNetworkImage] constructor surface plus automatic
/// DPR-aware RAM downsampling on both Native and Web, URL normalization
/// ([normalizeUrl]), [borderRadius] clipping, and [preload] / [evict] helpers.
class LikeCacheImage extends StatelessWidget {
  /// The absolute network HTTP/HTTPS URL of the image to display.
  final String imageUrl;

  /// Optional custom cache key override. When omitted and [normalizeUrl] is
  /// `true`, defaults to `AppCacheUtils.normalizeUrl(imageUrl)`.
  final String? cacheKey;

  /// Optional custom cache manager override. Defaults to [AppCacheManager()].
  final AppCacheManager? cacheManager;

  /// How the image should scale to fit its visual bounds.
  final BoxFit? fit;

  /// How to align the image within its bounds.
  final Alignment alignment;

  /// How to paint any portions of the layout bounds not covered by the image.
  final ImageRepeat repeat;

  /// Whether to paint the image in the direction of the [TextDirection].
  final bool matchTextDirection;

  /// The strict layout width constraint of the image widget.
  final double? width;

  /// The strict layout height constraint of the image widget.
  final double? height;

  /// Scale factor passed to the underlying image provider.
  final double scale;

  /// Optional HTTP headers (e.g. `Authorization`) sent with the image request.
  final Map<String, String>? httpHeaders;

  /// Optional builder that renders a temporary widget while downloading.
  final Widget Function(BuildContext, String)? placeholder;

  /// Optional builder that renders download progress on Native platforms.
  /// Cannot be combined with [placeholder].
  final Widget Function(BuildContext, String, DownloadProgress)?
  progressIndicatorBuilder;

  /// Optional builder that renders a custom error UI if loading fails.
  final Widget Function(BuildContext, String, dynamic)? errorWidget;

  /// Listener called when an image fails to load.
  final ValueChanged<Object>? errorListener;

  /// Optional builder that wraps the resolved [ImageProvider].
  final Widget Function(BuildContext, ImageProvider)? imageBuilder;

  /// Limits the horizontal resolution decoded in memory.
  /// Defaults to `(width * devicePixelRatio).round()` when [width] is finite.
  final int? memCacheWidth;

  /// Limits the vertical resolution decoded in memory.
  /// Defaults to `(height * devicePixelRatio).round()` when [height] is finite.
  final int? memCacheHeight;

  /// Optional maximum width stored in the Native disk cache.
  final int? maxWidthDiskCache;

  /// Optional maximum height stored in the Native disk cache.
  final int? maxHeightDiskCache;

  /// The duration of the fade-in animation for [placeholder].
  final Duration? placeholderFadeInDuration;

  /// The duration of the smooth fade-in animation when the image resolves.
  final Duration fadeInDuration;

  /// The curve of the fade-in animation for the image.
  final Curve fadeInCurve;

  /// The duration of the smooth fade-out animation for the placeholder.
  final Duration? fadeOutDuration;

  /// The curve of the fade-out animation for the placeholder.
  final Curve fadeOutCurve;

  /// If true, normalizes query string parameters/paths via
  /// [AppCacheUtils.normalizeUrl] to avoid duplicate disk cache entries.
  final bool normalizeUrl;

  /// If true, strips all query parameters (including signed `token`/`sig`
  /// parameters) when computing the cache key so rotated pre-signed URLs for
  /// the same image share one disk cache entry and ETag.
  final bool ignoreQueryParams;

  /// An optional tint color applied to the image pixels.
  final Color? color;

  /// Optional blend mode used with [color].
  final BlendMode? colorBlendMode;

  /// Rendering quality when scaling the image.
  final FilterQuality filterQuality;

  /// Optional border radius to clip the rendered image on both Web and Native.
  final BorderRadiusGeometry? borderRadius;

  /// Optional semantic description for accessibility screen readers.
  final String? semanticLabel;

  /// Keeps displaying the previous image while a new [imageUrl] loads.
  final bool useOldImageOnUrlChange;

  /// Optional test seam to exercise the Web fallback branch on VM tests.
  @visibleForTesting
  static bool? debugIsWebOverride;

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

  /// Pre-warms Flutter's in-memory [ImageCache] (and Native disk cache) for
  /// [imageUrl] using the same normalization and downsampling key.
  static Future<void> preload(
    BuildContext context,
    String imageUrl, {
    double? width,
    double? height,
    int? memCacheWidth,
    int? memCacheHeight,
    Map<String, String>? httpHeaders,
    String? cacheKey,
    AppCacheManager? cacheManager,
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
    final effectiveKey =
        cacheKey ??
        (normalizeUrl
            ? AppCacheUtils.normalizeUrl(
                imageUrl,
                ignoreQueryParams: ignoreQueryParams,
              )
            : null);
    if ((debugIsWebOverride ?? kIsWeb) && LikeConstants.supportWeb) {
      final provider = ResizeImage.resizeIfNeeded(
        cacheW,
        cacheH,
        NetworkImage(imageUrl, headers: httpHeaders, scale: scale),
      );
      await precacheImage(provider, context);
      return;
    }
    final file = await (cacheManager ?? AppCacheManager()).getSingleFile(
      imageUrl,
      key: effectiveKey,
      headers: httpHeaders,
    );
    if (!context.mounted) return;
    final provider = ResizeImage.resizeIfNeeded(
      cacheW,
      cacheH,
      FileImage(file, scale: scale),
    );
    await precacheImage(provider, context);
  }

  /// Evicts [imageUrl] from both Flutter's in-memory [ImageCache] and the
  /// Native disk cache ([AppCacheManager] or [cacheManager]).
  static Future<void> evict(
    String imageUrl, {
    Map<String, String>? httpHeaders,
    String? cacheKey,
    AppCacheManager? cacheManager,
    bool normalizeUrl = true,
    bool ignoreQueryParams = false,
    double scale = 1.0,
  }) async {
    if (imageUrl.trim().isEmpty) return;
    final effectiveKey =
        cacheKey ??
        (normalizeUrl
            ? AppCacheUtils.normalizeUrl(
                imageUrl,
                ignoreQueryParams: ignoreQueryParams,
              )
            : null);
    if ((debugIsWebOverride ?? kIsWeb) && LikeConstants.supportWeb) {
      await NetworkImage(imageUrl, headers: httpHeaders, scale: scale).evict();
      return;
    }
    final manager = cacheManager ?? AppCacheManager();
    await manager.removeFile(effectiveKey ?? imageUrl);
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
    // 1. Guard against empty URLs while preserving layout bounds & clipping
    if (imageUrl.trim().isEmpty) {
      errorListener?.call('Empty URL');
      return _buildFallbackError(context, 'Empty URL');
    }

    final dpr = MediaQuery.maybeDevicePixelRatioOf(context) ?? 1.0;
    final (validCacheWidth, validCacheHeight) = _resolveMemCacheBounds(
      dpr: dpr,
      width: width,
      height: height,
      memCacheWidth: memCacheWidth,
      memCacheHeight: memCacheHeight,
    );

    // 2. Handle Web Platform Safety (Dual-runtime fallback)
    if ((debugIsWebOverride ?? kIsWeb) && LikeConstants.supportWeb) {
      return _buildWebImage(
        context,
        validCacheWidth: validCacheWidth,
        validCacheHeight: validCacheHeight,
      );
    }

    // 3. Native Platform persistent cache with key normalization & RAM bounds
    final effectiveKey =
        cacheKey ??
        (normalizeUrl
            ? AppCacheUtils.normalizeUrl(
                imageUrl,
                ignoreQueryParams: ignoreQueryParams,
              )
            : null);

    final manager = cacheManager ?? AppCacheManager();
    final syncFile = manager.getFileFromMemorySync(imageUrl, key: effectiveKey);

    Widget buildFileImage(File file) {
      final provider = ResizeImage.resizeIfNeeded(
        validCacheWidth,
        validCacheHeight,
        FileImage(file, scale: scale),
      );
      if (imageBuilder != null) {
        return imageBuilder!(context, provider);
      }
      return Image(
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
      );
    }

    if (syncFile != null) {
      return _applyBorderRadius(buildFileImage(syncFile));
    }

    return _applyBorderRadius(
      FutureBuilder<File>(
        future: manager.getSingleFile(
          imageUrl,
          key: effectiveKey,
          headers: httpHeaders,
        ),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            errorListener?.call(snapshot.error!);
            if (errorWidget != null) {
              return errorWidget!(context, imageUrl, snapshot.error!);
            }
            return SizedBox(
              width: width,
              height: height,
              child: const Center(
                child: Icon(Icons.error_outline, color: Colors.grey),
              ),
            );
          }
          if (!snapshot.hasData) {
            if (placeholder != null) {
              return placeholder!(context, imageUrl);
            }
            return SizedBox(
              width: width,
              height: height,
              child: const Center(
                child: CircularProgressIndicator.adaptive(strokeWidth: 2),
              ),
            );
          }
          return buildFileImage(snapshot.data!);
        },
      ),
    );
  }

  Widget _buildWebImage(
    BuildContext context, {
    required int? validCacheWidth,
    required int? validCacheHeight,
  }) {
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
