import { relationalStore, ValuesBucket } from '@kit.ArkData';
import { common } from '@kit.AbilityKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { LocalTrackedRecord } from '../model/BangumiModels';
import { PreferencesStore, PrefKeys } from './PreferencesStore';

const LOG_DOMAIN: number = 0x0B60;
const LOG_TAG: string = 'BgmLocalDb';
const DB_NAME: string = 'bangumi_hmos.db';
const DB_VERSION: number = 2;

const TABLE_RESPONSE_CACHE_META: string = 'response_cache_meta';
const TABLE_ORIGINAL_IMAGE_META: string = 'original_image_meta';
const TABLE_LOCAL_TRACKED: string = 'local_tracked';
const TABLE_SEARCH_HISTORY: string = 'search_history';

interface LegacyLocalTrackedRaw {
  subjectId?: number;
  subjectType?: number;
  name?: string;
  nameCn?: string;
  coverUrl?: string;
  totalEpisodes?: number;
  watchedEpIds?: number[];
  wishEpIds?: number[];
  droppedEpIds?: number[];
  updatedAt?: number;
}

export class CacheMetaRecord {
  cacheKey: string = '';
  fileName: string = '';
  sizeBytes: number = 0;
  updatedAt: number = 0;
  lastAccessAt: number = 0;

  constructor(
    cacheKey: string = '',
    fileName: string = '',
    sizeBytes: number = 0,
    updatedAt: number = 0,
    lastAccessAt: number = 0
  ) {
    this.cacheKey = cacheKey;
    this.fileName = fileName;
    this.sizeBytes = sizeBytes;
    this.updatedAt = updatedAt;
    this.lastAccessAt = lastAccessAt;
  }
}

export class OriginalImageMetaRecord {
  cacheKey: string = '';
  fileName: string = '';
  sizeBytes: number = 0;
  createdAt: number = 0;
  lastAccessAt: number = 0;

  constructor(
    cacheKey: string = '',
    fileName: string = '',
    sizeBytes: number = 0,
    createdAt: number = 0,
    lastAccessAt: number = 0
  ) {
    this.cacheKey = cacheKey;
    this.fileName = fileName;
    this.sizeBytes = sizeBytes;
    this.createdAt = createdAt;
    this.lastAccessAt = lastAccessAt;
  }
}

export class CacheMetaStats {
  entryCount: number = 0;
  totalBytes: number = 0;

  constructor(entryCount: number = 0, totalBytes: number = 0) {
    this.entryCount = entryCount;
    this.totalBytes = totalBytes;
  }
}

export class LocalDatabase {
  private static store: relationalStore.RdbStore | null = null;
  private static initPromise: Promise<boolean> | null = null;
  private static writeQueue: Promise<void> = Promise.resolve();
  private static didMigrateLegacy: boolean = false;

  static init(context: common.UIAbilityContext): Promise<boolean> {
    if (LocalDatabase.initPromise !== null) {
      return LocalDatabase.initPromise;
    }
    LocalDatabase.initPromise = LocalDatabase.openAndMigrate(context);
    return LocalDatabase.initPromise;
  }

  static hasMigratedLegacyData(): boolean {
    return LocalDatabase.didMigrateLegacy;
  }

  static async ensureReady(): Promise<boolean> {
    if (LocalDatabase.store !== null) {
      return true;
    }
    if (LocalDatabase.initPromise !== null) {
      return await LocalDatabase.initPromise;
    }
    return false;
  }

  private static enqueueWrite(task: () => Promise<void>): Promise<void> {
    const next: Promise<void> = LocalDatabase.writeQueue.then(async () => {
      try {
        await task();
      } catch (error) {
        const err: BusinessError = error as BusinessError;
        hilog.warn(LOG_DOMAIN, LOG_TAG, 'Write task failed: %{public}s', err.message ?? '');
      }
    });
    LocalDatabase.writeQueue = next;
    return next;
  }

  private static async openAndMigrate(context: common.UIAbilityContext): Promise<boolean> {
    try {
      const config: relationalStore.StoreConfig = {
        name: DB_NAME,
        securityLevel: relationalStore.SecurityLevel.S1,
        encrypt: false
      };
      const db: relationalStore.RdbStore = await relationalStore.getRdbStore(context, config);
      LocalDatabase.store = db;
      await LocalDatabase.applySchemaMigrations(db);
      await LocalDatabase.migrateLegacyPreferencesIfNeeded(db);
      return true;
    } catch (error) {
      const err: BusinessError = error as BusinessError;
      hilog.error(LOG_DOMAIN, LOG_TAG, 'Failed to open RdbStore: %{public}s', err.message ?? '');
      LocalDatabase.store = null;
      return false;
    }
  }

