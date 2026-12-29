/** Pays d'un compte : il decide de la monnaie, du telephone et des calendriers. */
export type CountryCode = "MA" | "FR";

export const countryCodes: CountryCode[] = ["MA", "FR"];

const settings = {
  MA: { name: "Maroc", currency: "MAD", dial: "212" },
  FR: { name: "France", currency: "€", dial: "33" },
};

/** Les comptes crees avant ce choix sont marocains. */
export function countryCode(value: unknown): CountryCode {
  return String(value ?? "").trim().toUpperCase() === "FR" ? "FR" : "MA";
}

export function countrySettings(value: unknown) {
  return settings[countryCode(value)];
}

/**
 * Ecrit un numero au format international : « 06 12 34 56 78 » devient
 * « +33612345678 » pour un compte francais. Un numero etranger est garde.
 */
export function normalizePhone(value: string, country: unknown): string {
  const { dial } = countrySettings(country);
  let phone = value.trim().replace(/[\s().-]+/g, "");
  if (phone.startsWith("00")) {
    phone = `+${phone.slice(2)}`;
  } else if (phone.startsWith(dial) && phone.length === dial.length + 9) {
    phone = `+${phone}`;
  } else if (phone.startsWith("0") && phone.length === 10) {
    phone = `+${dial}${phone.slice(1)}`;
  }
  // « +33 (0)6 12… » : le zero ne se compose qu'a l'interieur du pays.
  return phone.replace(/^\+(212|33)0/, "+$1");
}

export function isPhone(value: string): boolean {
  return /^\+?[0-9]{6,20}$/.test(value);
}

/**
 * Ecritures possibles d'un numero tape a la connexion, ou une liste vide si ce
 * n'en est pas un. Sans indicatif, « 06 12… » peut etre marocain ou francais.
 */
export function phoneCandidates(value: string): string[] {
  const bare = value.trim().replace(/[\s().-]+/g, "");
  if (!isPhone(bare)) return [];
  return [
    ...new Set([bare, ...countryCodes.map((code) => normalizePhone(value, code))]),
  ];
}
