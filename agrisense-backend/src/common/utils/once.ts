import { Logger } from "@nestjs/common";

/**
 * Lance une preparation une seule fois : les appels suivants attendent la meme.
 * Un echec est oublie, pour qu'elle soit retentee au prochain appel.
 */
export function runOnce(task: () => Promise<unknown>): () => Promise<void> {
  let running: Promise<void> | undefined;
  return () => {
    running ??= task().then(
      () => undefined,
      (error) => {
        running = undefined;
        throw error;
      },
    );
    return running;
  };
}

/**
 * Prepare les tables des le demarrage : sans cela, le premier visiteur attend.
 * En cas d'echec, la preparation est retentee a la premiere demande.
 */
export function prepareAtStart(logger: Logger, prepare: () => Promise<unknown>) {
  prepare().catch((error) =>
    logger.warn(
      `Preparation reportee au prochain appel : ${error?.message}`,
    ),
  );
}

/** Lectures deja lancees pendant un meme calcul. */
export type SharedReads = Map<string, Promise<any>>;

/** Relit [key] seulement si ce calcul ne l'a pas deja demande. */
export function readOnce<T>(
  shared: SharedReads,
  key: string,
  read: () => Promise<T>,
): Promise<T> {
  const known = shared.get(key);
  if (known) return known;
  const reading = read();
  shared.set(key, reading);
  return reading;
}