  private static async applySchemaMigrations(db: relationalStore.RdbStore): Promise<void> {
    const currentVersion: number = db.version;
    if (currentVersion >= DB_VERSION) {
      return;
    }
    try {
      db.beginTransaction();
      if (currentVersion < 1) {
        await db.executeSql(
          `CREATE TABLE IF NOT EXISTS ${TABLE_RESPONSE_CACHE_META} (` +
            'cache_key TEXT PRIMARY KEY NOT NULL, ' +
            'file_name TEXT NOT NULL, ' +
            'size_bytes INTEGER NOT NULL, ' +
            'updated_at INTEGER NOT NULL, ' +
            'last_access_at INTEGER NOT NULL' +
            ')'
        );
        await db.executeSql(
          `CREATE INDEX IF NOT EXISTS idx_resp_meta_access ON ${TABLE_RESPONSE_CACHE_META}(last_access_at)`
        );
        await db.executeSql(
          `CREATE INDEX IF NOT EXISTS idx_resp_meta_updated ON ${TABLE_RESPONSE_CACHE_META}(updated_at)`
        );
        await db.executeSql(
          `CREATE TABLE IF NOT EXISTS ${TABLE_LOCAL_TRACKED} (` +
            'subject_id INTEGER PRIMARY KEY NOT NULL, ' +
            'subject_type INTEGER NOT NULL, ' +
            'name TEXT NOT NULL, ' +
            'name_cn TEXT NOT NULL, ' +
            'cover_url TEXT NOT NULL, ' +
            'total_episodes INTEGER NOT NULL, ' +
            'watched_ep_ids TEXT NOT NULL, ' +
            'wish_ep_ids TEXT NOT NULL, ' +
            'dropped_ep_ids TEXT NOT NULL, ' +
            'updated_at INTEGER NOT NULL' +
            ')'
        );
        await db.executeSql(
          `CREATE INDEX IF NOT EXISTS idx_local_tracked_updated ON ${TABLE_LOCAL_TRACKED}(updated_at DESC)`
        );
        await db.executeSql(
          `CREATE TABLE IF NOT EXISTS ${TABLE_SEARCH_HISTORY} (` +
            'keyword TEXT PRIMARY KEY NOT NULL, ' +
            'searched_at INTEGER NOT NULL' +
            ')'
        );
        await db.executeSql(
          `CREATE INDEX IF NOT EXISTS idx_search_history_time ON ${TABLE_SEARCH_HISTORY}(searched_at DESC)`
        );
      }
      if (currentVersion < 2) {
        await db.executeSql(
          `CREATE TABLE IF NOT EXISTS ${TABLE_ORIGINAL_IMAGE_META} (` +
            'cache_key TEXT PRIMARY KEY NOT NULL, ' +
            'file_name TEXT NOT NULL, ' +
            'size_bytes INTEGER NOT NULL, ' +
            'created_at INTEGER NOT NULL, ' +
            'last_access_at INTEGER NOT NULL' +
            ')'
        );
        await db.executeSql(
          `CREATE INDEX IF NOT EXISTS idx_orig_img_meta_access ON ${TABLE_ORIGINAL_IMAGE_META}(last_access_at)`
        );
        await db.executeSql(
          `CREATE INDEX IF NOT EXISTS idx_orig_img_meta_created ON ${TABLE_ORIGINAL_IMAGE_META}(created_at)`
        );
      }
      db.commit();
      db.version = DB_VERSION;
    } catch (error) {
      try {
        db.rollBack();
      } catch (rbErr) {
        // Ignore rollback failure
      }
      const err: BusinessError = error as BusinessError;
      hilog.error(LOG_DOMAIN, LOG_TAG, 'Schema migration failed: %{public}s', err.message ?? '');
      throw new Error(err.message ?? 'Schema migration failed');
    }
  }

