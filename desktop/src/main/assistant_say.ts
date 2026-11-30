// The texts of Resources/assistant.localizable.json as the main process needs them: what the model is told and the few words the assistant writes into the
// app's data (who made a stock entry). What the user reads on the screen goes as text keys and is resolved by the renderer.
import texts from '../../../Resources/assistant.localizable.json'

type Entry = Record<'de' | 'en', string>

/** A text of the given language; {1}, {2} are filled from the values. */
export const say = (key: string, language: 'de' | 'en', ...values: string[]) =>
  values.reduce((made, value, index) => made.replaceAll(`{${index + 1}}`, value), (texts.keys as unknown as Record<string, Entry>)[key]?.[language] ?? key)
