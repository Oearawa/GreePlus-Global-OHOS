import { connection } from '@kit.NetworkKit';
import { hilog } from '@kit.PerformanceAnalysisKit';

const DOMAIN: number = 0x4752;
const TAG: string = 'NetworkMonitorUtil';
const NETWORK_CHANGE_DEBOUNCE_MS: number = 1500;

/**
 * Monitors active default network bearer type (Wi-Fi vs Cellular) and coalesces
 * network transition events with a 1500ms debounce window.
 */
export class NetworkMonitorUtil {
  private static netConnection: connection.NetConnection | null = null;
  private static debounceTimerId: number = -1;
  private static listenerStartedAt: number = 0;
  private static lastBearerSignature: string = '';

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

  private static getCurrentBearerSignature(): string {
    if (NetworkMonitorUtil.isWifiNetwork()) {
      return 'wifi';
    }
    if (NetworkMonitorUtil.isCellularNetwork()) {
      return 'cellular';
    }
    return 'unknown';
  }

  static startListening(onNetworkChanged: () => void): void {
    NetworkMonitorUtil.stopListening();
    try {
      const netCon: connection.NetConnection = connection.createNetConnection();
      NetworkMonitorUtil.netConnection = netCon;
      NetworkMonitorUtil.listenerStartedAt = Date.now();
      NetworkMonitorUtil.lastBearerSignature = NetworkMonitorUtil.getCurrentBearerSignature();

      const scheduleDebouncedRefresh = (): void => {
        const nextSignature: string = NetworkMonitorUtil.getCurrentBearerSignature();
        const withinInitialBurst: boolean = Date.now() - NetworkMonitorUtil.listenerStartedAt < 800;
        if (withinInitialBurst && nextSignature === NetworkMonitorUtil.lastBearerSignature) {
          return;
        }
        NetworkMonitorUtil.lastBearerSignature = nextSignature;

        if (NetworkMonitorUtil.debounceTimerId !== -1) {
          clearTimeout(NetworkMonitorUtil.debounceTimerId);
        }
        NetworkMonitorUtil.debounceTimerId = setTimeout(() => {
          NetworkMonitorUtil.debounceTimerId = -1;
          onNetworkChanged();
        }, NETWORK_CHANGE_DEBOUNCE_MS);
      };

      netCon.on('netAvailable', () => {
        scheduleDebouncedRefresh();
      });

      netCon.on('netCapabilitiesChange', () => {
        scheduleDebouncedRefresh();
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
