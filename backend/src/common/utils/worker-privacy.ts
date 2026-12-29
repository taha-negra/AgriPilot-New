/**
 * Retire l'identite des ouvriers des textes envoyes a un service exterieur
 * (l'IA de l'assistant). Le registre n'est plus transmis, mais un nom peut encore
 * se trouver dans une remarque, une question ou une ancienne reponse.
 */
export interface WorkerIdentity {
  nom_mo?: string | null;
  nom?: string | null;
  prenom?: string | null;
  cin?: string | null;
  telephone?: string | null;
}

const REPLACEMENT = "un ouvrier";

/** Noms de lieux et de cultures : ils peuvent ressembler a un nom de personne. */
const PLACE_KEYS = new Set(["nom_parcelle", "nom_exploitation", "nom_culture"]);

/**
 * Ignore accents, majuscules, tirets et apostrophes typographiques. La longueur
 * ne change pas : une position trouvee ici est valable dans le texte d'origine.
 */
function fold(text: string): string {
  return text
    .split("")
    .map((char) => {
      if (/[\s\u00a0\u2010\u2011-]/.test(char)) return " ";
      if (char === "\u2019") return "'";
      return char.normalize("NFD")[0].toLowerCase()[0];
    })
    .join("");
}

function identifiers(workers: WorkerIdentity[]): string[] {
  const found = new Set<string>();
  for (const { nom_mo, nom, prenom, cin, telephone } of workers) {
    for (const parts of [
      [nom_mo],
      [prenom, nom],
      [nom, prenom],
      [cin],
      [telephone],
    ]) {
      const value = fold(parts.filter(Boolean).join(" ").normalize("NFC"))
        .replace(/ +/g, " ")
        .trim();
      if (value.length >= 3) found.add(value);
    }
  }
  // Le plus long d'abord : « Ali Ben Salah » passe avant « Ali Ben ».
  return [...found].sort((a, b) => b.length - a.length);
}

/** Renvoie une fonction qui nettoie un texte, un objet ou une liste. */
export function workerRedactor(
  workers: WorkerIdentity[],
): <T>(value: T) => T {
  const words = identifiers(workers).map((value) =>
    value.replace(/[.*+?^${}()|[\]\\]/g, "\\$&").replace(/ /g, " +"),
  );
  if (!words.length) return (value) => value;
  const pattern = new RegExp(
    `(?<![\\p{L}\\p{N}])(?:${words.join("|")})(?![\\p{L}\\p{N}])`,
    "gu",
  );

  const redactText = (input: string): string => {
    const text = input.normalize("NFC");
    let result = "";
    let end = 0;
    for (const match of fold(text).matchAll(pattern)) {
      result += text.slice(end, match.index) + REPLACEMENT;
      end = match.index + match[0].length;
    }
    return end ? result + text.slice(end) : input;
  };

  const redact = (value: unknown): unknown => {
    if (typeof value === "string") return redactText(value);
    if (Array.isArray(value)) return value.map(redact);
    if (value && typeof value === "object" && !(value instanceof Date)) {
      return Object.fromEntries(
        Object.entries(value).map(([key, item]) => [
          key,
          PLACE_KEYS.has(key) ? item : redact(item),
        ]),
      );
    }
    return value;
  };
  return <T>(value: T) => redact(value) as T;
}
