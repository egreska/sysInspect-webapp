import { describe, expect, it } from 'vitest';
import { recordHasStamp, selectStamped } from './stamp';

describe('recordHasStamp', () => {
  it('accepts a user id and rejects a missing one', () => {
    expect(recordHasStamp({ CD_userId: { value: '11111111-1111-1111-1111-111111111111' } })).toBe(true);
    expect(recordHasStamp(undefined)).toBe(false);
    expect(recordHasStamp({})).toBe(false);
    expect(recordHasStamp({ CD_userId: { value: '   ' } })).toBe(false);
    expect(recordHasStamp({ CD_userId: { value: 1 } })).toBe(false);
  });

  it('drops an unstamped record and keeps a stamped one', () => {
    const rows = selectStamped(
      [
        { fields: { CD_name: { value: 'Hidden' } } },
        { fields: { CD_userId: { value: 'abc' }, CD_name: { value: 'Shown' } } },
      ],
      (record) => record.fields.CD_name?.value
    );
    expect(rows).toEqual(['Shown']);
  });
});