  private static async migrateLegacyPreferencesIfNeeded(db: relationalStore.RdbStore): Promise<void> {
    const legacyTrackedRaw: string = PreferencesStore.getString(PrefKeys.LOCAL_TRACKED, '');
    if (legacyTrackedRaw.trim().length > 0) {
      let migratedTracked: boolean = false;
      try {
        const parsed: LegacyLocalTrackedRaw[] = JSON.parse(legacyTrackedRaw) as LegacyLocalTrackedRaw[];
        if (Array.isArray(parsed) && parsed.length > 0) {
          db.beginTransaction();
          try {
            for (let i: number = 0; i < parsed.length; i++) {
              const entry: LegacyLocalTrackedRaw = parsed[i];
              const sid: number = entry.subjectId ?? 0;
              if (sid <= 0) {
                continue;
              }
              const rec: LocalTrackedRecord = new LocalTrackedRecord();
              rec.subjectId = sid;
              rec.subjectType = entry.subjectType ?? 2;
              rec.name = entry.name ?? '';
              rec.nameCn = entry.nameCn ?? '';
              rec.coverUrl = entry.coverUrl ?? '';
              rec.totalEpisodes = entry.totalEpisodes ?? 12;
              rec.watchedEpIds = Array.isArray(entry.watchedEpIds) ? entry.watchedEpIds : [];
              rec.wishEpIds = Array.isArray(entry.wishEpIds) ? entry.wishEpIds : [];
              rec.droppedEpIds = Array.isArray(entry.droppedEpIds) ? entry.droppedEpIds : [];
              rec.updatedAt = entry.updatedAt ?? 0;
              await db.insert(
                TABLE_LOCAL_TRACKED,
                LocalDatabase.toTrackedBucket(rec),
                relationalStore.ConflictResolution.ON_CONFLICT_REPLACE
              );
            }
            db.commit();
            migratedTracked = true;
            LocalDatabase.didMigrateLegacy = true;
          } catch (txErr) {
            try {
              db.rollBack();
            } catch (rbErr) {
              // Ignore rollback failure
            }
          }
        } else {
          migratedTracked = true;
        }
      } catch (e) {
        hilog.warn(LOG_DOMAIN, LOG_TAG, 'Failed to parse legacy local tracked JSON during migration');
      }
      if (migratedTracked) {
        await PreferencesStore.remove(PrefKeys.LOCAL_TRACKED);
      }
    }

    const legacyHistoryRaw: string = PreferencesStore.getString(PrefKeys.SEARCH_HISTORY, '');
    if (legacyHistoryRaw.trim().length > 0) {
      let migratedHistory: boolean = false;
      try {
        const parsed: Object[] = JSON.parse(legacyHistoryRaw) as Object[];
        if (Array.isArray(parsed) && parsed.length > 0) {
          const baseTime: number = Date.now();
          db.beginTransaction();
          try {
            const seen: Set<string> = new Set<string>();
            for (let i: number = 0; i < parsed.length; i++) {
              if (typeof parsed[i] !== 'string') {
                continue;
              }
              const kw: string = (parsed[i] as string).trim();
              if (kw.length === 0 || seen.has(kw)) {
                continue;
              }
              seen.add(kw);
              const row: ValuesBucket = {
                'keyword': kw,
                'searched_at': baseTime - i
              };
              const insertPromise: Promise<number> = db.insert(
                TABLE_SEARCH_HISTORY,
                row,
                relationalStore.ConflictResolution.ON_CONFLICT_REPLACE
              );
              await insertPromise;
            }
            db.commit();
            migratedHistory = true;
            LocalDatabase.didMigrateLegacy = true;
          } catch (txErr) {
            try {
              db.rollBack();
            } catch (rbErr) {
              // Ignore rollback failure
            }
          }
        } else {
          migratedHistory = true;
        }
      } catch (e) {
        hilog.warn(LOG_DOMAIN, LOG_TAG, 'Failed to parse legacy search history JSON during migration');
      }
      if (migratedHistory) {
        await PreferencesStore.remove(PrefKeys.SEARCH_HISTORY);
      }
    }
  }

  private static closeResultSetSafe(rs: relationalStore.ResultSet | null): void {
    if (rs === null) {
      return;
    }
    try {
      rs.close();
    } catch (e) {
      // Ignore close error
    }
  }

  private static toTrackedBucket(rec: LocalTrackedRecord): ValuesBucket {
    const bucket: ValuesBucket = {
      'subject_id': rec.subjectId,
      'subject_type': rec.subjectType,
      'name': rec.name,
      'name_cn': rec.nameCn,
      'cover_url': rec.coverUrl,
      'total_episodes': rec.totalEpisodes,
      'watched_ep_ids': JSON.stringify(rec.watchedEpIds),
      'wish_ep_ids': JSON.stringify(rec.wishEpIds),
      'dropped_ep_ids': JSON.stringify(rec.droppedEpIds),
      'updated_at': rec.updatedAt
    };
    return bucket;
  }

