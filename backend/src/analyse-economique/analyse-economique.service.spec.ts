import { AnalyseEconomiqueService } from "./analyse-economique.service";

function serviceWithMocks() {
  return new AnalyseEconomiqueService({ query: jest.fn() } as any) as any;
}

function plannedRow(overrides: Record<string, any>) {
  return {
    id_operation_planifiee: 1,
    id_plan: 1,
    id_parcelle: 1,
    nom_parcelle: "Parcelle Nord",
    culture: "Tomate",
    variete: "Roma",
    campagne: "Campagne 2026",
    categorie_operation: "Fertilisation",
    nom_operation: "Fertilisation",
    operation_code: "FERTILISATION",
    superficie_parcelle: 2,
    date_planifiee: "2026-04-10",
    statut_execution: "non_executee",
    id_operation_reelle: null,
    ...overrides,
  };
}

describe("AnalyseEconomiqueService - main-d'oeuvre permanente hybride", () => {
  it("priorise les heures utilisateur sur les heures de reference", () => {
    const service = serviceWithMocks();
    const operation = service.plannedOperationFromRow(
      plannedRow({
        heures_estimees_utilisateur_par_ha: 5,
        heures_standard_par_ha: 8,
        superficie_parcelle: 3,
      }),
    );

    expect(operation.heuresUtiliseesParHa).toBe(5);
    expect(operation.sourceHeures).toBe("UTILISATEUR");
    expect(operation.effortPrevu).toBe(15);
    expect(operation.statut).toBe("OK");
  });

  it("utilise la reference comme fallback si l'utilisateur ne renseigne rien", () => {
    const service = serviceWithMocks();
    const operation = service.plannedOperationFromRow(
      plannedRow({
        heures_estimees_utilisateur_par_ha: null,
        heures_reference_par_ha: 7,
        superficie_parcelle: 2,
      }),
    );

    expect(operation.heuresUtiliseesParHa).toBe(7);
    expect(operation.sourceHeures).toBe("REFERENCE");
    expect(operation.effortPrevu).toBe(14);
  });

  it("signale les heures prevues manquantes sans inventer de valeur", () => {
    const service = serviceWithMocks();
    const operation = service.plannedOperationFromRow(
      plannedRow({
        heures_estimees_utilisateur_par_ha: null,
        heures_reference_par_ha: null,
        heures_standard_par_ha: null,
      }),
    );

    expect(operation.heuresUtiliseesParHa).toBeNull();
    expect(operation.sourceHeures).toBe("MANQUANTE");
    expect(operation.statut).toBe("HEURES_PREVUES_MANQUANTES");
  });

  it("calcule un ratio final, provisoire et previsionnel selon l'avancement", async () => {
    const service = serviceWithMocks();
    service.plannedOperationRows = jest.fn().mockResolvedValue([
      plannedRow({
        id_operation_planifiee: 11,
        id_parcelle: 1,
        nom_parcelle: "Parcelle A",
        heures_estimees_utilisateur_par_ha: 10,
        superficie_parcelle: 10,
        statut_execution: "executee",
        id_operation_reelle: 101,
      }),
      plannedRow({
        id_operation_planifiee: 21,
        id_parcelle: 2,
        nom_parcelle: "Parcelle B",
        heures_estimees_utilisateur_par_ha: 4,
        superficie_parcelle: 10,
        statut_execution: "executee",
        id_operation_reelle: 201,
      }),
      plannedRow({
        id_operation_planifiee: 22,
        id_parcelle: 2,
        nom_parcelle: "Parcelle B",
        nom_operation: "Recolte",
        heures_estimees_utilisateur_par_ha: 6,
        superficie_parcelle: 10,
      }),
      plannedRow({
        id_operation_planifiee: 31,
        id_parcelle: 3,
        nom_parcelle: "Parcelle C",
        heures_estimees_utilisateur_par_ha: 2,
        superficie_parcelle: 10,
      }),
    ]);
    service.realOperationRows = jest.fn().mockResolvedValue([
      {
        idOperation: 101,
        idOperationPlanifiee: 11,
        idParcelle: 1,
        nomParcelle: "Parcelle A",
        heuresReellesMainOeuvrePermanente: 120,
        heuresReellesDisponibles: true,
      },
      {
        idOperation: 201,
        idOperationPlanifiee: 21,
        idParcelle: 2,
        nomParcelle: "Parcelle B",
        heuresReellesMainOeuvrePermanente: 40,
        heuresReellesDisponibles: true,
      },
    ]);

    const result = await service.effortRatioMainOeuvrePermanente(1, 2026);

    const a = result.parcelles.find((row: any) => row.idParcelle === 1);
    const b = result.parcelles.find((row: any) => row.idParcelle === 2);
    const c = result.parcelles.find((row: any) => row.idParcelle === 3);
    expect(a.statutRatio).toBe("RATIO_FINAL");
    expect(a.effortUtiliseRatio).toBe(120);
    expect(b.statutRatio).toBe("RATIO_PROVISOIRE");
    expect(b.effortUtiliseRatio).toBe(100);
    expect(c.statutRatio).toBe("RATIO_PREVISIONNEL");
    expect(c.effortUtiliseRatio).toBe(20);
    expect(result.effortTotalUtilise).toBe(240);
    expect(a.ratioUtilise).toBe(0.5);
  });

  it("impute la masse salariale mensuelle avec le ratio hybride", async () => {
    const service = serviceWithMocks();
    service.effortRatioMainOeuvrePermanente = jest.fn().mockResolvedValue({
      statut: "RATIO_PROVISOIRE",
      effortTotalUtilise: 100,
      parcelles: [
        {
          idParcelle: 1,
          nomParcelle: "Nord",
          culture: "Tomate",
          effortPrevu: 60,
          effortReel: 20,
          effortRestantPrevu: 40,
          effortUtiliseRatio: 60,
          effortTotalUtilise: 100,
          ratioUtilise: 0.6,
          statutRatio: "RATIO_PROVISOIRE",
        },
        {
          idParcelle: 2,
          nomParcelle: "Sud",
          culture: "Oignon",
          effortPrevu: 40,
          effortReel: 0,
          effortRestantPrevu: 40,
          effortUtiliseRatio: 40,
          effortTotalUtilise: 100,
          ratioUtilise: 0.4,
          statutRatio: "RATIO_PREVISIONNEL",
        },
      ],
    });
    service.effortPrevisionnelMainOeuvre = jest.fn().mockResolvedValue({});
    service.masseSalarialePermanenteMensuelle = jest
      .fn()
      .mockResolvedValue({ masseSalarialeMensuelle: 10000, salaries: [] });

    const result = await service.imputationMensuelleMainOeuvrePermanente(
      1,
      2026,
      4,
    );

    expect(result.methodeCalcul).toBe("ABC_HYBRIDE_HEURES_HOMME_V1");
    expect(result.imputation[0].parcelles[0].coutImpute).toBe(6000);
    expect(result.imputation[0].parcelles[0].statutImputation).toBe(
      "IMPUTATION_PROVISOIRE",
    );
    expect(result.imputation[0].parcelles[1].coutImpute).toBe(4000);
    expect(result.imputation[0].parcelles[1].statutImputation).toBe(
      "IMPUTATION_PREVISIONNELLE",
    );
  });

  it("n'utilise pas les heures prevues comme fallback quand la campagne est cloturee", async () => {
    const service = serviceWithMocks();
    service.plannedOperationRows = jest.fn().mockResolvedValue([
      plannedRow({
        id_operation_planifiee: 11,
        id_parcelle: 1,
        nom_parcelle: "Parcelle A",
        heures_estimees_utilisateur_par_ha: 10,
        superficie_parcelle: 10,
        statut_execution: "executee",
        id_operation_reelle: 101,
        statut_campagne: "CLOTUREE",
      }),
    ]);
    service.realOperationRows = jest.fn().mockResolvedValue([
      {
        idOperation: 101,
        idOperationPlanifiee: 11,
        idParcelle: 1,
        nomParcelle: "Parcelle A",
        heuresReellesMainOeuvrePermanente: null,
        heuresReellesDisponibles: false,
        statutCampagneSource: "CLOTUREE",
      },
    ]);

    const result = await service.effortRatioMainOeuvrePermanente(1, 2026);
    const parcel = result.parcelles[0];

    expect(parcel.statutCampagne).toBe("CLOTUREE");
    expect(parcel.effortPrevu).toBe(100);
    expect(parcel.effortUtiliseRatio).toBe(0);
    expect(parcel.statutRatio).toBe("DONNEES_REELLES_INCOMPLETES");
  });

  it("refuse l'ajustement final quand les ratios ne sont pas finaux", async () => {
    const service = serviceWithMocks();
    service.effortRatioMainOeuvrePermanente = jest.fn().mockResolvedValue({
      effortTotalUtilise: 80,
      parcelles: [
        {
          idParcelle: 1,
          nomParcelle: "Nord",
          statutRatio: "RATIO_PROVISOIRE",
        },
      ],
    });

    const result = await service.ajustementFinalMainOeuvrePermanente(
      1,
      2026,
      4,
    );

    expect(result.statut).toBe("DONNEES_INSUFFISANTES");
    expect(result.ajustements).toEqual([]);
  });
});

