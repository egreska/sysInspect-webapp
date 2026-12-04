import { describe, expect, it, vi } from 'vitest';
import { createLoad } from './load';
import { cloudKitAdapter } from './cloudKitAdapter';
import {
  initCloudKit,
  inspectionItemQueryFilters,
  inspectionQueryFilters,
  queryRecords,
  type CloudKitRecord,
} from './cloudkit';

function record(recordName: string): CloudKitRecord {
  return { recordName, recordType: 'CD_Customer', fields: {} };
}

describe('queryRecords pages', () => {
  it('keeps paging when CloudKit omits moreComing but sends a continuation marker', async () => {
    let calls = 0;
    const result = await queryRecords('CD_Customer', [], undefined, 100, async () => {
      calls += 1;
      if (calls === 1) return { records: [record('a')], continuationMarker: 'abc' };
      return { records: [record('b')] };
    });
    expect(calls).toBe(2);
    expect(result.stoppedEarly).toBe(false);
    expect(result.records.map((row) => row.recordName)).toEqual(['a', 'b']);
  });

  it('keeps paging when moreComing is true and a marker is present', async () => {
    let calls = 0;
    const result = await queryRecords('CD_Customer', [], undefined, 100, async () => {
      calls += 1;
      if (calls === 1) {
        return { records: [record('a')], moreComing: true, continuationMarker: 'abc' };
      }
      return { records: [record('b')] };
    });
    expect(calls).toBe(2);
    expect(result.stoppedEarly).toBe(false);
    expect(result.records.map((row) => row.recordName)).toEqual(['a', 'b']);
  });

  it('stops when moreComing is false even if a marker is present', async () => {
    let calls = 0;
    const result = await queryRecords('CD_Customer', [], undefined, 100, async () => {
      calls += 1;
      return { records: [record('a')], moreComing: false, continuationMarker: 'abc' };
    });
    expect(calls).toBe(1);
    expect(result.stoppedEarly).toBe(false);
    expect(result.records.map((row) => row.recordName)).toEqual(['a']);
  });

  it('stops when moreComing is true but there is no marker', async () => {
    let calls = 0;
    const result = await queryRecords('CD_Customer', [], undefined, 100, async () => {
      calls += 1;
      return { records: [record('a')], moreComing: true };
    });
    expect(calls).toBe(1);
    expect(result.stoppedEarly).toBe(false);
    expect(result.records.map((row) => row.recordName)).toEqual(['a']);
  });

  it('stops on an empty response', async () => {
    let calls = 0;
    const result = await queryRecords('CD_Customer', [], undefined, 100, async () => {
      calls += 1;
      return { records: [] };
    });
    expect(calls).toBe(1);
    expect(result.stoppedEarly).toBe(false);
    expect(result.records).toEqual([]);
  });

  it('stops early at the page guard only when CloudKit still has another page', async () => {
    let guarded = 0;
    const hitGuard = await queryRecords('CD_Customer', [], undefined, 100, async () => {
      guarded += 1;
      return { records: [record(String(guarded))], continuationMarker: 'next' };
    });
    expect(guarded).toBe(50);
    expect(hitGuard.stoppedEarly).toBe(true);
    expect(hitGuard.records).toHaveLength(50);

    let finished = 0;
    const cloudKitEnded = await queryRecords('CD_Customer', [], undefined, 100, async () => {
      finished += 1;
      if (finished < 50) return { records: [record(String(finished))], continuationMarker: 'next' };
      return { records: [record('last')], moreComing: false, continuationMarker: 'next' };
    });
    expect(finished).toBe(50);
    expect(cloudKitEnded.stoppedEarly).toBe(false);
    expect(cloudKitEnded.records).toHaveLength(50);
  });
});

