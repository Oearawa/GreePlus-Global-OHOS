import {
  GreeAcMode,
  GreeFanSpeed,
  GreePowerState,
  GreeSwingLfRig,
  GreeSwingUpDown
} from '../common/constants/GreeConstants';
import { AppThemeManager } from '../common/theme/AppThemeManager';
import { GreeDeviceModel } from '../model/GreeDeviceModel';

interface RgbColor {
  r: number;
  g: number;
  b: number;
}

interface ModeWindPalette {
  primary: RgbColor;
  secondary: RgbColor;
}

interface WindPhysicsSpec {
  speed: number;
  streamCount: number;
  moteCount: number;
  opacityMul: number;
  waveAmp: number;
  waveFreq: number;
}

/**
 * Silky multi-point aerodynamic airflow ribbon that flows organically from the top vent.
 */
interface WindStream {
  laneOffset: number; // Normalized [-1..1] lane across vent mouth
  progress: number;   // [0..1] travel progress along airflow curve
  speedFactor: number;
  lengthFrac: number; // Fraction of path visible as flowing ribbon
  strokeWidth: number;
  phase: number;
  waveScale: number;
  useSecondary: boolean;
  alphaSeed: number;
}

/**
 * Fine elongated luminous air mote (motion-stretched light streak, never bubbly circles).
 */
interface WindMote {
  laneOffset: number;
  progress: number;
  speedFactor: number;
  streakLen: number;
  thickness: number;
  phase: number;
  useSecondary: boolean;
  alphaSeed: number;
}

const MAX_STREAMS: number = 14;
const MAX_MOTES: number = 16;
const FRAME_INTERVAL_MS: number = 33;
const RIBBON_SEGMENTS: number = 7;

/**
 * Continuous real-time luminous wind-stream & micro-streak Canvas simulating an overhead AC vent.
 * Renders compact multi-segment undulating airflow ribbons + fine motion-stretched wind motes
 * reacting continuously to Mode color, Wind speed tier, Vertical swing (swUpDn), Horizontal swing (swingLfRig),
 * and Light/Dark appearance.
 */
@ComponentV2
export struct AirflowParticleCanvas {
  @Require @Param device: GreeDeviceModel;
  @Param isActive: boolean = true;

  private readonly themeMgr: AppThemeManager = AppThemeManager.getInstance();
  private readonly settings: RenderingContextSettings = new RenderingContextSettings(true);
  private readonly ctx: CanvasRenderingContext2D = new CanvasRenderingContext2D(this.settings);

  private canvasW: number = 0;
  private canvasH: number = 0;
  private isCanvasReady: boolean = false;
  private timerId: number = -1;
  private lastTickMs: number = 0;
  private elapsedSec: number = 0;

  private streams: WindStream[] = [];
  private motes: WindMote[] = [];

  // Smoothly interpolated live parameters
  private curPowerAlpha: number = 0;
  private curR1: number = 14;
  private curG1: number = 128;
  private curB1: number = 255;
  private curR2: number = 64;
  private curG2: number = 214;
  private curB2: number = 255;
  private curYaw: number = 0;
  private curPitch: number = 0.56;
  private curSpeedMul: number = 1.0;

  @Monitor('device.pow', 'isActive')
  onPlaybackStateChanged(): void {
    if (!this.isActive) {
      this.stopLoop();
      return;
    }
    if (this.device.pow === GreePowerState.ON && this.isCanvasReady) {
      this.startLoop();
    }
  }

  aboutToDisappear(): void {
    this.stopLoop();
  }

  private getTargetPalette(): ModeWindPalette {
    switch (this.device.mod) {
      case GreeAcMode.HEAT:
        return {
          primary: { r: 244, g: 106, b: 28 },
          secondary: { r: 255, g: 184, b: 74 }
        };
      case GreeAcMode.FAN:
        return {
          primary: { r: 16, g: 185, b: 129 },
          secondary: { r: 82, g: 230, b: 176 }
        };
      case GreeAcMode.DRY:
        return {
          primary: { r: 146, g: 100, b: 246 },
          secondary: { r: 202, g: 172, b: 255 }
        };
      case GreeAcMode.AUTO:
        return {
          primary: { r: 58, g: 132, b: 246 },
          secondary: { r: 125, g: 198, b: 255 }
        };
      case GreeAcMode.COOL:
      default:
        return {
          primary: { r: 12, g: 124, b: 255 },
          secondary: { r: 64, g: 214, b: 255 }
        };
    }
  }

