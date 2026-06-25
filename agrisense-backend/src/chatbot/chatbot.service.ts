import axios, { AxiosError } from "axios";
import { randomUUID } from "crypto";
import {
  BadRequestException,
  Injectable,
  InternalServerErrorException,
  NotFoundException,
} from "@nestjs/common";
import { ConfigService } from "@nestjs/config";
import { DataSource } from "typeorm";
import { CreateChatbotDto } from "./dto/create-chatbot.dto";
import { UpdateChatbotDto } from "./dto/update-chatbot.dto";

@Injectable()
export class ChatbotService {
  private readonly assistantMaxOutputTokens = 1800;
  private readonly assistantContinuationMaxRounds = 2;
  private schemaReady?: Promise<void>;

  private readonly createColumns = [
    "id_exploitant",
    "conversation_id",
    "conversation_title",
    "conversation_created_at",
    "date_interaction",
    "question_utilisateur",
    "reponse_chatbot",
    "historique_interaction",
  ];
  private readonly updateColumns = [
    "id_exploitant",
    "conversation_id",
    "conversation_title",
    "date_interaction",
    "question_utilisateur",
    "reponse_chatbot",
    "historique_interaction",
  ];

  constructor(
    private readonly dataSource: DataSource,
    private readonly configService: ConfigService,
  ) {}

  private preparePayload(dto: Record<string, any>): Record<string, any> {
    const data = { ...dto };
    return data;
  }

  private async ensureChatbotSchema() {
    if (!this.schemaReady) {
      this.schemaReady = (async () => {
        await this.dataSource.query(`
          ALTER TABLE chatbot
            ADD COLUMN IF NOT EXISTS conversation_id TEXT,
            ADD COLUMN IF NOT EXISTS conversation_title TEXT,
            ADD COLUMN IF NOT EXISTS conversation_created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
        `);
        await this.dataSource.query(`
          UPDATE chatbot
          SET conversation_id = 'legacy-' || id_interaction::text,
              conversation_title = COALESCE(
                conversation_title,
                NULLIF(SUBSTRING(question_utilisateur FROM 1 FOR 80), ''),
                'Conversation'
              ),
              conversation_created_at = COALESCE(conversation_created_at, date_interaction, CURRENT_TIMESTAMP)
          WHERE conversation_id IS NULL OR conversation_id = ''
        `);
        await this.dataSource.query(
          `CREATE INDEX IF NOT EXISTS idx_chatbot_conversation_id ON chatbot(conversation_id)`,
        );
        await this.dataSource.query(
          `CREATE INDEX IF NOT EXISTS idx_chatbot_exploitant_conversation ON chatbot(id_exploitant, conversation_id, date_interaction)`,
        );
      })();
    }
    return this.schemaReady;
  }

  private text(value: unknown): string | null {
    const text = String(value ?? "").trim();
    return text.length ? text : null;
  }

  private nullablePositiveInt(value: unknown): number | null {
    if (value === undefined || value === null || value === "") return null;
    const parsed = Number(value);
    return Number.isInteger(parsed) && parsed > 0 ? parsed : null;
  }

  private sanitizeConversationId(value: unknown): string | null {
    const text = this.text(value);
    if (!text) return null;
    return text.replace(/[^A-Za-z0-9._:-]/g, "").slice(0, 80) || null;
  }

  private createConversationId() {
    return `conv-${randomUUID()}`;
  }

  private conversationTitle(question: string) {
    const cleaned = question.replace(/\s+/g, " ").trim();
    if (!cleaned) return "Nouvelle conversation";
    return cleaned.length <= 54 ? cleaned : `${cleaned.slice(0, 51)}...`;
  }

  private async existingConversationMeta(
    conversationId: string,
    idExploitant: number | null,
  ) {
    const rows = await this.dataSource.query(
      `SELECT conversation_title, conversation_created_at
       FROM chatbot
       WHERE conversation_id = $1
         AND ($2::int IS NULL OR id_exploitant = $2)
       ORDER BY conversation_created_at ASC NULLS LAST, id_interaction ASC
       LIMIT 1`,
      [conversationId, idExploitant],
    );
    return rows[0] ?? null;
  }

  private normalizeForSearch(value: unknown) {
    return String(value ?? "")
      .normalize("NFD")
      .replace(/[\u0300-\u036f]/g, "")
      .toLowerCase()
      .replace(/[^a-z0-9]+/g, " ")
      .trim();
  }

