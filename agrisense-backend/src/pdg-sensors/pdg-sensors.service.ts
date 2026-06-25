import {
  BadRequestException,
  HttpException,
  HttpStatus,
  Injectable,
  Logger,
  ServiceUnavailableException,
} from "@nestjs/common";
import { ConfigService } from "@nestjs/config";
import axios from "axios";

type ReadingValuesQuery = {
  sensorId?: string;
  readingId?: string;
  startDate?: string;
  endDate?: string;
  limit?: string;
};

type NormalizedReading = {
  id: number | null;
  label: string;
  type: string;
  unit: string;
  value: number | null;
  timestamp: string | null;
  chart_kind: "line" | "bar";
};

type NormalizedValue = NormalizedReading & {
  farm_id: number | null;
  farm_name: string;
  sensor_id: number | null;
  sensor_name: string;
};

const DEFAULT_BASE_URL = "https://api.visiogreenafrica.com/api/clients/pdg";
const DEFAULT_FARM_ID = 18;
const MAX_HISTORY_DAYS = 90;
const ACTIVE_MAX_AGE_HOURS = 24;

@Injectable()
export class PdgSensorsService {
  private readonly logger = new Logger(PdgSensorsService.name);
  private readonly baseUrl: string;
  private readonly farmId: number;
  private readonly timeoutMs: number;

  constructor(private readonly config: ConfigService) {
    this.baseUrl =
      this.config.get<string>("PDG_API_BASE_URL") || DEFAULT_BASE_URL;
    this.farmId =
      Number(this.config.get<string>("PDG_FARM_ID")) || DEFAULT_FARM_ID;
    this.timeoutMs =
      Number(this.config.get<string>("PDG_API_TIMEOUT")) ||
      Number(this.config.get<string>("DEFAULT_SENSOR_API_TIMEOUT")) ||
      30000;
  }

  async getSensors() {
    const payload = await this.request("/sensors/", {});
    const sensors = this.extractRows(payload).map((row) =>
      this.normalizeSensor(row),
    );

    return {
      metadata: {
        ...(this.isObject(payload?.metadata) ? payload.metadata : {}),
        farm_id: this.farmId,
        farm_name: "ENA Meknes",
        total_sensors: sensors.length,
      },
      data: sensors,
    };
  }

  async getLatestValues() {
    const payload = await this.request("/latest/", {});
    const values = this.extractRows(payload).map((row) =>
      this.normalizeLatestValue(row),
    );

    return {
      metadata: {
        ...(this.isObject(payload?.metadata) ? payload.metadata : {}),
        farm_id: this.farmId,
        farm_name: "ENA Meknes",
        total_readings: values.length,
      },
      data: values,
    };
  }

  async getReadings(sensorId?: string) {
    const params: Record<string, string> = {};
    const cleanSensorId = this.cleanPositiveInteger(sensorId, "sensor_id", {
      required: false,
    });
    if (cleanSensorId) params.sensor_id = String(cleanSensorId);

    const payload = await this.request("/readings/", params);
    const readings = this.extractRows(payload).map((row) =>
      this.normalizeReading(row),
    );

    return {
      metadata: {
        ...(this.isObject(payload?.metadata) ? payload.metadata : {}),
        farm_id: this.farmId,
        sensor_id: cleanSensorId,
        total_readings: readings.length,
      },
      data: readings,
    };
  }

