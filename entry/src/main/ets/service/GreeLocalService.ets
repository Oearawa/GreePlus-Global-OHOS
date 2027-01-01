import { socket } from '@kit.NetworkKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import {
  CMD_MAX_RETRIES,
  CMD_TIMEOUT_MS,
  DEVICE_OFFLINE_THRESHOLD_MS,
  GREE_APP_CID,
  GREE_GENERIC_KEY,
  GREE_LOCAL_GCM_KEY,
  GREE_STATUS_COLS,
  GREE_UDP_PORT,
  GreeOnlineChannel,
  POLL_INTERVAL_MS,
  SCAN_RETRY_COUNT
} from '../common/constants/GreeConstants';
import { GreeCryptoUtil } from '../common/utils/GreeCryptoUtil';
import { NetworkMonitorUtil } from '../common/utils/NetworkMonitorUtil';
import { NetworkUtil, WifiSubnetInfo } from '../common/utils/NetworkUtil';
import { StorageUtil } from '../common/utils/StorageUtil';
import { UserMessageUtil } from '../common/utils/UserMessageUtil';
import { GreeDeviceModel } from '../model/GreeDeviceModel';
import {
  GreeBindOkPack,
  GreeBindReqPack,
  GreeCloudDeviceDto,
  GreeCmdReqPack,
  GreeDatPack,
  GreeDevPack,
  GreeInnerTypeProbe,
  GreeOuterPack,
  GreeResPack,
  GreeScanPack,
  GreeStatusReqPack,
  PersistedDeviceInfo
} from '../model/GreeProtocolTypes';

const DOMAIN: number = 0x4752;
const TAG: string = 'GreeLocalService';

export interface ManualIpProbeResult {
  device: GreeDeviceModel | null;
  responded: boolean;
  message: string;
}

interface PendingCmdItem {
  mac: string;
  ip: string;
  port: number;
  key: string;
  opt: string[];
  p: number[];
  timeoutMs: number;
  maxRetries: number;
  resolve: (ok: boolean) => void;
}

interface ActiveCmdWaiter {
  mac: string;
  optKey: string;
  resolve: (ok: boolean) => void;
  timerId: number;
}

interface PendingStatusWaiter {
  resolve: (ok: boolean) => void;
  timerId: number;
}

export type DevicePoolChangeListener = () => void;
export type LanConfirmedListener = (mac: string) => void;
export type LanPollFilter = (mac: string) => boolean;

/**
 * Manages the UDP port-7000 lifecycle, dual-broadcast LAN discovery, AES key binding,
 * serialized command queue with retry/timeout, and 5-second background polling.
 */
export class GreeLocalService {
  private static instance: GreeLocalService | null = null;

  private udpSocket: socket.UDPSocket | null = null;
  private socketReady: boolean = false;
  private isDestroyed: boolean = false;
  private reconnecting: boolean = false;
  private pollTimerId: number = -1;

  private devicesByMac: Map<string, GreeDeviceModel> = new Map<string, GreeDeviceModel>();
  private listeners: DevicePoolChangeListener[] = [];
  private lanConfirmedListener: LanConfirmedListener | null = null;
  private lanPollFilter: LanPollFilter | null = null;

  private cmdQueueByMac: Map<string, PendingCmdItem[]> = new Map<string, PendingCmdItem[]>();
  private processingMacs: Set<string> = new Set<string>();
  private activeWaiterByMac: Map<string, ActiveCmdWaiter> = new Map<string, ActiveCmdWaiter>();
  private statusWaiters: Map<string, PendingStatusWaiter[]> = new Map<string, PendingStatusWaiter[]>();
  private discoveredMacsDuringScan: Set<string> | null = null;
  private pollingPaused: boolean = false;

  private readonly onMessageBound = (info: socket.SocketMessageInfo): void => {
    this.handleUdpMessage(info).catch((err: Object) => {
      hilog.error(DOMAIN, TAG, 'handleUdpMessage error: %{public}s', String(err));
    });
  };

  private readonly onErrorBound = (err: Object): void => {
    hilog.error(DOMAIN, TAG, 'UDP socket error event: %{public}s', String(err));
    this.socketReady = false;
    if (!this.isDestroyed) {
      this.scheduleReconnect();
    }
  };

  private readonly onCloseBound = (): void => {
    hilog.warn(DOMAIN, TAG, 'UDP socket closed event');
    this.socketReady = false;
    if (!this.isDestroyed) {
      this.scheduleReconnect();
    }
  };

  static getInstance(): GreeLocalService {
    if (GreeLocalService.instance === null) {
      GreeLocalService.instance = new GreeLocalService();
    }
    return GreeLocalService.instance;
  }

  addListener(listener: DevicePoolChangeListener): void {
    if (this.listeners.indexOf(listener) < 0) {
      this.listeners.push(listener);
    }
  }

  removeListener(listener: DevicePoolChangeListener): void {
    const idx: number = this.listeners.indexOf(listener);
    if (idx >= 0) {
      this.listeners.splice(idx, 1);
    }
  }

  setLanConfirmedListener(listener: LanConfirmedListener | null): void {
    this.lanConfirmedListener = listener;
  }

  setLanPollFilter(filter: LanPollFilter | null): void {
    this.lanPollFilter = filter;
  }

