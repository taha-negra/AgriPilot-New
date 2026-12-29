import {
  BadRequestException,
  Injectable,
  NotFoundException,
  OnModuleInit,
  Logger,
} from "@nestjs/common";
import { DataSource } from "typeorm";
import { prepareAtStart } from "../common/utils/once";
import { CreateEquipementDto } from "./dto/create-equipement.dto";
import { UpdateEquipementDto } from "./dto/update-equipement.dto";
import { returnedRows } from "../common/utils/returned-rows";

type MaterialSeed = {
  nom: string;
  famille: string;
  typeMateriel: string;
  puissance: string | null;
  motorise: boolean;
  carburant: boolean;
  energie: string | null;
  duree: number;
  heures: number;
  residuel: number;
  conso: number | null;
  consoLabel: string | null;
  amortissementPct: number;
  reparationPct: number;
  categories: string[];
};

const MATERIAL_REFERENCES: MaterialSeed[] = [
  {
    nom: "Tracteur 2 roues motrices",
    famille: "Traction",
    typeMateriel: "Motorisé",
    puissance: "60-100 ch",
    motorise: true,
    carburant: true,
    energie: "diesel",
    duree: 20,
    heures: 300,
    residuel: 0.33,
    conso: 15.2,
    consoLabel: "0,19 L/ch.h",
    amortissementPct: 3.3,
    reparationPct: 2.31,
    categories: [
      "Préparation du sol",
      "Semis & plantation",
      "Fertilisation",
      "Traitement phytosanitaire",
      "Récolte",
      "Entretien cultural",
    ],
  },
  {
    nom: "Tracteur traction assistée (FWA)",
    famille: "Traction",
    typeMateriel: "Motorisé",
    puissance: "100-160 ch",
    motorise: true,
    carburant: true,
    energie: "diesel",
    duree: 15,
    heures: 450,
    residuel: 0.33,
    conso: 24.7,
    consoLabel: "0,19 L/ch.h",
    amortissementPct: 4.4,
    reparationPct: 2.73,
    categories: [
      "Préparation du sol",
      "Semis & plantation",
      "Fertilisation",
      "Traitement phytosanitaire",
      "Récolte",
      "Entretien cultural",
    ],
  },
  {
    nom: "Tracteur 4 roues motrices",
    famille: "Traction",
    typeMateriel: "Motorisé",
    puissance: "160-350+ ch",
    motorise: true,
    carburant: true,
    energie: "diesel",
    duree: 15,
    heures: 450,
    residuel: 0.33,
    conso: 48.5,
    consoLabel: "0,19 L/ch.h",
    amortissementPct: 4.4,
    reparationPct: 2.63,
    categories: [
      "Préparation du sol",
      "Semis & plantation",
      "Fertilisation",
      "Traitement phytosanitaire",
      "Récolte",
      "Entretien cultural",
    ],
  },
  {
    nom: "Tracteur montagne / pente",
    famille: "Traction",
    typeMateriel: "Motorisé",
    puissance: "70-110 ch",
    motorise: true,
    carburant: true,
    energie: "diesel",
    duree: 15,
    heures: 200,
    residuel: 0.33,
    conso: 14.5,
    consoLabel: "11-18 L/h",
    amortissementPct: 5.3,
    reparationPct: 3,
    categories: [
      "Préparation du sol",
      "Semis & plantation",
      "Fertilisation",
      "Traitement phytosanitaire",
      "Récolte",
      "Entretien cultural",
    ],
  },
  {
    nom: "Tracteur chenilles (crawler)",
    famille: "Traction",
    typeMateriel: "Motorisé",
    puissance: "20-100 ch",
    motorise: true,
    carburant: true,
    energie: "diesel",
    duree: 10,
    heures: 100,
    residuel: 0.33,
    conso: 10,
    consoLabel: "5-15 L/h",
    amortissementPct: 10,
    reparationPct: 2.2,
    categories: ["Préparation du sol", "Entretien cultural"],
  },
  {
    nom: "Quad agricole 4x4",
    famille: "Traction",
    typeMateriel: "Motorisé",
    puissance: "25-55 ch",
    motorise: true,
    carburant: true,
    energie: "essence",
    duree: 10,
    heures: 150,
    residuel: 0.33,
    conso: 4.75,
    consoLabel: "3,5-6 L/h",
    amortissementPct: 10,
    reparationPct: 5,
    categories: [
      "Surveillance / suivi cultural",
      "Entretien cultural",
      "Autre opération",
    ],
  },
  {
    nom: "Charrue portée 4-8 corps",
    famille: "Travail du sol",
    typeMateriel: "Traîné",
    puissance: "85-250 ch",
    motorise: false,
    carburant: false,
    energie: null,
    duree: 20,
    heures: 100,
    residuel: 0.33,
    conso: null,
    consoLabel: "16-45 L/h indicatif traction",
    amortissementPct: 3.3,
    reparationPct: 3.68,
    categories: ["Préparation du sol"],
  },
  {
    nom: "Déchaumeur à disques/dents",
    famille: "Travail du sol",
    typeMateriel: "Traîné",
    puissance: "120-200 ch",
    motorise: false,
    carburant: false,
    energie: null,
    duree: 10,
    heures: 150,
    residuel: 0.33,
    conso: null,
    consoLabel: "12-25 L/h indicatif traction",
    amortissementPct: 10,
    reparationPct: 2.5,
    categories: ["Préparation du sol"],
  },
  {
    nom: "Cultivateur / bineuse",
    famille: "Travail du sol",
    typeMateriel: "Traîné",
    puissance: "80-160 ch",
    motorise: false,
    carburant: false,
    energie: null,
    duree: 20,
    heures: 200,
    residuel: 0.33,
    conso: null,
    consoLabel: "8-15 L/h indicatif traction",
    amortissementPct: 3.3,
    reparationPct: 1.58,
    categories: ["Préparation du sol", "Entretien cultural"],
  },
  {
    nom: "Herse vibrante",
    famille: "Travail du sol",
    typeMateriel: "Traîné",
    puissance: "75-120 ch",
    motorise: false,
    carburant: false,
    energie: null,
    duree: 25,
    heures: 75,
    residuel: 0.33,
    conso: null,
    consoLabel: "5-10 L/h indicatif traction",
    amortissementPct: 2.7,
    reparationPct: 1.26,
    categories: ["Préparation du sol"],
  },
  {
    nom: "Herse rotative",
    famille: "Travail du sol",
    typeMateriel: "Motorisé",
    puissance: "120-180 ch",
    motorise: true,
    carburant: true,
    energie: "diesel",
    duree: 7,
    heures: 100,
    residuel: 0.33,
    conso: 16,
    consoLabel: "12-20 L/h",
    amortissementPct: 15,
    reparationPct: 4,
    categories: ["Préparation du sol"],
  },
  {
    nom: "Sous-soleuse (décompacteur)",
    famille: "Travail du sol",
    typeMateriel: "Traîné",
    puissance: "130-180 ch",
    motorise: false,
    carburant: false,
    energie: null,
    duree: 10,
    heures: 50,
    residuel: 0.33,
    conso: null,
    consoLabel: "20-35 L/h indicatif traction",
    amortissementPct: 10,
    reparationPct: 6.5,
    categories: ["Préparation du sol"],
  },
  {
    nom: "Labour vertical (strip-till lourd)",
    famille: "Travail du sol",
    typeMateriel: "Motorisé",
    puissance: "215-420 ch",
    motorise: true,
    carburant: true,
    energie: "diesel",
    duree: 20,
    heures: 100,
    residuel: 0.33,
    conso: 60,
    consoLabel: "40-80 L/h",
    amortissementPct: 3.3,
    reparationPct: 3.68,
    categories: ["Préparation du sol"],
  },
  {
    nom: "Rouleau agricole",
    famille: "Travail du sol",
    typeMateriel: "Traîné",
    puissance: "80-110 ch",
    motorise: false,
    carburant: false,
    energie: null,
    duree: 10,
    heures: 75,
    residuel: 0.33,
    conso: null,
    consoLabel: "3-5 L/h indicatif traction",
    amortissementPct: 10,
    reparationPct: 0.7,
    categories: ["Préparation du sol", "Semis & plantation"],
  },
  {
    nom: "Semoir céréales en ligne",
    famille: "Semis",
    typeMateriel: "Traîné",
    puissance: "100-160 ch",
    motorise: false,
    carburant: false,
    energie: null,
    duree: 10,
    heures: 100,
    residuel: 0.33,
    conso: null,
    consoLabel: "7-15 L/h indicatif traction",
    amortissementPct: 6.7,
    reparationPct: 4.2,
    categories: ["Semis & plantation"],
  },
  {
    nom: "Semoir monograine (maïs)",
    famille: "Semis",
    typeMateriel: "Traîné",
    puissance: "110-200 ch",
    motorise: false,
    carburant: false,
    energie: null,
    duree: 15,
    heures: 200,
    residuel: 0.33,
    conso: null,
    consoLabel: "21-38 L/h indicatif traction",
    amortissementPct: 4.4,
    reparationPct: 3.15,
    categories: ["Semis & plantation"],
  },
  {
    nom: "Semoir semis direct (SD)",
    famille: "Semis",
    typeMateriel: "Traîné",
    puissance: "130-240 ch",
    motorise: false,
    carburant: false,
    energie: null,
    duree: 10,
    heures: 150,
    residuel: 0.33,
    conso: null,
    consoLabel: "15-30 L/h indicatif traction",
    amortissementPct: 10,
    reparationPct: 3,
    categories: ["Semis & plantation"],
  },
  {
    nom: "Planteuse pommes de terre",
    famille: "Semis",
    typeMateriel: "Traîné",
    puissance: "80-110 ch",
    motorise: false,
    carburant: false,
    energie: null,
    duree: 10,
    heures: 80,
    residuel: 0.33,
    conso: null,
    consoLabel: "5-9 L/h indicatif traction",
    amortissementPct: 15,
    reparationPct: 30,
    categories: ["Semis & plantation"],
  },
  {
    nom: "Épandeur engrais centrifuge",
    famille: "Fertilisation & amendements",
    typeMateriel: "Porté",
    puissance: "80-120 ch",
    motorise: false,
    carburant: false,
    energie: null,
    duree: 10,
    heures: 600,
    residuel: 0.33,
    conso: null,
    consoLabel: "3-6 L/h indicatif traction",
    amortissementPct: 12,
    reparationPct: 0.65,
    categories: ["Fertilisation"],
  },
  {
    nom: "Épandeur fumier solide",
    famille: "Fertilisation & amendements",
    typeMateriel: "Traîné",
    puissance: "100-170 ch",
    motorise: false,
    carburant: false,
    energie: null,
    duree: 10,
    heures: 100,
    residuel: 0.33,
    conso: null,
    consoLabel: "13-25 L/h indicatif traction",
    amortissementPct: 6.7,
    reparationPct: 4.62,
    categories: ["Fertilisation"],
  },
  {
    nom: "Tonne à lisier avec rampe",
    famille: "Fertilisation & amendements",
    typeMateriel: "Traîné",
    puissance: "100-230 ch",
    motorise: false,
    carburant: false,
    energie: null,
    duree: 11,
    heures: 700,
    residuel: 0.33,
    conso: null,
    consoLabel: "15-35 L/h indicatif traction",
    amortissementPct: 9,
    reparationPct: 2.5,
    categories: ["Fertilisation"],
  },
  {
    nom: "Pulvérisateur automoteur",
    famille: "Protection des cultures",
    typeMateriel: "Motorisé",
    puissance: "140-250 ch",
    motorise: true,
    carburant: true,
    energie: "diesel",
    duree: 8,
    heures: 200,
    residuel: 0.33,
    conso: 25.5,
    consoLabel: "16-35 L/h",
    amortissementPct: 8.3,
    reparationPct: 3.68,
    categories: ["Traitement phytosanitaire"],
  },
  {
    nom: "Pulvérisateur traîné grande largeur",
    famille: "Protection des cultures",
    typeMateriel: "Traîné",
    puissance: "110-140 ch",
    motorise: false,
    carburant: false,
    energie: null,
    duree: 10,
    heures: 150,
    residuel: 0.33,
    conso: null,
    consoLabel: "10-15 L/h indicatif traction",
    amortissementPct: 12,
    reparationPct: 2.5,
    categories: ["Traitement phytosanitaire"],
  },
  {
    nom: "Bineuse guidage caméra",
    famille: "Protection des cultures",
    typeMateriel: "Traîné",
    puissance: "90-130 ch",
    motorise: false,
    carburant: false,
    energie: null,
    duree: 10,
    heures: 120,
    residuel: 0.33,
    conso: null,
    consoLabel: "8-12 L/h indicatif traction",
    amortissementPct: 15,
    reparationPct: 3.94,
    categories: ["Entretien cultural"],
  },
  {
    nom: "Moissonneuse-batteuse",
    famille: "Récolte",
    typeMateriel: "Motorisé",
    puissance: "275-550 ch",
    motorise: true,
    carburant: true,
    energie: "diesel",
    duree: 12,
    heures: 250,
    residuel: 0.33,
    conso: 65,
    consoLabel: "50-80 L/h",
    amortissementPct: 5.6,
    reparationPct: 2.63,
    categories: ["Récolte"],
  },
  {
    nom: "Ensileuse automotrice",
    famille: "Récolte",
    typeMateriel: "Motorisé",
    puissance: "300-800 ch",
    motorise: true,
    carburant: true,
    energie: "diesel",
    duree: 10,
    heures: 400,
    residuel: 0.33,
    conso: 155,
    consoLabel: "100-210 L/h",
    amortissementPct: 6.7,
    reparationPct: 8.4,
    categories: ["Récolte"],
  },
  {
    nom: "Arracheuse betteraves",
    famille: "Récolte",
    typeMateriel: "Motorisé",
    puissance: "550+ ch",
    motorise: true,
    carburant: true,
    energie: "diesel",
    duree: 7,
    heures: 250,
    residuel: 0.33,
    conso: 90,
    consoLabel: "60-120 L/h",
    amortissementPct: 20,
    reparationPct: 25,
    categories: ["Récolte"],
  },
  {
    nom: "Arracheuse pommes de terre",
    famille: "Récolte",
    typeMateriel: "Motorisé",
    puissance: "400 ch",
    motorise: true,
    carburant: true,
    energie: "diesel",
    duree: 7,
    heures: 150,
    residuel: 0.33,
    conso: 65,
    consoLabel: "60-70 L/h",
    amortissementPct: 20,
    reparationPct: 66,
    categories: ["Récolte"],
  },
  {
    nom: "Bec cueilleur céréales",
    famille: "Récolte",
    typeMateriel: "Passif",
    puissance: null,
    motorise: false,
    carburant: false,
    energie: null,
    duree: 15,
    heures: 250,
    residuel: 0.33,
    conso: null,
    consoLabel: null,
    amortissementPct: 4.4,
    reparationPct: 2.79,
    categories: ["Récolte"],
  },
  {
    nom: "Bec cueilleur maïs",
    famille: "Récolte",
    typeMateriel: "Passif",
    puissance: null,
    motorise: false,
    carburant: false,
    energie: null,
    duree: 15,
    heures: 100,
    residuel: 0.33,
    conso: null,
    consoLabel: null,
    amortissementPct: 4.4,
    reparationPct: 2.94,
    categories: ["Récolte"],
  },
  {
    nom: "Faucheuse-conditionneuse",
    famille: "Fenaison",
    typeMateriel: "Motorisé",
    puissance: "85-110 ch",
    motorise: true,
    carburant: true,
    energie: "diesel",
    duree: 15,
    heures: 150,
    residuel: 0.33,
    conso: 13,
    consoLabel: "10-16 L/h",
    amortissementPct: 4.4,
    reparationPct: 2.63,
    categories: ["Récolte"],
  },
  {
    nom: "Faneuse rotative",
    famille: "Fenaison",
    typeMateriel: "Traîné",
    puissance: "70-90 ch",
    motorise: false,
    carburant: false,
    energie: null,
    duree: 10,
    heures: 170,
    residuel: 0.33,
    conso: null,
    consoLabel: "5-8 L/h indicatif traction",
    amortissementPct: 10,
    reparationPct: 1,
    categories: ["Récolte"],
  },
  {
    nom: "Andaineur double rotor",
    famille: "Fenaison",
    typeMateriel: "Traîné",
    puissance: "80-100 ch",
    motorise: false,
    carburant: false,
    energie: null,
    duree: 10,
    heures: 150,
    residuel: 0.33,
    conso: null,
    consoLabel: "6-10 L/h indicatif traction",
    amortissementPct: 10,
    reparationPct: 1.5,
    categories: ["Récolte"],
  },
  {
    nom: "Presse balles rondes",
    famille: "Fenaison",
    typeMateriel: "Traîné",
    puissance: "100-160 ch",
    motorise: false,
    carburant: false,
    energie: null,
    duree: 15,
    heures: 100,
    residuel: 0.33,
    conso: null,
    consoLabel: "13-18 L/h indicatif traction",
    amortissementPct: 4.4,
    reparationPct: 1.58,
    categories: ["Récolte"],
  },
  {
    nom: "Presse grosses balles carrées",
    famille: "Fenaison",
    typeMateriel: "Traîné",
    puissance: "160-210 ch",
    motorise: false,
    carburant: false,
    energie: null,
    duree: 15,
    heures: 150,
    residuel: 0.33,
    conso: null,
    consoLabel: "20-35 L/h indicatif traction",
    amortissementPct: 4.4,
    reparationPct: 1.79,
    categories: ["Récolte"],
  },
  {
    nom: "Presse petites balles carrées",
    famille: "Fenaison",
    typeMateriel: "Traîné",
    puissance: "60-80 ch",
    motorise: false,
    carburant: false,
    energie: null,
    duree: 20,
    heures: 100,
    residuel: 0.33,
    conso: null,
    consoLabel: "5-9 L/h indicatif traction",
    amortissementPct: 3.3,
    reparationPct: 1.05,
    categories: ["Récolte"],
  },
  {
    nom: "Enrubanneuse",
    famille: "Fenaison",
    typeMateriel: "Traîné",
    puissance: "80 ch",
    motorise: false,
    carburant: false,
    energie: null,
    duree: 10,
    heures: 600,
    residuel: 0.33,
    conso: null,
    consoLabel: "2-4 L/h indicatif traction",
    amortissementPct: 15,
    reparationPct: 0.26,
    categories: ["Récolte"],
  },
  {
    nom: "Remorque autochargeuse",
    famille: "Fenaison",
    typeMateriel: "Traîné",
    puissance: "150-240 ch",
    motorise: false,
    carburant: false,
    energie: null,
    duree: 12,
    heures: 220,
    residuel: 0.33,
    conso: null,
    consoLabel: "15-25 L/h indicatif traction",
    amortissementPct: 10,
    reparationPct: 0.3,
    categories: ["Récolte", "Autre opération"],
  },
  {
    nom: "Chariot télescopique",
    famille: "Manutention & logistique",
    typeMateriel: "Motorisé",
    puissance: "110-140 ch",
    motorise: true,
    carburant: true,
    energie: "diesel",
    duree: 7,
    heures: 700,
    residuel: 0.33,
    conso: 10.5,
    consoLabel: "9-12 L/h",
    amortissementPct: 15,
    reparationPct: 10,
    categories: ["Récolte", "Autre opération"],
  },
  {
    nom: "Tractopelle",
    famille: "Manutention & logistique",
    typeMateriel: "Motorisé",
    puissance: "90 ch",
    motorise: true,
    carburant: true,
    energie: "diesel",
    duree: 7,
    heures: 100,
    residuel: 0.33,
    conso: 7.6,
    consoLabel: "7,6 L/h",
    amortissementPct: 20,
    reparationPct: 10.1,
    categories: ["Préparation du sol", "Autre opération"],
  },
  {
    nom: "Remorque agricole",
    famille: "Manutention & logistique",
    typeMateriel: "Traîné",
    puissance: "100-160 ch",
    motorise: false,
    carburant: false,
    energie: null,
    duree: 15,
    heures: 350,
    residuel: 0.33,
    conso: null,
    consoLabel: "5-12 L/h indicatif traction",
    amortissementPct: 7,
    reparationPct: 1.5,
    categories: ["Récolte", "Autre opération"],
  },
  {
    nom: "Bétaillère",
    famille: "Manutention & logistique",
    typeMateriel: "Traîné",
    puissance: "80-120 ch",
    motorise: false,
    carburant: false,
    energie: null,
    duree: 12,
    heures: 200,
    residuel: 0.33,
    conso: null,
    consoLabel: "6-10 L/h indicatif traction",
    amortissementPct: 10,
    reparationPct: 0.8,
    categories: ["Autre opération"],
  },
  {
    nom: "Chariot à grain",
    famille: "Manutention & logistique",
    typeMateriel: "Traîné",
    puissance: "100-130 ch",
    motorise: false,
    carburant: false,
    energie: null,
    duree: 20,
    heures: 250,
    residuel: 0.33,
    conso: null,
    consoLabel: "5-8 L/h indicatif traction",
    amortissementPct: 3.3,
    reparationPct: 2.1,
    categories: ["Récolte"],
  },
  {
    nom: "Broyeur de haies",
    famille: "Divers",
    typeMateriel: "Motorisé",
    puissance: "100-130 ch",
    motorise: true,
    carburant: true,
    energie: "diesel",
    duree: 10,
    heures: 300,
    residuel: 0.33,
    conso: 20,
    consoLabel: "15-25 L/h",
    amortissementPct: 25,
    reparationPct: 8.5,
    categories: ["Entretien cultural"],
  },
  {
    nom: "Tarière agricole",
    famille: "Divers",
    typeMateriel: "Motorisé",
    puissance: "80 ch",
    motorise: true,
    carburant: true,
    energie: "diesel",
    duree: 15,
    heures: 100,
    residuel: 0.33,
    conso: 6.7,
    consoLabel: "6,7 L/h",
    amortissementPct: 10,
    reparationPct: 1.5,
    categories: ["Préparation du sol", "Autre opération"],
  },
  {
    nom: "Enrouleur d'irrigation",
    famille: "Divers",
    typeMateriel: "Passif",
    puissance: null,
    motorise: false,
    carburant: false,
    energie: null,
    duree: 20,
    heures: 900,
    residuel: 0.33,
    conso: null,
    consoLabel: null,
    amortissementPct: 10,
    reparationPct: 0.14,
    categories: ["Irrigation"],
  },
  {
    nom: "Autre matériel agricole",
    famille: "Divers",
    typeMateriel: "Autre",
    puissance: null,
    motorise: false,
    carburant: false,
    energie: null,
    duree: 10,
    heures: 100,
    residuel: 0.33,
    conso: null,
    consoLabel: null,
    amortissementPct: 10,
    reparationPct: 2,
    categories: ["Autre opération"],
  },
];

