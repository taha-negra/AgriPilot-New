import axios from "axios";
import { ChatbotService } from "./chatbot.service";

const worker = {
  nom_mo: "Youssef El Idrissi",
  nom: "El Idrissi",
  prenom: "Youssef",
  cin: "ZZ123456",
  telephone: "0600000000",
};

/** Fausse base : une parcelle, un ouvrier, et son nom dans plusieurs textes. */
function fakeDatabase() {
  const queries: string[] = [];
  const query = jest.fn(async (sql: string, values: unknown[] = []) => {
    queries.push(sql);
    if (sql.includes("INSERT INTO chatbot")) {
      return [{ question_utilisateur: values[5], reponse_chatbot: values[6] }];
    }
    if (sql.includes("mo.telephone")) return [worker];
    if (sql.includes("LEFT JOIN LATERAL")) {
      return [{ id_parcelle: 1, nom_parcelle: "Parcelle du Puits" }];
    }
    if (sql.includes("SELECT p.*")) {
      return [{ id_parcelle: 1, nom_parcelle: "Parcelle du Puits" }];
    }
    if (sql.includes("SELECT question_utilisateur, reponse_chatbot")) {
      return [
        {
          question_utilisateur: "Qui a taillé ?",
          reponse_chatbot: "Youssef El Idrissi (ZZ123456) a taillé 6 h.",
        },
      ];
    }
    if (sql.includes("SELECT * FROM operation_agricole")) {
      return [{ id_operation: 4, remarques: "Fait par El Idrissi Youssef" }];
    }
    return [];
  });
  return { dataSource: { query }, queries };
}