  private notifyLanConfirmed(mac: string): void {
    if (this.lanConfirmedListener !== null && mac.length > 0) {
      this.lanConfirmedListener(mac);
    }
  }

  private notifyListeners(): void {
    for (let i: number = 0; i < this.listeners.length; i++) {
      this.listeners[i]();
    }
  }

  getDevicesSnapshot(): GreeDeviceModel[] {
    const list: GreeDeviceModel[] = [];
    this.devicesByMac.forEach((dev: GreeDeviceModel) => {
      list.push(dev);
    });
    return list;
  }

  getDeviceByMac(mac: string): GreeDeviceModel | null {
    const normalized: string = mac.trim().toLowerCase();
    let found: GreeDeviceModel | null = null;
    this.devicesByMac.forEach((dev: GreeDeviceModel, key: string) => {
      if (key.toLowerCase() === normalized) {
        found = dev;
      }
    });
    return found;
  }

  async init(): Promise<void> {
    this.isDestroyed = false;
    await this.loadPersistedDevices();
    await this.ensureSocketReady();
    this.startPollingTimer();
  }

  /**
   * Lightweight socket initialization for one-shot senders (e.g. FormExtensionAbility)
   * without starting the background polling timer or reloading the full device pool.
   */
  async ensureUdpSocketForOneShot(): Promise<boolean> {
    this.isDestroyed = false;
    return await this.ensureSocketReady();
  }

  private async loadPersistedDevices(): Promise<void> {
    const saved: PersistedDeviceInfo[] = await StorageUtil.getInstance().loadDevices();
    for (let i: number = 0; i < saved.length; i++) {
      const dev: GreeDeviceModel = GreeDeviceModel.fromPersistedInfo(saved[i]);
      this.devicesByMac.set(dev.mac.toLowerCase(), dev);
    }
    this.notifyListeners();
  }

  private async ensureSocketReady(): Promise<boolean> {
    if (this.isDestroyed) {
      return false;
    }
    if (this.udpSocket !== null && this.socketReady) {
      return true;
    }
    try {
      await this.closeSocketInternal();
      const sock: socket.UDPSocket = socket.constructUDPSocketInstance();
      sock.on('message', this.onMessageBound);
      sock.on('error', this.onErrorBound);
      sock.on('close', this.onCloseBound);

      const bindAddr: socket.NetAddress = {
        address: '0.0.0.0',
        port: 0,
        family: 1
      };
      await sock.bind(bindAddr);

      const extraOpts: socket.UDPExtraOptions = {
        broadcast: true,
        receiveBufferSize: 65536,
        sendBufferSize: 65536
      };
      await sock.setExtraOptions(extraOpts);

      this.udpSocket = sock;
      this.socketReady = true;
      hilog.info(DOMAIN, TAG, 'UDP socket bound and broadcast enabled');
      return true;
    } catch (err) {
      hilog.error(DOMAIN, TAG, 'ensureSocketReady failed: %{public}s', String(err));
      this.socketReady = false;
      return false;
    }
  }

  private scheduleReconnect(): void {
    if (this.reconnecting || this.isDestroyed) {
      return;
    }
    this.reconnecting = true;
    setTimeout(() => {
      this.reconnecting = false;
      if (!this.isDestroyed) {
        this.ensureSocketReady().catch((err: Object) => {
          hilog.warn(DOMAIN, TAG, 'Reconnect attempt failed: %{public}s', String(err));
        });
      }
    }, 1000);
  }

  private async closeSocketInternal(): Promise<void> {
    if (this.udpSocket !== null) {
      const sock: socket.UDPSocket = this.udpSocket;
      this.udpSocket = null;
      this.socketReady = false;
      try {
        sock.off('message', this.onMessageBound);
        sock.off('error', this.onErrorBound);
        sock.off('close', this.onCloseBound);
        await sock.close();
      } catch (err) {
        hilog.warn(DOMAIN, TAG, 'closeSocketInternal ignored error: %{public}s', String(err));
      }
    }
  }

  private startPollingTimer(): void {
    if (this.pollTimerId !== -1) {
      clearInterval(this.pollTimerId);
    }
    this.pollTimerId = setInterval(() => {
      if (this.pollingPaused || this.isDestroyed) {
        return;
      }
      this.pollAllDevices().catch((err: Object) => {
        hilog.warn(DOMAIN, TAG, 'pollAllDevices error: %{public}s', String(err));
      });
    }, POLL_INTERVAL_MS);
  }

  pausePolling(): void {
    this.pollingPaused = true;
  }

  resumePolling(): void {
    this.pollingPaused = false;
    if (!this.isDestroyed && this.pollTimerId === -1) {
      this.startPollingTimer();
    }
  }

  async resetSocket(): Promise<void> {
    if (this.isDestroyed) {
      return;
    }
    this.activeWaiterByMac.forEach((waiter: ActiveCmdWaiter) => {
      clearTimeout(waiter.timerId);
      waiter.resolve(false);
    });
    this.activeWaiterByMac.clear();
    this.statusWaiters.forEach((list: PendingStatusWaiter[]) => {
      for (let i: number = 0; i < list.length; i++) {
        list[i].resolve(false);
      }
    });
    this.statusWaiters.clear();
    await this.closeSocketInternal();
    await this.ensureSocketReady();
  }