  private getWindSpec(timeSec: number): WindPhysicsSpec {
    if (this.device.mod === GreeAcMode.DRY) {
      return {
        speed: 0.46,
        streamCount: 9,
        moteCount: 10,
        opacityMul: 0.78,
        waveAmp: 10,
        waveFreq: 1.6
      };
    }
    if (this.device.quiet > 0) {
      return {
        speed: 0.36,
        streamCount: 6,
        moteCount: 6,
        opacityMul: 0.68,
        waveAmp: 12,
        waveFreq: 1.3
      };
    }
    if (this.device.tur === 1) {
      return {
        speed: 2.35,
        streamCount: 14,
        moteCount: 16,
        opacityMul: 1.18,
        waveAmp: 5,
        waveFreq: 3.6
      };
    }
    switch (this.device.wdSpd) {
      case GreeFanSpeed.LOW:
        return {
          speed: 0.58,
          streamCount: 7,
          moteCount: 8,
          opacityMul: 0.78,
          waveAmp: 11,
          waveFreq: 1.7
        };
      case GreeFanSpeed.MEDIUM_LOW:
        return {
          speed: 0.80,
          streamCount: 8,
          moteCount: 9,
          opacityMul: 0.85,
          waveAmp: 9.5,
          waveFreq: 2.0
        };
      case GreeFanSpeed.MEDIUM:
        return {
          speed: 1.08,
          streamCount: 10,
          moteCount: 11,
          opacityMul: 0.92,
          waveAmp: 8.5,
          waveFreq: 2.3
        };
      case GreeFanSpeed.MEDIUM_HIGH:
        return {
          speed: 1.42,
          streamCount: 11,
          moteCount: 13,
          opacityMul: 1.0,
          waveAmp: 7.5,
          waveFreq: 2.7
        };
      case GreeFanSpeed.HIGH:
        return {
          speed: 1.80,
          streamCount: 13,
          moteCount: 15,
          opacityMul: 1.08,
          waveAmp: 6,
          waveFreq: 3.1
        };
      case GreeFanSpeed.AUTO:
      default:
        return {
          speed: 0.92 + 0.16 * Math.sin(timeSec * 0.85),
          streamCount: 9,
          moteCount: 10,
          opacityMul: 0.88,
          waveAmp: 9.5,
          waveFreq: 2.1
        };
    }
  }

  /**
   * Vertical pitch [0.16..0.98]:
   * 0.18 = high wide horizontal breeze (定格 1档), 0.96 = deep steep downward flow (定格 5档).
   */
  private getTargetPitch(timeSec: number): number {
    switch (this.device.swUpDn) {
      case GreeSwingUpDown.FULL:
        return 0.56 + 0.38 * Math.sin(timeSec * 1.15);
      case GreeSwingUpDown.FIXED_TOP:
        return 0.18;
      case GreeSwingUpDown.FIXED_UPPER:
        return 0.38;
      case GreeSwingUpDown.FIXED_MIDDLE:
        return 0.58;
      case GreeSwingUpDown.FIXED_LOWER:
        return 0.78;
      case GreeSwingUpDown.FIXED_BOTTOM:
        return 0.96;
      case GreeSwingUpDown.DEFAULT:
      default:
        return 0.56;
    }
  }

  /**
   * Horizontal yaw [-0.9..+0.9]:
   * -0.9 = far left (定格 1档), 0 = center (定格 3档 / 关闭), +0.9 = far right (定格 5档).
   */
  private getTargetYaw(timeSec: number): number {
    switch (this.device.swingLfRig) {
      case GreeSwingLfRig.FULL:
        return 0.84 * Math.sin(timeSec * 0.90);
      case GreeSwingLfRig.FIXED_1:
        return -0.88;
      case GreeSwingLfRig.FIXED_2:
        return -0.45;
      case GreeSwingLfRig.FIXED_3:
        return 0.0;
      case GreeSwingLfRig.FIXED_4:
        return 0.45;
      case GreeSwingLfRig.FIXED_5:
        return 0.88;
      case GreeSwingLfRig.OFF:
      default:
        return 0.0;
    }
  }

  private lerp(a: number, b: number, t: number): number {
    return a + (b - a) * t;
  }

  private clampByte(v: number): number {
    return Math.max(0, Math.min(255, Math.round(v)));
  }

