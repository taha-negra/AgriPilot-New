import { buildInsertFragments, buildUpdateFragments } from "./sql-columns";

describe("buildInsertFragments", () => {
  it("construit colonnes/placeholders/valeurs pour un DTO complet", () => {
    const r = buildInsertFragments(["nom", "prenom", "email"], {
      nom: "Demo",
      prenom: "Test",
      email: "a@b.com",
    });
    expect(r.columns).toBe("nom, prenom, email");
    expect(r.placeholders).toBe("$1, $2, $3");
    expect(r.values).toEqual(["Demo", "Test", "a@b.com"]);
  });

  it("remplace les colonnes absentes du DTO par null", () => {
    const r = buildInsertFragments(["nom", "telephone"], { nom: "Demo" });
    expect(r.values).toEqual(["Demo", null]);
  });

  it("preserve l'ordre des colonnes meme si le DTO est dans un autre ordre", () => {
    const r = buildInsertFragments(["a", "b", "c"], { c: 3, a: 1, b: 2 });
    expect(r.values).toEqual([1, 2, 3]);
  });
});

describe("buildUpdateFragments", () => {
  it("ne genere des assignments que pour les colonnes definies dans le DTO", () => {
    const r = buildUpdateFragments(["nom", "prenom", "email"], {
      nom: "Demo",
      email: "x@y.com",
    });
    expect(r.fields).toEqual(["nom", "email"]);
    expect(r.assignments).toBe("nom = $1, email = $2");
    expect(r.values).toEqual(["Demo", "x@y.com"]);
  });

  it("renvoie une chaine vide si aucune colonne n'est definie", () => {
    const r = buildUpdateFragments(["nom"], {});
    expect(r.fields).toEqual([]);
    expect(r.assignments).toBe("");
    expect(r.values).toEqual([]);
  });

  it("respecte placeholderOffset pour reserver $1 a une clause WHERE", () => {
    const r = buildUpdateFragments(
      ["nom", "prenom"],
      { nom: "A", prenom: "B" },
      1,
    );
    expect(r.assignments).toBe("nom = $2, prenom = $3");
  });

  it("ne confond pas null avec undefined : null est une valeur a affecter", () => {
    const r = buildUpdateFragments(["telephone", "adresse"], {
      telephone: null,
      adresse: undefined,
    });
    expect(r.fields).toEqual(["telephone"]);
    expect(r.values).toEqual([null]);
  });
});