  async pollAllDevices(): Promise<void> {
    if (this.pollingPaused || NetworkMonitorUtil.isCellularNetwork()) {
      return;
    }
    const wifiInfo: WifiSubnetInfo = NetworkUtil.getWifiSubnetInfo();
    if (wifiInfo.localIp.length === 0) {
      return;
    }
    const now: number = Date.now();
    const targets: GreeDeviceModel[] = [];
    let changed: boolean = false;

    this.devicesByMac.forEach((dev: GreeDeviceModel) => {
      if (dev.mac.startsWith('manual_')) {
        return;
      }
      const sameSubnet: boolean = dev.ip.length > 0 &&
        NetworkUtil.isSameSubnet(wifiInfo.localIp, dev.ip, wifiInfo.netmask);

      if (dev.onlineChannel === GreeOnlineChannel.LAN) {
        const lanTimedOut: boolean = dev.lastLanSeenMs > 0 && now - dev.lastLanSeenMs > DEVICE_OFFLINE_THRESHOLD_MS;
        if (!sameSubnet || lanTimedOut) {
          dev.onlineChannel = dev.homeId.length > 0 ? GreeOnlineChannel.CLOUD : GreeOnlineChannel.OFFLINE;
          changed = true;
        }
      }

      if (sameSubnet && dev.key.length > 0 && dev.isBound) {
        if (this.lanPollFilter === null || this.lanPollFilter(dev.mac)) {
          targets.push(dev);
        }
      }
    });

    if (changed) {
      this.notifyListeners();
    }

    for (let i: number = 0; i < targets.length; i++) {
      await this.requestDeviceStatus(targets[i]);
    }
  }

  /**
   * Dual-broadcasts {"t":"scan"} to 255.255.255.255:7000 and the directed Wi-Fi subnet broadcast
   * (e.g. 192.168.x.255:7000), plus unicasts to known same-subnet device IPs.
   * Returns the MAC addresses of devices that actually replied within `waitWindowMs`.
   */
  async scanLanDevices(waitWindowMs: number = 850): Promise<string[]> {
    if (NetworkMonitorUtil.isCellularNetwork()) {
      return [];
    }
    const ready: boolean = await this.ensureSocketReady();
    if (!ready) {
      return [];
    }

    const targets: string[] = NetworkUtil.getDiscoveryBroadcastTargets();
    const wifiInfo: WifiSubnetInfo = NetworkUtil.getWifiSubnetInfo();
    const scanPack: GreeScanPack = { t: 'scan' };
    const payload: string = JSON.stringify(scanPack);

    // Also probe cached same-subnet device IPs directly in case router blocks UDP broadcast
    const allTargets: string[] = [];
    for (let i: number = 0; i < targets.length; i++) {
      allTargets.push(targets[i]);
    }
    this.devicesByMac.forEach((dev: GreeDeviceModel) => {
      if (dev.ip.length > 0 &&
        !dev.mac.startsWith('manual_') &&
        (wifiInfo.localIp.length === 0 || NetworkUtil.isSameSubnet(wifiInfo.localIp, dev.ip, wifiInfo.netmask)) &&
        allTargets.indexOf(dev.ip) < 0) {
        allTargets.push(dev.ip);
      }
    });

    const foundSet: Set<string> = new Set<string>();
    this.discoveredMacsDuringScan = foundSet;
    try {
      for (let round: number = 0; round < SCAN_RETRY_COUNT; round++) {
        for (let i: number = 0; i < allTargets.length; i++) {
          await this.sendRawUdp(payload, allTargets[i], GREE_UDP_PORT);
        }
        if (round + 1 < SCAN_RETRY_COUNT) {
          await this.delayMs(200);
        }
      }
      if (waitWindowMs > 0) {
        await this.delayMs(waitWindowMs);
      }
    } finally {
      if (this.discoveredMacsDuringScan === foundSet) {
        this.discoveredMacsDuringScan = null;
      }
    }

    const discovered: string[] = [];
    foundSet.forEach((mac: string) => {
      discovered.push(mac);
    });
    return discovered;
  }

  /**
   * Sends unicast {"t":"scan"} directly to an AC IP on port 7000 and waits briefly for discovery.
   */
  async addOrProbeDeviceByIp(ip: string, customName?: string): Promise<ManualIpProbeResult> {
    const cleanIp: string = ip.trim();
    if (!NetworkUtil.isValidIpv4(cleanIp)) {
      return {
        device: null,
        responded: false,
        message: UserMessageUtil.ERR_INVALID_ADDRESS
      };
    }

    await this.ensureSocketReady();
    const scanPack: GreeScanPack = { t: 'scan' };
    const payload: string = JSON.stringify(scanPack);

    // Remember pending manual name so dev response can inherit custom name if desired
    await this.sendRawUdp(payload, cleanIp, GREE_UDP_PORT);
    await this.delayMs(200);
    await this.sendRawUdp(payload, cleanIp, GREE_UDP_PORT);
    await this.delayMs(1100);

    let matched: GreeDeviceModel | null = null;
    this.devicesByMac.forEach((dev: GreeDeviceModel) => {
      if (dev.ip === cleanIp && !dev.mac.startsWith('manual_')) {
        matched = dev;
      }
    });

    if (matched !== null) {
      const resolvedDevice: GreeDeviceModel = matched;
      if (customName !== undefined && customName.trim().length > 0) {
        resolvedDevice.name = customName.trim();
        await StorageUtil.getInstance().upsertDevice(resolvedDevice.toPersistedInfo());
      }
      this.notifyListeners();
      return {
        device: resolvedDevice,
        responded: true,
        message: `已添加 ${resolvedDevice.name}`
      };
    }

    // Create a manual IP entry so user can retry probing when device is reachable
    const manualMac: string = `manual_${cleanIp.replace(/\./g, '_')}`;
    const displayName: string = customName !== undefined && customName.trim().length > 0
      ? customName.trim()
      : '手动空调';
    const placeholder: GreeDeviceModel = new GreeDeviceModel(manualMac, displayName);
    placeholder.ip = cleanIp;
    placeholder.port = GREE_UDP_PORT;
    placeholder.onlineChannel = GreeOnlineChannel.OFFLINE;
    this.devicesByMac.set(manualMac.toLowerCase(), placeholder);
    await StorageUtil.getInstance().upsertDevice(placeholder.toPersistedInfo());
    this.notifyListeners();

    return {
      device: placeholder,
      responded: false,
      message: UserMessageUtil.ERR_DEVICE_OFFLINE
    };
  }

