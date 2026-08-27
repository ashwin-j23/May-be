# Assets Optimization Guide

## Image Optimization

- All network images should use `OptimizedNetworkImage` which wraps `CachedNetworkImage`
- Use `width` and `height` constraints for all images
- Prefer `BoxFit.cover` over other fit modes
- Provide meaningful `placeholder` and `errorWidget` for all images
- Target WebP format for new assets; PNG/JPG accepted for compatibility
- Maximum asset size: 200KB per image
- Compress with `flutter_image_compress` before bundling

## Skeleton Screens

- Use `ShimmerSkeleton` for loading placeholders
- Match skeleton dimensions to actual content
- Animate with 1.5s ease-in-out loop

## Transitions

- All page transitions use `SlideTransition` with 300ms duration
- Player screen uses `FadeTransition` for subtlety
- Tab switches use `FadeTransition` at 150ms
