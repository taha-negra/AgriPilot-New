import {
  backfillOperationStockMovements,
  recordIntrantStockMovement,
} from "./intrant-stock";

const SCHEMA_CHANGE = /^\s*(CREATE|ALTER|DROP|LOCK)\b/i;

/** Fausse base : `available` est la quantite lue une fois le verrou obtenu. */
function fakeExecutor(available: number) {
  const queries: string[] = [];
  const query = jest.fn(async (sql: string, _parameters?: any[]) => {
    queries.push(sql);
    if (sql.includes("AS id_intrant")) {
      return [
        {
          id_intrant: 5,
          id_stock: 9,
          nom_intrant: "Ammonitrate 33,5%",
          prix_unitaire: "5.500",
          unite: "kg",
          id_exploitation: 73,
          quantite_stock: "100",
        },
      ];
    }
    if (sql.includes("AS quantite_stock FROM stock")) {
      return [{ quantite_stock: available }];
    }
    if (sql.includes("INSERT INTO mouvement_stock_intrant")) {
      return [{ id_mouvement: 1 }];
    }
    return [];
  });
  const position = (fragment: string) =>
    queries.findIndex((sql) => sql.includes(fragment));
  return { executor: { query }, query, queries, position };
}

const fertilizer = { type_intrant: "fertilisant", id_fertilisant: 5 };

describe("recordIntrantStockMovement", () => {
  it("ne modifie jamais les tables pendant une transaction", async () => {
    const { executor, queries } = fakeExecutor(100);

    await recordIntrantStockMovement(executor, fertilizer, {
      stockDelta: 40,
      typeMouvement: "entree",
      dateMouvement: "2026-12-25",
    });

    expect(queries.filter((sql) => SCHEMA_CHANGE.test(sql))).toEqual([]);
  });

  it("verrouille le stock de l'exploitation avant de lire et de modifier la quantite", async () => {
    const { executor, query, position } = fakeExecutor(100);

    await recordIntrantStockMovement(executor, fertilizer, {
      stockDelta: -40,
      typeMouvement: "sortie_operation",
      dateMouvement: "2026-12-25",
    });

    const lock = position("pg_advisory_xact_lock");
    expect(lock).toBeGreaterThanOrEqual(0);
    expect(query.mock.calls[lock][1]).toEqual([expect.any(Number), 73]);
    expect(lock).toBeLessThan(position("AS quantite_stock FROM stock"));
    expect(lock).toBeLessThan(position("UPDATE stock"));
  });

  it("refuse une sortie quand le stock a ete consomme entre-temps", async () => {
    // 100 kg au moment du choix de l'article, 10 kg une fois le verrou obtenu.
    const { executor, position } = fakeExecutor(10);

    await expect(
      recordIntrantStockMovement(executor, fertilizer, {
        stockDelta: -40,
        typeMouvement: "sortie_operation",
        dateMouvement: "2026-12-25",
      }),
    ).rejects.toThrow("Stock insuffisant. Disponible : 10, demandé : 40.");
    expect(position("UPDATE stock")).toBe(-1);
    expect(position("INSERT INTO mouvement_stock_intrant")).toBe(-1);
  });
});

describe("prepareIntrantStock", () => {
  /** Module neuf a chaque test : la preparation est memorisee par le module. */
  function freshPrepare() {
    let prepare!: (typeof import("./intrant-stock"))["prepareIntrantStock"];
    jest.isolateModules(() => {
      prepare = require("./intrant-stock").prepareIntrantStock;
    });
    return prepare;
  }

  it("ne met les tables a niveau qu'une fois, meme pour des appels simultanes", async () => {
    const prepare = freshPrepare();
    const query = jest.fn().mockResolvedValue([]);

    await Promise.all([prepare({ query }), prepare({ query })]);
    const statements = query.mock.calls.length;
    await prepare({ query });

    expect(statements).toBeGreaterThan(0);
    expect(query).toHaveBeenCalledTimes(statements);
    const texts = query.mock.calls.map(([sql]) => sql);
    expect(new Set(texts).size).toBe(texts.length);
  });

  it("reessaie apres un echec", async () => {
    const prepare = freshPrepare();
    const query = jest
      .fn()
      .mockRejectedValueOnce(new Error("connexion coupee"))
      .mockResolvedValue([]);

    await expect(prepare({ query })).rejects.toThrow("connexion coupee");
    await expect(prepare({ query })).resolves.toBeUndefined();
  });
});

describe("backfillOperationStockMovements", () => {
  it("ignore les operations dont la sortie est deja enregistree, quel que soit son nom", async () => {
    const query = jest.fn().mockResolvedValue([]);

    await backfillOperationStockMovements({ query });

    const sql = query.mock.calls[0][0];
    expect(sql).toContain("NOT EXISTS");
    expect(sql).toContain("m.type_mouvement <> 'ajustement'");
    expect(sql).not.toContain("m.type_mouvement = 'utilisation_operation'");
  });
});