  async sendBindRequest(device: GreeDeviceModel): Promise<void> {
    if (device.ip.length === 0 || device.mac.length === 0) {
      return;
    }
    const innerBind: GreeBindReqPack = {
      mac: device.mac,
      t: 'bind',
      uid: 0
    };
    const encrypted: string = await GreeCryptoUtil.encryptPack(JSON.stringify(innerBind), GREE_GENERIC_KEY);
    if (encrypted.length === 0) {
      return;
    }
    const outer: GreeOuterPack = {
      cid: GREE_APP_CID,
      i: 1,
      pack: encrypted,
      t: 'pack',
      tcid: device.mac,
      uid: 0
    };
    await this.sendRawUdp(JSON.stringify(outer), device.ip, device.port);
  }

  async requestDeviceStatus(device: GreeDeviceModel): Promise<boolean> {
    if (device.ip.length === 0 || device.key.length === 0) {
      return false;
    }
    const ready: boolean = await this.ensureSocketReady();
    if (!ready) {
      return false;
    }
    const statusReq: GreeStatusReqPack = {
      cols: GREE_STATUS_COLS,
      mac: device.mac,
      t: 'status'
    };
    const encrypted: string = await GreeCryptoUtil.encryptPack(JSON.stringify(statusReq), device.key);
    if (encrypted.length === 0) {
      return false;
    }
    const outer: GreeOuterPack = {
      cid: GREE_APP_CID,
      i: 0,
      pack: encrypted,
      t: 'pack',
      tcid: device.mac,
      uid: 0
    };
    return await this.sendRawUdp(JSON.stringify(outer), device.ip, device.port);
  }

  async requestDeviceStatusAwait(device: GreeDeviceModel, timeoutMs: number = 900): Promise<boolean> {
    if (device.ip.length === 0 || device.key.length === 0) {
      return false;
    }
    const ready: boolean = await this.ensureSocketReady();
    if (!ready) {
      return false;
    }
    const macKey: string = device.mac.toLowerCase();
    return await new Promise<boolean>((resolve: (ok: boolean) => void) => {
      let settled: boolean = false;
      const timerId: number = setTimeout(() => {
        if (settled) {
          return;
        }
        settled = true;
        this.removeStatusWaiter(macKey, waiter);
        resolve(false);
      }, timeoutMs);

      const waiter: PendingStatusWaiter = {
        resolve: (ok: boolean): void => {
          if (settled) {
            return;
          }
          settled = true;
          clearTimeout(timerId);
          resolve(ok);
        },
        timerId: timerId
      };

      const existing: PendingStatusWaiter[] | undefined = this.statusWaiters.get(macKey);
      if (existing !== undefined) {
        existing.push(waiter);
      } else {
        this.statusWaiters.set(macKey, [waiter]);
      }

      this.requestDeviceStatus(device).then((sent: boolean) => {
        if (!sent && !settled) {
          this.removeStatusWaiter(macKey, waiter);
          waiter.resolve(false);
        }
      }).catch(() => {
        if (!settled) {
          this.removeStatusWaiter(macKey, waiter);
          waiter.resolve(false);
        }
      });
    });
  }

  private removeStatusWaiter(macKey: string, target: PendingStatusWaiter): void {
    const list: PendingStatusWaiter[] | undefined = this.statusWaiters.get(macKey);
    if (list === undefined) {
      return;
    }
    const filtered: PendingStatusWaiter[] = list.filter((w: PendingStatusWaiter) => w !== target);
    if (filtered.length > 0) {
      this.statusWaiters.set(macKey, filtered);
    } else {
      this.statusWaiters.delete(macKey);
    }
  }

  private resolveStatusWaiters(macKey: string, ok: boolean): void {
    const list: PendingStatusWaiter[] | undefined = this.statusWaiters.get(macKey);
    if (list === undefined || list.length === 0) {
      return;
    }
    this.statusWaiters.delete(macKey);
    for (let i: number = 0; i < list.length; i++) {
      list[i].resolve(ok);
    }
  }