  async getReadingValues(query: ReadingValuesQuery) {
    const sensorId = this.cleanPositiveInteger(query.sensorId, "sensor_id", {
      required: true,
    });
    const readingId = this.cleanPositiveInteger(query.readingId, "reading_id", {
      required: true,
    });
    const limit = this.cleanLimit(query.limit);
    const range = this.resolveDateRange(query.startDate, query.endDate);

    let payload: any;
    try {
      payload = await this.request("/reading-values/", {
        sensor_id: String(sensorId),
        reading_id: String(readingId),
        start_date: this.formatApiDate(range.start),
        end_date: this.formatApiDate(range.end),
        limit: String(limit),
      });
    } catch (error) {
      if (this.isHistoryNoDataError(error)) {
        return {
          metadata: {
            farm_id: this.farmId,
            sensor_id: sensorId,
            reading_id: readingId,
            limit,
            start_date: range.start.toISOString(),
            end_date: range.end.toISOString(),
            max_range_days: MAX_HISTORY_DAYS,
            total_records: 0,
            warning: "Aucune donnee historique exploitable pour cette periode.",
          },
          stats: this.computeStats([]),
          data: [],
        };
      }
      throw error;
    }

    const values = this.extractRows(payload)
      .map((row) => this.normalizeHistoryValue(row, sensorId, readingId))
      .filter((row) => row.value !== null && row.timestamp !== null)
      .sort((a, b) => {
        const left = Date.parse(a.timestamp ?? "");
        const right = Date.parse(b.timestamp ?? "");
        return left - right;
      });

    return {
      metadata: {
        ...(this.isObject(payload?.metadata) ? payload.metadata : {}),
        farm_id: this.farmId,
        sensor_id: sensorId,
        reading_id: readingId,
        limit,
        start_date: range.start.toISOString(),
        end_date: range.end.toISOString(),
        max_range_days: MAX_HISTORY_DAYS,
        total_records: values.length,
      },
      stats: this.computeStats(values),
      data: values,
    };
  }

  private async request(endpoint: string, params: Record<string, string>) {
    const apiKey = this.config.get<string>("PDG_API_KEY")?.trim();
    if (!apiKey) {
      throw new ServiceUnavailableException(
        "Cle API VisioGreen absente. Ajoutez PDG_API_KEY dans le fichier .env du backend.",
      );
    }

    const url = this.buildUrl(endpoint);
    url.searchParams.set("farm_id", String(this.farmId));
    for (const [key, value] of Object.entries(params)) {
      if (value !== "") url.searchParams.set(key, value);
    }

    this.logger.log(`VisioGreen request ${endpoint}`);
    try {
      const response = await axios.get(url.toString(), {
        headers: {
          Accept: "application/json",
          "x-api-key": apiKey,
        },
        timeout: this.timeoutMs,
      });
      return response.data;
    } catch (error) {
      this.handleExternalError(error);
    }
  }

  private buildUrl(endpoint: string) {
    const base = this.baseUrl.replace(/\/+$/, "");
    const cleanEndpoint = endpoint.replace(/^\/+/, "");
    return new URL(`${base}/${cleanEndpoint}`);
  }

  private handleExternalError(error: unknown): never {
    if (!axios.isAxiosError(error)) {
      throw new ServiceUnavailableException("API VisioGreen indisponible.");
    }

    if (error.code === "ECONNABORTED") {
      throw new HttpException(
        "Delai d'attente depasse lors de l'appel VisioGreen.",
        HttpStatus.GATEWAY_TIMEOUT,
      );
    }

    const status = error.response?.status;
    if (status === 400) {
      throw new BadRequestException(
        "Requete refusee par VisioGreen. Verifiez les parametres du capteur et de la mesure.",
      );
    }
    if (status === 401 || status === 403) {
      throw new HttpException(
        "Cle API VisioGreen absente ou invalide.",
        HttpStatus.UNAUTHORIZED,
      );
    }
    if (status === 404) {
      throw new HttpException(
        "Endpoint ou ressource VisioGreen introuvable.",
        HttpStatus.NOT_FOUND,
      );
    }
    if (status && status >= 500) {
      throw new HttpException(
        "Erreur serveur VisioGreen. Reessayez plus tard.",
        HttpStatus.BAD_GATEWAY,
      );
    }

    throw new ServiceUnavailableException("API VisioGreen indisponible.");
  }

  private normalizeSensor(row: any) {
    const readings = this.arrayOf(row?.readings).map((reading) =>
      this.normalizeReading({
        ...reading,
        sensor_id: row?.id,
        sensor_name: row?.name,
        farm_id: row?.farm_id,
        farm_name: row?.farm_name,
      }),
    );
    const latestTimestamp = this.latestTimestamp(readings);

    return {
      id: this.toNumber(row?.id),
      name: this.cleanText(row?.name) || "Capteur sans nom",
      type: this.cleanText(row?.type) || "Type non renseigne",
      category: this.sensorCategory(row),
      location_type: this.cleanText(row?.location_type),
      farm_id: this.toNumber(row?.farm_id) ?? this.farmId,
      farm_name: this.cleanText(row?.farm_name) || "ENA Meknes",
      readings_count: readings.length,
      latest_timestamp: latestTimestamp,
      status: this.sensorStatus(latestTimestamp, readings.length),
      readings,
    };
  }