  private createStream(index: number, preWarm: boolean): WindStream {
    // Spread lanes evenly across the vent with slight organic jitter
    const baseLane: number = ((index % 7) / 6) * 2 - 1;
    const jitter: number = (Math.random() - 0.5) * 0.32;
    return {
      laneOffset: Math.max(-1.05, Math.min(1.05, baseLane + jitter)),
      progress: preWarm ? Math.random() : -0.14 - Math.random() * 0.12,
      speedFactor: 0.78 + Math.random() * 0.48,
      lengthFrac: 0.13 + Math.random() * 0.11,
      strokeWidth: 1.2 + Math.random() * 1.2,
      phase: Math.random() * Math.PI * 2,
      waveScale: 0.65 + Math.random() * 0.70,
      useSecondary: Math.random() > 0.45,
      alphaSeed: 0.55 + Math.random() * 0.45
    };
  }

  private createMote(preWarm: boolean): WindMote {
    return {
      laneOffset: (Math.random() - 0.5) * 2.0,
      progress: preWarm ? Math.random() : -0.05 - Math.random() * 0.12,
      speedFactor: 0.85 + Math.random() * 0.55,
      streakLen: 6 + Math.random() * 9,
      thickness: 1.1 + Math.random() * 0.9,
      phase: Math.random() * Math.PI * 2,
      useSecondary: Math.random() > 0.4,
      alphaSeed: 0.50 + Math.random() * 0.50
    };
  }

  private ensurePoolsInitialized(): void {
    if (this.streams.length === 0) {
      for (let i: number = 0; i < MAX_STREAMS; i++) {
        this.streams.push(this.createStream(i, true));
      }
    }
    if (this.motes.length === 0) {
      for (let i: number = 0; i < MAX_MOTES; i++) {
        this.motes.push(this.createMote(true));
      }
    }
  }

  /**
   * Computes a point (x, y) along a realistic curving AC airflow streamline for parameter u in [0..1].
   */
  private evalAirflowX(
    u: number,
    laneOffset: number,
    phase: number,
    waveScale: number,
    spec: WindPhysicsSpec,
    w: number
  ): number {
    const ventWidth: number = w * 0.52;
    const ventCenterX: number = w * 0.5 + this.curYaw * w * 0.08;
    const startX: number = ventCenterX + laneOffset * (ventWidth * 0.5);

    // Airflow curves gently in the horizontal louver direction (yaw) and fans outward as it travels
    const fanOutSpread: number = (1.15 - this.curPitch * 0.62) * (w * 0.24);
    const yawDeflection: number = this.curYaw * (w * 0.36) * Math.pow(Math.max(0, u), 1.15);
    const fanDrift: number = laneOffset * fanOutSpread * Math.pow(Math.max(0, u), 1.25);

    // Organic gentle air undulation growing softly downstream
    const ripple: number = Math.sin(u * 4.8 - this.elapsedSec * spec.waveFreq + phase) *
      spec.waveAmp * waveScale * Math.sin(Math.min(1, Math.max(0, u)) * Math.PI);

    return startX + yawDeflection + fanDrift + ripple;
  }

  private evalAirflowY(u: number, laneOffset: number, h: number): number {
    // High pitch (1档) glides shallowly across upper area; low pitch (5档) drives deeply downward
    const maxDepth: number = h * (0.46 + this.curPitch * 0.58);
    // Outer lanes bend slightly more gently when pitch is shallow
    const edgeLift: number = (1.0 - this.curPitch) * Math.abs(laneOffset) * h * 0.08;
    const effectiveDepth: number = Math.max(h * 0.34, maxDepth - edgeLift);
    return -4 + u * effectiveDepth;
  }

  private startLoop(): void {
    if (this.timerId !== -1) {
      return;
    }
    const palette: ModeWindPalette = this.getTargetPalette();
    this.curR1 = palette.primary.r;
    this.curG1 = palette.primary.g;
    this.curB1 = palette.primary.b;
    this.curR2 = palette.secondary.r;
    this.curG2 = palette.secondary.g;
    this.curB2 = palette.secondary.b;
    this.lastTickMs = Date.now();
    this.timerId = setInterval(() => {
      this.stepAndRender();
    }, FRAME_INTERVAL_MS);
  }

  private stopLoop(): void {
    if (this.timerId !== -1) {
      clearInterval(this.timerId);
      this.timerId = -1;
    }
  }