  /**
   * Queues a command per-device (`t === "cmd"`, outer `i: 0`, encrypted with device-specific `key`)
   * and waits for `t === "res"` acknowledgement with automatic retries on timeout.
   */
  sendCommand(
    device: GreeDeviceModel,
    opt: string[],
    p: number[],
    timeoutMs: number = CMD_TIMEOUT_MS,
    maxRetries: number = CMD_MAX_RETRIES
  ): Promise<boolean> {
    if (device.ip.length === 0 || device.key.length === 0 || opt.length === 0 || opt.length !== p.length) {
      return Promise.resolve(false);
    }
    const macKey: string = device.mac.toLowerCase();
    return new Promise<boolean>((resolve: (ok: boolean) => void) => {
      const item: PendingCmdItem = {
        mac: device.mac,
        ip: device.ip,
        port: device.port,
        key: device.key,
        opt: opt,
        p: p,
        timeoutMs: timeoutMs > 0 ? timeoutMs : CMD_TIMEOUT_MS,
        maxRetries: maxRetries >= 0 ? maxRetries : CMD_MAX_RETRIES,
        resolve: resolve
      };
      const queue: PendingCmdItem[] | undefined = this.cmdQueueByMac.get(macKey);
      if (queue !== undefined) {
        queue.push(item);
      } else {
        this.cmdQueueByMac.set(macKey, [item]);
      }
      if (!this.processingMacs.has(macKey)) {
        this.processDeviceCommandQueue(macKey).catch((err: Object) => {
          hilog.error(DOMAIN, TAG, 'processDeviceCommandQueue error: %{public}s', String(err));
        });
      }
    });
  }

  private async processDeviceCommandQueue(macKey: string): Promise<void> {
    this.processingMacs.add(macKey);
    try {
      while (!this.isDestroyed) {
        const queue: PendingCmdItem[] | undefined = this.cmdQueueByMac.get(macKey);
        if (queue === undefined || queue.length === 0) {
          this.cmdQueueByMac.delete(macKey);
          break;
        }
        const nextItem: PendingCmdItem | undefined = queue.shift();
        if (nextItem === undefined) {
          continue;
        }
        const ok: boolean = await this.executeCommandWithRetry(nextItem);
        nextItem.resolve(ok);
      }
    } finally {
      this.processingMacs.delete(macKey);
    }
  }

  private async executeCommandWithRetry(item: PendingCmdItem): Promise<boolean> {
    const ready: boolean = await this.ensureSocketReady();
    if (!ready) {
      return false;
    }

    const cmdInner: GreeCmdReqPack = {
      opt: item.opt,
      p: item.p,
      t: 'cmd'
    };
    const encrypted: string = await GreeCryptoUtil.encryptPack(JSON.stringify(cmdInner), item.key);
    if (encrypted.length === 0) {
      return false;
    }

    const outer: GreeOuterPack = {
      cid: GREE_APP_CID,
      i: 0,
      pack: encrypted,
      t: 'pack',
      tcid: item.mac,
      uid: 0
    };
    const payload: string = JSON.stringify(outer);
    const optKey: string = item.opt.join(',');

    for (let attempt: number = 0; attempt <= item.maxRetries; attempt++) {
      const acked: boolean = await this.sendAndAwaitAck(
        item.mac,
        optKey,
        payload,
        item.ip,
        item.port,
        item.timeoutMs
      );
      if (acked) {
        return true;
      }
      if (attempt < item.maxRetries) {
        hilog.warn(DOMAIN, TAG, 'Command timeout for %{public}s [%{public}s], retrying (%{public}d)',
          item.mac, optKey, attempt + 1);
      }
    }
    return false;
  }

  private sendAndAwaitAck(
    mac: string,
    optKey: string,
    payload: string,
    ip: string,
    port: number,
    timeoutMs: number
  ): Promise<boolean> {
    const macKey: string = mac.toLowerCase();
    return new Promise<boolean>((resolve: (ok: boolean) => void) => {
      const prevWaiter: ActiveCmdWaiter | undefined = this.activeWaiterByMac.get(macKey);
      if (prevWaiter !== undefined) {
        clearTimeout(prevWaiter.timerId);
        this.activeWaiterByMac.delete(macKey);
        prevWaiter.resolve(false);
      }

      const timerId: number = setTimeout(() => {
        const current: ActiveCmdWaiter | undefined = this.activeWaiterByMac.get(macKey);
        if (current !== undefined && current.timerId === timerId) {
          this.activeWaiterByMac.delete(macKey);
          resolve(false);
        }
      }, timeoutMs);

      this.activeWaiterByMac.set(macKey, {
        mac: macKey,
        optKey: optKey,
        resolve: resolve,
        timerId: timerId
      });

      this.sendRawUdp(payload, ip, port).then((sent: boolean) => {
        const current: ActiveCmdWaiter | undefined = this.activeWaiterByMac.get(macKey);
        if (!sent && current !== undefined && current.timerId === timerId) {
          clearTimeout(timerId);
          this.activeWaiterByMac.delete(macKey);
          resolve(false);
        }
      }).catch(() => {
        const current: ActiveCmdWaiter | undefined = this.activeWaiterByMac.get(macKey);
        if (current !== undefined && current.timerId === timerId) {
          clearTimeout(timerId);
          this.activeWaiterByMac.delete(macKey);
          resolve(false);
        }
      });
    });
  }