  private normalizeReading(row: any): NormalizedReading {
    const latest = this.latestValueObject(row);
    const label =
      this.cleanText(row?.label) ||
      this.cleanText(row?.reading_label) ||
      this.cleanText(row?.reading) ||
      "Mesure";
    const type = this.cleanText(row?.type);
    const unit = this.cleanText(row?.unit);

    return {
      id: this.toNumber(row?.id ?? row?.reading_id),
      label,
      type,
      unit,
      value: this.toNumber(row?.value ?? row?.latest_value ?? latest?.value),
      timestamp: this.cleanText(
        row?.timestamp ?? row?.latest_timestamp ?? latest?.timestamp,
      ),
      chart_kind: this.chartKind(label, type),
    };
  }

  private normalizeLatestValue(row: any): NormalizedValue {
    const reading = this.normalizeReading({
      id: row?.reading_id,
      label: row?.reading_label,
      type: row?.type,
      unit: row?.unit,
      value: row?.value,
      timestamp: row?.timestamp,
    });

    return {
      ...reading,
      farm_id: this.toNumber(row?.farm_id) ?? this.farmId,
      farm_name: this.cleanText(row?.farm_name) || "ENA Meknes",
      sensor_id: this.toNumber(row?.sensor_id),
      sensor_name: this.cleanText(row?.sensor_name) || "Capteur",
    };
  }

  private normalizeHistoryValue(
    row: any,
    sensorId: number,
    readingId: number,
  ): NormalizedValue {
    const label =
      this.cleanText(row?.reading_label) ||
      this.cleanText(row?.reading) ||
      "Mesure";
    const type = this.cleanText(row?.type);

    return {
      id: this.toNumber(row?.id ?? row?.reading_id) ?? readingId,
      label,
      type,
      unit: this.cleanText(row?.unit),
      value: this.toNumber(row?.value),
      timestamp: this.cleanText(row?.timestamp),
      chart_kind: this.chartKind(label, type),
      farm_id: this.toNumber(row?.farm_id) ?? this.farmId,
      farm_name: this.cleanText(row?.farm_name) || "ENA Meknes",
      sensor_id: this.toNumber(row?.sensor_id) ?? sensorId,
      sensor_name:
        this.cleanText(row?.sensor_name) ||
        this.cleanText(row?.sensor) ||
        "Capteur",
    };
  }

  private computeStats(values: NormalizedValue[]) {
    const numericValues = values
      .map((row) => row.value)
      .filter((value): value is number => typeof value === "number");
    if (!numericValues.length) {
      return {
        min: null,
        max: null,
        average: null,
        latest: null,
        count: 0,
        first_timestamp: null,
        last_timestamp: null,
      };
    }

    const sum = numericValues.reduce((total, value) => total + value, 0);
    return {
      min: Math.min(...numericValues),
      max: Math.max(...numericValues),
      average: sum / numericValues.length,
      latest: values[values.length - 1]?.value ?? null,
      count: numericValues.length,
      first_timestamp: values[0]?.timestamp ?? null,
      last_timestamp: values[values.length - 1]?.timestamp ?? null,
    };
  }

  private resolveDateRange(startDate?: string, endDate?: string) {
    const end = endDate ? this.parseDate(endDate, "end_date") : new Date();
    const start = startDate
      ? this.parseDate(startDate, "start_date")
      : new Date(end.getTime() - 30 * 24 * 60 * 60 * 1000);

    if (start.getTime() > end.getTime()) {
      throw new BadRequestException(
        "La date de debut doit etre avant la date de fin.",
      );
    }

    const diffDays = (end.getTime() - start.getTime()) / (24 * 60 * 60 * 1000);
    if (diffDays > MAX_HISTORY_DAYS) {
      throw new BadRequestException(
        `La plage historique ne peut pas depasser ${MAX_HISTORY_DAYS} jours.`,
      );
    }

    return { start, end };
  }

