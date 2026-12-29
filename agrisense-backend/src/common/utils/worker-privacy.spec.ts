import { workerRedactor } from "./worker-privacy";

const clean = workerRedactor([
  {
    nom_mo: "Youssef El Idrissi",
    nom: "El Idrissi",
    prenom: "Youssef",
    cin: "ZZ123456",
    telephone: "0600000000",
  },
  { nom_mo: "Aïcha Aït-Ali", cin: "ZZ999" },
]);

describe("workerRedactor", () => {
  it("retire nom, CIN et telephone d'un texte", () => {
    expect(
      clean("Youssef El Idrissi (CIN ZZ123456, 0600000000) a taillé 6 h."),
    ).toBe("un ouvrier (CIN un ouvrier, un ouvrier) a taillé 6 h.");
  });

  it("reconnait un nom inverse, sans accents, en majuscules ou avec un tiret", () => {
    expect(clean("EL IDRISSI Youssef, aicha ait ali et Aïcha Aït-Ali")).toBe(
      "un ouvrier, un ouvrier et un ouvrier",
    );
  });

  it("ne touche ni aux autres mots, ni aux nombres plus longs", () => {
    const text = "Récolte d’août : 1ZZ9990 kg, l'équipe a fini — très bien.";
    expect(clean(text)).toBe(text);
  });

  it("nettoie les objets et les listes, sauf les noms de lieux", () => {
    const date = new Date("2026-12-28T10:00:00Z");
    expect(
      clean({
        nom_parcelle: "Youssef El Idrissi",
        date,
        cout: 12,
        vide: null,
        historique: [{ reponse: "Vu avec Youssef El Idrissi" }],
      }),
    ).toEqual({
      nom_parcelle: "Youssef El Idrissi",
      date,
      cout: 12,
      vide: null,
      historique: [{ reponse: "Vu avec un ouvrier" }],
    });
  });

  it("laisse tout passer quand la ferme n'a pas d'ouvrier", () => {
    expect(workerRedactor([])("Arroser la parcelle")).toBe(
      "Arroser la parcelle",
    );
    expect(workerRedactor([{ nom_mo: null, cin: "" }])("Arroser")).toBe(
      "Arroser",
    );
  });
});
