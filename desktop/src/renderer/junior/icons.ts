// Stroke glyphs in a 16-unit box. The paths live in Resources/icons.json, the one source.
import paths from '@resources/icons.json'

export const icons: Record<string, string> = paths
export type Icon = keyof typeof paths