describe("AnalyseEconomiqueService - historique annuel d'une parcelle", () => {
  function historyService(fixed: { available: boolean; fixed: Map<number, number> }) {
    const service = serviceWithMocks();
    service.marginParcelContext = jest.fn().mockResolvedValue({ idExploitation: 73 });
    service.saleAmountExpression = jest.fn().mockReturnValue("v.montant");
    service.operationDirectCostExpression = jest.fn().mockReturnValue("oa.cout");
    service.fixedCostsByParcel = jest.fn().mockResolvedValue(fixed);
    service.dataSource.query
      .mockResolvedValueOnce([{ annee: 2026, recettes: "246700", charges_vente: "9800" }])
      .mockResolvedValueOnce([{ annee: 2026, charges_directes: "78103.27" }]);
    return service;
  }

  it("deduit aussi les frais de vente, comme la marge de la parcelle", async () => {
    const service = historyService({ available: true, fixed: new Map([[1, 35360.58]]) });
    const [row] = await service.historiqueEconomiqueParcelle(1);

    expect(row.chargesVente).toBe(9800);
    expect(row.charges).toBe(123263.85);
    expect(row.margeComplete).toBe(123436.15);
    expect(row.marge).toBe(123436.15);
  });

  it("garde la marge brute quand le cout fixe est inconnu", async () => {
    const service = historyService({ available: false, fixed: new Map() });
    const [row] = await service.historiqueEconomiqueParcelle(1);

    expect(row.charges).toBe(78103.27);
    expect(row.margeComplete).toBeNull();
    expect(row.marge).toBe(168596.73);
  });

  it("n'est finale qu'une fois la campagne cloturee", async () => {
    const statutAvec = async (context: Record<string, unknown>) => {
      const service = historyService({ available: true, fixed: new Map() });
      service.marginParcelContext.mockResolvedValue({ idExploitation: 73, ...context });
      const [row] = await service.historiqueEconomiqueParcelle(1);
      return row.statut;
    };

    expect(await statutAvec({ campagneCloturee: true, dateDebut: "2026-04-12" })).toBe("FINAL");
    expect(await statutAvec({ campagneCloturee: false, dateDebut: "2026-04-12" })).toBe("PROVISOIRE");
  });
});

