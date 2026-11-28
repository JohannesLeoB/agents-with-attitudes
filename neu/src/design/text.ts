import strings from "./strings.json";

export function t(key: string, ...args: (string | number)[]): string {
  const value = (strings as Record<string, unknown>)[key];
  if (typeof value !== "string") return key;
  return args.reduce<string>((text, arg, i) => text.replace(`{${i + 1}}`, String(arg)), value);
}