  private static parseNumberArray(raw: string): number[] {
    if (raw.length === 0) {
      return [];
    }
    try {
      const parsed: Object[] = JSON.parse(raw) as Object[];
      if (!Array.isArray(parsed)) {
        return [];
      }
      const out: number[] = [];
      for (let i: number = 0; i < parsed.length; i++) {
        if (typeof parsed[i] === 'number') {
          out.push(parsed[i] as number);
        }
      }
      return out;
    } catch (e) {
      return [];
    }
  }

  // ==================== response_cache_meta ====================

  static async upsertCacheMeta(record: CacheMetaRecord): Promise<void> {
    const ready: boolean = await LocalDatabase.ensureReady();
    if (!ready || LocalDatabase.store === null) {
      return;
    }
    await LocalDatabase.enqueueWrite(async () => {
      const db: relationalStore.RdbStore | null = LocalDatabase.store;
      if (db === null) {
        return;
      }
      const bucket: ValuesBucket = {
        'cache_key': record.cacheKey,
        'file_name': record.fileName,
        'size_bytes': record.sizeBytes,
        'updated_at': record.updatedAt,
        'last_access_at': record.lastAccessAt
      };
      const insertPromise: Promise<number> = db.insert(
        TABLE_RESPONSE_CACHE_META,
        bucket,
        relationalStore.ConflictResolution.ON_CONFLICT_REPLACE
      );
      await insertPromise;
    });
  }

  static async touchCacheMetaAccess(cacheKey: string, accessedAtMs: number): Promise<void> {
    const ready: boolean = await LocalDatabase.ensureReady();
    if (!ready || LocalDatabase.store === null) {
      return;
    }
    await LocalDatabase.enqueueWrite(async () => {
      const db: relationalStore.RdbStore | null = LocalDatabase.store;
      if (db === null) {
        return;
      }
      const predicates: relationalStore.RdbPredicates = new relationalStore.RdbPredicates(TABLE_RESPONSE_CACHE_META);
      predicates.equalTo('cache_key', cacheKey);
      const bucket: ValuesBucket = {
        'last_access_at': accessedAtMs
      };
      await db.update(bucket, predicates);
    });
  }

  static async getCacheMeta(cacheKey: string): Promise<CacheMetaRecord | null> {
    const ready: boolean = await LocalDatabase.ensureReady();
    if (!ready || LocalDatabase.store === null) {
      return null;
    }
    let rs: relationalStore.ResultSet | null = null;
    try {
      const predicates: relationalStore.RdbPredicates = new relationalStore.RdbPredicates(TABLE_RESPONSE_CACHE_META);
      predicates.equalTo('cache_key', cacheKey);
      rs = await LocalDatabase.store.query(
        predicates,
        ['cache_key', 'file_name', 'size_bytes', 'updated_at', 'last_access_at']
      );
      if (rs.goToFirstRow()) {
        return new CacheMetaRecord(
          rs.getString(rs.getColumnIndex('cache_key')),
          rs.getString(rs.getColumnIndex('file_name')),
          rs.getLong(rs.getColumnIndex('size_bytes')),
          rs.getLong(rs.getColumnIndex('updated_at')),
          rs.getLong(rs.getColumnIndex('last_access_at'))
        );
      }
      return null;
    } catch (error) {
      return null;
    } finally {
      LocalDatabase.closeResultSetSafe(rs);
    }
  }

  static async getAllCacheMetasOrderByAccessAsc(): Promise<CacheMetaRecord[]> {
    const ready: boolean = await LocalDatabase.ensureReady();
    if (!ready || LocalDatabase.store === null) {
      return [];
    }
    let rs: relationalStore.ResultSet | null = null;
    const out: CacheMetaRecord[] = [];
    try {
      const predicates: relationalStore.RdbPredicates = new relationalStore.RdbPredicates(TABLE_RESPONSE_CACHE_META);
      predicates.orderByAsc('last_access_at');
      rs = await LocalDatabase.store.query(
        predicates,
        ['cache_key', 'file_name', 'size_bytes', 'updated_at', 'last_access_at']
      );
      while (rs.goToNextRow()) {
        out.push(new CacheMetaRecord(
          rs.getString(rs.getColumnIndex('cache_key')),
          rs.getString(rs.getColumnIndex('file_name')),
          rs.getLong(rs.getColumnIndex('size_bytes')),
          rs.getLong(rs.getColumnIndex('updated_at')),
          rs.getLong(rs.getColumnIndex('last_access_at'))
        ));
      }
      return out;
    } catch (error) {
      return out;
    } finally {
      LocalDatabase.closeResultSetSafe(rs);
    }
  }