describe('inspectionQueryFilters', () => {
  it('asks CloudKit for inspections linked to that customer', () => {
    const [filter] = inspectionQueryFilters('cust-1');
    expect(filter).toEqual({
      fieldName: 'CD_customer',
      comparator: 'EQUALS',
      fieldValue: {
        value: {
          recordName: 'cust-1',
          action: 'NONE',
          zoneID: { zoneName: 'com.apple.coredata.cloudkit.zone' },
        },
        type: 'REFERENCE',
      },
    });
  });
});

describe('inspectionItemQueryFilters', () => {
  it('asks CloudKit for items linked to that inspection', () => {
    const [filter] = inspectionItemQueryFilters('insp-1');
    expect(filter).toEqual({
      fieldName: 'CD_inspection',
      comparator: 'EQUALS',
      fieldValue: {
        value: {
          recordName: 'insp-1',
          action: 'NONE',
          zoneID: { zoneName: 'com.apple.coredata.cloudkit.zone' },
        },
        type: 'REFERENCE',
      },
    });
  });
});

describe('fetchRecord scan', () => {
  it('reports a missing customer when the by-id scan stops early', async () => {
    const previous = (globalThis as { window?: unknown }).window;
    (globalThis as { window?: unknown }).window = {
      CloudKit: {
        configure() {},
        getDefaultContainer() {
          return {
            setUpAuth: async () => null,
            whenUserSignsIn: Promise.resolve(null),
            whenUserSignsOut: Promise.resolve(),
            privateCloudDatabase: {
              performQuery: async () => ({
                records: [{ recordName: 'someone-else', recordType: 'CD_Customer', fields: {} }],
                continuationMarker: 'next',
              }),
            },
          };
        },
        getContainer() {
          throw new Error('unused');
        },
      },
      __CLOUDKIT_RUNTIME_CONFIG__: {
        containerId: 'iCloud.test',
        apiToken: 'token',
      },
    };
    try {
      await initCloudKit();
      const load = createLoad(cloudKitAdapter);
      await expect(load.customerById('missing-customer')).rejects.toThrow('Customer not found');
    } finally {
      (globalThis as { window?: unknown }).window = previous;
    }
  });
});

describe('list field lists', () => {
  it('sends codec fields for Customer and Inspection and none for InspectionItem', async () => {
    vi.resetModules();
    const seen: { recordType: string; desiredKeys?: string[] }[] = [];
    const previous = (globalThis as { window?: unknown }).window;
    (globalThis as { window?: unknown }).window = {
      CloudKit: {
        configure() {},
        getDefaultContainer() {
          return {
            setUpAuth: async () => null,
            whenUserSignsIn: Promise.resolve(null),
            whenUserSignsOut: Promise.resolve(),
            privateCloudDatabase: {
              performQuery: async (
                query: { recordType: string },
                options: { desiredKeys?: string[] }
              ) => {
                seen.push({ recordType: query.recordType, desiredKeys: options.desiredKeys });
                return { records: [] };
              },
            },
          };
        },
        getContainer() {
          throw new Error('unused');
        },
      },
      __CLOUDKIT_RUNTIME_CONFIG__: {
        containerId: 'iCloud.test',
        apiToken: 'token',
      },
    };
    try {
      const { initCloudKit, queryRecords } = await import('./cloudkit');
      const { customerDesiredKeys } = await import('./customerCodec');
      const { inspectionDesiredKeys } = await import('./inspectionCodec');
      await initCloudKit();
      await queryRecords('CD_Customer');
      await queryRecords('CD_Inspection');
      await queryRecords('CD_InspectionItem');
      expect(seen.map((row) => row.recordType)).toEqual([
        'CD_Customer',
        'CD_Inspection',
        'CD_InspectionItem',
      ]);
      expect(seen[0].desiredKeys).toEqual([...customerDesiredKeys]);
      expect(seen[1].desiredKeys).toEqual([...inspectionDesiredKeys]);
      expect(seen[2].desiredKeys).toBeUndefined();
    } finally {
      (globalThis as { window?: unknown }).window = previous;
      vi.resetModules();
    }
  });
});