  private significantTokens(value: unknown) {
    const ignored = new Set([
      "la",
      "le",
      "les",
      "de",
      "du",
      "des",
      "une",
      "un",
      "sur",
      "parcelle",
      "demo",
    ]);
    return this.normalizeForSearch(value)
      .split(/\s+/)
      .filter((token) => token.length >= 3 && !ignored.has(token));
  }

  private truncateJson(value: unknown, maxLength = 14000): string {
    const text = JSON.stringify(value, null, 2);
    if (text.length <= maxLength) return text;
    return `${text.slice(0, maxLength)}\n... contexte tronque ...`;
  }

  private sanitizeAssistantOutput(value: string) {
    return value
      .replace(/\r\n/g, "\n")
      .replace(/\r/g, "\n")
      .replace(/&nbsp;/gi, " ")
      .replace(/&amp;/gi, "&")
      .replace(/&lt;/gi, "<")
      .replace(/&gt;/gi, ">")
      .replace(/<br\s*\/?>/gi, "\n")
      .replace(/^\s*\|?\s*:?-{3,}:?\s*(\|\s*:?-{3,}:?\s*)+\|?\s*$/gm, "")
      .replace(/[ \t]+\n/g, "\n")
      .replace(/\n{3,}/g, "\n\n")
      .trim();
  }

  private extractOpenRouterText(payload: any): {
    text: string | null;
    finishReason: string | null;
  } {
    const choices = Array.isArray(payload?.choices) ? payload.choices : [];
    for (const choice of choices) {
      const content = choice?.message?.content ?? choice?.text;
      const text = Array.isArray(content)
        ? content
            .map((part: any) => this.text(part?.text ?? part?.content))
            .filter(Boolean)
            .join("\n")
            .trim()
        : this.text(content);
      if (text) {
        return {
          text,
          finishReason: this.text(choice?.finish_reason),
        };
      }
    }
    return { text: null, finishReason: null };
  }

  private matchParcelFromQuestion(
    question: string,
    parcels: Array<Record<string, any>>,
  ) {
    const normalizedQuestion = this.normalizeForSearch(question);
    let bestParcel: Record<string, any> | null = null;
    let bestScore = 0;
    let bestIsCultureOnly = false;

    for (const parcel of parcels) {
      const name = this.normalizeForSearch(parcel.nom_parcelle);
      const culture = this.normalizeForSearch(parcel.nom_culture);
      let score = 0;
      let cultureOnly = false;

      if (name && normalizedQuestion.includes(name)) score += 8;
      const nameTokens = this.significantTokens(parcel.nom_parcelle);
      score +=
        nameTokens.filter((token) => normalizedQuestion.includes(token))
          .length * 2;

      if (culture && normalizedQuestion.includes(culture)) {
        score += 2;
        cultureOnly = score === 2;
      }

      if (score > bestScore) {
        bestScore = score;
        bestParcel = parcel;
        bestIsCultureOnly = cultureOnly;
      }
    }

    if (!bestParcel || bestScore < 2) return null;
    if (bestIsCultureOnly) {
      const sameCultureCount = parcels.filter(
        (parcel) =>
          this.normalizeForSearch(parcel.nom_culture) ===
          this.normalizeForSearch(bestParcel?.nom_culture),
      ).length;
      if (sameCultureCount > 1) return null;
    }
    return bestParcel;
  }

  private async findContextExploitations(
    idExploitant: number,
    idExploitation: number | null,
  ) {
    return this.dataSource.query(
      `SELECT id_exploitation, nom_exploitation, superficie_exp, latitude, longitude, nombre_parcelle
       FROM exploitation
       WHERE id_exploitant = $1
         AND ($2::int IS NULL OR id_exploitation = $2)
       ORDER BY id_exploitation`,
      [idExploitant, idExploitation],
    );
  }

  private async findContextParcels(
    idExploitant: number,
    idExploitation: number | null,
  ) {
    return this.dataSource.query(
      `SELECT p.id_parcelle,
              p.id_exploitation,
              e.nom_exploitation,
              p.nom_parcelle,
              p.superficie_parcelle,
              p.type_sol,
              p.methode_irrigation,
              pc.id_parcelle_culture,
              pc.campagne,
              pc.statut_campagne,
              pc.date_debut,
              pc.date_fin,
              pc.date_cloture,
              pc.precedent_cultural,
              pc.resultats_a_recalculer,
              c.nom_culture,
              c.variete
       FROM parcelle p
       JOIN exploitation e ON e.id_exploitation = p.id_exploitation
       LEFT JOIN LATERAL (
         SELECT pc.*
         FROM parcelle_culture pc
         WHERE pc.id_parcelle = p.id_parcelle
         ORDER BY (pc.statut_campagne <> 'CLOTUREE') DESC,
                  pc.date_debut DESC NULLS LAST,
                  pc.id_parcelle_culture DESC
         LIMIT 1
       ) pc ON true
       LEFT JOIN culture c ON c.id_culture = pc.id_culture
       WHERE e.id_exploitant = $1
         AND ($2::int IS NULL OR e.id_exploitation = $2)
       ORDER BY p.nom_parcelle`,
      [idExploitant, idExploitation],
    );
  }