  static async getCacheMetaStats(): Promise<CacheMetaStats> {
    const ready: boolean = await LocalDatabase.ensureReady();
    if (!ready || LocalDatabase.store === null) {
      return new CacheMetaStats(0, 0);
    }
    let rs: relationalStore.ResultSet | null = null;
    try {
      rs = await LocalDatabase.store.querySql(
        `SELECT COUNT(*) AS cnt, COALESCE(SUM(size_bytes), 0) AS total_bytes FROM ${TABLE_RESPONSE_CACHE_META}`
      );
      if (rs.goToFirstRow()) {
        const count: number = rs.getLong(rs.getColumnIndex('cnt'));
        const totalBytes: number = rs.getLong(rs.getColumnIndex('total_bytes'));
        return new CacheMetaStats(count, totalBytes);
      }
      return new CacheMetaStats(0, 0);
    } catch (error) {
      return new CacheMetaStats(0, 0);
    } finally {
      LocalDatabase.closeResultSetSafe(rs);
    }
  }

  static async deleteCacheMetaByKeys(keys: string[]): Promise<void> {
    if (keys.length === 0) {
      return;
    }
    const ready: boolean = await LocalDatabase.ensureReady();
    if (!ready || LocalDatabase.store === null) {
      return;
    }
    await LocalDatabase.enqueueWrite(async () => {
      const db: relationalStore.RdbStore | null = LocalDatabase.store;
      if (db === null) {
        return;
      }
      db.beginTransaction();
      try {
        for (let i: number = 0; i < keys.length; i++) {
          const predicates: relationalStore.RdbPredicates = new relationalStore.RdbPredicates(TABLE_RESPONSE_CACHE_META);
          predicates.equalTo('cache_key', keys[i]);
          await db.delete(predicates);
        }
        db.commit();
      } catch (error) {
        try {
          db.rollBack();
        } catch (rbErr) {
          // Ignore rollback failure
        }
      }
    });
  }

  static async clearAllCacheMeta(): Promise<void> {
    const ready: boolean = await LocalDatabase.ensureReady();
    if (!ready || LocalDatabase.store === null) {
      return;
    }
    await LocalDatabase.enqueueWrite(async () => {
      const db: relationalStore.RdbStore | null = LocalDatabase.store;
      if (db === null) {
        return;
      }
      const predicates: relationalStore.RdbPredicates = new relationalStore.RdbPredicates(TABLE_RESPONSE_CACHE_META);
      await db.delete(predicates);
    });
  }

  // ==================== original_image_meta ====================

  static async upsertOriginalImageMeta(record: OriginalImageMetaRecord): Promise<void> {
    const ready: boolean = await LocalDatabase.ensureReady();
    if (!ready || LocalDatabase.store === null) {
      return;
    }
    await LocalDatabase.enqueueWrite(async () => {
      const db: relationalStore.RdbStore | null = LocalDatabase.store;
      if (db === null) {
        return;
      }
      const bucket: ValuesBucket = {
        'cache_key': record.cacheKey,
        'file_name': record.fileName,
        'size_bytes': record.sizeBytes,
        'created_at': record.createdAt,
        'last_access_at': record.lastAccessAt
      };
      const insertPromise: Promise<number> = db.insert(
        TABLE_ORIGINAL_IMAGE_META,
        bucket,
        relationalStore.ConflictResolution.ON_CONFLICT_REPLACE
      );
      await insertPromise;
    });
  }

  static async touchOriginalImageAccess(cacheKey: string, accessedAtMs: number): Promise<void> {
    const ready: boolean = await LocalDatabase.ensureReady();
    if (!ready || LocalDatabase.store === null) {
      return;
    }
    await LocalDatabase.enqueueWrite(async () => {
      const db: relationalStore.RdbStore | null = LocalDatabase.store;
      if (db === null) {
        return;
      }
      const predicates: relationalStore.RdbPredicates = new relationalStore.RdbPredicates(TABLE_ORIGINAL_IMAGE_META);
      predicates.equalTo('cache_key', cacheKey);
      const bucket: ValuesBucket = {
        'last_access_at': accessedAtMs
      };
      await db.update(bucket, predicates);
    });
  }