describe("ChatbotService - donnees envoyees a l'IA", () => {
  afterEach(() => jest.restoreAllMocks());

  it.each([
    [" modele/a:free, modele/b:free ,", { models: ["modele/a:free", "modele/b:free"] }],
    ["modele/a:free", { model: "modele/a:free" }],
  ])("transmet le ou les modeles configures (%s)", async (setting, expected) => {
    const post = jest.spyOn(axios, "post").mockResolvedValue({
      data: { choices: [{ message: { content: "Réponse" } }] },
    });
    const service = new ChatbotService(
      fakeDatabase().dataSource as any,
      {
        get: (key: string) =>
          ({ OPENROUTER_API_KEY: "test", OPENROUTER_MODEL: setting })[key],
      } as any,
    );

    await service.create({
      id_exploitant: 7,
      question_utilisateur: "Que faire cette semaine ?",
    } as any);

    const { model, models } = post.mock.calls[0][1] as any;
    expect(JSON.parse(JSON.stringify({ model, models }))).toEqual(expected);
  });

  it("envoie le detail de la parcelle meme quand la ferme a beaucoup d'operations", async () => {
    const post = jest.spyOn(axios, "post").mockResolvedValue({
      data: { choices: [{ message: { content: "Réponse" } }] },
    });
    const { dataSource } = fakeDatabase();
    const answer = dataSource.query.getMockImplementation()!;
    dataSource.query.mockImplementation(async (sql, values) => {
      if (sql.includes("dont_main_oeuvre_occasionnelle")) {
        return [
          {
            id_parcelle: 1,
            nom_parcelle: "Parcelle du Puits",
            dont_main_oeuvre_occasionnelle: "27500.00",
          },
        ] as any;
      }
      if (sql.includes("FROM operation_planifiee op")) {
        return [
          { nom_operation: "Préparation du sol", stade_associe: null },
        ] as any;
      }
      if (sql.includes("oa.categorie_operation")) {
        return Array.from({ length: 40 }, (_, index) => ({
          id_operation: index,
          type_operation: "Traitement ".repeat(200),
        })) as any;
      }
      return answer(sql, values);
    });
    const service = new ChatbotService(
      dataSource as any,
      { get: (key: string) => (key === "OPENROUTER_API_KEY" ? "test" : "") } as any,
    );

    await service.create({
      id_exploitant: 7,
      question_utilisateur: "Coût de la main-d'œuvre sur la Parcelle du Puits ?",
    } as any);

    const prompt = (post.mock.calls[0][1] as any).messages[1].content;
    expect(prompt).toContain('"dont_main_oeuvre_occasionnelle":27500');
    expect(prompt).toContain("Préparation du sol");
    expect(prompt).toContain("Fait par un ouvrier");
    expect(prompt).toMatch(/"date_du_jour":"\w+ \d+ \S+ \d{4}"/);
    expect(prompt).toContain("contexte tronque");
    // Ni champs vides, ni identifiants techniques.
    expect(prompt).not.toMatch(/"id_|:null/);
  });

  it("enregistre la deuxieme question d'une conversation", async () => {
    jest.spyOn(axios, "post").mockResolvedValue({
      data: { choices: [{ message: { content: "Réponse" } }] },
    });
    const { dataSource } = fakeDatabase();
    const answer = dataSource.query.getMockImplementation()!;
    const startedAt = new Date(2026, 11, 28, 17, 55, 59);
    dataSource.query.mockImplementation(async (sql, values) =>
      sql.includes("SELECT conversation_title, conversation_created_at")
        ? ([
            { conversation_title: "Tâches", conversation_created_at: startedAt },
          ] as any)
        : answer(sql, values),
    );
    const service = new ChatbotService(
      dataSource as any,
      { get: (key: string) => (key === "OPENROUTER_API_KEY" ? "test" : "") } as any,
    );

    await service.create({
      id_exploitant: 7,
      conversation_id: "conv-1",
      question_utilisateur: "Et les ventes ?",
    } as any);

    const insert = dataSource.query.mock.calls.find(([sql]) =>
      sql.includes("INSERT INTO chatbot"),
    )!;
    // Une Date (ou une date ISO), jamais « Mon Dec 28 2026… ».
    expect(insert[1]![3]).toBe(startedAt);
    expect(insert[1]![2]).toBe("Tâches");
  });

  it("garde la question entiere comme titre de la conversation", async () => {
    jest.spyOn(axios, "post").mockResolvedValue({
      data: { choices: [{ message: { content: "Réponse" } }] },
    });
    const { dataSource } = fakeDatabase();
    const service = new ChatbotService(
      dataSource as any,
      { get: (key: string) => (key === "OPENROUTER_API_KEY" ? "test" : "") } as any,
    );
    const question =
      "Parcelle du Grand Chemin : quelles sont les dernières opérations ?";

    await service.create({
      id_exploitant: 7,
      question_utilisateur: question,
    } as any);

    const insert = dataSource.query.mock.calls.find(([sql]) =>
      sql.includes("INSERT INTO chatbot"),
    )!;
    expect(insert[1]![2]).toBe(question);
  });

  it("n'efface une conversation que chez l'exploitant connecte", async () => {
    const { dataSource } = fakeDatabase();
    const answer = dataSource.query.getMockImplementation()!;
    dataSource.query.mockImplementation(async (sql, values = []) =>
      sql.includes("DELETE FROM chatbot")
        ? ([{ nombre: values[0] === "conv-1" && values[1] === 7 ? 3 : 0 }] as any)
        : answer(sql, values),
    );
    const service = new ChatbotService(dataSource as any, {} as any);

    await expect(service.removeConversation("conv-1", 7)).resolves.toEqual({
      questions_supprimees: 3,
    });
    const [sql] = dataSource.query.mock.calls.find(([text]) =>
      text.includes("DELETE FROM chatbot"),
    )!;
    expect(sql).toContain("conversation_id = $1 AND id_exploitant = $2");
    await expect(service.removeConversation("conv-1", 8)).rejects.toThrow(
      "Conversation introuvable.",
    );
    await expect(service.removeConversation("conv-1'%", 7)).rejects.toThrow(
      "Conversation invalide.",
    );
  });

  it("laisse reflechir un modele de secours qui l'exige", async () => {
    const post = jest
      .spyOn(axios, "post")
      .mockRejectedValueOnce({
        response: {
          status: 400,
          data: { error: { message: "Reasoning is mandatory for this endpoint" } },
        },
      })
      .mockResolvedValueOnce({
        data: { choices: [{ message: { content: "Réponse" } }] },
      });
    const service = new ChatbotService(
      fakeDatabase().dataSource as any,
      { get: (key: string) => (key === "OPENROUTER_API_KEY" ? "test" : "") } as any,
    );

    const saved = await service.create({
      id_exploitant: 7,
      question_utilisateur: "Que faire cette semaine ?",
    } as any);

    expect(saved.reponse_chatbot).toBe("Réponse");
    expect((post.mock.calls[0][1] as any).reasoning).toEqual({ enabled: false });
    expect(post.mock.calls[1][1]).not.toHaveProperty("reasoning");
  });

  it("redonne les donnees de la ferme pour finir une reponse coupee", async () => {
    const reply = (content: string, finish_reason: string) => ({
      data: { choices: [{ message: { content }, finish_reason }] },
    });
    const post = jest
      .spyOn(axios, "post")
      .mockResolvedValueOnce(reply("Début", "length"))
      .mockResolvedValueOnce(reply("Fin", "stop"));
    const service = new ChatbotService(
      fakeDatabase().dataSource as any,
      { get: (key: string) => (key === "OPENROUTER_API_KEY" ? "test" : "") } as any,
    );

    const saved = await service.create({
      id_exploitant: 7,
      question_utilisateur: "Que faire cette semaine ?",
    } as any);

    expect(saved.reponse_chatbot).toBe("Début\nFin");
    const second = (post.mock.calls[1][1] as any).messages[1].content;
    expect(second).toContain("Parcelle du Puits");
    expect(second).toContain("date_du_jour");
  });

  it("n'envoie ni nom, ni CIN, ni telephone d'ouvrier", async () => {
    const post = jest.spyOn(axios, "post").mockResolvedValue({
      data: {
        choices: [
          { message: { content: "Réponse" }, finish_reason: "stop" },
        ],
      },
    });
    const { dataSource, queries } = fakeDatabase();
    const service = new ChatbotService(
      dataSource as any,
      { get: (key: string) => (key === "OPENROUTER_API_KEY" ? "test" : "") } as any,
    );
    const question =
      "Combien a coûté Youssef El Idrissi sur la Parcelle du Puits ?";

    const saved = await service.create({
      id_exploitant: 7,
      conversation_id: "conv-1",
      question_utilisateur: question,
    } as any);

    const sent = JSON.stringify(post.mock.calls[0][1]);
    for (const secret of ["Youssef", "Idrissi", "ZZ123456", "0600000000"]) {
      expect(sent).not.toContain(secret);
    }
    // Le reste du contexte part toujours, et la question garde son texte d'origine.
    expect(sent).toContain("un ouvrier");
    expect(sent).toContain("a taillé 6 h.");
    expect(sent).toContain("Parcelle du Puits");
    expect(saved.question_utilisateur).toBe(question);

    const labor = queries.find((sql) =>
      sql.includes("JOIN operation_main_oeuvre omo ON omo.id_operation"),
    );
    const columns = labor?.slice(0, labor.indexOf("FROM")) ?? "";
    expect(columns).toContain("omo.cout_total");
    expect(columns).not.toMatch(/\*|cin|nom_mo|nom_snapshot|id_main_oeuvre|remarque/);
  });
});