  private async findContextPlannedTasks(
    idExploitant: number,
    idExploitation: number | null,
  ) {
    return this.dataSource.query(
      `SELECT po.id_plan,
              po.date_operation,
              po.date_demande,
              po.etat,
              p.id_parcelle,
              p.nom_parcelle,
              c.nom_culture,
              c.variete
       FROM plan_operatoire po
       JOIN parcelle_culture pc ON pc.id_parcelle_culture = po.id_parcelle_culture
       JOIN parcelle p ON p.id_parcelle = pc.id_parcelle
       JOIN exploitation e ON e.id_exploitation = p.id_exploitation
       LEFT JOIN culture c ON c.id_culture = pc.id_culture
       WHERE e.id_exploitant = $1
         AND ($2::int IS NULL OR e.id_exploitation = $2)
         AND (
           po.etat IS NULL
           OR LOWER(po.etat) NOT IN ('realisee', 'annulee', 'terminee')
         )
       ORDER BY po.date_operation ASC NULLS LAST, po.id_plan DESC
       LIMIT 50`,
      [idExploitant, idExploitation],
    );
  }

  private async findContextRecentOperations(
    idExploitant: number,
    idExploitation: number | null,
  ) {
    return this.dataSource.query(
      `SELECT oa.id_operation,
              oa.id_parcelle,
              p.nom_parcelle,
              oa.type_operation,
              oa.categorie_operation,
              oa.date_operation,
              COALESCE(oa.cout_total_operation, oa.cout_operation, 0) AS cout_operation
       FROM operation_agricole oa
       JOIN parcelle p ON p.id_parcelle = oa.id_parcelle
       JOIN exploitation e ON e.id_exploitation = p.id_exploitation
       WHERE e.id_exploitant = $1
         AND ($2::int IS NULL OR e.id_exploitation = $2)
       ORDER BY oa.date_operation DESC NULLS LAST, oa.id_operation DESC
       LIMIT 40`,
      [idExploitant, idExploitation],
    );
  }

  private async findContextCostsByParcel(
    idExploitant: number,
    idExploitation: number | null,
  ) {
    return this.dataSource.query(
      `SELECT p.id_parcelle,
              p.nom_parcelle,
              COUNT(oa.id_operation)::int AS nombre_operations,
              COALESCE(SUM(COALESCE(oa.cout_total_operation, oa.cout_operation, 0)), 0) AS cout_operations
       FROM parcelle p
       JOIN exploitation e ON e.id_exploitation = p.id_exploitation
       LEFT JOIN operation_agricole oa ON oa.id_parcelle = p.id_parcelle
       WHERE e.id_exploitant = $1
         AND ($2::int IS NULL OR e.id_exploitation = $2)
       GROUP BY p.id_parcelle, p.nom_parcelle
       ORDER BY cout_operations DESC, p.nom_parcelle`,
      [idExploitant, idExploitation],
    );
  }

  private async findContextSalesByParcel(
    idExploitant: number,
    idExploitation: number | null,
  ) {
    return this.dataSource.query(
      `SELECT p.id_parcelle,
              p.nom_parcelle,
              COUNT(v.id_vente)::int AS nombre_ventes,
              COALESCE(SUM(COALESCE(v.montant_total_recu_mad, COALESCE(v.quantite_vendue, 0) * COALESCE(v.prix_unitaire_calcule_mad, v.prix_unitaire, 0))), 0) AS chiffre_affaires,
              COALESCE(SUM(v.total_charges_vente), 0) AS charges_vente,
              MAX(v.date_vente) AS derniere_vente
       FROM parcelle p
       JOIN exploitation e ON e.id_exploitation = p.id_exploitation
       LEFT JOIN vente v ON v.id_parcelle = p.id_parcelle
       WHERE e.id_exploitant = $1
         AND ($2::int IS NULL OR e.id_exploitation = $2)
       GROUP BY p.id_parcelle, p.nom_parcelle
       ORDER BY chiffre_affaires DESC, p.nom_parcelle`,
      [idExploitant, idExploitation],
    );
  }