  static async getOriginalImageMeta(cacheKey: string): Promise<OriginalImageMetaRecord | null> {
    const ready: boolean = await LocalDatabase.ensureReady();
    if (!ready || LocalDatabase.store === null) {
      return null;
    }
    let rs: relationalStore.ResultSet | null = null;
    try {
      const predicates: relationalStore.RdbPredicates = new relationalStore.RdbPredicates(TABLE_ORIGINAL_IMAGE_META);
      predicates.equalTo('cache_key', cacheKey);
      rs = await LocalDatabase.store.query(
        predicates,
        ['cache_key', 'file_name', 'size_bytes', 'created_at', 'last_access_at']
      );
      if (rs.goToFirstRow()) {
        return new OriginalImageMetaRecord(
          rs.getString(rs.getColumnIndex('cache_key')),
          rs.getString(rs.getColumnIndex('file_name')),
          rs.getLong(rs.getColumnIndex('size_bytes')),
          rs.getLong(rs.getColumnIndex('created_at')),
          rs.getLong(rs.getColumnIndex('last_access_at'))
        );
      }
      return null;
    } catch (error) {
      return null;
    } finally {
      LocalDatabase.closeResultSetSafe(rs);
    }
  }

  static async getAllOriginalImageMetasOrderByAccessAsc(): Promise<OriginalImageMetaRecord[]> {
    const ready: boolean = await LocalDatabase.ensureReady();
    if (!ready || LocalDatabase.store === null) {
      return [];
    }
    let rs: relationalStore.ResultSet | null = null;
    const out: OriginalImageMetaRecord[] = [];
    try {
      const predicates: relationalStore.RdbPredicates = new relationalStore.RdbPredicates(TABLE_ORIGINAL_IMAGE_META);
      predicates.orderByAsc('last_access_at');
      rs = await LocalDatabase.store.query(
        predicates,
        ['cache_key', 'file_name', 'size_bytes', 'created_at', 'last_access_at']
      );
      while (rs.goToNextRow()) {
        out.push(new OriginalImageMetaRecord(
          rs.getString(rs.getColumnIndex('cache_key')),
          rs.getString(rs.getColumnIndex('file_name')),
          rs.getLong(rs.getColumnIndex('size_bytes')),
          rs.getLong(rs.getColumnIndex('created_at')),
          rs.getLong(rs.getColumnIndex('last_access_at'))
        ));
      }
      return out;
    } catch (error) {
      return out;
    } finally {
      LocalDatabase.closeResultSetSafe(rs);
    }
  }

  static async getOriginalImageMetaStats(): Promise<CacheMetaStats> {
    const ready: boolean = await LocalDatabase.ensureReady();
    if (!ready || LocalDatabase.store === null) {
      return new CacheMetaStats(0, 0);
    }
    let rs: relationalStore.ResultSet | null = null;
    try {
      rs = await LocalDatabase.store.querySql(
        `SELECT COUNT(*) AS cnt, COALESCE(SUM(size_bytes), 0) AS total_bytes FROM ${TABLE_ORIGINAL_IMAGE_META}`
      );
      if (rs.goToFirstRow()) {
        const count: number = rs.getLong(rs.getColumnIndex('cnt'));
        const totalBytes: number = rs.getLong(rs.getColumnIndex('total_bytes'));
        return new CacheMetaStats(count, totalBytes);
      }
      return new CacheMetaStats(0, 0);
    } catch (error) {
      return new CacheMetaStats(0, 0);
    } finally {
      LocalDatabase.closeResultSetSafe(rs);
    }
  }

  static async deleteOriginalImageMetaByKeys(keys: string[]): Promise<void> {
    if (keys.length === 0) {
      return;
    }
    const ready: boolean = await LocalDatabase.ensureReady();
    if (!ready || LocalDatabase.store === null) {
      return;
    }
    await LocalDatabase.enqueueWrite(async () => {
      const db: relationalStore.RdbStore | null = LocalDatabase.store;
      if (db === null) {
        return;
      }
      db.beginTransaction();
      try {
        for (let i: number = 0; i < keys.length; i++) {
          const predicates: relationalStore.RdbPredicates = new relationalStore.RdbPredicates(TABLE_ORIGINAL_IMAGE_META);
          predicates.equalTo('cache_key', keys[i]);
          await db.delete(predicates);
        }
        db.commit();
      } catch (error) {
        try {
          db.rollBack();
        } catch (rbErr) {
          // Ignore rollback failure
        }
      }
    });
  }