  private stepAndRender(): void {
    if (!this.isCanvasReady || this.canvasW <= 2 || this.canvasH <= 2) {
      return;
    }

    const nowMs: number = Date.now();
    const rawDt: number = this.lastTickMs > 0 ? (nowMs - this.lastTickMs) / 1000 : 0.033;
    this.lastTickMs = nowMs;
    const dt: number = Math.min(0.06, Math.max(0.008, rawDt));
    this.elapsedSec += dt;

    const isOn: boolean = this.device.pow === GreePowerState.ON;
    const targetAlpha: number = isOn ? 1.0 : 0.0;
    this.curPowerAlpha = this.lerp(this.curPowerAlpha, targetAlpha, Math.min(1, dt * 6.5));

    if (!isOn && this.curPowerAlpha < 0.01) {
      this.curPowerAlpha = 0;
      this.ctx.clearRect(0, 0, this.canvasW, this.canvasH);
      this.stopLoop();
      return;
    }

    const spec: WindPhysicsSpec = this.getWindSpec(this.elapsedSec);
    const targetPalette: ModeWindPalette = this.getTargetPalette();
    const targetYaw: number = this.getTargetYaw(this.elapsedSec);
    const targetPitch: number = this.getTargetPitch(this.elapsedSec);

    const smoothColor: number = Math.min(1, dt * 5.0);
    this.curR1 = this.lerp(this.curR1, targetPalette.primary.r, smoothColor);
    this.curG1 = this.lerp(this.curG1, targetPalette.primary.g, smoothColor);
    this.curB1 = this.lerp(this.curB1, targetPalette.primary.b, smoothColor);
    this.curR2 = this.lerp(this.curR2, targetPalette.secondary.r, smoothColor);
    this.curG2 = this.lerp(this.curG2, targetPalette.secondary.g, smoothColor);
    this.curB2 = this.lerp(this.curB2, targetPalette.secondary.b, smoothColor);

    const smoothMotion: number = Math.min(1, dt * 5.0);
    this.curYaw = this.lerp(this.curYaw, targetYaw, smoothMotion);
    this.curPitch = this.lerp(this.curPitch, targetPitch, smoothMotion);
    this.curSpeedMul = this.lerp(this.curSpeedMul, spec.speed, smoothMotion);

    this.ensurePoolsInitialized();

    const w: number = this.canvasW;
    const h: number = this.canvasH;
    const darkBoost: number = this.themeMgr.isDark ? 1.18 : 1.0;
    const r1: number = this.clampByte(this.curR1);
    const g1: number = this.clampByte(this.curG1);
    const b1: number = this.clampByte(this.curB1);
    const r2: number = this.clampByte(this.curR2);
    const g2: number = this.clampByte(this.curG2);
    const b2: number = this.clampByte(this.curB2);

    this.ctx.clearRect(0, 0, w, h);

    // 1. Overhead Vent Soft Glow & Directional Air Mist
    const ventCenterX: number = w * 0.5 + this.curYaw * w * 0.08;
    const mistTargetX: number = ventCenterX + this.curYaw * w * 0.24;
    const mistDepth: number = h * (0.44 + this.curPitch * 0.44);
    const pulse: number = 0.92 + 0.08 * Math.sin(this.elapsedSec * (1.6 + this.curSpeedMul * 0.7));

    const ventMist = this.ctx.createRadialGradient(
      ventCenterX,
      -6,
      4,
      mistTargetX,
      mistDepth * 0.32,
      Math.max(w * 0.50, mistDepth)
    );
    const mistAlpha: number = Math.min(0.22, 0.13 * spec.opacityMul * darkBoost * pulse * this.curPowerAlpha);
    ventMist.addColorStop(0.0, `rgba(${r2}, ${g2}, ${b2}, ${mistAlpha.toFixed(3)})`);
    ventMist.addColorStop(0.45, `rgba(${r1}, ${g1}, ${b1}, ${(mistAlpha * 0.42).toFixed(3)})`);
    ventMist.addColorStop(1.0, `rgba(${r1}, ${g1}, ${b1}, 0)`);
    this.ctx.fillStyle = ventMist;
    this.ctx.fillRect(0, 0, w, h);

    // Sleek overhead vent mouth highlight bar
    const slitW: number = w * 0.48;
    const slitLeft: number = ventCenterX - slitW * 0.5;
    const slitGrad = this.ctx.createLinearGradient(slitLeft, 0, slitLeft + slitW, 0);
    const slitAlpha: number = Math.min(0.62, 0.40 * spec.opacityMul * darkBoost * pulse * this.curPowerAlpha);
    slitGrad.addColorStop(0.0, `rgba(${r2}, ${g2}, ${b2}, 0)`);
    slitGrad.addColorStop(0.25, `rgba(${r1}, ${g1}, ${b1}, ${(slitAlpha * 0.55).toFixed(3)})`);
    slitGrad.addColorStop(0.5, `rgba(255, 255, 255, ${(slitAlpha * 0.95).toFixed(3)})`);
    slitGrad.addColorStop(0.75, `rgba(${r2}, ${g2}, ${b2}, ${(slitAlpha * 0.55).toFixed(3)})`);
    slitGrad.addColorStop(1.0, `rgba(${r2}, ${g2}, ${b2}, 0)`);
    this.ctx.fillStyle = slitGrad;
    this.ctx.fillRect(slitLeft, 0, slitW, 3);

    const activeStreams: number = Math.min(MAX_STREAMS, spec.streamCount);
    const activeMotes: number = Math.min(MAX_MOTES, spec.moteCount);

    // 2. Compact Flowing Multi-Segment Wind Ribbons (Dual-Pass: Soft Air Aura + Crisp Wind Filament)
    this.ctx.lineCap = 'round';
    this.ctx.lineJoin = 'round';
    for (let i: number = 0; i < activeStreams; i++) {
      const st: WindStream = this.streams[i];
      const deltaProgress: number = dt * 0.38 * this.curSpeedMul * st.speedFactor;
      st.progress += deltaProgress;

      if (st.progress - st.lengthFrac > 1.05) {
        this.streams[i] = this.createStream(i, false);
        continue;
      }

      const headU: number = Math.min(1.0, st.progress);
      const tailU: number = Math.max(0.0, st.progress - st.lengthFrac * (0.76 + this.curSpeedMul * 0.16));
      if (headU - tailU < 0.035) {
        continue;
      }

      const midU: number = (headU + tailU) * 0.5;
      const envFade: number = midU < 0.14
        ? midU / 0.14
        : (midU > 0.72 ? Math.max(0, (1.0 - midU) / 0.28) : 1.0);
      const coreAlpha: number = Math.max(0, envFade * st.alphaSeed * 0.42 * spec.opacityMul * darkBoost * this.curPowerAlpha);
      if (coreAlpha < 0.015) {
        continue;
      }

      const startX: number = this.evalAirflowX(tailU, st.laneOffset, st.phase, st.waveScale, spec, w);
      const startY: number = this.evalAirflowY(tailU, st.laneOffset, h);
      const endX: number = this.evalAirflowX(headU, st.laneOffset, st.phase, st.waveScale, spec, w);
      const endY: number = this.evalAirflowY(headU, st.laneOffset, h);

      const cr: number = st.useSecondary ? r2 : r1;
      const cg: number = st.useSecondary ? g2 : g1;
      const cb: number = st.useSecondary ? b2 : b1;

      // Build smooth undulating path
      this.ctx.beginPath();
      this.ctx.moveTo(startX, startY);
      for (let s: number = 1; s <= RIBBON_SEGMENTS; s++) {
        const frac: number = s / RIBBON_SEGMENTS;
        const u: number = tailU + (headU - tailU) * frac;
        const px: number = this.evalAirflowX(u, st.laneOffset, st.phase, st.waveScale, spec, w);
        const py: number = this.evalAirflowY(u, st.laneOffset, h);
        this.ctx.lineTo(px, py);
      }

      // Pass A: Soft wide air-current glow band
      this.ctx.strokeStyle = `rgba(${cr}, ${cg}, ${cb}, ${(coreAlpha * 0.24).toFixed(3)})`;
      this.ctx.lineWidth = st.strokeWidth * 3.4;
      this.ctx.stroke();

      // Pass B: Fine luminous wind filament core
      const coreGrad = this.ctx.createLinearGradient(startX, startY, endX, endY);
      coreGrad.addColorStop(0.0, `rgba(${cr}, ${cg}, ${cb}, 0)`);
      coreGrad.addColorStop(0.40, `rgba(${cr}, ${cg}, ${cb}, ${(coreAlpha * 0.85).toFixed(3)})`);
      coreGrad.addColorStop(0.78, `rgba(255, 255, 255, ${Math.min(0.85, coreAlpha * 1.15).toFixed(3)})`);
      coreGrad.addColorStop(1.0, `rgba(${cr}, ${cg}, ${cb}, 0)`);
      this.ctx.strokeStyle = coreGrad;
      this.ctx.lineWidth = st.strokeWidth;
      this.ctx.stroke();
    }

    // 3. Fine Short Luminous Wind-Streak Motes (motion-stretched along airflow tangent)
    for (let i: number = 0; i < activeMotes; i++) {
      const m: WindMote = this.motes[i];
      m.progress += dt * 0.44 * this.curSpeedMul * m.speedFactor;

      if (m.progress > 1.02) {
        this.motes[i] = this.createMote(false);
        continue;
      }
      if (m.progress < 0.02) {
        continue;
      }

      const uHead: number = m.progress;
      const uPrev: number = Math.max(0.0, uHead - 0.035);
      const hx: number = this.evalAirflowX(uHead, m.laneOffset, m.phase, 0.75, spec, w);
      const hy: number = this.evalAirflowY(uHead, m.laneOffset, h);
      const px: number = this.evalAirflowX(uPrev, m.laneOffset, m.phase, 0.75, spec, w);
      const py: number = this.evalAirflowY(uPrev, m.laneOffset, h);

      const dx: number = hx - px;
      const dy: number = hy - py;
      const dist: number = Math.max(0.001, Math.sqrt(dx * dx + dy * dy));
      const stretchLen: number = m.streakLen * (0.65 + this.curSpeedMul * 0.36);
      const tx: number = hx - (dx / dist) * stretchLen;
      const ty: number = hy - (dy / dist) * stretchLen;

      const fadeIn: number = uHead < 0.12 ? uHead / 0.12 : 1.0;
      const fadeOut: number = uHead > 0.74 ? Math.max(0, (1.0 - uHead) / 0.26) : 1.0;
      const alpha: number = Math.max(0, fadeIn * fadeOut * m.alphaSeed * 0.62 * spec.opacityMul * darkBoost * this.curPowerAlpha);
      if (alpha < 0.02) {
        continue;
      }

      const cr: number = m.useSecondary ? r2 : r1;
      const cg: number = m.useSecondary ? g2 : g1;
      const cb: number = m.useSecondary ? b2 : b1;

      const moteGrad = this.ctx.createLinearGradient(tx, ty, hx, hy);
      moteGrad.addColorStop(0.0, `rgba(${cr}, ${cg}, ${cb}, 0)`);
      moteGrad.addColorStop(0.65, `rgba(${cr}, ${cg}, ${cb}, ${(alpha * 0.80).toFixed(3)})`);
      moteGrad.addColorStop(1.0, `rgba(255, 255, 255, ${Math.min(0.90, alpha * 1.25).toFixed(3)})`);

      this.ctx.strokeStyle = moteGrad;
      this.ctx.lineWidth = m.thickness;
      this.ctx.beginPath();
      this.ctx.moveTo(tx, ty);
      this.ctx.lineTo(hx, hy);
      this.ctx.stroke();
    }
  }

  build() {
    Canvas(this.ctx)
      .width('100%')
      .height('100%')
      .hitTestBehavior(HitTestMode.None)
      .onAreaChange((_oldVal: Area, newVal: Area) => {
        const w: number = Number(newVal.width);
        const h: number = Number(newVal.height);
        const prevW: number = this.canvasW;
        if (!Number.isNaN(w) && w > 0) {
          this.canvasW = w;
        }
        if (!Number.isNaN(h) && h > 0) {
          this.canvasH = h;
        }
        if (prevW <= 2 && this.canvasW > 2 && this.canvasH > 2) {
          this.streams = [];
          this.motes = [];
          this.ensurePoolsInitialized();
        }
      })
      .onReady(() => {
        this.isCanvasReady = true;
        if (this.canvasW <= 0) {
          this.canvasW = this.ctx.width;
        }
        if (this.canvasH <= 0) {
          this.canvasH = this.ctx.height;
        }
        if (this.device.pow === GreePowerState.ON && this.isActive) {
          this.curPowerAlpha = 1.0;
          this.ensurePoolsInitialized();
          this.startLoop();
        }
      })
  }
}