  private async findContextWeather(
    idExploitant: number,
    idExploitation: number | null,
  ) {
    return this.dataSource.query(
      `SELECT DISTINCT ON (e.id_exploitation)
              e.id_exploitation,
              e.nom_exploitation,
              m.date_mesure,
              m.temperature,
              m.humidite,
              COALESCE(m.precipitation, m.pluie, 0) AS precipitation,
              m.vitesse_vent,
              m.source
       FROM exploitation e
       LEFT JOIN meteo m ON m.id_exploitation = e.id_exploitation
       WHERE e.id_exploitant = $1
         AND ($2::int IS NULL OR e.id_exploitation = $2)
       ORDER BY e.id_exploitation, m.date_mesure DESC NULLS LAST`,
      [idExploitant, idExploitation],
    );
  }

  private async recentConversationHistory(
    conversationId: string | null,
    idExploitant: number,
  ) {
    if (!conversationId) return [];
    const rows = await this.dataSource.query(
      `SELECT question_utilisateur, reponse_chatbot, date_interaction
       FROM chatbot
       WHERE conversation_id = $1 AND id_exploitant = $2
       ORDER BY date_interaction DESC NULLS LAST, id_interaction DESC
       LIMIT 8`,
      [conversationId, idExploitant],
    );
    return rows.reverse();
  }

  private async chatbotContext(
    dto: Record<string, any>,
    question: string,
    conversationId: string | null,
  ) {
    const idExploitant = this.nullablePositiveInt(dto.id_exploitant);
    if (!idExploitant) {
      return {
        portee: "generale",
        erreur_contexte: "Identifiant exploitant absent.",
      };
    }

    const idExploitation = this.nullablePositiveInt(
      dto.id_exploitation ?? dto.idExploitation,
    );
    const forcedParcelleId = this.nullablePositiveInt(
      dto.id_parcelle ?? dto.idParcelle,
    );

    const [
      exploitations,
      parcels,
      plannedTasks,
      recentOperations,
      costsByParcel,
      salesByParcel,
      weather,
      history,
    ] = await Promise.all([
      this.findContextExploitations(idExploitant, idExploitation),
      this.findContextParcels(idExploitant, idExploitation),
      this.findContextPlannedTasks(idExploitant, idExploitation),
      this.findContextRecentOperations(idExploitant, idExploitation),
      this.findContextCostsByParcel(idExploitant, idExploitation),
      this.findContextSalesByParcel(idExploitant, idExploitation),
      this.findContextWeather(idExploitant, idExploitation),
      this.recentConversationHistory(conversationId, idExploitant),
    ]);

    const matchedParcel = forcedParcelleId
      ? parcels.find(
          (parcel: Record<string, any>) =>
            Number(parcel.id_parcelle) === forcedParcelleId,
        )
      : this.matchParcelFromQuestion(question, parcels);

    const [parcelleDetail, economieDetail] = matchedParcel
      ? await Promise.all([
          this.contextParcelle(Number(matchedParcel.id_parcelle)),
          this.contextEconomique(Number(matchedParcel.id_parcelle)),
        ])
      : [null, null];

    return {
      portee: matchedParcel ? "parcelle_detectee" : "exploitation_complete",
      consigne_selection:
        "Par defaut, repondre sur toutes les parcelles de l'exploitation. Si la question nomme clairement une parcelle ou une culture unique, se focaliser sur cette parcelle uniquement. Ne pas demander a l'utilisateur de choisir dans une liste.",
      parcelle_detectee: matchedParcel
        ? {
            id_parcelle: matchedParcel.id_parcelle,
            nom_parcelle: matchedParcel.nom_parcelle,
            culture: matchedParcel.nom_culture,
            variete: matchedParcel.variete,
          }
        : null,
      exploitations,
      parcelles: parcels,
      taches_planifiees: plannedTasks,
      operations_recentes: recentOperations,
      couts_par_parcelle: costsByParcel,
      ventes_par_parcelle: salesByParcel,
      meteo_recente: weather,
      historique_conversation: history,
      details_parcelle_detectee: parcelleDetail,
      economie_parcelle_detectee: economieDetail,
    };
  }