  static async clearAllOriginalImageMeta(): Promise<void> {
    const ready: boolean = await LocalDatabase.ensureReady();
    if (!ready || LocalDatabase.store === null) {
      return;
    }
    await LocalDatabase.enqueueWrite(async () => {
      const db: relationalStore.RdbStore | null = LocalDatabase.store;
      if (db === null) {
        return;
      }
      const predicates: relationalStore.RdbPredicates = new relationalStore.RdbPredicates(TABLE_ORIGINAL_IMAGE_META);
      await db.delete(predicates);
    });
  }

  // ==================== local_tracked ====================

  static async loadLocalTracked(): Promise<LocalTrackedRecord[]> {
    const ready: boolean = await LocalDatabase.ensureReady();
    if (!ready || LocalDatabase.store === null) {
      return [];
    }
    let rs: relationalStore.ResultSet | null = null;
    const out: LocalTrackedRecord[] = [];
    try {
      const predicates: relationalStore.RdbPredicates = new relationalStore.RdbPredicates(TABLE_LOCAL_TRACKED);
      predicates.orderByDesc('updated_at');
      rs = await LocalDatabase.store.query(
        predicates,
        [
          'subject_id', 'subject_type', 'name', 'name_cn', 'cover_url',
          'total_episodes', 'watched_ep_ids', 'wish_ep_ids', 'dropped_ep_ids', 'updated_at'
        ]
      );
      while (rs.goToNextRow()) {
        const rec: LocalTrackedRecord = new LocalTrackedRecord();
        rec.subjectId = rs.getLong(rs.getColumnIndex('subject_id'));
        rec.subjectType = rs.getLong(rs.getColumnIndex('subject_type'));
        rec.name = rs.getString(rs.getColumnIndex('name'));
        rec.nameCn = rs.getString(rs.getColumnIndex('name_cn'));
        rec.coverUrl = rs.getString(rs.getColumnIndex('cover_url'));
        rec.totalEpisodes = rs.getLong(rs.getColumnIndex('total_episodes'));
        rec.watchedEpIds = LocalDatabase.parseNumberArray(rs.getString(rs.getColumnIndex('watched_ep_ids')));
        rec.wishEpIds = LocalDatabase.parseNumberArray(rs.getString(rs.getColumnIndex('wish_ep_ids')));
        rec.droppedEpIds = LocalDatabase.parseNumberArray(rs.getString(rs.getColumnIndex('dropped_ep_ids')));
        rec.updatedAt = rs.getLong(rs.getColumnIndex('updated_at'));
        if (rec.subjectId > 0) {
          out.push(rec);
        }
      }
      return out;
    } catch (error) {
      return out;
    } finally {
      LocalDatabase.closeResultSetSafe(rs);
    }
  }

  static async upsertLocalTracked(record: LocalTrackedRecord): Promise<void> {
    if (record.subjectId <= 0) {
      return;
    }
    const ready: boolean = await LocalDatabase.ensureReady();
    if (!ready || LocalDatabase.store === null) {
      return;
    }
    await LocalDatabase.enqueueWrite(async () => {
      const db: relationalStore.RdbStore | null = LocalDatabase.store;
      if (db === null) {
        return;
      }
      await db.insert(
        TABLE_LOCAL_TRACKED,
        LocalDatabase.toTrackedBucket(record),
        relationalStore.ConflictResolution.ON_CONFLICT_REPLACE
      );
    });
  }

  static async replaceAllLocalTracked(records: LocalTrackedRecord[]): Promise<void> {
    const ready: boolean = await LocalDatabase.ensureReady();
    if (!ready || LocalDatabase.store === null) {
      return;
    }
    await LocalDatabase.enqueueWrite(async () => {
      const db: relationalStore.RdbStore | null = LocalDatabase.store;
      if (db === null) {
        return;
      }
      db.beginTransaction();
      try {
        const delAll: relationalStore.RdbPredicates = new relationalStore.RdbPredicates(TABLE_LOCAL_TRACKED);
        await db.delete(delAll);
        for (let i: number = 0; i < records.length; i++) {
          const rec: LocalTrackedRecord = records[i];
          if (rec.subjectId <= 0) {
            continue;
          }
          await db.insert(
            TABLE_LOCAL_TRACKED,
            LocalDatabase.toTrackedBucket(rec),
            relationalStore.ConflictResolution.ON_CONFLICT_REPLACE
          );
        }
        db.commit();
      } catch (error) {
        try {
          db.rollBack();
        } catch (rbErr) {
          // Ignore rollback failure
        }
      }
    });
  }