  private async sendRawUdp(jsonPayload: string, ip: string, port: number): Promise<boolean> {
    if (this.udpSocket === null || !this.socketReady) {
      return false;
    }
    try {
      const targetAddr: socket.NetAddress = {
        address: ip,
        port: port,
        family: 1
      };
      const bytes: Uint8Array = GreeCryptoUtil.utf8ToBytes(jsonPayload);
      const sendOpts: socket.UDPSendOptions = {
        data: bytes.buffer,
        address: targetAddr
      };
      await this.udpSocket.send(sendOpts);
      return true;
    } catch (err) {
      hilog.warn(DOMAIN, TAG, 'sendRawUdp to %{public}s failed: %{public}s', ip, String(err));
      return false;
    }
  }

  private async handleUdpMessage(info: socket.SocketMessageInfo): Promise<void> {
    const rawBytes: Uint8Array = new Uint8Array(info.message);
    const rawText: string = GreeCryptoUtil.bytesToUtf8(rawBytes).trim();
    if (rawText.length === 0) {
      return;
    }

    let outer: GreeOuterPack | null = null;
    try {
      outer = JSON.parse(rawText) as GreeOuterPack;
    } catch (err) {
      hilog.warn(DOMAIN, TAG, 'Invalid JSON from %{public}s', info.remoteInfo.address);
      return;
    }

    if (outer === null || outer.t !== 'pack' || typeof outer.pack !== 'string' || outer.pack.length === 0) {
      return;
    }

    const senderIp: string = info.remoteInfo.address;
    const senderPort: number = info.remoteInfo.port > 0 ? info.remoteInfo.port : GREE_UDP_PORT;
    const matchedDev: GreeDeviceModel | null = this.findDeviceByTcidOrIp(outer.tcid, senderIp);

    const plainJson: string = await this.decryptOuterPack(outer, matchedDev);
    if (plainJson.length === 0) {
      return;
    }

    let probe: GreeInnerTypeProbe | null = null;
    try {
      probe = JSON.parse(plainJson) as GreeInnerTypeProbe;
    } catch (err) {
      hilog.warn(DOMAIN, TAG, 'Failed to parse decrypted inner JSON from %{public}s', senderIp);
      return;
    }
    if (probe === null || typeof probe.t !== 'string') {
      return;
    }

    switch (probe.t) {
      case 'dev':
        await this.onDevDiscovered(JSON.parse(plainJson) as GreeDevPack, senderIp, senderPort);
        break;
      case 'bindok':
        await this.onBindOk(JSON.parse(plainJson) as GreeBindOkPack, senderIp, senderPort);
        break;
      case 'dat':
        await this.onStatusData(JSON.parse(plainJson) as GreeDatPack, outer.tcid, senderIp);
        break;
      case 'res':
        await this.onCmdResponse(JSON.parse(plainJson) as GreeResPack, outer.tcid, senderIp);
        break;
      default:
        break;
    }
  }

  private async decryptOuterPack(outer: GreeOuterPack, device: GreeDeviceModel | null): Promise<string> {
    const hasDeviceKey: boolean = device !== null && device.key.length > 0;
    const hasTag: boolean = outer.tag !== undefined && outer.tag.length > 0;

    if (hasTag && outer.tag !== undefined) {
      if (outer.i === 0 && hasDeviceKey && device !== null) {
        const gcmDev: string = await GreeCryptoUtil.decryptPackGcm(outer.pack, outer.tag, device.key);
        if (gcmDev.length > 0) {
          return gcmDev;
        }
      }
      const gcmGeneric: string = await GreeCryptoUtil.decryptPackGcm(outer.pack, outer.tag, GREE_LOCAL_GCM_KEY);
      if (gcmGeneric.length > 0) {
        return gcmGeneric;
      }
      if (hasDeviceKey && device !== null) {
        return await GreeCryptoUtil.decryptPackGcm(outer.pack, outer.tag, device.key);
      }
      return '';
    }

    if (outer.i === 0 && hasDeviceKey && device !== null) {
      const decryptedWithDevKey: string = await GreeCryptoUtil.decryptPack(outer.pack, device.key);
      if (decryptedWithDevKey.length > 0) {
        return decryptedWithDevKey;
      }
      return await GreeCryptoUtil.decryptPack(outer.pack, GREE_GENERIC_KEY);
    }

    const decryptedWithGeneric: string = await GreeCryptoUtil.decryptPack(outer.pack, GREE_GENERIC_KEY);
    if (decryptedWithGeneric.length > 0) {
      return decryptedWithGeneric;
    }
    if (hasDeviceKey && device !== null) {
      return await GreeCryptoUtil.decryptPack(outer.pack, device.key);
    }
    return '';
  }

  private findDeviceByTcidOrIp(tcid: string | undefined, ip: string): GreeDeviceModel | null {
    if (tcid !== undefined && tcid.length > 0) {
      const byMac: GreeDeviceModel | null = this.getDeviceByMac(tcid);
      if (byMac !== null) {
        return byMac;
      }
    }
    let foundByIp: GreeDeviceModel | null = null;
    this.devicesByMac.forEach((dev: GreeDeviceModel) => {
      if (dev.ip === ip && !dev.mac.startsWith('manual_')) {
        foundByIp = dev;
      }
    });
    return foundByIp;
  }