  private buildAssistantPrompt(question: string, context: unknown) {
    return [
      "Question utilisateur:",
      question,
      "",
      "Contexte AgriPilot disponible:",
      this.truncateJson(context),
      "",
      "Consignes de reponse:",
      "- Repondre en francais simple, utile pour un agriculteur.",
      "- S'appuyer sur les donnees AgriPilot ci-dessus quand elles existent.",
      "- Si la question demande les taches a faire sans citer de parcelle, analyser toutes les parcelles et prioriser les actions.",
      "- Si une parcelle est detectee dans le contexte, rester focalise sur cette parcelle et ne pas faire une revue de toutes les autres.",
      "- Tenir compte de l'historique de conversation pour continuer le meme fil sans redemander les informations deja donnees.",
      "- Ne pas inventer une valeur absente; dire clairement si une donnee manque.",
      "- Pour les recommandations agronomiques, rester prudent et proposer des verifications terrain.",
      "- Donner une reponse complete, structuree et concise en Markdown simple.",
      "- Utiliser des titres courts et des listes avec '- '. Utiliser **gras** seulement pour les montants, risques ou actions importantes.",
      "- Ne jamais utiliser de tableau Markdown, de lignes avec |---|, ni de HTML comme <br>.",
      "- Si plusieurs parcelles doivent etre comparees, utiliser une section par parcelle avec des listes courtes.",
      "- Terminer la reponse proprement; ne jamais laisser une phrase ou une liste inachevee.",
    ].join("\n");
  }

  private buildContinuationPrompt(question: string, previousAnswer: string) {
    return [
      "La reponse precedente a ete interrompue avant la fin.",
      "Continue uniquement la meme reponse, sans recommencer depuis le debut.",
      "Reprends a partir de la derniere idee incomplete si necessaire, puis termine clairement.",
      "Ne repete pas les paragraphes deja ecrits.",
      "Garde le format en titres courts et listes. N'utilise pas de tableau Markdown ni de HTML.",
      "",
      "Question utilisateur:",
      question,
      "",
      "Reponse deja fournie:",
      previousAnswer,
    ].join("\n");
  }

  private async requestOpenRouterContent(
    baseUrl: string,
    apiKey: string,
    model: string,
    prompt: string,
  ) {
    const response = await axios.post(
      `${baseUrl.replace(/\/+$/, "")}/chat/completions`,
      {
        model,
        messages: [
          {
            role: "system",
            content:
              "Tu es l'assistant agricole d'AgriPilot. Tu aides a comprendre les parcelles, operations, stocks, meteo, ventes, couts et marges. Tu ne remplaces pas un expert terrain. Reponds avec des titres courts et des listes, sans tableau Markdown et sans HTML.",
          },
          {
            role: "user",
            content: prompt,
          },
        ],
        temperature: 0.35,
        max_tokens: this.assistantMaxOutputTokens,
      },
      {
        headers: {
          Authorization: `Bearer ${apiKey}`,
          "Content-Type": "application/json",
          "HTTP-Referer":
            this.text(
              this.configService.get<string>("OPENROUTER_HTTP_REFERER"),
            ) ?? "http://localhost:5556",
          "X-Title":
            this.text(this.configService.get<string>("OPENROUTER_APP_TITLE")) ??
            "AgriPilot",
        },
        timeout: 45000,
      },
    );
    return this.extractOpenRouterText(response.data);
  }

  private isProviderLimitError(status: number | undefined, message: unknown) {
    const text = this.normalizeForSearch(message);
    return (
      status === 429 ||
      text.includes("quota") ||
      text.includes("rate limit") ||
      text.includes("free model") ||
      text.includes("free-model") ||
      text.includes("insufficient credits") ||
      text.includes("resource exhausted") ||
      text.includes("too many requests")
    );
  }

  private isContinuationFinishReason(value: string | null) {
    const normalized = this.normalizeForSearch(value);
    return normalized === "length" || normalized === "max tokens";
  }