@Injectable()
export class EquipementService implements OnModuleInit {
  private readonly logger = new Logger(EquipementService.name);
  private schemaReady?: Promise<void>;

  constructor(private readonly dataSource: DataSource) {}

  onModuleInit() {
    prepareAtStart(this.logger, () => this.ensureSchema());
  }

  async ensureSchema() {
    this.schemaReady ??= this.dataSource
      .query(
        `CREATE TABLE IF NOT EXISTS materiel_reference (
          id_materiel_reference SERIAL PRIMARY KEY,
          nom VARCHAR(180) UNIQUE NOT NULL,
          famille VARCHAR(120) NOT NULL,
          type_materiel VARCHAR(60),
          puissance_reference_ch VARCHAR(80),
          est_motorise BOOLEAN DEFAULT FALSE,
          consomme_carburant_directement BOOLEAN DEFAULT FALSE,
          type_energie_possible VARCHAR(40),
          duree_vie_defaut_ans NUMERIC(8,2) DEFAULT 10,
          heures_annuelles_suggerees NUMERIC(10,2) DEFAULT 150,
          taux_valeur_residuelle_defaut NUMERIC(8,4) DEFAULT 0.33,
          consommation_reference_l_h NUMERIC(10,3),
          consommation_reference_libelle VARCHAR(120),
          taux_amortissement_reference_pct NUMERIC(8,2),
          taux_reparation_reference_pct NUMERIC(8,2),
          categories_operations_compatibles TEXT,
          actif BOOLEAN DEFAULT TRUE,
          ordre_affichage INTEGER DEFAULT 0,
          created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
          updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
        )`,
      )
      .then(() =>
        this.dataSource.query(
          `ALTER TABLE materiel_reference
            ADD COLUMN IF NOT EXISTS type_materiel VARCHAR(60),
            ADD COLUMN IF NOT EXISTS puissance_reference_ch VARCHAR(80),
            ADD COLUMN IF NOT EXISTS consommation_reference_libelle VARCHAR(120),
            ADD COLUMN IF NOT EXISTS taux_amortissement_reference_pct NUMERIC(8,2),
            ADD COLUMN IF NOT EXISTS taux_reparation_reference_pct NUMERIC(8,2)`,
        ),
      )
      .then(() =>
        this.dataSource.query(
          `ALTER TABLE materiel_reference
           ALTER COLUMN taux_valeur_residuelle_defaut SET DEFAULT 0.33`,
        ),
      )
      .then(() =>
        this.dataSource.query(
          `ALTER TABLE equipement_materiel
            ADD COLUMN IF NOT EXISTS id_materiel_reference INTEGER REFERENCES materiel_reference(id_materiel_reference),
            ADD COLUMN IF NOT EXISTS nom_interne VARCHAR(180),
            ADD COLUMN IF NOT EXISTS marque VARCHAR(100),
            ADD COLUMN IF NOT EXISTS modele VARCHAR(100),
            ADD COLUMN IF NOT EXISTS etat_acquisition VARCHAR(40),
            ADD COLUMN IF NOT EXISTS annee_acquisition INTEGER,
            ADD COLUMN IF NOT EXISTS annee_fabrication INTEGER,
            ADD COLUMN IF NOT EXISTS heures_utilisation_avant_achat NUMERIC(12,2),
            ADD COLUMN IF NOT EXISTS majoration_reparation_occasion_pct NUMERIC(8,2),
            ADD COLUMN IF NOT EXISTS cout_remise_etat_initiale_mad NUMERIC(14,2) DEFAULT 0,
            ADD COLUMN IF NOT EXISTS etat_actuel VARCHAR(40),
            ADD COLUMN IF NOT EXISTS actif BOOLEAN DEFAULT TRUE,
            ADD COLUMN IF NOT EXISTS prix_achat_mad NUMERIC(14,2) DEFAULT 0,
            ADD COLUMN IF NOT EXISTS cout_annuel_entretien_mad NUMERIC(14,2) DEFAULT 0,
            ADD COLUMN IF NOT EXISTS duree_vie_retenue_ans NUMERIC(8,2),
            ADD COLUMN IF NOT EXISTS heures_annuelles_retenues NUMERIC(10,2),
            ADD COLUMN IF NOT EXISTS taux_valeur_residuelle_applique NUMERIC(8,4),
            ADD COLUMN IF NOT EXISTS valeur_residuelle_estimee_mad NUMERIC(14,2),
            ADD COLUMN IF NOT EXISTS type_carburant VARCHAR(40),
            ADD COLUMN IF NOT EXISTS puissance_ch NUMERIC(10,2),
            ADD COLUMN IF NOT EXISTS consommation_moyenne_l_h NUMERIC(10,3),
            ADD COLUMN IF NOT EXISTS amortissement_annuel_mad NUMERIC(14,2),
            ADD COLUMN IF NOT EXISTS amortissement_horaire_mad_h NUMERIC(14,4),
            ADD COLUMN IF NOT EXISTS entretien_horaire_mad_h NUMERIC(14,4),
            ADD COLUMN IF NOT EXISTS cout_horaire_hors_carburant_mad_h NUMERIC(14,4),
            ADD COLUMN IF NOT EXISTS remarque TEXT,
            ADD COLUMN IF NOT EXISTS updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP`,
        ),
      )
      .then(() => this.seedReferences())
      .then(() => undefined);
    return this.schemaReady;
  }

