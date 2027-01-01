import { uiMaterial } from '@kit.ArkUI';

/**
 * Shared HarmonyOS native Liquid Glass (`uiMaterial.ImmersiveMaterial`) factory
 * with graceful `BackgroundEffectOptions` fallback for devices without immersive material support.
 */
export class LiquidGlassHelper {
  private static supportCached: boolean | null = null;
  private static materialCache: Map<string, uiMaterial.Material> = new Map<string, uiMaterial.Material>();

  static isNativeLiquidGlassSupported(): boolean {
    if (LiquidGlassHelper.supportCached !== null) {
      return LiquidGlassHelper.supportCached;
    }
    try {
      LiquidGlassHelper.supportCached = uiMaterial.isImmersiveMaterialSupported();
    } catch {
      LiquidGlassHelper.supportCached = false;
    }
    return LiquidGlassHelper.supportCached;
  }

  /**
   * Returns a cached native HarmonyOS ImmersiveMaterial for non-interactive glass backdrops.
   * Cached to avoid re-instantiating native material handles on every ArkUI render pass.
   */
  static cardMaterial(tintColor?: string, interactive: boolean = false): uiMaterial.Material | undefined {
    if (!LiquidGlassHelper.isNativeLiquidGlassSupported()) {
      return undefined;
    }
    const resolvedTint: string = tintColor !== undefined && tintColor.length > 0 ? tintColor : '#4DFFFFFF';
    const cacheKey: string = `card|${resolvedTint}|${interactive ? '1' : '0'}`;
    const existing: uiMaterial.Material | undefined = LiquidGlassHelper.materialCache.get(cacheKey);
    if (existing !== undefined) {
      return existing;
    }
    try {
      const options: uiMaterial.ImmersiveOptions = {
        style: uiMaterial.ImmersiveStyle.REGULAR,
        materialColor: resolvedTint,
        applyShadow: true,
        interactive: interactive
      };
      const created: uiMaterial.Material = new uiMaterial.ImmersiveMaterial(options);
      LiquidGlassHelper.materialCache.set(cacheKey, created);
      return created;
    } catch {
      return undefined;
    }
  }

  /**
   * Returns a cached thinner, interactive Liquid Glass material with light-sensing touch glow.
   */
  static interactivePillMaterial(
    tintColor?: string,
    lightColor?: string
  ): uiMaterial.Material | undefined {
    if (!LiquidGlassHelper.isNativeLiquidGlassSupported()) {
      return undefined;
    }
    const resolvedTint: string = tintColor !== undefined && tintColor.length > 0 ? tintColor : '#59FFFFFF';
    const resolvedLight: string = lightColor !== undefined && lightColor.length > 0 ? lightColor : '#FFFFFFFF';
    const cacheKey: string = `pill|${resolvedTint}|${resolvedLight}`;
    const existing: uiMaterial.Material | undefined = LiquidGlassHelper.materialCache.get(cacheKey);
    if (existing !== undefined) {
      return existing;
    }
    try {
      const options: uiMaterial.ImmersiveOptions = {
        style: uiMaterial.ImmersiveStyle.THIN,
        materialColor: resolvedTint,
        applyShadow: true,
        interactive: true,
        lightEffect: {
          color: resolvedLight
        }
      };
      const created: uiMaterial.Material = new uiMaterial.ImmersiveMaterial(options);
      LiquidGlassHelper.materialCache.set(cacheKey, created);
      return created;
    } catch {
      return undefined;
    }
  }

  /**
   * Returns a cached prominent tinted Liquid Glass material for active primary action buttons.
   */
  static accentedGlassMaterial(
    accentTint: string,
    lightColor: string = '#CCFFFFFF'
  ): uiMaterial.Material | undefined {
    if (!LiquidGlassHelper.isNativeLiquidGlassSupported()) {
      return undefined;
    }
    const cacheKey: string = `accent|${accentTint}|${lightColor}`;
    const existing: uiMaterial.Material | undefined = LiquidGlassHelper.materialCache.get(cacheKey);
    if (existing !== undefined) {
      return existing;
    }
    try {
      const options: uiMaterial.ImmersiveOptions = {
        style: uiMaterial.ImmersiveStyle.THIN,
        materialColor: accentTint,
        applyShadow: true,
        interactive: true,
        lightEffect: {
          color: lightColor
        }
      };
      const created: uiMaterial.Material = new uiMaterial.ImmersiveMaterial(options);
      LiquidGlassHelper.materialCache.set(cacheKey, created);
      return created;
    } catch {
      return undefined;
    }
  }

  /**
   * High-saturation translucent frosted glass effect used for floating cards (zero touch interception).
   * Adapts brightness and saturation automatically for Light and Dark appearances.
   */
  static cardBackdropEffect(tintColor?: string, isDark: boolean = false): BackgroundEffectOptions {
    const fallbackTint: string = isDark ? '#AD151F30' : '#B0FFFFFF';
    return {
      radius: 34,
      saturation: isDark ? 1.42 : 1.6,
      brightness: isDark ? 0.92 : 1.05,
      color: tintColor !== undefined && tintColor.length > 0 ? tintColor : fallbackTint
    };
  }

  /**
   * Lighter frosted glass effect for floating circular navigation and action pills.
   */
  static pillBackdropEffect(tintColor?: string, isDark: boolean = false): BackgroundEffectOptions {
    const fallbackTint: string = isDark ? '#BA1C273B' : '#C2FFFFFF';
    return {
      radius: 24,
      saturation: isDark ? 1.45 : 1.65,
      brightness: isDark ? 0.94 : 1.06,
      color: tintColor !== undefined && tintColor.length > 0 ? tintColor : fallbackTint
    };
  }
}
