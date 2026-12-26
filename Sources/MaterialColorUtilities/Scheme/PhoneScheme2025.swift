// Copyright 2025 Google LLC
//
// Licensed under the Apache License, Version 2.0 (the "License");
// you may not use this file except in compliance with the License.
// You may obtain a copy of the License at
//
//      http://www.apache.org/licenses/LICENSE-2.0
//
// Unless required by applicable law or agreed to in writing, software
// distributed under the License is distributed on an "AS IS" BASIS,
// WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
// See the License for the specific language governing permissions and
// limitations under the License.

// ADDED FOR MATERIALGLASS. Not part of Google's Swift library, which only has
// the 2021 color spec. A port of ColorSpec2025.kt, cut down to the phone
// platform at standard contrast, for the four variants that spec redefines.

import Foundation

/// The 2025 color spec's roles for one source color. `nil` from the
/// initializer means the spec doesn't cover the variant (use the 2021 one).
public struct PhoneScheme2025 {
  public let primary, onPrimary, primaryContainer, onPrimaryContainer, inversePrimary: Int
  public let secondary, onSecondary, secondaryContainer, onSecondaryContainer: Int
  public let tertiary, onTertiary, tertiaryContainer, onTertiaryContainer: Int
  public let error, onError, errorContainer, onErrorContainer: Int
  public let surface, surfaceDim, surfaceBright: Int
  public let surfaceContainerLowest, surfaceContainerLow, surfaceContainer: Int
  public let surfaceContainerHigh, surfaceContainerHighest: Int
  public let onSurface, onSurfaceVariant, outline, outlineVariant: Int
  public let inverseSurface, inverseOnSurface: Int

