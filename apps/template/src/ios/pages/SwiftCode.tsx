// Storybook's own highlighter does not know Swift, so the few kinds of words that help reading are found here.
// Their colours are in .storybook/storybook.css.
const kinds: [RegExp, string][] = [
  [/\/\/.*|\/\*[^]*?\*\//, 'swift-comment'],
  [/"""[^]*?"""|"(?:\\.|[^"\\\n])*"/, 'swift-string'],
  [/[@#]\w+|\b(?:actor|any|as|async|await|break|case|catch|class|continue|default|defer|do|else|enum|extension|false|for|func|guard|if|import|in|init|internal|is|let|nil|private|protocol|public|return|self|Self|some|static|struct|super|switch|throw|throws|true|try|var|where|while)\b/, 'swift-keyword'],
  [/\b[A-Z]\w*\b/, 'swift-type'],
  [/\b\d[\d_.]*\b/, 'swift-number'],
]
const words = new RegExp(kinds.map(([pattern]) => `(${pattern.source})`).join('|'), 'g')

export function SwiftCode({ children }: { children: string }) {
  const parts = []
  let end = 0
  for (const match of children.matchAll(words)) {
    const kind = match.slice(1).findIndex((found) => found !== undefined)
    parts.push(children.slice(end, match.index))
    parts.push(<span key={match.index} className={kinds[kind][1]}>{match[0]}</span>)
    end = match.index + match[0].length
  }
  parts.push(children.slice(end))
  return <>{parts}</>
}