  private async seedReferences() {
    let order = 1;
    for (const material of MATERIAL_REFERENCES) {
      await this.dataSource.query(
        `INSERT INTO materiel_reference (
           nom, famille, type_materiel, puissance_reference_ch,
           est_motorise, consomme_carburant_directement,
           type_energie_possible, duree_vie_defaut_ans, heures_annuelles_suggerees,
           taux_valeur_residuelle_defaut, consommation_reference_l_h,
           consommation_reference_libelle, taux_amortissement_reference_pct,
           taux_reparation_reference_pct, categories_operations_compatibles,
           actif, ordre_affichage
         )
         VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11,$12,$13,$14,$15,TRUE,$16)
         ON CONFLICT (nom) DO UPDATE SET
           famille = EXCLUDED.famille,
           type_materiel = EXCLUDED.type_materiel,
           puissance_reference_ch = EXCLUDED.puissance_reference_ch,
           est_motorise = EXCLUDED.est_motorise,
           consomme_carburant_directement = EXCLUDED.consomme_carburant_directement,
           type_energie_possible = EXCLUDED.type_energie_possible,
           duree_vie_defaut_ans = EXCLUDED.duree_vie_defaut_ans,
           heures_annuelles_suggerees = EXCLUDED.heures_annuelles_suggerees,
           taux_valeur_residuelle_defaut = EXCLUDED.taux_valeur_residuelle_defaut,
           consommation_reference_l_h = EXCLUDED.consommation_reference_l_h,
           consommation_reference_libelle = EXCLUDED.consommation_reference_libelle,
           taux_amortissement_reference_pct = EXCLUDED.taux_amortissement_reference_pct,
           taux_reparation_reference_pct = EXCLUDED.taux_reparation_reference_pct,
           categories_operations_compatibles = EXCLUDED.categories_operations_compatibles,
           actif = TRUE,
           ordre_affichage = EXCLUDED.ordre_affichage,
           updated_at = CURRENT_TIMESTAMP`,
        [
          material.nom,
          material.famille,
          material.typeMateriel,
          material.puissance,
          material.motorise,
          material.carburant,
          material.energie,
          material.duree,
          material.heures,
          material.residuel,
          material.conso,
          material.consoLabel,
          material.amortissementPct,
          material.reparationPct,
          material.categories.join("|"),
          order++,
        ],
      );
    }
    await this.dataSource.query(
      `UPDATE materiel_reference
       SET actif = FALSE, updated_at = CURRENT_TIMESTAMP
       WHERE nom <> ALL($1::text[])`,
      [MATERIAL_REFERENCES.map((material) => material.nom)],
    );
  }

