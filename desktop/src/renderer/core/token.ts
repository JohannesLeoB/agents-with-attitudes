// Reads a token's number from Resources/tokens.css at run time, for measures code needs (lane widths, thresholds).
export const token = (name: string, element: Element = document.documentElement) =>
  parseFloat(getComputedStyle(element).getPropertyValue(name)) || 0;