  static async removeLocalTracked(subjectId: number): Promise<void> {
    const ready: boolean = await LocalDatabase.ensureReady();
    if (!ready || LocalDatabase.store === null) {
      return;
    }
    await LocalDatabase.enqueueWrite(async () => {
      const db: relationalStore.RdbStore | null = LocalDatabase.store;
      if (db === null) {
        return;
      }
      const predicates: relationalStore.RdbPredicates = new relationalStore.RdbPredicates(TABLE_LOCAL_TRACKED);
      predicates.equalTo('subject_id', subjectId);
      await db.delete(predicates);
    });
  }

  static async clearLocalTracked(): Promise<void> {
    const ready: boolean = await LocalDatabase.ensureReady();
    if (!ready || LocalDatabase.store === null) {
      return;
    }
    await LocalDatabase.enqueueWrite(async () => {
      const db: relationalStore.RdbStore | null = LocalDatabase.store;
      if (db === null) {
        return;
      }
      const predicates: relationalStore.RdbPredicates = new relationalStore.RdbPredicates(TABLE_LOCAL_TRACKED);
      await db.delete(predicates);
    });
  }

  // ==================== search_history ====================

  static async loadSearchHistory(limit: number = 50): Promise<string[]> {
    const ready: boolean = await LocalDatabase.ensureReady();
    if (!ready || LocalDatabase.store === null) {
      return [];
    }
    let rs: relationalStore.ResultSet | null = null;
    const out: string[] = [];
    try {
      const predicates: relationalStore.RdbPredicates = new relationalStore.RdbPredicates(TABLE_SEARCH_HISTORY);
      predicates.orderByDesc('searched_at');
      if (limit > 0) {
        predicates.limitAs(limit);
      }
      rs = await LocalDatabase.store.query(predicates, ['keyword']);
      while (rs.goToNextRow()) {
        const kw: string = rs.getString(rs.getColumnIndex('keyword'));
        if (kw.length > 0) {
          out.push(kw);
        }
      }
      return out;
    } catch (error) {
      return out;
    } finally {
      LocalDatabase.closeResultSetSafe(rs);
    }
  }

  static async replaceAllSearchHistory(history: string[]): Promise<void> {
    const ready: boolean = await LocalDatabase.ensureReady();
    if (!ready || LocalDatabase.store === null) {
      return;
    }
    await LocalDatabase.enqueueWrite(async () => {
      const db: relationalStore.RdbStore | null = LocalDatabase.store;
      if (db === null) {
        return;
      }
      const baseTime: number = Date.now();
      db.beginTransaction();
      try {
        const delAll: relationalStore.RdbPredicates = new relationalStore.RdbPredicates(TABLE_SEARCH_HISTORY);
        await db.delete(delAll);
        const seen: Set<string> = new Set<string>();
        for (let i: number = 0; i < history.length; i++) {
          const kw: string = history[i].trim();
          if (kw.length === 0 || seen.has(kw)) {
            continue;
          }
          seen.add(kw);
          const bucket: ValuesBucket = {
            'keyword': kw,
            'searched_at': baseTime - i
          };
          const insertPromise: Promise<number> = db.insert(
            TABLE_SEARCH_HISTORY,
            bucket,
            relationalStore.ConflictResolution.ON_CONFLICT_REPLACE
          );
          await insertPromise;
        }
        db.commit();
      } catch (error) {
        try {
          db.rollBack();
        } catch (rbErr) {
          // Ignore rollback failure
        }
      }
    });
  }

  static async getSearchHistoryCount(): Promise<number> {
    const ready: boolean = await LocalDatabase.ensureReady();
    if (!ready || LocalDatabase.store === null) {
      return 0;
    }
    let rs: relationalStore.ResultSet | null = null;
    try {
      rs = await LocalDatabase.store.querySql(`SELECT COUNT(*) AS cnt FROM ${TABLE_SEARCH_HISTORY}`);
      if (rs.goToFirstRow()) {
        return rs.getLong(rs.getColumnIndex('cnt'));
      }
      return 0;
    } catch (error) {
      return 0;
    } finally {
      LocalDatabase.closeResultSetSafe(rs);
    }
  }

  static async clearSearchHistory(): Promise<void> {
    const ready: boolean = await LocalDatabase.ensureReady();
    if (!ready || LocalDatabase.store === null) {
      return;
    }
    await LocalDatabase.enqueueWrite(async () => {
      const db: relationalStore.RdbStore | null = LocalDatabase.store;
      if (db === null) {
        return;
      }
      const predicates: relationalStore.RdbPredicates = new relationalStore.RdbPredicates(TABLE_SEARCH_HISTORY);
      await db.delete(predicates);
    });
  }
}