  private text(value: unknown): string | null {
    const text = String(value ?? "").trim();
    return text.length ? text : null;
  }

  private number(value: unknown): number | null {
    if (value === undefined || value === null || value === "") return null;
    const number = Number(value);
    return Number.isFinite(number) ? number : null;
  }

  private formatLocalDate(date: Date) {
    const year = date.getFullYear();
    const month = String(date.getMonth() + 1).padStart(2, "0");
    const day = String(date.getDate()).padStart(2, "0");
    return `${year}-${month}-${day}`;
  }

  private normalizeDate(value: unknown): string | null {
    if (value === null || value === undefined) return null;
    if (value instanceof Date) {
      return Number.isNaN(value.getTime()) ? null : this.formatLocalDate(value);
    }
    const text = String(value).trim();
    if (!text) return null;
    const iso = text.match(/^(\d{4}-\d{2}-\d{2})/);
    if (iso) return iso[1];
    const parsed = new Date(text);
    if (!Number.isNaN(parsed.getTime())) {
      return this.formatLocalDate(parsed);
    }
    throw new BadRequestException("La date d'acquisition est invalide.");
  }

  private positive(value: unknown, label: string) {
    const number = this.number(value);
    if (number === null || number <= 0) {
      throw new BadRequestException(`${label} doit être supérieur à 0.`);
    }
    return number;
  }

