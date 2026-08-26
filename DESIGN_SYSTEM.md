# May~be — Adaptive Theming Design System

## 1. Design Philosophy

May~be's UI is a **living interface** that breathes with the music. The design system is built on three pillars:

1. **Reactivity** — Colors, motion, and depth respond instantly to audio features and album art
2. **Sophistication** — High-end typography, calibrated spacing, and material depth create a premium feel
3. **Consistency** — A strict token system ensures every screen, component, and state feels unified

The interface should feel like a gallery: minimal chrome, maximum content, with the album art as the source of truth for the visual experience.

---

## 2. Color Architecture

### 2.1 Source: Album Art Extraction Pipeline

```
Album Art URL
     │
     ▼
HTTP Fetch (max 200KB, cache 24h)
     │
     ▼
Decode to RGBA Bitmap (max 512×512)
     │
     ▼
16-Level Quantization (per channel)
     │
     ▼
Frequency Map → Top 5 Dominant Colors
     │
     ▼
HCL Refinement → Perceptual Uniformity
     │
     ▼
Palette Generation
```

### 2.2 16-Level Quantization

Each RGB channel is quantized to 16 levels (4-bit per channel):

```dart
final quantizedR = (r / 16).floor() * 16;
final quantizedG = (g / 16).floor() * 16;
final quantizedB = (b / 16).floor() * 16;
```

This reduces color noise and groups similar hues, producing cleaner dominant colors.

### 2.3 HCL Color Space Refinement

After extracting dominant RGB colors, convert to HCL (Hue-Chroma-Lightness) for perceptual uniformity:

- **Hue**: Preserved for identity
- **Chroma**: Clamped to 0.0–0.35 for UI safety (prevents neon oversaturation)
- **Lightness**: Clamped based on role (background: 0.90–0.98, surface: 0.85–0.95, primary: 0.20–0.55)

### 2.4 Dynamic Palette Roles

| Role | Source | Lightness Range | Usage |
|------|--------|-----------------|-------|
| **Primary** | Most dominant color | 0.20–0.55 | App bars, FABs, active states, brand elements |
| **Secondary** | 2nd dominant color | 0.30–0.60 | Secondary buttons, chips, badges |
| **Accent** | 3rd dominant color | 0.40–0.70 | Highlights, links, progress indicators |
| **Background** | Derived from Primary | 0.92–0.98 | Scaffold, page backgrounds |
| **Surface** | Derived from Primary | 0.85–0.95 | Cards, sheets, dialogs, bottom nav |

### 2.5 Semantic Colors (Derived)

All semantic colors are derived from the palette, not hardcoded:

| Semantic | Derivation | Usage |
|----------|------------|-------|
| `onPrimary` | Contrast check vs Primary | Text/icons on Primary |
| `onSecondary` | Contrast check vs Secondary | Text/icons on Secondary |
| `onBackground` | Luminance check vs Background | Primary text |
| `onSurface` | Luminance check vs Surface | Secondary text |
| `error` | Fixed red-600 | Error states |
| `success` | Derived from Primary (green-shift) | Success indicators |

---

## 3. Mood-Based Adaptation

### 3.1 Audio Feature → Mood Mapping

| Feature | Range | Mood Influence |
|---------|-------|----------------|
| **Energy** | 0.0–1.0 | Controls saturation intensity and animation speed |
| **Valence** | 0.0–1.0 | Controls warmth/coolness bias |
| **Tempo** | 60–180 BPM | Controls animation duration and transition speed |
| **Acousticness** | 0.0–1.0 | Controls blur softness and corner rounding |

### 3.2 Mood Presets

| Mood | Energy | Valence | Tempo | Acousticness | Animation Speed | Blur | Radius |
|------|--------|---------|-------|--------------|-----------------|------|--------|
| **Energetic** | >0.8 | >0.6 | >120 | <0.4 | 1.4× | 0px | 16dp |
| **Happy** | >0.6 | >0.7 | >110 | <0.5 | 1.2× | 0px | 12dp |
| **Calm** | <0.3 | <0.4 | <90 | >0.7 | 0.7× | 8px | 24dp |
| **Sad** | <0.3 | <0.3 | <90 | >0.5 | 0.8× | 4px | 20dp |
| **Dark** | >0.7 | <0.4 | >100 | <0.3 | 0.9× | 12px | 8dp |
| **Romantic** | <0.5 | >0.6 | <100 | >0.5 | 0.9× | 6px | 28dp |
| **Chill** | 0.3–0.6 | 0.4–0.6 | 80–120 | 0.3–0.7 | 1.0× | 4px | 16dp |