  private async onDevDiscovered(devPack: GreeDevPack, ip: string, port: number): Promise<void> {
    if (typeof devPack.mac !== 'string' || devPack.mac.length === 0) {
      return;
    }
    const macKey: string = devPack.mac.toLowerCase();

    // Remove placeholder manual_<ip> entry if real MAC just answered from that IP
    const manualPlaceholderKey: string = `manual_${ip.replace(/\./g, '_')}`;
    let inheritedName: string = '';
    const existingPlaceholder: GreeDeviceModel | undefined = this.devicesByMac.get(manualPlaceholderKey);
    if (existingPlaceholder !== undefined) {
      inheritedName = existingPlaceholder.name;
      this.devicesByMac.delete(manualPlaceholderKey);
      await StorageUtil.getInstance().removeDevice(existingPlaceholder.mac);
    }

    let device: GreeDeviceModel | null = this.getDeviceByMac(macKey);
    if (device === null) {
      const devName: string = devPack.name !== undefined && devPack.name.length > 0
        ? devPack.name
        : (inheritedName.length > 0 && !inheritedName.startsWith('手动空调') ? inheritedName : `Gree ${devPack.mac.slice(-4)}`);
      device = new GreeDeviceModel(devPack.mac, devName);
      this.devicesByMac.set(macKey, device);
    } else if (devPack.name !== undefined && devPack.name.length > 0 && device.name.startsWith('Gree ')) {
      device.name = devPack.name;
    }

    const nowMs: number = Date.now();
    device.ip = ip;
    device.port = port;
    device.brand = devPack.brand !== undefined && devPack.brand.length > 0 ? devPack.brand : device.brand;
    device.model = devPack.model !== undefined && devPack.model.length > 0 ? devPack.model : device.model;
    device.ver = devPack.ver !== undefined && devPack.ver.length > 0 ? devPack.ver : device.ver;
    device.lastSeenMs = nowMs;
    device.lastLanSeenMs = nowMs;
    device.onlineChannel = GreeOnlineChannel.LAN;
    if (this.discoveredMacsDuringScan !== null) {
      this.discoveredMacsDuringScan.add(devPack.mac);
    }
    this.notifyLanConfirmed(device.mac);

    await StorageUtil.getInstance().upsertDevice(device.toPersistedInfo());
    this.notifyListeners();

    if (!device.isBound || device.key.length === 0) {
      await this.sendBindRequest(device);
    } else {
      await this.requestDeviceStatus(device);
    }
  }

  private async onBindOk(bindPack: GreeBindOkPack, ip: string, port: number): Promise<void> {
    if (typeof bindPack.mac !== 'string' || typeof bindPack.key !== 'string' || bindPack.key.length === 0) {
      return;
    }
    const macKey: string = bindPack.mac.toLowerCase();
    let device: GreeDeviceModel | null = this.getDeviceByMac(macKey);
    if (device === null) {
      device = new GreeDeviceModel(bindPack.mac, `Gree ${bindPack.mac.slice(-4)}`);
      this.devicesByMac.set(macKey, device);
    }
    const nowMs: number = Date.now();
    device.ip = ip;
    device.port = port;
    device.key = bindPack.key;
    device.isBound = true;
    device.lastSeenMs = nowMs;
    device.lastLanSeenMs = nowMs;
    device.onlineChannel = GreeOnlineChannel.LAN;
    this.notifyLanConfirmed(device.mac);

    await StorageUtil.getInstance().upsertDevice(device.toPersistedInfo());
    this.notifyListeners();
    hilog.info(DOMAIN, TAG, 'Device bound and AES key persisted: %{public}s', device.mac);

    await this.requestDeviceStatus(device);
  }

  private async onStatusData(datPack: GreeDatPack, tcid: string | undefined, ip: string): Promise<void> {
    const targetMac: string | undefined = datPack.mac !== undefined && datPack.mac.length > 0 ? datPack.mac : tcid;
    const device: GreeDeviceModel | null = this.findDeviceByTcidOrIp(targetMac, ip);
    if (device === null) {
      return;
    }
    if (!device.isWithinControlProtectionWindow(2000) &&
      Array.isArray(datPack.cols) && Array.isArray(datPack.dat)) {
      device.applyStatusArrays(datPack.cols, datPack.dat);
    }
    const nowMs: number = Date.now();
    device.ip = ip;
    device.lastSeenMs = nowMs;
    device.lastLanSeenMs = nowMs;
    device.onlineChannel = GreeOnlineChannel.LAN;
    this.notifyLanConfirmed(device.mac);
    await StorageUtil.getInstance().upsertDevice(device.toPersistedInfo());
    this.resolveStatusWaiters(device.mac.toLowerCase(), true);
    this.notifyListeners();
  }