  private nonNegative(value: unknown, label: string) {
    const number = this.number(value) ?? 0;
    if (number < 0) {
      throw new BadRequestException(`${label} doit être positif ou nul.`);
    }
    return number;
  }

  private estimateUsedRepairIncreasePct(
    reference: any,
    acquisitionYear: number,
    manufacturingYear: number | null,
    usedHoursBeforePurchase: number | null,
    currentState: string | null,
  ) {
    const refLife = Math.max(Number(reference.duree_vie_defaut_ans ?? 10), 1);
    const refHours = Math.max(
      Number(reference.heures_annuelles_suggerees ?? 150),
      1,
    );
    const currentYear = new Date().getFullYear();
    const ageYear = manufacturingYear ?? acquisitionYear;
    const machineAgeYears = Math.max(currentYear - ageYear, 0);
    const ageRatio = Math.min(machineAgeYears / refLife, 1);
    const hourRatio =
      usedHoursBeforePurchase !== null
        ? Math.min(usedHoursBeforePurchase / (refLife * refHours), 1)
        : 0;
    const wearRatio = Math.max(ageRatio, hourRatio, 0.2);
    let suggestion = 15 + wearRatio * 60;
    const state = this.normalizeKeyword(currentState);
    if (state === "moyen") suggestion += 10;
    if (state.includes("reparer")) suggestion += 25;
    if (state === "tres_bon") suggestion -= 5;
    return Number(Math.min(Math.max(suggestion, 10), 100).toFixed(2));
  }