### 3.3 Blending Algorithm

The final palette is a weighted blend between the extracted palette and the mood preset:

```dart
Color blend(Color extracted, Color moodPreset, double weight) {
  return Color.lerp(extracted, moodPreset, weight)!;
}
```

**Blend weights:**
- Primary: 70% extracted + 30% mood
- Secondary: 60% extracted + 40% mood
- Accent: 50% extracted + 50% mood
- Background: 80% extracted + 20% mood
- Surface: 75% extracted + 25% mood

The mood weight is dynamically adjusted by `energy`:
- High energy → closer to mood preset (more dramatic)
- Low energy → closer to extracted colors (more subtle)

---

## 4. Typography Scale

### 4.1 Typeface

- **Primary**: `Inter` (weights: 400, 500, 600, 700)
- **Display**: `Instrument Serif` (weights: 400, 700) — for hero text and large titles
- **Monospace**: `JetBrains Mono` (weight: 400) — for metadata, timestamps, technical info

### 4.2 Type Scale (Modular: 1.25)

| Token | Size | Weight | Line Height | Usage |
|-------|------|--------|-------------|-------|
| `displayLarge` | 57sp | 700 | 64sp | Album title, hero |
| `displayMedium` | 45sp | 700 | 52sp | Section headers |
| `displaySmall` | 36sp | 700 | 44sp | Player track title |
| `headlineLarge` | 32sp | 600 | 40sp | Screen titles |
| `headlineMedium` | 28sp | 600 | 36sp | Card titles |
| `headlineSmall` | 24sp | 600 | 32sp | List item titles |
| `titleLarge` | 22sp | 600 | 28sp | Tab labels, nav items |
| `titleMedium` | 18sp | 500 | 24sp | Subheadings |
| `titleSmall` | 16sp | 500 | 22sp | Button text, chips |
| `bodyLarge` | 16sp | 400 | 24sp | Body text, lyrics |
| `bodyMedium` | 14sp | 400 | 20sp | Secondary text |
| `bodySmall` | 12sp | 400 | 16sp | Captions, metadata |
| `labelLarge` | 14sp | 500 | 20sp | Button labels |
| `labelMedium` | 12sp | 500 | 16sp | Small buttons |
| `labelSmall` | 10sp | 500 | 14sp | Badges, tags |

---

## 5. Spacing System

### 5.1 Base Unit: 4dp

All spacing is derived from a 4dp base grid:

| Token | Value | Usage |
|-------|-------|-------|
| `space.1` | 4dp | Tight gaps, icon padding |
| `space.2` | 8dp | Compact spacing |
| `space.3` | 12dp | Default padding, list spacing |
| `space.4` | 16dp | Standard padding, card padding |
| `space.5` | 20dp | Medium spacing |
| `space.6` | 24dp | Section padding |
| `space.7` | 28dp | Large spacing |
| `space.8` | 32dp | Screen padding, card margins |
| `space.9` | 36dp | Extra large spacing |
| `space.10` | 40dp | Hero sections |
| `space.12` | 48dp | Large sections |
| `space.16` | 64dp | Full-width sections |

### 5.2 Component Spacing

| Component | Padding | Margin |
|-----------|---------|--------|
| List Tile | 16dp horizontal, 12dp vertical | 0 |
| Card | 16dp | 12dp |
| Button (Large) | 16dp horizontal, 20dp vertical | 12dp |
| Button (Medium) | 12dp horizontal, 16dp vertical | 8dp |
| FAB | 16dp | 16dp |
| Bottom Nav | 8dp top/bottom | 0 |
| Dialog | 24dp | 24dp |
| Sheet | 24dp top/bottom | 0 |

---

## 6. Component Specifications

### 6.1 Cards

- **Elevation**: Dynamic based on surface lightness
  - Light surface: elevation 2
  - Dark surface: elevation 4
- **Border Radius**: 16dp standard, 24dp for featured cards
- **Border**: 1dp solid with 10% opacity of `onSurface`
- **Padding**: 16dp
- **Margin**: 12dp
- **States**: Hover/elevation +2, Focus/outline ring 2dp

### 6.2 Buttons

#### Primary Button
- **Height**: 48dp
- **Padding**: 16dp horizontal
- **Border Radius**: 24dp (full pill)
- **Font**: `labelLarge`, 500 weight
- **Background**: Primary color
- **Text**: `onPrimary`
- **States**: Hover +8% lightness, Pressed -8% lightness, Disabled 38% opacity

