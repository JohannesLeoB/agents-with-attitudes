// Checks a tool's input against the schema the tool declared, before the tool runs. The model's input is untrusted: a missing field, a wrong type or a
// value outside the enum is reported back to the model as an error result it can correct, never run. Covers the parts of JSON Schema the tools use.

export type Schema = {
  type?: 'string' | 'number' | 'integer' | 'boolean' | 'array' | 'object'
  description?: string
  enum?: (string | number)[]
  properties?: Record<string, Schema>
  required?: string[]
  items?: Schema
  minimum?: number
  minLength?: number
  additionalProperties?: boolean
}

export function validate(schema: Schema, value: unknown, at = 'input'): string[] {
  const problems: string[] = []
  const kind = value === null ? 'null' : Array.isArray(value) ? 'array' : typeof value
  switch (schema.type) {
    case 'string':
      if (typeof value !== 'string') return [`${at}: expected a string, got ${kind}`]
      if (schema.minLength && value.length < schema.minLength) problems.push(`${at}: must not be empty`)
      break
    case 'number':
    case 'integer':
      if (typeof value !== 'number' || !Number.isFinite(value)) return [`${at}: expected a number, got ${kind}`]
      if (schema.type === 'integer' && !Number.isInteger(value)) problems.push(`${at}: expected a whole number`)
      if (schema.minimum !== undefined && value < schema.minimum) problems.push(`${at}: must be at least ${schema.minimum}`)
      break
    case 'boolean':
      if (typeof value !== 'boolean') return [`${at}: expected true or false, got ${kind}`]
      break
    case 'array':
      if (!Array.isArray(value)) return [`${at}: expected a list, got ${kind}`]
      if (schema.items) value.forEach((entry, index) => problems.push(...validate(schema.items!, entry, `${at}[${index}]`)))
      break
    case 'object': {
      if (kind !== 'object') return [`${at}: expected an object, got ${kind}`]
      const object = value as Record<string, unknown>
      for (const name of schema.required ?? []) if (object[name] === undefined) problems.push(`${at}.${name}: required`)
      for (const [name, entry] of Object.entries(object)) {
        const known = schema.properties?.[name]
        if (known) problems.push(...validate(known, entry, `${at}.${name}`))
        else if (schema.additionalProperties === false) problems.push(`${at}.${name}: not a parameter of this tool`)
      }
      break
    }
  }
  if (schema.enum && !schema.enum.includes(value as string | number)) problems.push(`${at}: must be one of ${schema.enum.join(', ')}`)
  return problems
}