  private estimateUsefulLifeForUsedEquipment(
    reference: any,
    acquisitionYear: number,
    manufacturingYear: number | null,
    usedHoursBeforePurchase: number | null,
  ) {
    const refLife = Math.max(Number(reference.duree_vie_defaut_ans ?? 10), 1);
    const refHours = Math.max(
      Number(reference.heures_annuelles_suggerees ?? 150),
      1,
    );
    const ageAtPurchase =
      manufacturingYear !== null
        ? Math.max(acquisitionYear - manufacturingYear, 0)
        : 0;
    const hoursEquivalentYears =
      usedHoursBeforePurchase !== null ? usedHoursBeforePurchase / refHours : 0;
    const consumedLife = Math.max(ageAtPurchase, hoursEquivalentYears);
    return Math.max(Number((refLife - consumedLife).toFixed(2)), 1);
  }

  private normalizeKeyword(value: unknown): string {
    return String(value ?? "")
      .trim()
      .toLowerCase()
      .normalize("NFD")
      .replace(/[\u0300-\u036f]/g, "")
      .replace(/[’']/g, "")
      .replace(/[&/]+/g, " ")
      .replace(/[\s-]+/g, "_");
  }

  private async reference(id: number) {
    const rows = await this.dataSource.query(
      "SELECT * FROM materiel_reference WHERE id_materiel_reference = $1",
      [id],
    );
    if (!rows.length) {
      throw new BadRequestException("Type de matériel introuvable.");
    }
    return rows[0];
  }

  private async assertExploitationExists(idExploitation: number) {
    const rows = await this.dataSource.query(
      "SELECT 1 FROM exploitation WHERE id_exploitation = $1",
      [idExploitation],
    );
    if (!rows.length) {
      throw new BadRequestException(
        "Exploitation introuvable. Rechargez l'application puis réessayez.",
      );
    }
  }

  private async assertFournisseurExists(idFournisseur: number | null) {
    if (!idFournisseur) return;
    const rows = await this.dataSource.query(
      "SELECT 1 FROM fournisseur WHERE id_fournisseur = $1",
      [idFournisseur],
    );
    if (!rows.length) {
      throw new BadRequestException("Fournisseur introuvable.");
    }
  }

  private rethrowAsBusinessError(error: any): never {
    if (error?.response?.statusCode) throw error;
    if (error?.code === "23503") {
      const constraint = String(error.constraint ?? "");
      if (constraint.includes("id_exploitation")) {
        throw new BadRequestException(
          "Exploitation introuvable. Rechargez l'application puis réessayez.",
        );
      }
      if (constraint.includes("id_fournisseur")) {
        throw new BadRequestException("Fournisseur introuvable.");
      }
      if (constraint.includes("id_materiel_reference")) {
        throw new BadRequestException("Type de matériel introuvable.");
      }
      throw new BadRequestException(
        "Une référence liée à cet équipement est introuvable.",
      );
    }
    if (error?.code === "22007") {
      throw new BadRequestException("Une date de l'équipement est invalide.");
    }
    if (error?.code === "23502") {
      throw new BadRequestException(
        "Une information obligatoire de l'équipement est manquante.",
      );
    }
    throw error;
  }

  private async preparePayload(dto: Record<string, any>) {
    await this.ensureSchema();
    const idReference = Number(dto.id_materiel_reference ?? 0);
    const reference = await this.reference(idReference);
    const idExploitation = Number(dto.id_exploitation ?? 0);
    if (!idExploitation) {
      throw new BadRequestException("L'exploitation est obligatoire.");
    }
    await this.assertExploitationExists(idExploitation);
    const idFournisseur = dto.id_fournisseur
      ? Number(dto.id_fournisseur)
      : null;
    await this.assertFournisseurExists(idFournisseur);

    const purchasePrice = this.nonNegative(
      dto.prix_achat_mad,
      "Le prix d'achat",
    );
    const acquisitionState =
      this.normalizeKeyword(this.text(dto.etat_acquisition) ?? "neuf") ===
      "occasion"
        ? "occasion"
        : "neuf";
    const isUsed = acquisitionState === "occasion";
    const acquisitionYear = Number(
      dto.annee_acquisition ?? new Date().getFullYear(),
    );
    if (!Number.isFinite(acquisitionYear) || acquisitionYear <= 1900) {
      throw new BadRequestException("L'année d'acquisition est obligatoire.");
    }
    const usedHoursBeforePurchase = isUsed
      ? this.number(dto.heures_utilisation_avant_achat)
      : null;
    if (usedHoursBeforePurchase !== null && usedHoursBeforePurchase < 0) {
      throw new BadRequestException(
        "Les heures déjà effectuées doivent être positives ou nulles.",
      );
    }
    const manufacturingYear = this.number(dto.annee_fabrication);
    const currentState = this.text(dto.etat_actuel) ?? "bon";
    const explicitUsedRepairIncreasePct = this.number(
      dto.majoration_reparation_occasion_pct,
    );
    if (
      explicitUsedRepairIncreasePct !== null &&
      explicitUsedRepairIncreasePct < 0
    ) {
      throw new BadRequestException(
        "La majoration des réparations d'occasion doit être positive ou nulle.",
      );
    }
    const usedRepairIncreasePct = isUsed
      ? (explicitUsedRepairIncreasePct ??
        this.estimateUsedRepairIncreasePct(
          reference,
          acquisitionYear,
          manufacturingYear,
          usedHoursBeforePurchase,
          currentState,
        ))
      : null;
    const reconditioningCost = isUsed
      ? this.nonNegative(
          dto.cout_remise_etat_initiale_mad,
          "Le coût de remise en état",
        )
      : 0;
    const defaultLife = isUsed
      ? this.estimateUsefulLifeForUsedEquipment(
          reference,
          acquisitionYear,
          manufacturingYear,
          usedHoursBeforePurchase,
        )
      : reference.duree_vie_defaut_ans;
    const life = this.positive(
      dto.duree_vie_retenue_ans ?? defaultLife,
      "La durée de vie retenue",
    );
    const annualHours = this.positive(
      dto.heures_annuelles_retenues ?? reference.heures_annuelles_suggerees,
      "Les heures annuelles retenues",
    );
    const residualRate =
      this.number(dto.taux_valeur_residuelle_applique) ??
      Number(reference.taux_valeur_residuelle_defaut ?? 0.33);
    if (residualRate < 0) {
      throw new BadRequestException(
        "Le taux de valeur résiduelle doit être positif ou nul.",
      );
    }

    const age = new Date().getFullYear() - acquisitionYear;
    const explicitAnnualMaintenance = this.number(
      dto.cout_annuel_entretien_mad,
    );
    const repairRatePct = this.number(reference.taux_reparation_reference_pct);
    let annualMaintenance: number;
    if (explicitAnnualMaintenance === null && repairRatePct !== null) {
      const baseMaintenance = (purchasePrice * repairRatePct) / 100;
      const usedMaintenance = isUsed
        ? baseMaintenance * (1 + (usedRepairIncreasePct ?? 0) / 100)
        : baseMaintenance;
      const firstYearReconditioning =
        isUsed && age <= 1 ? reconditioningCost : 0;
      annualMaintenance = Number(
        (usedMaintenance + firstYearReconditioning).toFixed(2),
      );
    } else {
      annualMaintenance = this.nonNegative(
        dto.cout_annuel_entretien_mad,
        "Le coût annuel d'entretien",
      );
    }
    const residualValue = Number((purchasePrice * residualRate).toFixed(2));
    const annualDepreciation =
      age > life
        ? 0
        : Number(((purchasePrice - residualValue) / life).toFixed(2));
    const hourlyDepreciation = Number(
      (annualDepreciation / annualHours).toFixed(4),
    );
    const hourlyMaintenance = Number(
      (annualMaintenance / annualHours).toFixed(4),
    );
    const hourlyWithoutFuel = Number(
      (hourlyDepreciation + hourlyMaintenance).toFixed(4),
    );
    const consumesFuel = reference.consomme_carburant_directement === true;
    const fuelType = this.text(
      dto.type_carburant ?? reference.type_energie_possible,
    );
    if (consumesFuel && !fuelType) {
      throw new BadRequestException(
        "Le type de carburant est obligatoire pour un matériel motorisé.",
      );
    }

    return {
      id_exploitation: idExploitation,
      id_fournisseur: idFournisseur,
      type_em: this.text(dto.type_em) ?? reference.nom,
      date_acquisition:
        this.normalizeDate(dto.date_acquisition) ?? `${acquisitionYear}-01-01`,
      cout_utilisation: hourlyWithoutFuel,
      etat: this.text(dto.etat) ?? this.text(dto.etat_actuel) ?? "bon",
      id_materiel_reference: idReference,
      nom_interne: this.text(dto.nom_interne) ?? reference.nom,
      marque: this.text(dto.marque),
      modele: this.text(dto.modele),
      etat_acquisition: acquisitionState,
      annee_acquisition: acquisitionYear,
      annee_fabrication: manufacturingYear,
      heures_utilisation_avant_achat: usedHoursBeforePurchase,
      majoration_reparation_occasion_pct: usedRepairIncreasePct,
      cout_remise_etat_initiale_mad: reconditioningCost,
      etat_actuel: currentState,
      actif: dto.actif === undefined || dto.actif === null ? true : !!dto.actif,
      prix_achat_mad: purchasePrice,
      cout_annuel_entretien_mad: annualMaintenance,
      duree_vie_retenue_ans: life,
      heures_annuelles_retenues: annualHours,
      taux_valeur_residuelle_applique: residualRate,
      valeur_residuelle_estimee_mad: residualValue,
      type_carburant: fuelType,
      puissance_ch: this.number(dto.puissance_ch),
      consommation_moyenne_l_h:
        this.number(dto.consommation_moyenne_l_h) ??
        this.number(reference.consommation_reference_l_h),
      amortissement_annuel_mad: annualDepreciation,
      amortissement_horaire_mad_h: hourlyDepreciation,
      entretien_horaire_mad_h: hourlyMaintenance,
      cout_horaire_hors_carburant_mad_h: hourlyWithoutFuel,
      remarque: this.text(dto.remarque),
    };
  }

  private equipmentColumns() {
    return [
      "id_exploitation",
      "id_fournisseur",
      "type_em",
      "date_acquisition",
      "cout_utilisation",
      "etat",
      "id_materiel_reference",
      "nom_interne",
      "marque",
      "modele",
      "etat_acquisition",
      "annee_acquisition",
      "annee_fabrication",
      "heures_utilisation_avant_achat",
      "majoration_reparation_occasion_pct",
      "cout_remise_etat_initiale_mad",
      "etat_actuel",
      "actif",
      "prix_achat_mad",
      "cout_annuel_entretien_mad",
      "duree_vie_retenue_ans",
      "heures_annuelles_retenues",
      "taux_valeur_residuelle_applique",
      "valeur_residuelle_estimee_mad",
      "type_carburant",
      "puissance_ch",
      "consommation_moyenne_l_h",
      "amortissement_annuel_mad",
      "amortissement_horaire_mad_h",
      "entretien_horaire_mad_h",
      "cout_horaire_hors_carburant_mad_h",
      "remarque",
    ];
  }

  async findReferences() {
    await this.ensureSchema();
    return this.dataSource.query(
      "SELECT * FROM materiel_reference WHERE COALESCE(actif, TRUE) = TRUE ORDER BY famille, ordre_affichage, nom",
    );
  }

  async findReference(id: number) {
    await this.ensureSchema();
    return this.reference(id);
  }

  async findCompatibleReferences(category: string) {
    await this.ensureSchema();
    const clean = this.normalizeKeyword(category);
    if (!clean || clean === "tous") {
      return this.findReferences();
    }
    const rows = await this.findReferences();
    return rows.filter((row: any) =>
      String(row.categories_operations_compatibles ?? "")
        .split("|")
        .some((item) => this.normalizeKeyword(item) === clean),
    );
  }

  async create(dto: CreateEquipementDto) {
    try {
      const data = await this.preparePayload(dto as Record<string, any>);
      const columns = this.equipmentColumns();
      const values = columns.map((column) => (data as any)[column] ?? null);
      const result = await this.dataSource.query(
        `INSERT INTO equipement_materiel (${columns.join(", ")})
         VALUES (${columns.map((_, index) => `$${index + 1}`).join(", ")})
         RETURNING *`,
        values,
      );
      return result[0];
    } catch (error) {
      this.rethrowAsBusinessError(error);
    }
  }

  async findAll() {
    await this.ensureSchema();
    return this.dataSource.query(
      `SELECT em.*, mr.nom AS nom_reference, mr.famille, mr.est_motorise,
              mr.consomme_carburant_directement, mr.type_energie_possible,
              mr.type_materiel, mr.puissance_reference_ch,
              mr.consommation_reference_l_h, mr.consommation_reference_libelle,
              mr.taux_amortissement_reference_pct,
              mr.taux_reparation_reference_pct,
              mr.categories_operations_compatibles
       FROM equipement_materiel em
       LEFT JOIN materiel_reference mr ON mr.id_materiel_reference = em.id_materiel_reference
       ORDER BY COALESCE(em.actif, TRUE) DESC, em.nom_interne, em.id_em`,
    );
  }

  async findByExploitation(idExploitation: number) {
    await this.ensureSchema();
    return this.dataSource.query(
      `SELECT em.*, mr.nom AS nom_reference, mr.famille, mr.est_motorise,
              mr.consomme_carburant_directement, mr.type_energie_possible,
              mr.type_materiel, mr.puissance_reference_ch,
              mr.consommation_reference_l_h, mr.consommation_reference_libelle,
              mr.taux_amortissement_reference_pct,
              mr.taux_reparation_reference_pct,
              mr.categories_operations_compatibles
       FROM equipement_materiel em
       LEFT JOIN materiel_reference mr ON mr.id_materiel_reference = em.id_materiel_reference
       WHERE em.id_exploitation = $1
       ORDER BY COALESCE(em.actif, TRUE) DESC, em.nom_interne, em.id_em`,
      [idExploitation],
    );
  }

  async findOne(id: number) {
    await this.ensureSchema();
    const rows = await this.dataSource.query(
      `SELECT em.*, mr.nom AS nom_reference, mr.famille, mr.est_motorise,
              mr.consomme_carburant_directement, mr.type_energie_possible,
              mr.type_materiel, mr.puissance_reference_ch,
              mr.consommation_reference_l_h, mr.consommation_reference_libelle,
              mr.taux_amortissement_reference_pct,
              mr.taux_reparation_reference_pct,
              mr.categories_operations_compatibles
       FROM equipement_materiel em
       LEFT JOIN materiel_reference mr ON mr.id_materiel_reference = em.id_materiel_reference
       WHERE em.id_em = $1`,
      [id],
    );
    if (!rows[0]) {
      throw new NotFoundException("Équipement introuvable");
    }
    return rows[0];
  }

  async update(id: number, dto: UpdateEquipementDto) {
    try {
      await this.ensureSchema();
      const current = await this.dataSource.query(
        "SELECT * FROM equipement_materiel WHERE id_em = $1",
        [id],
      );
      if (!current.length) {
        throw new NotFoundException("Équipement introuvable");
      }
      const data = await this.preparePayload({ ...current[0], ...dto });
      const columns = this.equipmentColumns();
      const assignments = columns
        .map((column, index) => `${column} = $${index + 1}`)
        .join(", ");
      const values = columns.map((column) => (data as any)[column] ?? null);
      const result = returnedRows(
        await this.dataSource.query(
          `UPDATE equipement_materiel
         SET ${assignments}, updated_at = CURRENT_TIMESTAMP
         WHERE id_em = $${columns.length + 1}
         RETURNING *`,
          [...values, id],
        ),
      );
      return { equipement: result[0] };
    } catch (error) {
      this.rethrowAsBusinessError(error);
    }
  }

  async setActive(id: number, actif: boolean) {
    await this.ensureSchema();
    const result = returnedRows(
      await this.dataSource.query(
        `UPDATE equipement_materiel
       SET actif = $1, updated_at = CURRENT_TIMESTAMP
       WHERE id_em = $2
       RETURNING *`,
        [actif, id],
      ),
    );
    if (!result[0]) {
      throw new NotFoundException("Équipement introuvable");
    }
    return result[0];
  }

  async remove(id: number) {
    return this.setActive(id, false);
  }
}
