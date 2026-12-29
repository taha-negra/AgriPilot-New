import { types } from "pg";

/**
 * Lit les colonnes DATE de PostgreSQL comme du texte `YYYY-MM-DD`.
 *
 * Par defaut, `pg` les convertit en `Date` a minuit, heure locale du serveur.
 * Au Maroc (UTC+1), le JSON envoye a l'application contient alors la veille :
 * le 25/12 devient `2026-12-24T23:00:00.000Z`. Une DATE n'a ni heure ni fuseau,
 * elle doit donc rester un texte.
 *
 * Les horodatages (`timestamp`, `timestamptz`) gardent la conversion habituelle.
 */
export function readDateColumnsAsText(): void {
  types.setTypeParser(types.builtins.DATE, (value: string) => value);
}
