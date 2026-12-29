import { StockService } from "./stock.service";

const purchase = {
  id_exploitation: 73,
  categorie: "autre",
  nom_intrant: "Caisses de récolte",
  quantite: 100,
  prix_total_paye: 1500,
  date_achat: "2026-12-25",
};

/** Fausse base : note chaque requete et dit si elle part dans la transaction. */
function fakeDatabase() {
  const queries: { sql: string; inTransaction: boolean }[] = [];
  const answer = (inTransaction: boolean) => async (sql: string) => {
    queries.push({ sql, inTransaction });
    if (sql.includes("INSERT INTO stock")) return [{ id_stock: 9 }];
    if (sql.includes("INSERT INTO autre_article_stock")) {
      return [{ id_intrant: 5, id_stock: 9 }];
    }
    if (sql.includes("INSERT INTO mouvement_stock_intrant")) {
      return sql.includes("RETURNING") ? [{ id_mouvement: 1 }] : [];
    }
    if (sql.includes("total_quantite")) {
      return [{ total_quantite: "100", total_montant: "1500" }];
    }
    if (sql.includes("WHERE i.id_article_autre = $1")) {
      return [
        {
          id_intrant: 5,
          id_stock: 9,
          nom_intrant: "Caisses de récolte",
          unite: "unite",
          id_exploitation: 73,
          quantite_stock: "0",
        },
      ];
    }
    return [];
  };
  const dataSource = {
    query: jest.fn(answer(false)),
    transaction: jest.fn(async (work: (manager: any) => Promise<any>) =>
      work({ query: answer(true) }),
    ),
  };
  return { dataSource, queries };
}

describe("StockService - achat d'un intrant", () => {
  it("enregistre l'achat sans modifier les tables dans la transaction", async () => {
    const { dataSource, queries } = fakeDatabase();
    const service = new StockService(dataSource as any);

    const saved = await service.createIntrantPurchase({ ...purchase } as any);

    expect(saved).toMatchObject({
      id_intrant: 5,
      type_intrant: "autre",
      prix_unitaire_pondere: 15,
    });
    const inTransaction = queries.filter((item) => item.inTransaction);
    expect(inTransaction.length).toBeGreaterThan(0);
    expect(
      inTransaction.filter(({ sql }) => /^\s*(CREATE|ALTER|DROP)\b/i.test(sql)),
    ).toEqual([]);
  });

  it("prend le verrou de l'exploitation avant de chercher l'article existant", async () => {
    const { dataSource, queries } = fakeDatabase();
    const service = new StockService(dataSource as any);

    await service.createIntrantPurchase({ ...purchase } as any);

    const [first, second] = queries.filter((item) => item.inTransaction);
    expect(first.sql).toContain("pg_advisory_xact_lock");
    expect(second.sql).toContain("LOWER(i.nom_article) = LOWER($2)");
  });
});
