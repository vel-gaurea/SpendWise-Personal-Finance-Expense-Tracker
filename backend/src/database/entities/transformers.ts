import { ValueTransformer } from 'typeorm';

/// Converts PostgreSQL BIGINT columns safely to/from JS integers.
export const bigIntNumberTransformer: ValueTransformer = {
  to: (value?: number | null) => value,
  from: (value?: string | number | null) => {
    if (value === null || value === undefined) return value;
    return typeof value === 'number' ? value : Number(value);
  },
};
