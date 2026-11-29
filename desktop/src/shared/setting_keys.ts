// The Swift setting keys the settings area reads and shows. It is a list of what the area has fields for, not a limit: the main process writes any key.
export const SETTING_KEYS = [
  'settings.identity.name', 'settings.identity.role', 'settings.identity.code', 'settings.identity.phone', 'settings.identity.birthdays',
  'settings.company.name', 'settings.company.address', 'settings.company.phone', 'settings.company.web', 'settings.company.mail',
  'appearance', 'settings.startView', 'settings.lock.on', 'settings.lock.delay', 'settings.privacy.loadImages', 'settings.mail.undoSend', 'settings.gait',
  'projects.folder.scheme', 'projects.company.form',
  'projects.folder.path', 'projects.today.days',
] as const

export type SettingKey = (typeof SETTING_KEYS)[number]