describe("AnalyseEconomiqueService - marge d'une campagne cloturee", () => {
  function marginService(statut: string) {
    const service = serviceWithMocks();
    service.marginBaseParcels = jest.fn().mockResolvedValue([
      { id_parcelle: 1, nom_parcelle: "Nord", superficie_parcelle: "2", statut_campagne: statut },
    ]);
    service.marginCostsByParcel = jest.fn().mockResolvedValue(new Map([[1, { couts_directs: "4000" }]]));
    service.marginSalesByParcel = jest.fn().mockResolvedValue(new Map([[1, { recettes: "10000" }]]));
    service.fixedCostsByParcel = jest
      .fn()
      .mockResolvedValue({ available: true, fixed: new Map([[1, 1000]]) });
    return service;
  }

  it("est finale sans avoir a le demander", async () => {
    const [closed] = await marginService("CLOTUREE").margesParParcelle(73, { annee: 2026 });
    const [open] = await marginService("EN_COURS").margesParParcelle(73, { annee: 2026 });

    expect(closed.statutCampagne).toBe("FINALE");
    expect(open.statutCampagne).toBe("PROVISOIRE");
  });

  it("repartit les salaires permanents comme la page Marges", async () => {
    const service = serviceWithMocks();
    service.fixedCostsByParcel = jest
      .fn()
      .mockResolvedValueOnce({ available: true, fixed: new Map([[1, 1200]]) })
      .mockResolvedValueOnce({ available: false, fixed: new Map([[1, 999]]) })
      .mockResolvedValueOnce({ available: true, fixed: new Map([[1, 800.5]]) });

    const fixed = await service.fixedCostsForFinalCampaign(
      73,
      1,
      "2026-11-12",
      "2027-01-08",
      new Map(),
    );

    expect(service.fixedCostsByParcel.mock.calls.map((call: any[]) => call[1])).toEqual([
      { annee: 2026, mois: 11 },
      { annee: 2026, mois: 12 },
      { annee: 2027, mois: 1 },
    ]);
    expect(fixed.cout).toBe(2000.5);
    expect(fixed.disponible).toBe(true);
  });

  it("nomme la recolte en entier, pas seulement la facon de faire", async () => {
    const service = serviceWithMocks();
    service.dataSource.query.mockResolvedValue([
      { categorie: "Recolte", operation: "Manuelle" },
      { categorie: "Récolte", operation: "Mecanisee" },
      { categorie: "Recolte", operation: "Mixte" },
      { categorie: "Recolte", operation: "Deuxième récolte" },
      { categorie: "Fertilisation", operation: "Manuelle" },
      { categorie: null, operation: "Fumure de fond" },
    ]);
    const costs = await service.marginDetailCosts(1, {});

    expect(costs.map((cost: any) => cost.operation)).toEqual([
      "Récolte manuelle",
      "Récolte mécanisée",
      "Récolte manuelle et mécanisée",
      "Deuxième récolte",
      "Manuelle",
      "Fumure de fond",
    ]);
  });
});
