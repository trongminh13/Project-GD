/**
 * Shared safe storage wrapper for WebView and Web iframe games.
 * Pure TypeScript / DOM (0% Three.js), compatible with TypeScript 5.8+.
 *
 * - Wraps all storage access in try/catch (private mode / SecurityError / QuotaExceededError).
 * - Falls back to an in-memory Map when `localStorage` is unavailable or blocked.
 * - Namespaces keys as `${namespace}:${key}` unless `raw` option is set for legacy keys.
 */

export interface StorageBackend {
  getItem(key: string): string | null;
  setItem(key: string, value: string): void;
  removeItem(key: string): void;
}

export interface StorageKeyOptions {
  raw?: boolean;
}

export interface GameStorage {
  get(key: string, options?: StorageKeyOptions): string | null;
  set(key: string, value: string, options?: StorageKeyOptions): boolean;
  remove(key: string, options?: StorageKeyOptions): void;
  getBoolean(key: string, fallback?: boolean, options?: StorageKeyOptions): boolean;
  setBoolean(key: string, value: boolean, options?: StorageKeyOptions): boolean;
  getJson<T>(key: string, fallback: T, options?: StorageKeyOptions): T;
  setJson(key: string, value: unknown, options?: StorageKeyOptions): boolean;
}

function getDefaultBackend(): StorageBackend | undefined {
  if (typeof window === 'undefined') return undefined;
  try {
    return window.localStorage;
  } catch {
    return undefined;
  }
}

export function createStorage(namespace: string, backend?: StorageBackend): GameStorage {
  const memory = new Map<string, string>();
  const prefix = namespace.trim();

  const resolveKey = (key: string, options?: StorageKeyOptions): string => {
    if (options?.raw || prefix.length === 0) return key;
    return `${prefix}:${key}`;
  };

  const getBackend = (): StorageBackend | undefined => backend ?? getDefaultBackend();

  const storage: GameStorage = {
    get(key: string, options?: StorageKeyOptions): string | null {
      const fullKey = resolveKey(key, options);
      const target = getBackend();
      if (target) {
        try {
          const val = target.getItem(fullKey);
          if (val !== null) return val;
        } catch {
          // Fall through to in-memory fallback.
        }
      }
      return memory.has(fullKey) ? (memory.get(fullKey) ?? null) : null;
    },

    set(key: string, value: string, options?: StorageKeyOptions): boolean {
      const fullKey = resolveKey(key, options);
      const target = getBackend();
      if (target) {
        try {
          target.setItem(fullKey, value);
          memory.delete(fullKey);
          return true;
        } catch {
          // Persist in memory so session stays consistent.
        }
      }
      memory.set(fullKey, value);
      return false;
    },

    remove(key: string, options?: StorageKeyOptions): void {
      const fullKey = resolveKey(key, options);
      memory.delete(fullKey);
      const target = getBackend();
      if (target) {
        try {
          target.removeItem(fullKey);
        } catch {
          // Ignore removal errors on blocked storage.
        }
      }
    },

    getBoolean(key: string, fallback = false, options?: StorageKeyOptions): boolean {
      const raw = storage.get(key, options);
      if (raw === null) return fallback;
      if (raw === '1' || raw === 'true') return true;
      if (raw === '0' || raw === 'false') return false;
      return fallback;
    },

    setBoolean(key: string, value: boolean, options?: StorageKeyOptions): boolean {
      return storage.set(key, value ? '1' : '0', options);
    },

    getJson<T>(key: string, fallback: T, options?: StorageKeyOptions): T {
      const raw = storage.get(key, options);
      if (raw === null) return fallback;
      try {
        return JSON.parse(raw) as T;
      } catch {
        return fallback;
      }
    },

    setJson(key: string, value: unknown, options?: StorageKeyOptions): boolean {
      try {
        return storage.set(key, JSON.stringify(value), options);
      } catch {
        return false;
      }
    },
  };

  return storage;
}