#### Secondary Button
- **Height**: 48dp
- **Padding**: 16dp horizontal
- **Border Radius**: 24dp
- **Font**: `labelLarge`, 500 weight
- **Background**: Transparent
- **Border**: 1dp solid primary
- **Text**: Primary color
- **States**: Hover 12% primary opacity fill, Pressed 20% fill

### 6.3 Navigation

#### Bottom Navigation Bar
- **Height**: 80dp
- **Background**: Surface color
- **Elevation**: 8dp
- **Item Width**: 80dp
- **Icon Size**: 24dp
- **Label**: `labelSmall`, below icon
- **Active**: Primary color icon + label
- **Inactive**: 60% opacity of `onSurface`
- **Indicator**: 4dp height primary pill behind active item

#### Top App Bar
- **Height**: 64dp
- **Background**: Surface color with 80% opacity
- **Elevation**: 0dp (flat), scrolls to 4dp
- **Title**: `titleLarge`, 600 weight
- **Actions**: 24dp icons, 16dp spacing

### 6.4 Inputs

- **Height**: 56dp
- **Border Radius**: 12dp
- **Border**: 1dp solid outline
- **Focus Border**: 2dp primary
- **Padding**: 16dp horizontal
- **Font**: `bodyMedium`
- **Hint**: 60% opacity of `onSurface`
- **Error**: Error color + error text below

### 6.5 Sliders

- **Track Height**: 4dp
- **Track Color**: 30% opacity of primary
- **Active Track**: Primary color
- **Thumb Size**: 20dp
- **Thumb Color**: Primary
- **Thumb Elevation**: 4dp

---

## 7. Motion & Animation

### 7.1 Timing Functions

| Curve | Usage |
|-------|-------|
| `emphasized` | Page transitions, major state changes |
| `emphasizedDecelerate` | Elements entering screen |
| `emphasizedAccelerate` | Elements exiting screen |
| `standard` | Most interactive states |
| `standardEase` | Expansion, fade in/out |
| `decelerate` | Overscroll, bounce effects |
| `accelerate` | Dismissal, removal |

### 7.2 Duration Scale

| Duration | Value | Usage |
|----------|-------|-------|
| `duration.instant` | 50ms | Micro-interactions |
| `duration.short` | 150ms | Button press, toggle |
| `duration.medium` | 300ms | Page transitions, expansion |
| `duration.long` | 500ms | Hero animations, theme transitions |
| `duration.extraLong` | 700ms | Full-screen transitions |

### 7.3 Theme Transition

When the palette changes between tracks:

```dart
// Animate all color properties
AnimatedTheme(
  data: newTheme,
  duration: const Duration(milliseconds: 800),
  curve: Curves.easeInOutCubic,
  child: ...
);

// Staggered reveal for cards
StaggeredAnimation(
  intervalStart: 0.0,
  intervalEnd: 0.6,
  child: card,
);
```

### 7.4 Audio-Reactive Motion

- **Play/Pause**: Icon morphs with `AnimatedSize` + `TweenRotation`
- **Progress Bar**: Smooth seek with `AnimationController` driven by position stream
- **Visualizer**: Bars animate at `animationSpeed` from mood config
- **Album Art**: Slow zoom (1.0 → 1.05) over 10s, looped
- **Background**: Gradient shifts position based on `energy` (0–50px offset)

---

## 8. Responsive Breakpoints

### 8.1 Mobile (Default)
- Width: < 600dp
- Layout: Single column, bottom nav, FAB
- Card Grid: 1 column
- Player: Full-screen overlay from bottom

### 8.2 Tablet
- Width: 600–840dp
- Layout: Two-column (nav rail + content)
- Card Grid: 2 columns
- Player: Side panel on large screens

### 8.3 Desktop
- Width: > 840dp
- Layout: Three-column (sidebar + content + now playing)
- Card Grid: 3–4 columns
- Player: Persistent side panel

### 8.4 Adaptive Rules

```dart
LayoutBuilder(builder: (context, constraints) {
  final isMobile = constraints.maxWidth < 600;
  final isTablet = constraints.maxWidth >= 600 && constraints.maxWidth < 840;
  final isDesktop = constraints.maxWidth >= 840;
  
  // Adjust layouts accordingly
});
```

---

## 9. State Specifications

### 9.1 Interactive States

