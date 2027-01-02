import { useEffect, useState } from 'react'
import type { Recorded } from './graph.ts'

const requests = new Map<string, Promise<unknown>>()
/** A file that the converter wrote, or nothing while it is loading. It is loaded once for all that need it. */
export function useConverted<File extends object>(name: string) {
  const [file, setFile] = useState<File>()
  useEffect(() => {
    let isGone = false
    if (!requests.has(name)) {
      requests.set(name, fetch(`./ui-flow/${name}`).then((response) => (response.ok ? response.json() : {}), () => ({})))
    }
    requests.get(name)!.then((all) => isGone || setFile(all as File))
    return () => {
      isGone = true
    }
  }, [name])
  return file
}

/** The recorded pictures. */
export const useRecorded = () => useConverted<Recorded>('recordings.json')
