import { economicBalance, localDay, taskStatus } from "./chatbot-context";

describe("economicBalance", () => {
  it("calcule la marge de chaque parcelle et de l'exploitation", () => {
    const { total_exploitation, par_parcelle } = economicBalance(
      [
        {
          id_parcelle: 1,
          nom_parcelle: "Hangar",
          cout_operations: "29639.23",
          dont_main_oeuvre_occasionnelle: "11440.00",
        },
        { id_parcelle: 2, nom_parcelle: "Puits", cout_operations: "30050.08" },
      ],
      [
        {
          id_parcelle: 1,
          nombre_ventes: 3,
          chiffre_affaires: "91700.00",
          charges_vente: "2400.00",
        },
      ],
    );

    expect(par_parcelle[0]).toMatchObject({
      nom_parcelle: "Hangar",
      dont_main_oeuvre_occasionnelle: 11440,
      nombre_ventes: 3,
      marge_avant_charges_fixes: 59660.77,
    });
    expect(par_parcelle[1]).toMatchObject({
      nombre_ventes: 0,
      chiffre_affaires: 0,
      marge_avant_charges_fixes: -30050.08,
    });
    expect(total_exploitation).toMatchObject({
      cout_operations: 59689.31,
      chiffre_affaires: 91700,
      marge_avant_charges_fixes: 29610.69,
    });
  });
});

describe("taskStatus", () => {
  const today = "2026-12-28";
  it.each([
    ["2026-12-26", "2026-12-20", "2027-01-05", "en retard, encore dans la periode conseillee"],
    ["2026-12-26", "2026-12-20", "2026-12-27", "en retard, periode conseillee depassee"],
    ["2026-12-28", "2026-12-26", "2026-12-30", "a faire aujourd'hui"],
    ["2027-01-01", "2026-12-22", "2027-01-16", "peut deja etre faite"],
    ["2027-01-20", "2027-01-18", "2027-01-25", "a venir"],
    [null, null, null, "sans date"],
  ])("prevue le %s (du %s au %s) : %s", (date, start, end, expected) => {
    expect(
      taskStatus(
        { date_prevue: date, periode_debut: start, periode_fin: end },
        today,
      ),
    ).toBe(expected);
  });

  it("utilise le jour local", () => {
    expect(localDay(new Date(2026, 0, 5, 0, 30))).toBe("2026-01-05");
  });
});