| State | Elevation | Opacity | Scale | Shadow |
|-------|-----------|---------|-------|--------|
| Rest | 0dp / 1dp | 100% | 1.0 | None |
| Hover | +2dp | 100% | 1.02 | Soft |
| Focus | +1dp | 100% | 1.0 | Ring |
| Pressed | +1dp | 80% | 0.98 | None |
| Disabled | 0dp | 38% | 1.0 | None |
| Dragging | +4dp | 100% | 1.05 | Prominent |

### 9.2 Theming States

| State | Description |
|-------|-------------|
| `default` | System default, no track playing |
| `loading` | Fetching album art / extracting colors |
| `active` | Theme applied, animating smoothly |
| `transitioning` | Interpolating between two palettes |
| `fallback` | Error state, using safe default palette |

---

## 10. Accessibility

### 10.1 Contrast Ratios

- **Normal text**: Minimum 4.5:1 (WCAG AA)
- **Large text**: Minimum 3:1 (WCAG AA)
- **Interactive elements**: Minimum 3:1

All color combinations are validated at runtime:

```dart
double contrastRatio(Color a, Color b) {
  final lumA = a.computeLuminance();
  final lumB = b.computeLuminance();
  final brightest = max(lumA, lumB);
  final darkest = min(lumA, lumB);
  return (brightest + 0.05) / (darkest + 0.05);
}
```

### 10.2 Dynamic Type

All text scales with system font size:

```dart
MediaQuery.textScalerOf(context).scale(16);
```

Minimum supported scale: 0.85×, Maximum: 1.3×

---

## 11. Dark Mode

Dark mode is **not** a separate theme — it is derived from the adaptive palette:

```dart
Brightness brightness = palette.background.computeLuminance() > 0.5
    ? Brightness.light
    : Brightness.dark;
```

- **Light mode**: Background lightness 0.92–0.98
- **Dark mode**: Background lightness 0.05–0.15

The system automatically switches when the extracted background crosses the 0.5 luminance threshold.

---

## 12. Token Architecture

```
Design Tokens
├── Color Tokens
│   ├── Primitive (raw HCL values)
│   ├── Semantic (primary, secondary, etc.)
│   └── Component (button-primary, card-surface, etc.)
├── Typography Tokens
│   ├── Font Family
│   ├── Font Size
│   ├── Font Weight
│   ├── Line Height
│   └── Letter Spacing
├── Spacing Tokens
│   ├── Base Unit (4dp)
│   ├── Component Spacing
│   └── Layout Spacing
├── Motion Tokens
│   ├── Duration
│   ├── Curve
│   └── Easing
├── Shape Tokens
│   ├── Border Radius
│   ├── Border Width
│   └── Shadow Elevation
└── State Tokens
    ├── Opacity
    ├── Scale
    └── Elevation
```

---

## 13. Implementation Priority

| Priority | Component | Status |
|----------|-----------|--------|
| P0 | Album Art → Bitmap → 16-Level Quantization | ✅ Existing |
| P0 | Dominant Color Extraction | ✅ Existing |
| P0 | HCL Refinement & Clamping | 🔄 Enhancement needed |
| P0 | Mood Detection from Audio Features | ✅ Existing |
| P0 | Mood Preset Definitions | ✅ Existing |
| P1 | Palette Blending Algorithm | 🔄 To implement |
| P1 | Animated Theme Transitions | 🔄 To implement |
| P1 | Typography Scale | 🔄 To implement |
| P1 | Spacing System | 🔄 To implement |
| P2 | Component Specifications | 🔄 To implement |
| P2 | Motion Guidelines | 🔄 To implement |
| P2 | Accessibility Validation | 🔄 To implement |
| P2 | Responsive Breakpoints | 🔄 To implement |

---

## 14. File Structure

```
lib/
├── core/
│   └── theme/
│       ├── album_color_extractor.dart      # P0 — Color extraction
│       ├── mood_detector.dart              # P0 — Mood detection
│       ├── mood_palette_blender.dart       # P1 — Palette blending
│       ├── adaptive_theme_provider.dart    # P1 — Theme provider
│       ├── app_typography.dart             # P1 — Typography scale
│       ├── app_spacing.dart                # P1 — Spacing system
│       ├── app_colors.dart                 # P0 — Color tokens
│       ├── app_motion.dart                 # P2 — Motion tokens
│       ├── app_shapes.dart                 # P2 — Shape tokens
│       └── visualizer_effect.dart          # Visualizer
├── shared/
│   └── models/
│       ├── color_palette.dart              # Palette model
│       ├── mood.dart                       # Mood enum & configs
│       └── audio_features.dart             # Audio features model
└── main.dart                               # Theme integration
```
