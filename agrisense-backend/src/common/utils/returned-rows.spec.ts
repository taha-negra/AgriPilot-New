import { returnedRows } from "./returned-rows";

describe("returnedRows", () => {
  it("rend les lignes d'un INSERT ou d'un SELECT telles quelles", () => {
    expect(returnedRows([{ id: 1 }, { id: 2 }])).toEqual([
      { id: 1 },
      { id: 2 },
    ]);
    expect(returnedRows([])).toEqual([]);
  });

  it("retire le nombre ajoute par TypeORM a un UPDATE ou un DELETE", () => {
    expect(returnedRows([[{ id: 1 }], 1])).toEqual([{ id: 1 }]);
    expect(returnedRows([[], 0])[0]).toBeUndefined();
  });

  it("supporte l'absence de resultat", () => {
    expect(returnedRows(undefined)).toEqual([]);
  });
});
