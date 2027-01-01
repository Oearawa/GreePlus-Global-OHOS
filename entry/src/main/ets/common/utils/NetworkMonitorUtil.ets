import { connection } from '@kit.NetworkKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { NetworkUtil } from './NetworkUtil';

const DOMAIN: number = 0x4752;
const TAG: string = 'NetworkMonitorUtil';
const NETWORK_CHANGE_DEBOUNCE_MS: number = 400;

/**
 * Monitors active default network bearer type (Wi-Fi vs Cellular vs Offline),
 * builds fine-grained network fingerprints (including netId and Wi-Fi subnet),
 * and coalesces transition events with a 400ms debounce window.
 */
export class NetworkMonitorUtil {
  private static netConnection: connection.NetConnection | null = null;
  private static debounceTimerId: number = -1;
  private static listenerStartedAt: number = 0;
  private static lastDispatchedFingerprint: string = '';

  static isNetworkAvailable(): boolean {
    try {
      const netHandle: connection.NetHandle = connection.getDefaultNetSync();
      return netHandle.netId > 0;
    } catch {
      return false;
    }
  }

  static isWifiNetwork(): boolean {
    try {
      const netHandle: connection.NetHandle = connection.getDefaultNetSync();
      if (netHandle.netId <= 0) {
        return false;
      }
      const caps: connection.NetCapabilities = connection.getNetCapabilitiesSync(netHandle);
      if (caps === undefined || caps === null || !Array.isArray(caps.bearerTypes)) {
        return false;
      }
      for (let i: number = 0; i < caps.bearerTypes.length; i++) {
        if (caps.bearerTypes[i] === connection.NetBearType.BEARER_WIFI) {
          return true;
        }
      }
      return false;
    } catch {
      return false;
    }
  }

  static isCellularNetwork(): boolean {
    try {
      const netHandle: connection.NetHandle = connection.getDefaultNetSync();
      if (netHandle.netId <= 0) {
        return false;
      }
      const caps: connection.NetCapabilities = connection.getNetCapabilitiesSync(netHandle);
      if (caps === undefined || caps === null || !Array.isArray(caps.bearerTypes)) {
        return false;
      }
      let hasWifi: boolean = false;
      let hasCellular: boolean = false;
      for (let i: number = 0; i < caps.bearerTypes.length; i++) {
        if (caps.bearerTypes[i] === connection.NetBearType.BEARER_WIFI) {
          hasWifi = true;
        } else if (caps.bearerTypes[i] === connection.NetBearType.BEARER_CELLULAR) {
          hasCellular = true;
        }
      }
      return !hasWifi && hasCellular;
    } catch {
      return false;
    }
  }

  static getNetworkFingerprint(): string {
    try {
      const netHandle: connection.NetHandle = connection.getDefaultNetSync();
      if (netHandle.netId <= 0) {
        return 'none';
      }
      const caps: connection.NetCapabilities = connection.getNetCapabilitiesSync(netHandle);
      let hasWifi: boolean = false;
      let hasCellular: boolean = false;
      if (caps !== undefined && caps !== null && Array.isArray(caps.bearerTypes)) {
        for (let i: number = 0; i < caps.bearerTypes.length; i++) {
          if (caps.bearerTypes[i] === connection.NetBearType.BEARER_WIFI) {
            hasWifi = true;
          } else if (caps.bearerTypes[i] === connection.NetBearType.BEARER_CELLULAR) {
            hasCellular = true;
          }
        }
      }
      if (hasWifi) {
        const lanKey: string = NetworkUtil.getLanNetworkKey();
        return `wifi:${netHandle.netId}:${lanKey}`;
      }
      if (hasCellular) {
        return `cellular:${netHandle.netId}`;
      }
      return `other:${netHandle.netId}`;
    } catch {
      return 'none';
    }
  }

  static startListening(onNetworkChanged: (fingerprint: string) => void): void {
    NetworkMonitorUtil.stopListening();
    try {
      const netCon: connection.NetConnection = connection.createNetConnection();
      NetworkMonitorUtil.netConnection = netCon;
      NetworkMonitorUtil.listenerStartedAt = Date.now();
      NetworkMonitorUtil.lastDispatchedFingerprint = NetworkMonitorUtil.getNetworkFingerprint();

      const scheduleDebouncedRefresh = (forceNotify: boolean): void => {
        if (NetworkMonitorUtil.debounceTimerId !== -1) {
          clearTimeout(NetworkMonitorUtil.debounceTimerId);
        }
        NetworkMonitorUtil.debounceTimerId = setTimeout(() => {
          NetworkMonitorUtil.debounceTimerId = -1;
          const nextFp: string = NetworkMonitorUtil.getNetworkFingerprint();
          const withinInitialBurst: boolean = Date.now() - NetworkMonitorUtil.listenerStartedAt < 800;
          if (!forceNotify && nextFp === NetworkMonitorUtil.lastDispatchedFingerprint) {
            return;
          }
          if (withinInitialBurst && nextFp === NetworkMonitorUtil.lastDispatchedFingerprint) {
            return;
          }
          NetworkMonitorUtil.lastDispatchedFingerprint = nextFp;
          hilog.info(DOMAIN, TAG, 'Network fingerprint changed -> %{public}s', nextFp);
          onNetworkChanged(nextFp);
        }, NETWORK_CHANGE_DEBOUNCE_MS);
      };

      netCon.on('netAvailable', () => {
        scheduleDebouncedRefresh(false);
      });

      netCon.on('netCapabilitiesChange', () => {
        scheduleDebouncedRefresh(false);
      });

      netCon.on('netLost', () => {
        scheduleDebouncedRefresh(true);
      });

      netCon.on('netUnavailable', () => {
        scheduleDebouncedRefresh(true);
      });

      netCon.register((err) => {
        if (err) {
          hilog.warn(DOMAIN, TAG, 'NetConnection register warning: %{public}s', String(err.code));
        }
      });
    } catch (err) {
      hilog.warn(DOMAIN, TAG, 'startListening ignored: %{public}s', String(err));
    }
  }

  static stopListening(): void {
    if (NetworkMonitorUtil.debounceTimerId !== -1) {
      clearTimeout(NetworkMonitorUtil.debounceTimerId);
      NetworkMonitorUtil.debounceTimerId = -1;
    }
    if (NetworkMonitorUtil.netConnection !== null) {
      const netCon: connection.NetConnection = NetworkMonitorUtil.netConnection;
      NetworkMonitorUtil.netConnection = null;
      try {
        netCon.unregister(() => {});
      } catch {
      }
    }
  }
}
