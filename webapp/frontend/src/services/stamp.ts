/** Core Data CloudKit name for the Session stamp. */
export const stampField = 'CD_userId';

type StampFields = Record<string, { value?: unknown } | undefined>;

/** A Stamp is a non-empty user id. The web does not compare it to a Session. */
export function recordHasStamp(fields: StampFields | undefined): boolean {
  const value = fields?.[stampField]?.value;
  return typeof value === 'string' && value.trim().length > 0;
}

export function selectStamped<TRecord extends { fields: StampFields }, T>(
  records: TRecord[],
  decode: (record: TRecord) => T
): T[] {
  return records.filter((record) => recordHasStamp(record.fields)).map(decode);
}
