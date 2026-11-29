// Number helpers both processes use.

/** A sum or difference without the noise of binary fractions: 2.5 - 0.1 is 2.4. */
export const tidy = (value: number) => Number(value.toPrecision(15))