  public init?(sourceColorHct source: Hct, variant: Variant, isDark: Bool) {
    guard let p = Palettes2025(source: source, variant: variant, isDark: isDark) else { return nil }
    let neutral = p.neutral
    let yellow = isYellow(neutral.keyColor.hue)
    let vibrant = variant == .vibrant

    // Neutral roles raise the palette's chroma by a different factor each.
    func neutralColor(_ tone: Double, _ multiplier: Double) -> Int {
      if multiplier == 1 { return neutral.tone(tone) }
      let chroma = neutral.chroma * multiplier
      if tone == 99, isYellow(neutral.hue) {
        return TonalPalette.of(neutral.hue, chroma).tone(tone)
      }
      return Hct.from(neutral.hue, chroma, tone).toInt()
    }
    func pick(_ n: Double, _ spot: Double, _ yellowExpressive: Double, _ expressive: Double, _ v: Double) -> Double {
      switch variant {
      case .neutral: return n
      case .tonalSpot: return spot
      case .expressive: return yellow ? yellowExpressive : expressive
      default: return v
      }
    }
    func lightTone(_ y: Double, _ v: Double, _ other: Double) -> Double { yellow ? y : vibrant ? v : other }

    let surfaceTone = isDark ? 4 : lightTone(99, 97, 98)
    let dimTone = isDark ? 4 : lightTone(90, 85, 87)
    let brightTone = isDark ? 18 : lightTone(99, 97, 98)
    let extreme = pick(2.5, 1.7, 2.7, 1.75, 1.36)
    surface = neutralColor(surfaceTone, 1)
    surfaceDim = neutralColor(dimTone, isDark ? 1 : extreme)
    surfaceBright = neutralColor(brightTone, isDark ? extreme : 1)
    surfaceContainerLowest = neutralColor(isDark ? 0 : 100, 1)
    surfaceContainerLow = neutralColor(isDark ? 6 : lightTone(98, 95, 96), pick(1.3, 1.25, 1.3, 1.15, 1.08))
    surfaceContainer = neutralColor(isDark ? 9 : lightTone(96, 92, 94), pick(1.6, 1.4, 1.6, 1.3, 1.15))
    surfaceContainerHigh = neutralColor(isDark ? 12 : lightTone(94, 90, 92), pick(1.9, 1.5, 1.95, 1.45, 1.22))
    surfaceContainerHighest = neutralColor(isDark ? 15 : lightTone(92, 88, 90), pick(2.2, 1.7, 2.3, 1.6, 1.29))

    // What accents and text are checked for contrast against.
    let backdrop = isDark ? brightTone : dimTone
    let content = pick(2.2, 1.7, isDark ? 3 : 2.3, 1.6, 1)
    func onBackdrop(_ initial: Double, _ ratio: Double) -> Double { contrasting(initial, on: backdrop, ratio) }
    onSurface = neutralColor(
      onBackdrop(vibrant ? maxChromaTone(neutral, 0, 100, 1.1) : backdrop, isDark ? 11 : 9), content)
    onSurfaceVariant = neutralColor(onBackdrop(backdrop, isDark ? 6 : 4.5), content)
    outline = neutralColor(onBackdrop(backdrop, 3), content)
    outlineVariant = neutralColor(onBackdrop(backdrop, 1.5), vibrant ? 1.29 : content)
    let inverseTone: Double = isDark ? 98 : 4
    inverseSurface = neutralColor(inverseTone, 1)
    inverseOnSurface = neutralColor(contrasting(inverseTone, on: inverseTone, 7), 1)

    // An accent stays at least 5 tones from its container, readable on the
    // backdrop, and out of the murky 50s.
    func accent(_ initial: Double, container: Double) -> Double {
      var tone = isDark
        ? max(min(initial, 100), container + 5)
        : min(max(initial, 0), container - 5)
      tone = onBackdrop(tone, 4.5)
      return tone >= 57 ? min(max(tone, 65), 100) : min(max(tone, 0), 49)
    }
    func roles(
      _ palette: TonalPalette, _ initial: Double, _ containerTone: Double, onContainer ratio: Double = 6
    ) -> (Int, Int, Int, Int) {
      let tone = accent(initial, container: containerTone)
      return (
        palette.tone(tone), palette.tone(contrasting(tone, on: tone, 6)),
        palette.tone(containerTone), palette.tone(contrasting(containerTone, on: containerTone, ratio))
      )
    }

    let primaryCyan = isCyan(p.primary.keyColor.hue)
    let primaryTone: Double
    let primaryContainerTone: Double
    switch variant {
    case .neutral:
      primaryTone = isDark ? 80 : 40
      primaryContainerTone = isDark ? 30 : 90
    case .tonalSpot:
      primaryTone = isDark ? 80 : maxChromaTone(p.primary)
      primaryContainerTone = isDark ? minChromaTone(p.primary, 35, 93) : maxChromaTone(p.primary, 0, 90)
    case .expressive:
      let limit: Double = isYellow(p.primary.keyColor.hue) ? 25 : primaryCyan ? 88 : 98
      primaryTone = maxChromaTone(p.primary, 0, limit)
      primaryContainerTone =
        isDark ? maxChromaTone(p.primary, 30, 93) : maxChromaTone(p.primary, 78, primaryCyan ? 88 : 90)
    default:
      primaryTone = maxChromaTone(p.primary, 0, primaryCyan ? 88 : 98)
      primaryContainerTone =
        isDark ? minChromaTone(p.primary, 66, 93) : maxChromaTone(p.primary, 66, primaryCyan ? 88 : 93)
    }
    (primary, onPrimary, primaryContainer, onPrimaryContainer) = roles(p.primary, primaryTone, primaryContainerTone)
    inversePrimary = p.primary.tone(contrasting(maxChromaTone(p.primary), on: inverseTone, 6))

    let secondaryTone: Double
    let secondaryContainerTone: Double
    switch variant {
    case .neutral:
      secondaryTone = isDark ? minChromaTone(p.secondary, 0, 98) : maxChromaTone(p.secondary)
      secondaryContainerTone = isDark ? 25 : 90
    case .vibrant:
      secondaryTone = maxChromaTone(p.secondary, 0, isDark ? 90 : 98)
      secondaryContainerTone = isDark ? minChromaTone(p.secondary, 30, 40) : maxChromaTone(p.secondary, 84, 90)
    case .expressive:
      secondaryTone = isDark ? 80 : maxChromaTone(p.secondary)
      secondaryContainerTone = isDark ? 15 : maxChromaTone(p.secondary, 90, 95)
    default:
      secondaryTone = isDark ? 80 : maxChromaTone(p.secondary)
      secondaryContainerTone = isDark ? 25 : 90
    }
    (secondary, onSecondary, secondaryContainer, onSecondaryContainer) =
      roles(p.secondary, secondaryTone, secondaryContainerTone)

    let tertiaryCyan = isCyan(p.tertiary.keyColor.hue)
    let tertiaryTone: Double
    let tertiaryContainerTone: Double
    switch variant {
    case .neutral:
      tertiaryTone = maxChromaTone(p.tertiary, 0, isDark ? 98 : 100)
      tertiaryContainerTone = maxChromaTone(p.tertiary, 0, isDark ? 93 : 96)
    case .tonalSpot:
      tertiaryTone = maxChromaTone(p.tertiary, 0, isDark ? 98 : 100)
      tertiaryContainerTone = maxChromaTone(p.tertiary, 0, isDark ? 93 : 100)
    case .expressive:
      tertiaryTone = maxChromaTone(p.tertiary, 0, tertiaryCyan ? 88 : isDark ? 98 : 100)
      tertiaryContainerTone = maxChromaTone(p.tertiary, 75, tertiaryCyan ? 88 : isDark ? 93 : 100)
    default:
      tertiaryTone = maxChromaTone(p.tertiary, 0, tertiaryCyan ? 88 : isDark ? 98 : 100)
      tertiaryContainerTone = isDark ? maxChromaTone(p.tertiary, 0, 93) : maxChromaTone(p.tertiary, 72, 100)
    }
    (tertiary, onTertiary, tertiaryContainer, onTertiaryContainer) =
      roles(p.tertiary, tertiaryTone, tertiaryContainerTone)

    (error, onError, errorContainer, onErrorContainer) = roles(
      p.error,
      isDark ? minChromaTone(p.error, 0, 98) : maxChromaTone(p.error),
      isDark ? minChromaTone(p.error, 30, 93) : maxChromaTone(p.error, 0, 90),
      onContainer: 4.5)
  }
}