  private async onCmdResponse(resPack: GreeResPack, tcid: string | undefined, ip: string): Promise<void> {
    const device: GreeDeviceModel | null = this.findDeviceByTcidOrIp(tcid, ip);
    if (device !== null) {
      const values: number[] = resPack.val !== undefined ? resPack.val : (resPack.p !== undefined ? resPack.p : []);
      if (Array.isArray(resPack.opt) && values.length > 0) {
        device.applyStatusArrays(resPack.opt, values);
      }
      const nowMs: number = Date.now();
      device.ip = ip;
      device.lastSeenMs = nowMs;
      device.lastLanSeenMs = nowMs;
      device.onlineChannel = GreeOnlineChannel.LAN;
      this.notifyLanConfirmed(device.mac);
      await StorageUtil.getInstance().upsertDevice(device.toPersistedInfo());
      this.notifyListeners();
    }

    const resolvedMacKey: string = device !== null
      ? device.mac.toLowerCase()
      : (tcid !== undefined ? tcid.toLowerCase() : '');
    if (resolvedMacKey.length > 0) {
      const waiter: ActiveCmdWaiter | undefined = this.activeWaiterByMac.get(resolvedMacKey);
      if (waiter !== undefined) {
        this.activeWaiterByMac.delete(resolvedMacKey);
        clearTimeout(waiter.timerId);
        waiter.resolve(true);
      }
    }
  }

  /**
   * Merges devices and keys fetched from Overseas Gree+ Cloud into the local device pool,
   * enabling zero-latency LAN UDP direct control whenever on the same Wi-Fi network.
   */
  async mergeCloudDevices(
    cloudDevs: GreeCloudDeviceDto[],
    countryCode: string,
    apiBaseUrl: string
  ): Promise<number> {
    let mergedCount: number = 0;
    for (let i: number = 0; i < cloudDevs.length; i++) {
      const dto: GreeCloudDeviceDto = cloudDevs[i];
      if (dto.mac.length === 0) {
        continue;
      }
      const macKey: string = dto.mac.toLowerCase();
      let device: GreeDeviceModel | null = this.getDeviceByMac(macKey);
      if (device === null) {
        device = new GreeDeviceModel(dto.mac, dto.name);
        this.devicesByMac.set(macKey, device);
      } else if (dto.name.length > 0) {
        device.name = dto.name;
      }

      if (dto.brand !== undefined && dto.brand.length > 0) {
        device.brand = dto.brand;
      }
      if (dto.model !== undefined && dto.model.length > 0) {
        device.model = dto.model;
      }
      if (dto.ver !== undefined && dto.ver.length > 0) {
        device.ver = dto.ver;
      }
      if (dto.parentMac !== undefined && dto.parentMac.length > 0) {
        device.parentMac = dto.parentMac;
      }
      if (dto.key !== undefined && dto.key.length > 0) {
        device.key = dto.key;
        device.isBound = true;
      }
      if (dto.ip !== undefined && dto.ip.length > 0 && device.ip.length === 0) {
        device.ip = dto.ip;
      }
      if (dto.homeId !== undefined && dto.homeId.length > 0) {
        device.homeId = dto.homeId;
      }
      device.countryCode = countryCode;
      device.apiBaseUrl = apiBaseUrl;
      if (dto.mqttHost !== undefined && dto.mqttHost.length > 0) {
        device.mqttHost = dto.mqttHost;
      }
      if (dto.mqttPort !== undefined && dto.mqttPort > 0) {
        device.mqttPort = dto.mqttPort;
      }

      if (device.onlineChannel !== GreeOnlineChannel.LAN) {
        device.onlineChannel = dto.online === 1 || device.homeId.length > 0
          ? GreeOnlineChannel.CLOUD
          : GreeOnlineChannel.OFFLINE;
      }

      await StorageUtil.getInstance().upsertDevice(device.toPersistedInfo());
      mergedCount++;
    }

    this.notifyListeners();
    // Non-blocking LAN probe to upgrade synced cloud devices into LAN direct mode if on same Wi-Fi
    if (!NetworkMonitorUtil.isCellularNetwork()) {
      this.scanLanDevices(0).catch(() => {});
    }
    return mergedCount;
  }

  async upsertLocalDevice(device: GreeDeviceModel): Promise<void> {
    this.devicesByMac.set(device.mac.toLowerCase(), device);
    await StorageUtil.getInstance().upsertDevice(device.toPersistedInfo());
    this.notifyListeners();
  }

  async removeDevice(mac: string): Promise<void> {
    this.devicesByMac.delete(mac.toLowerCase());
    await StorageUtil.getInstance().removeDevice(mac);
    this.notifyListeners();
  }

  private delayMs(ms: number): Promise<void> {
    return new Promise<void>((resolve: () => void) => {
      setTimeout(() => {
        resolve();
      }, ms);
    });
  }

  async destroy(): Promise<void> {
    this.isDestroyed = true;
    if (this.pollTimerId !== -1) {
      clearInterval(this.pollTimerId);
      this.pollTimerId = -1;
    }
    this.activeWaiterByMac.forEach((waiter: ActiveCmdWaiter) => {
      clearTimeout(waiter.timerId);
      waiter.resolve(false);
    });
    this.activeWaiterByMac.clear();
    this.cmdQueueByMac.forEach((queue: PendingCmdItem[]) => {
      while (queue.length > 0) {
        const pending: PendingCmdItem | undefined = queue.shift();
        if (pending !== undefined) {
          pending.resolve(false);
        }
      }
    });
    this.cmdQueueByMac.clear();
    this.processingMacs.clear();
    this.statusWaiters.forEach((list: PendingStatusWaiter[]) => {
      for (let i: number = 0; i < list.length; i++) {
        list[i].resolve(false);
      }
    });
    this.statusWaiters.clear();
    await this.closeSocketInternal();
    hilog.info(DOMAIN, TAG, 'GreeLocalService destroyed');
  }
}
