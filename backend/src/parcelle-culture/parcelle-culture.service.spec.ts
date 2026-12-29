import { ParcelleCultureService } from "./parcelle-culture.service";

/** Une campagne sans recolte, avec deux travaux deja payes. */
function serviceWith(sales: {
  nombre_ventes: number;
  chiffre_affaires: number;
}) {
  const query = jest.fn(async (sql: string) => {
    if (sql.includes("FROM vente v")) return [sales];
    if (sql.includes("FROM production")) return [{ nombre_productions: 0 }];
    if (sql.includes("SELECT DISTINCT ON (oa.id_operation)")) {
      return [
        { id_operation: 1, cout_total_operation: "20000.41" },
        { id_operation: 2, cout_total_operation: "12594" },
      ];
    }
    if (sql.includes("operation_planifiee")) return [];
    return [
      {
        id_parcelle_culture: 5,
        id_parcelle: 4,
        id_exploitation: 1,
        statut_campagne: "EN_COURS",
      },
    ];
  });
  return new ParcelleCultureService({ query } as any);
}

describe("diagnosticCloture", () => {
  it("compte les travaux dans la marge, même avant la récolte", async () => {
    const check = await serviceWith({
      nombre_ventes: 0,
      chiffre_affaires: 0,
    }).diagnosticCloture(5);
    expect(check.margeProvisoireActuelle.marge).toBe(-32594.41);
  });

  it("retire ces travaux des ventes", async () => {
    const check = await serviceWith({
      nombre_ventes: 1,
      chiffre_affaires: 50000,
    }).diagnosticCloture(5);
    expect(check.margeProvisoireActuelle.marge).toBe(17405.59);
  });
});
