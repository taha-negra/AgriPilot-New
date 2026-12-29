import {
  Injectable,
  InternalServerErrorException,
  Logger,
  NotFoundException,
} from "@nestjs/common";
import { DataSource } from "typeorm";
import type { OwnedListRule } from "./access.decorators";
import {
  OWNED_RESOURCES,
  OwnedReference,
  OwnedResource,
  readIds,
} from "./owned-resources";

const keyOf = (reference: OwnedReference) =>
  `${reference.resource}:${reference.id}`;

/** Repond a une seule question : cette donnee appartient-elle a ce compte ? */
@Injectable()
export class OwnershipService {
  private readonly logger = new Logger(OwnershipService.name);

  constructor(private readonly dataSource: DataSource) {}

  /**
   * Refuse la requete si une seule des donnees n'appartient pas au compte.
   * La reponse est la meme que la donnee existe ou non, pour ne pas reveler
   * les identifiants des autres comptes.
   */
  async assertOwned(idExploitant: number, references: OwnedReference[]) {
    const owned = await this.findOwned(idExploitant, references);
    const denied = references.find(
      (reference) => !owned.has(keyOf(reference)),
    );
    if (denied) {
      this.logger.warn(
        `Acces refuse : exploitant=${idExploitant} ${keyOf(denied)}`,
      );
      throw new NotFoundException(
        `${OWNED_RESOURCES[denied.resource].label} introuvable.`,
      );
    }
  }

  /** Retire d'une liste les lignes qui n'appartiennent pas au compte. */
  async keepOwned(idExploitant: number, rows: unknown, rule: OwnedListRule) {
    if (!Array.isArray(rows)) {
      throw new InternalServerErrorException("Liste inattendue.");
    }
    const idOf = (row: Record<string, unknown>) =>
      readIds(rule.resource, row[rule.column])[0];
    const references = rows
      .map(idOf)
      .filter((id) => id !== undefined)
      .map((id) => ({ resource: rule.resource, id }));
    const owned = await this.findOwned(idExploitant, references);
    return rows.filter((row) =>
      owned.has(keyOf({ resource: rule.resource, id: idOf(row) })),
    );
  }

  private async findOwned(
    idExploitant: number,
    references: OwnedReference[],
  ): Promise<Set<string>> {
    const owned = new Set<string>();
    const idsByResource = new Map<OwnedResource, Set<string>>();
    for (const reference of references) {
      if (reference.resource === "exploitant") {
        if (Number(reference.id) === idExploitant) owned.add(keyOf(reference));
        continue;
      }
      const ids = idsByResource.get(reference.resource) ?? new Set<string>();
      idsByResource.set(reference.resource, ids.add(reference.id));
    }
    if (idsByResource.size === 0) return owned;

    // Une seule requete pour toutes les ressources : la base est distante.
    const params: unknown[] = [idExploitant];
    const queries = [...idsByResource].map(([resource, ids]) => {
      const definition = OWNED_RESOURCES[resource];
      params.push([...ids]);
      const placeholder = `$${params.length}::${definition.textId ? "text" : "bigint"}[]`;
      return `SELECT '${resource}' AS resource, q.id::text AS id
              FROM (${definition.sql(placeholder)}) q
              WHERE q.owner = $1`;
    });
    const rows: OwnedReference[] = await this.dataSource.query(
      queries.join("\nUNION ALL\n"),
      params,
    );
    for (const row of rows) owned.add(keyOf(row));
    return owned;
  }
}