  private async generateWithOpenRouter(question: string, context: unknown) {
    const apiKey = this.text(
      this.configService.get<string>("OPENROUTER_API_KEY"),
    );
    if (!apiKey) {
      throw new BadRequestException(
        "OPENROUTER_API_KEY n'est pas configuree dans le backend.",
      );
    }
    const model =
      this.text(this.configService.get<string>("OPENROUTER_MODEL")) ??
      "openai/gpt-oss-20b:free";
    const baseUrl =
      this.text(this.configService.get<string>("OPENROUTER_BASE_URL")) ??
      "https://openrouter.ai/api/v1";
    try {
      const firstResult = await this.requestOpenRouterContent(
        baseUrl,
        apiKey,
        model,
        this.buildAssistantPrompt(question, context),
      );
      let text = firstResult.text;
      if (!text) {
        throw new InternalServerErrorException(
          "OpenRouter n'a pas retourne de reponse exploitable.",
        );
      }

      let finishReason = firstResult.finishReason;
      for (
        let round = 0;
        this.isContinuationFinishReason(finishReason) &&
        round < this.assistantContinuationMaxRounds;
        round += 1
      ) {
        const continuation = await this.requestOpenRouterContent(
          baseUrl,
          apiKey,
          model,
          this.buildContinuationPrompt(question, text),
        );
        if (!continuation.text) break;
        text = `${text.trimEnd()}\n${continuation.text.trimStart()}`.trim();
        finishReason = continuation.finishReason;
      }

      return this.sanitizeAssistantOutput(text);
    } catch (error) {
      if (
        error instanceof BadRequestException ||
        error instanceof InternalServerErrorException
      ) {
        throw error;
      }
      const axiosError = error as AxiosError<any>;
      const status = axiosError.response?.status;
      const providerMessage =
        axiosError.response?.data?.error?.message ??
        axiosError.response?.data?.message;
      if (this.isProviderLimitError(status, providerMessage)) {
        throw new BadRequestException(
          "Vous avez depasse la limite de conversation. Reessayez plus tard.",
        );
      }
      if (status === 401 || status === 403) {
        throw new BadRequestException(
          "Configuration OpenRouter invalide ou cle API refusee.",
        );
      }
      throw new InternalServerErrorException(
        status
          ? `Appel OpenRouter impossible (${status})${providerMessage ? ` : ${providerMessage}` : "."}`
          : "Appel OpenRouter impossible.",
      );
    }
  }

  async create(dto: CreateChatbotDto) {
    await this.ensureChatbotSchema();
    const data = this.preparePayload(dto as Record<string, any>);
    const question = this.text(data.question_utilisateur);
    const idExploitant = this.nullablePositiveInt(data.id_exploitant);
    const conversationId =
      this.sanitizeConversationId(data.conversation_id) ??
      this.createConversationId();
    const existingMeta = await this.existingConversationMeta(
      conversationId,
      idExploitant,
    );
    data.conversation_id = conversationId;
    data.conversation_title =
      this.text(data.conversation_title) ??
      this.text(existingMeta?.conversation_title) ??
      (question ? this.conversationTitle(question) : "Nouvelle conversation");
    data.conversation_created_at =
      this.text(data.conversation_created_at) ??
      this.text(existingMeta?.conversation_created_at) ??
      new Date().toISOString();
    if (!this.text(data.reponse_chatbot) && question) {
      const context = await this.chatbotContext(data, question, conversationId);
      data.reponse_chatbot = await this.generateWithOpenRouter(
        question,
        context,
      );
      data.historique_interaction =
        this.text(data.historique_interaction) ??
        `Utilisateur: ${question}\nAssistant: ${data.reponse_chatbot}`;
    }
    data.date_interaction =
      this.text(data.date_interaction) ?? new Date().toISOString();
    const values = this.createColumns.map((column) => data[column] ?? null);
    const result = await this.dataSource.query(
      `INSERT INTO chatbot (id_exploitant, conversation_id, conversation_title, conversation_created_at, date_interaction, question_utilisateur, reponse_chatbot, historique_interaction)
       VALUES ($1, $2, $3, $4, $5, $6, $7, $8)
       RETURNING *`,
      values,
    );
    return result[0];
  }

  async findAll() {
    await this.ensureChatbotSchema();
    return this.dataSource.query(
      `SELECT cb.*, ex.nom, ex.prenom FROM chatbot cb LEFT JOIN exploitant ex ON ex.id_exploitant = cb.id_exploitant ORDER BY cb.id_interaction DESC`,
    );
  }

  async findByExploitant(idExploitant: number) {
    await this.ensureChatbotSchema();
    return this.dataSource.query(
      `SELECT cb.*, ex.nom, ex.prenom FROM chatbot cb LEFT JOIN exploitant ex ON ex.id_exploitant = cb.id_exploitant WHERE cb.id_exploitant = $1 ORDER BY cb.date_interaction DESC NULLS LAST`,
      [idExploitant],
    );
  }

