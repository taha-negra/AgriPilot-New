import * as Joi from "joi";

// Modeles gratuits d'OpenRouter, par ordre de preference (3 au maximum). Ils sont
// souvent satures et parfois retires : l'assistant passe alors au suivant.
export const DEFAULT_OPENROUTER_MODELS =
  "nvidia/nemotron-3.5-super-vl:free,google/gemma-4-31b-it:free,z-ai/glm-5.3:free";

// Schema de validation des variables d'environnement.
// Les valeurs par defaut sont celles du poste de developpement local (Windows + PostgreSQL).
// Un message d'avertissement est affiche au boot si le mot de passe par defaut est utilise.
export const envValidationSchema = Joi.object({
  NODE_ENV: Joi.string()
    .valid("development", "production", "test")
    .default("development"),
  PORT: Joi.number().port().default(3002),

  DB_HOST: Joi.string().default("localhost"),
  DB_PORT: Joi.number().port().default(5432),
  DB_USERNAME: Joi.string().default("postgres"),
  // Inutile quand DATABASE_URL donne deja toute la connexion.
  DB_PASSWORD: Joi.string().when("DATABASE_URL", {
    is: Joi.string().min(1).required(),
    then: Joi.optional(),
    otherwise: Joi.required(),
  }),
  DB_DATABASE: Joi.string().default("AgriSense"),
  DATABASE_URL: Joi.string().uri().allow("").optional(),
  DB_SSL: Joi.boolean().truthy("true").falsy("false").default(false),
  DB_SSL_REJECT_UNAUTHORIZED: Joi.boolean()
    .truthy("true")
    .falsy("false")
    .default(false),

  OPEN_METEO_URL: Joi.string()
    .uri()
    .default("https://api.open-meteo.com/v1/forecast"),

  // La valeur par defaut est publique : en ligne, il en faut une vraie.
  SENSOR_API_ENCRYPTION_KEY: Joi.string()
    .min(24)
    .when("NODE_ENV", {
      is: "production",
      then: Joi.required(),
      otherwise: Joi.string().default(
        "agri-pilot-dev-sensor-api-key-change-me",
      ),
    }),
  DEFAULT_SENSOR_API_TIMEOUT: Joi.number().integer().min(1000).default(10000),
  PDG_API_KEY: Joi.string().allow("").optional(),
  PDG_API_BASE_URL: Joi.string()
    .uri()
    .default("https://api.visiogreenafrica.com/api/clients/pdg"),
  PDG_FARM_ID: Joi.number().integer().positive().default(18),
  PDG_API_TIMEOUT: Joi.number().integer().min(1000).default(30000),

  OPENROUTER_API_KEY: Joi.string().allow("").optional(),
  OPENROUTER_MODEL: Joi.string().default(DEFAULT_OPENROUTER_MODELS),
  OPENROUTER_BASE_URL: Joi.string()
    .uri()
    .default("https://openrouter.ai/api/v1"),
  OPENROUTER_HTTP_REFERER: Joi.string()
    .uri({ allowRelative: false })
    .default("http://localhost:5556"),
  OPENROUTER_APP_TITLE: Joi.string().default("AgriPilot"),

  // Sites autorises a appeler l'API. En ligne, l'interface est a la meme
  // adresse que l'API : aucun autre site n'en a besoin.
  CORS_ORIGIN: Joi.string().allow("").optional(),

  // Comptes de demonstration en lecture seule (voir common/auth/read-only.ts).
  READ_ONLY_ACCOUNTS: Joi.string().allow("").optional(),

  // Interface compilee a servir avec l'API. Par defaut, le dossier « public ».
  WEB_DIR: Joi.string().allow("").optional(),

  JWT_SECRET: Joi.string().min(32).required(),
  JWT_EXPIRATION: Joi.string().default("7d"),
}).unknown(true);

export interface AgriPilotEnv {
  NODE_ENV: "development" | "production" | "test";
  PORT: number;
  DB_HOST: string;
  DB_PORT: number;
  DB_USERNAME: string;
  DB_PASSWORD: string;
  DB_DATABASE: string;
  DATABASE_URL?: string;
  DB_SSL: boolean;
  DB_SSL_REJECT_UNAUTHORIZED: boolean;
  OPEN_METEO_URL: string;
  SENSOR_API_ENCRYPTION_KEY: string;
  DEFAULT_SENSOR_API_TIMEOUT: number;
  PDG_API_KEY?: string;
  PDG_API_BASE_URL: string;
  PDG_FARM_ID: number;
  PDG_API_TIMEOUT: number;
  OPENROUTER_API_KEY?: string;
  OPENROUTER_MODEL: string;
  OPENROUTER_BASE_URL: string;
  OPENROUTER_HTTP_REFERER: string;
  OPENROUTER_APP_TITLE: string;
  JWT_SECRET: string;
  JWT_EXPIRATION: string;
}
