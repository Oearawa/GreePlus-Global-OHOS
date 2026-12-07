/**
 * Translates internal network, protocol, and backend errors into concise,
 * user-friendly Chinese messages without exposing technical or engineering terms.
 */
export class UserMessageUtil {
  static readonly ERR_TIMEOUT: string = '网络连接超时，请检查网络后重试';
  static readonly ERR_NETWORK_OFFLINE: string = '当前网络不可用，请检查网络连接';
  static readonly ERR_BAD_CREDENTIALS: string = '账号或密码不正确，请重新输入';
  static readonly ERR_ACCOUNT_REGION: string = '未找到该账号，请核对所选国家/地区与账号信息';
  static readonly ERR_SESSION_EXPIRED: string = '登录已过期，请重新登录';
  static readonly ERR_DEVICE_OFFLINE: string = '空调暂无响应，请稍后重试';
  static readonly ERR_DEVICE_UNAUTH: string = '该空调尚未完成授权，请先同步账号或重新查找设备';
  static readonly ERR_LAN_NOT_FOUND: string = '附近未发现可用空调，请确认手机与空调连接同一 Wi-Fi';
  static readonly ERR_INVALID_ADDRESS: string = '请输入正确的设备网络地址';
  static readonly ERR_FALLBACK: string = '操作未能完成，请稍后重试';

  static toUserMessage(rawMessage: string, fallback: string = UserMessageUtil.ERR_FALLBACK): string {
    const clean: string = rawMessage.trim();
    if (clean.length === 0) {
      return fallback;
    }

    const lower: string = clean.toLowerCase();
    if (lower.includes('411') || clean.includes('密码') || clean.includes('账号不存在') || clean.includes('不正确')) {
      return UserMessageUtil.ERR_BAD_CREDENTIALS;
    }
    if (clean.includes('未找到该账号') || clean.includes('所属区域')) {
      return UserMessageUtil.ERR_ACCOUNT_REGION;
    }
    if (
      clean.includes('过期') ||
      clean.includes('重新登录') ||
      clean.includes('鉴权') ||
      lower.includes('401') ||
      lower.includes('403') ||
      lower.includes('token') ||
      lower.includes('auth')
    ) {
      return UserMessageUtil.ERR_SESSION_EXPIRED;
    }
    if (clean.includes('授权') || clean.includes('密钥') || lower.includes('key')) {
      return UserMessageUtil.ERR_DEVICE_UNAUTH;
    }
    if (clean.includes('网络地址') || lower.includes('ipv4')) {
      return UserMessageUtil.ERR_INVALID_ADDRESS;
    }
    if (clean.includes('附近未发现') || clean.includes('同一 wi-fi')) {
      return UserMessageUtil.ERR_LAN_NOT_FOUND;
    }
    if (clean.includes('超时') || lower.includes('timeout') || lower.includes('timed out') || lower.includes('2300028')) {
      return UserMessageUtil.ERR_TIMEOUT;
    }
    if (
      clean.includes('离线') ||
      clean.includes('暂无响应') ||
      clean.includes('未收到') ||
      lower.includes('queryonline')
    ) {
      return UserMessageUtil.ERR_DEVICE_OFFLINE;
    }
    if (
      clean.includes('无法连接') ||
      clean.includes('网络') ||
      clean.includes('断开') ||
      lower.includes('dns') ||
      lower.includes('socket') ||
      lower.includes('mqtt') ||
      lower.includes('tls') ||
      lower.includes('tcp') ||
      lower.includes('http') ||
      lower.includes('reset') ||
      lower.includes('closed') ||
      lower.includes('eof') ||
      lower.includes('2300006') ||
      lower.includes('2300007') ||
      lower.includes('2300056')
    ) {
      return UserMessageUtil.ERR_NETWORK_OFFLINE;
    }

    // Never pass raw code, object strings, URLs, or protocol abbreviations through to the UI
    if (
      clean.includes('[') ||
      clean.includes('http') ||
      clean.includes('object') ||
      clean.includes('=') ||
      lower.includes('error') ||
      lower.includes('json') ||
      lower.includes('aes') ||
      lower.includes('md5') ||
      lower.includes('uid')
    ) {
      return fallback;
    }

    return clean;
  }
}