  async findConversations(idExploitant: number) {
    await this.ensureChatbotSchema();
    return this.dataSource.query(
      `SELECT conversation_id,
              COALESCE(
                NULLIF(MAX(conversation_title), ''),
                NULLIF((ARRAY_AGG(question_utilisateur ORDER BY date_interaction ASC NULLS LAST, id_interaction ASC))[1], ''),
                'Conversation'
              ) AS conversation_title,
              MIN(conversation_created_at) AS conversation_created_at,
              MAX(date_interaction) AS last_interaction_at,
              COUNT(*)::int AS message_count,
              (ARRAY_AGG(question_utilisateur ORDER BY date_interaction DESC NULLS LAST, id_interaction DESC))[1] AS last_question,
              (ARRAY_AGG(reponse_chatbot ORDER BY date_interaction DESC NULLS LAST, id_interaction DESC))[1] AS last_answer
       FROM chatbot
       WHERE id_exploitant = $1
       GROUP BY conversation_id
       ORDER BY MAX(date_interaction) DESC NULLS LAST, MIN(conversation_created_at) DESC NULLS LAST`,
      [idExploitant],
    );
  }

  async findConversationMessages(
    conversationId: string,
    idExploitant?: number,
  ) {
    await this.ensureChatbotSchema();
    const safeConversationId = this.sanitizeConversationId(conversationId);
    if (!safeConversationId) {
      throw new BadRequestException("Conversation invalide.");
    }
    return this.dataSource.query(
      `SELECT cb.*, ex.nom, ex.prenom
       FROM chatbot cb
       LEFT JOIN exploitant ex ON ex.id_exploitant = cb.id_exploitant
       WHERE cb.conversation_id = $1
         AND ($2::int IS NULL OR cb.id_exploitant = $2)
       ORDER BY cb.date_interaction ASC NULLS LAST, cb.id_interaction ASC`,
      [safeConversationId, idExploitant ?? null],
    );
  }

  async contextParcelle(idParcelle: number) {
    const parcelle = await this.dataSource.query(
      `SELECT p.*, e.nom_exploitation FROM parcelle p LEFT JOIN exploitation e ON e.id_exploitation = p.id_exploitation WHERE p.id_parcelle = $1`,
      [idParcelle],
    );
    if (!parcelle.length) {
      return { message: "Parcelle introuvable" };
    }
    const cultures = await this.dataSource.query(
      `SELECT pc.*, c.nom_culture, c.variete, i.nom_itineraire FROM parcelle_culture pc LEFT JOIN culture c ON c.id_culture = pc.id_culture LEFT JOIN itineraire_cultural i ON i.id_itineraire = pc.id_itineraire WHERE pc.id_parcelle = $1 ORDER BY pc.date_debut DESC NULLS LAST`,
      [idParcelle],
    );
    const operations = await this.dataSource.query(
      `SELECT * FROM operation_agricole WHERE id_parcelle = $1 ORDER BY date_operation DESC NULLS LAST LIMIT 10`,
      [idParcelle],
    );
    const couts = await this.dataSource.query(
      `SELECT COALESCE(SUM(cout_operation), 0) AS cout_total_operations FROM operation_agricole WHERE id_parcelle = $1`,
      [idParcelle],
    );
    const mainOeuvre = await this.dataSource.query(
      `SELECT omo.*, mo.nom_mo, mo.poste_ou_role, COALESCE(omo.duree_heures_imputee, oa.duree_heures, oa.duree_operation, 0) AS nombre_heures, oa.id_operation, oa.type_operation FROM operation_agricole oa JOIN operation_main_oeuvre omo ON omo.id_operation = oa.id_operation LEFT JOIN main_oeuvre mo ON mo.cin = omo.cin WHERE oa.id_parcelle = $1 ORDER BY oa.date_operation DESC NULLS LAST LIMIT 10`,
      [idParcelle],
    );
    const equipements = await this.dataSource.query(
      `SELECT COALESCE(em.nom_interne, oe.nom_materiel_snapshot) AS nom_interne,
              COALESCE(mr.nom, em.type_em, oe.nom_materiel_snapshot) AS type_em,
              COALESCE(oe.duree_utilisation_heures, oa.duree_operation, 0) AS duree_operation,
              COALESCE(oe.cout_total_equipement_mad, COALESCE(oa.duree_operation, 0) * COALESCE(em.cout_utilisation, 0)) AS cout_total_equipement,
              oa.id_operation,
              oa.type_operation
       FROM operation_agricole oa
       JOIN operation_equipement oe ON oe.id_operation = oa.id_operation
       LEFT JOIN equipement_materiel em ON em.id_em = COALESCE(oe.id_equipement_permanent, oe.id_em)
       LEFT JOIN materiel_reference mr ON mr.id_materiel_reference = COALESCE(oe.id_materiel_reference, em.id_materiel_reference)
       WHERE oa.id_parcelle = $1
       ORDER BY oa.date_operation DESC NULLS LAST LIMIT 10`,
      [idParcelle],
    );
    const meteo = await this.dataSource.query(
      `SELECT m.* FROM meteo m JOIN exploitation e ON e.id_exploitation = m.id_exploitation JOIN parcelle p ON p.id_exploitation = e.id_exploitation WHERE p.id_parcelle = $1 ORDER BY m.date_mesure DESC NULLS LAST LIMIT 1`,
      [idParcelle],
    );
    return {
      parcelle: parcelle[0],
      cultures,
      operations_recentes: operations,
      couts: couts[0],
      main_oeuvre: mainOeuvre,
      equipements,
      meteo_recente: meteo[0] ?? null,
    };
  }