private struct Palettes2025 {
  let primary, secondary, tertiary, neutral, error: TonalPalette

  init?(source: Hct, variant: Variant, isDark: Bool) {
    let hue = source.hue
    let blue = hue >= 250 && hue < 270
    func rotated(_ breakpoints: [Double], _ rotations: [Double]) -> Double {
      MathUtils.sanitizeDegreesDouble(hue + (piecewise(hue, breakpoints, rotations) ?? 0))
    }
    let errorHue = piecewise(hue, [0, 3, 13, 23, 33, 43, 153, 273, 360], [12, 22, 32, 12, 22, 32, 22, 12]) ?? hue

    switch variant {
    case .neutral:
      primary = .of(hue, blue ? 12 : 8)
      secondary = .of(hue, blue ? 6 : 4)
      tertiary = .of(rotated([0, 38, 105, 161, 204, 278, 333, 360], [-32, 26, 10, -39, 24, -15, -32]), 20)
      neutral = .of(hue, 1.4)
      error = .of(errorHue, 50)
    case .tonalSpot:
      primary = .of(hue, isDark ? 26 : 32)
      secondary = .of(hue, 16)
      tertiary = .of(rotated([0, 20, 71, 161, 333, 360], [-40, 48, -32, 40, -32]), 28)
      neutral = .of(hue, 5)
      error = .of(errorHue, 60)
    case .expressive:
      let breakpoints: [Double] = [0, 105, 140, 204, 253, 278, 300, 333, 360]
      primary = .of(hue, isDark ? 36 : 48)
      secondary = .of(rotated(breakpoints, [-160, 155, -100, 96, -96, -156, -165, -160]), isDark ? 16 : 24)
      tertiary = .of(rotated(breakpoints, [-165, 160, -105, 101, -101, -160, -170, -165]), 48)
      let neutralHue = rotated([0, 71, 124, 253, 278, 300, 360], [10, 0, 10, 0, 10, 0])
      neutral = .of(neutralHue, isDark ? (isYellow(neutralHue) ? 6 : 14) : 18)
      error = .of(errorHue, 64)
    case .vibrant:
      let nearHue = rotated([0, 38, 105, 140, 333, 360], [-14, 10, -14, 10, -14])
      primary = .of(hue, 74)
      secondary = .of(nearHue, 56)
      tertiary = .of(rotated([0, 38, 71, 105, 140, 161, 253, 333, 360], [-72, 35, 24, -24, 62, 50, 62, -72]), 56)
      neutral = .of(nearHue, 28)
      error = .of(errorHue, 80)
    default:
      return nil
    }
  }
}

private func piecewise(_ hue: Double, _ breakpoints: [Double], _ values: [Double]) -> Double? {
  values.indices.first { hue >= breakpoints[$0] && hue < breakpoints[$0 + 1] }.map { values[$0] }
}

private func isYellow(_ hue: Double) -> Bool { hue >= 105 && hue < 125 }
private func isCyan(_ hue: Double) -> Bool { hue >= 170 && hue < 207 }

/// `tone`, or the nearest one that reads against `background` at `ratio`.
private func contrasting(_ tone: Double, on background: Double, _ ratio: Double) -> Double {
  Contrast.ratioOfTones(background, tone) >= ratio ? tone : DynamicColor.foregroundTone(background, ratio)
}

/// The lightest tone that reaches the palette's chroma.
private func maxChromaTone(
  _ palette: TonalPalette, _ lower: Double = 0, _ upper: Double = 100, _ multiplier: Double = 1
) -> Double {
  min(max(bestTone(palette.hue, palette.chroma * multiplier, from: 100, step: -1), lower), upper)
}

/// The darkest tone that reaches the palette's chroma.
private func minChromaTone(_ palette: TonalPalette, _ lower: Double, _ upper: Double) -> Double {
  min(max(bestTone(palette.hue, palette.chroma, from: 0, step: 1), lower), upper)
}

private func bestTone(_ hue: Double, _ chroma: Double, from start: Double, step: Double) -> Double {
  var tone = start
  var answer = start
  var best = Hct.from(hue, chroma, start)
  while best.chroma < chroma {
    guard (0...100).contains(tone) else { break }
    tone += step
    let candidate = Hct.from(hue, chroma, tone)
    if best.chroma < candidate.chroma {
      best = candidate
      answer = tone
    }
  }
  return answer
}
