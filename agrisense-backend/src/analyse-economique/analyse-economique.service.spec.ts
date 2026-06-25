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