  async contextEconomique(idParcelle: number) {
    return this.dataSource.query(
      `SELECT p.nom_parcelle, c.nom_culture, pr.cout_production,
         COALESCE(SUM(COALESCE(vc.montant_total_recu_mad, COALESCE(vc.quantite_vendue, 0) * COALESCE(vc.prix_unitaire_calcule_mad, vc.prix_unitaire, 0))), 0) AS chiffre_affaires,
         COALESCE(SUM(vc.total_charges_vente), 0) AS charges_vente,
         pr.cout_production AS charges,
         COALESCE(SUM(COALESCE(vc.montant_total_recu_mad, COALESCE(vc.quantite_vendue, 0) * COALESCE(vc.prix_unitaire_calcule_mad, vc.prix_unitaire, 0))), 0) - COALESCE(pr.cout_production, 0) - COALESCE(SUM(vc.total_charges_vente), 0) AS marge,
         pr.rendement_hectare
       FROM parcelle p
       JOIN parcelle_culture pc ON pc.id_parcelle = p.id_parcelle
       LEFT JOIN culture c ON c.id_culture = pc.id_culture
       LEFT JOIN production pr ON pr.id_parcelle_culture = pc.id_parcelle_culture
       LEFT JOIN (
         SELECT v.*, COALESCE(v.id_produit, pr2.id_produit) AS id_produit_effectif
         FROM vente v
         LEFT JOIN lot_recolte lr ON lr.id_lot_recolte = v.id_lot_recolte
         LEFT JOIN recolte r ON r.id_recolte = lr.id_recolte
         LEFT JOIN production pr2 ON pr2.id_parcelle_culture = r.id_parcelle_culture
       ) vc ON vc.id_produit_effectif = pr.id_produit
       WHERE p.id_parcelle = $1
       GROUP BY p.nom_parcelle, c.nom_culture, pr.id_produit, pr.cout_production, pr.rendement_hectare
       ORDER BY pr.id_produit DESC NULLS LAST`,
      [idParcelle],
    );
  }

  async findOne(id: number) {
    await this.ensureChatbotSchema();
    const result = await this.dataSource.query(
      `SELECT cb.*, ex.nom, ex.prenom FROM chatbot cb LEFT JOIN exploitant ex ON ex.id_exploitant = cb.id_exploitant WHERE cb.id_interaction = $1`,
      [id],
    );
    if (!result[0]) {
      throw new NotFoundException("Interaction chatbot introuvable");
    }
    return result[0];
  }

  async update(id: number, dto: UpdateChatbotDto) {
    await this.ensureChatbotSchema();
    const data = this.preparePayload(dto as Record<string, any>);
    const fields = this.updateColumns.filter(
      (column) => data[column] !== undefined,
    );
    if (fields.length === 0) {
      return { message: "Aucun champ à mettre à jour" };
    }
    const assignments = fields
      .map((column, index) => `${column} = $${index + 1}`)
      .join(", ");
    const values = fields.map((column) => data[column] ?? null);
    const result = await this.dataSource.query(
      `UPDATE chatbot SET ${assignments} WHERE id_interaction = $${fields.length + 1} RETURNING *`,
      [...values, id],
    );
    if (!result[0]) {
      throw new NotFoundException("Interaction chatbot introuvable");
    }
    return result[0];
  }

  async remove(id: number) {
    await this.ensureChatbotSchema();
    const result = await this.dataSource.query(
      `DELETE FROM chatbot WHERE id_interaction = $1 RETURNING *`,
      [id],
    );
    if (!result[0]) {
      throw new NotFoundException("Interaction chatbot introuvable");
    }
    return result[0];
  }
}