  private parseDate(value: string, label: string) {
    const parsed = new Date(value);
    if (Number.isNaN(parsed.getTime())) {
      throw new BadRequestException(`${label} est invalide.`);
    }
    return parsed;
  }

  private formatApiDate(value: Date) {
    return value.toISOString().slice(0, 19);
  }

  private isHistoryNoDataError(error: unknown) {
    if (!(error instanceof HttpException)) return false;
    return error.getStatus() === HttpStatus.BAD_GATEWAY;
  }

  private cleanPositiveInteger(
    value: string | undefined,
    label: string,
    options: { required: boolean },
  ) {
    const clean = this.cleanText(value);
    if (!clean) {
      if (options.required) {
        throw new BadRequestException(`${label} est obligatoire.`);
      }
      return null;
    }
    const parsed = Number(clean);
    if (!Number.isInteger(parsed) || parsed <= 0) {
      throw new BadRequestException(`${label} doit etre un entier positif.`);
    }
    return parsed;
  }

  private cleanLimit(value?: string) {
    if (!value || !value.trim()) return 1000;
    const parsed = Number(value);
    if (!Number.isInteger(parsed) || parsed <= 0) {
      throw new BadRequestException("limit doit etre un entier positif.");
    }
    return Math.min(parsed, 10000);
  }

  private extractRows(payload: any): any[] {
    if (Array.isArray(payload)) return payload;
    if (Array.isArray(payload?.data)) return payload.data;
    if (Array.isArray(payload?.results)) return payload.results;
    if (Array.isArray(payload?.readings)) return payload.readings;
    return [];
  }

  private arrayOf(value: any): any[] {
    return Array.isArray(value) ? value : [];
  }

  private latestValueObject(row: any) {
    const latest = row?.latest_value;
    return this.isObject(latest) ? latest : null;
  }

  private latestTimestamp(readings: NormalizedReading[]) {
    let latest: string | null = null;
    let latestMs = Number.NEGATIVE_INFINITY;
    for (const reading of readings) {
      if (!reading.timestamp) continue;
      const ms = Date.parse(reading.timestamp);
      if (!Number.isNaN(ms) && ms > latestMs) {
        latestMs = ms;
        latest = reading.timestamp;
      }
    }
    return latest;
  }

  private sensorStatus(timestamp: string | null, readingsCount: number) {
    if (!readingsCount || !timestamp) {
      return {
        code: "inactive",
        label: "Inactif ou aucune donnee",
        age_hours: null,
      };
    }
    const parsed = Date.parse(timestamp);
    if (Number.isNaN(parsed)) {
      return {
        code: "old",
        label: "Donnees anciennes",
        age_hours: null,
      };
    }
    const ageHours = (Date.now() - parsed) / (60 * 60 * 1000);
    if (ageHours <= ACTIVE_MAX_AGE_HOURS) {
      return {
        code: "active",
        label: "Actif",
        age_hours: Math.max(0, ageHours),
      };
    }
    return {
      code: "old",
      label: "Donnees anciennes",
      age_hours: ageHours,
    };
  }

  private sensorCategory(row: any) {
    const text = `${this.cleanText(row?.name)} ${this.cleanText(row?.type)}`;
    const lower = text.toLowerCase();
    if (lower.includes("water") || lower.includes("compteur")) {
      return "water_meter";
    }
    if (lower.includes("pyranometer") || lower.includes("rayonnement")) {
      return "pyranometer";
    }
    if (lower.includes("weather") || lower.includes("meteo")) {
      return "weather_station";
    }
    return "other";
  }

  private chartKind(label: string, type: string): "line" | "bar" {
    const text = `${label} ${type}`.toLowerCase();
    if (
      text.includes("rain") ||
      text.includes("precip") ||
      text.includes("quantity") ||
      text.includes("quantite") ||
      text.includes("eau")
    ) {
      return "bar";
    }
    return "line";
  }

  private cleanText(value: unknown) {
    if (value === null || value === undefined) return "";
    return String(value).trim();
  }

  private toNumber(value: unknown): number | null {
    if (value === null || value === undefined || value === "") return null;
    const parsed = Number(value);
    return Number.isFinite(parsed) ? parsed : null;
  }

  private isObject(value: any): value is Record<string, any> {
    return value !== null && typeof value === "object" && !Array.isArray(value);
  }
}
