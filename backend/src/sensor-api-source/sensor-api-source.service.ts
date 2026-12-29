import { prepareAtStart, runOnce } from "../common/utils/once";
import {
  BadRequestException,
  Injectable,
  Logger,
  NotFoundException,
} from "@nestjs/common";
import { ConfigService } from "@nestjs/config";
import axios from "axios";
import {
  assertPublicHost,
  PUBLIC_ONLY,
} from "../common/utils/public-address";
import {
  createCipheriv,
  createDecipheriv,
  createHash,
  randomBytes,
} from "crypto";
import { DataSource } from "typeorm";
import {
  SensorApiAuthType,
  TestSensorApiSourceDto,
  UpsertSensorApiSourceDto,
} from "./dto/sensor-api-source.dto";
import { returnedRows } from "../common/utils/returned-rows";

type SourceInput = {
  user_id: number | null;
  exploitation_id: number;
  source_name: string;
  provider_name: string;
  base_url: string;
  farm_external_id: string | null;
  farm_param_name: string;
  auth_type: SensorApiAuthType;
  auth_header_name: string;
  latest_endpoint: string;
  sensors_endpoint: string;
  readings_endpoint: string;
  reading_values_endpoint: string;
  parameter_names: string[];
  is_active: boolean;
};

type NormalizedSensorValue = {
  id: string;
  external_sensor_id: string;
  sensor_name: string;
  sensor_type: string;
  location: string;
  external_reading_id: string;
  reading_label: string;
  reading_type: string;
  value: number | null;
  unit: string;
  measured_at: string | null;
  status: string;
  raw: any;
};

type TestConnectionResult = {
  success: boolean;
  status: string;
  message: string;
  checks: Record<string, any>;
};

@Injectable()
export class SensorApiSourceService {
  private readonly logger = new Logger(SensorApiSourceService.name);
  private readonly defaultTimeout: number;
  private readonly encryptionSecret: string;

  constructor(
    private readonly dataSource: DataSource,
    private readonly config: ConfigService,
  ) {
    this.defaultTimeout =
      Number(this.config.get("DEFAULT_SENSOR_API_TIMEOUT")) || 10000;
    this.encryptionSecret =
      this.config.get<string>("SENSOR_API_ENCRYPTION_KEY") ||
      "agri-pilot-dev-sensor-api-key";
    prepareAtStart(this.logger, () => this.ensureSchema());
  }

  readonly ensureSchema = runOnce(async () => {
    await this.dataSource.query(`
      CREATE TABLE IF NOT EXISTS sensor_api_source (
        id SERIAL PRIMARY KEY,
        user_id INT REFERENCES exploitant(id_exploitant) ON DELETE SET NULL,
        exploitation_id INT NOT NULL REFERENCES exploitation(id_exploitation) ON DELETE CASCADE,
        source_name VARCHAR(180) NOT NULL,
        provider_name VARCHAR(120),
        base_url TEXT NOT NULL,
        farm_external_id VARCHAR(120),
        farm_param_name VARCHAR(80) DEFAULT 'farm_id',
        auth_type VARCHAR(40) DEFAULT 'api_key_header',
        auth_header_name VARCHAR(120) DEFAULT 'x-api-key',
        api_key_encrypted TEXT NOT NULL,
        latest_endpoint VARCHAR(220) DEFAULT '/latest',
        sensors_endpoint VARCHAR(220) DEFAULT '/sensors',
        readings_endpoint VARCHAR(220) DEFAULT '/readings',
        reading_values_endpoint VARCHAR(220) DEFAULT '/reading-values',
        parameter_names JSONB DEFAULT '["farm_id","sensor_id","reading_id","date_start","date_end"]'::jsonb,
        is_active BOOLEAN DEFAULT TRUE,
        last_test_status VARCHAR(40),
        last_test_message TEXT,
        last_test_at TIMESTAMP,
        created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
        updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
      )`);

    await this.dataSource.query(`
      CREATE TABLE IF NOT EXISTS iot_sensor (
        id SERIAL PRIMARY KEY,
        source_id INT NOT NULL REFERENCES sensor_api_source(id) ON DELETE CASCADE,
        external_sensor_id VARCHAR(160) NOT NULL,
        name VARCHAR(220),
        type VARCHAR(160),
        location TEXT,
        unit VARCHAR(40),
        status VARCHAR(60),
        created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
        updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
        UNIQUE (source_id, external_sensor_id)
      )`);

    await this.dataSource.query(`
      CREATE TABLE IF NOT EXISTS iot_reading_type (
        id SERIAL PRIMARY KEY,
        source_id INT NOT NULL REFERENCES sensor_api_source(id) ON DELETE CASCADE,
        sensor_id INT REFERENCES iot_sensor(id) ON DELETE CASCADE,
        external_reading_id VARCHAR(160),
        label VARCHAR(220),
        type VARCHAR(160),
        unit VARCHAR(40),
        created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
        updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
        UNIQUE (source_id, sensor_id, external_reading_id, label, type)
      )`);

    await this.dataSource.query(`
      CREATE TABLE IF NOT EXISTS iot_sensor_value (
        id SERIAL PRIMARY KEY,
        sensor_id INT NOT NULL REFERENCES iot_sensor(id) ON DELETE CASCADE,
        reading_type VARCHAR(220),
        value NUMERIC(18,6),
        unit VARCHAR(40),
        measured_at TIMESTAMP,
        synced_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
        UNIQUE (sensor_id, reading_type, measured_at)
      )`);

    await this.dataSource.query(
      `CREATE INDEX IF NOT EXISTS idx_sensor_api_source_exploitation
       ON sensor_api_source(exploitation_id)`,
    );
    await this.dataSource.query(
      `CREATE INDEX IF NOT EXISTS idx_iot_sensor_source
       ON iot_sensor(source_id)`,
    );
    await this.dataSource.query(
      `CREATE INDEX IF NOT EXISTS idx_iot_sensor_value_sensor
       ON iot_sensor_value(sensor_id, measured_at DESC)`,
    );
  });

  async create(dto: UpsertSensorApiSourceDto) {
    await this.ensureSchema();
    const input = this.normalizeInput(dto);
    await this.ensureExploitationExists(input.exploitation_id);
    if (input.user_id) await this.ensureUserExists(input.user_id);

    const apiKey = this.cleanText(dto.api_key);
    if (!apiKey) {
      throw new BadRequestException("La clé API est obligatoire");
    }

    const rows = await this.dataSource.query(
      `INSERT INTO sensor_api_source (
         user_id,
         exploitation_id,
         source_name,
         provider_name,
         base_url,
         farm_external_id,
         farm_param_name,
         auth_type,
         auth_header_name,
         api_key_encrypted,
         latest_endpoint,
         sensors_endpoint,
         readings_endpoint,
         reading_values_endpoint,
         parameter_names,
         is_active,
         updated_at
       )
       VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11,$12,$13,$14,$15::jsonb,$16,CURRENT_TIMESTAMP)
       RETURNING *`,
      [
        input.user_id,
        input.exploitation_id,
        input.source_name,
        input.provider_name,
        input.base_url,
        input.farm_external_id,
        input.farm_param_name,
        input.auth_type,
        input.auth_header_name,
        this.encryptSecret(apiKey),
        input.latest_endpoint,
        input.sensors_endpoint,
        input.readings_endpoint,
        input.reading_values_endpoint,
        JSON.stringify(input.parameter_names),
        input.is_active,
      ],
    );

    return this.sanitize(rows[0]);
  }

  async findAll(filters: { exploitationId?: number; userId?: number }) {
    await this.ensureSchema();
    const clauses: string[] = [];
    const params: any[] = [];
    if (filters.exploitationId) {
      params.push(filters.exploitationId);
      clauses.push(`exploitation_id = $${params.length}`);
    }
    if (filters.userId) {
      params.push(filters.userId);
      clauses.push(`user_id = $${params.length}`);
    }
    const where = clauses.length ? `WHERE ${clauses.join(" AND ")}` : "";
    const rows = await this.dataSource.query(
      `SELECT *
       FROM sensor_api_source
       ${where}
       ORDER BY is_active DESC, updated_at DESC NULLS LAST, id DESC`,
      params,
    );
    return rows.map((row: any) => this.sanitize(row));
  }

  async findOne(id: number) {
    return this.sanitize(await this.requireRaw(id));
  }

  async update(id: number, dto: UpsertSensorApiSourceDto) {
    const current = await this.requireRaw(id);
    const input = this.normalizeInput(dto, current);
    await this.ensureExploitationExists(input.exploitation_id);
    if (input.user_id) await this.ensureUserExists(input.user_id);

    const apiKey = this.cleanText(dto.api_key);
    const encrypted = apiKey
      ? this.encryptSecret(apiKey)
      : current.api_key_encrypted;

    const rows = returnedRows(
      await this.dataSource.query(
        `UPDATE sensor_api_source
       SET user_id = $1,
           exploitation_id = $2,
           source_name = $3,
           provider_name = $4,
           base_url = $5,
           farm_external_id = $6,
           farm_param_name = $7,
           auth_type = $8,
           auth_header_name = $9,
           api_key_encrypted = $10,
           latest_endpoint = $11,
           sensors_endpoint = $12,
           readings_endpoint = $13,
           reading_values_endpoint = $14,
           parameter_names = $15::jsonb,
           is_active = $16,
           updated_at = CURRENT_TIMESTAMP
       WHERE id = $17
       RETURNING *`,
        [
          input.user_id,
          input.exploitation_id,
          input.source_name,
          input.provider_name,
          input.base_url,
          input.farm_external_id,
          input.farm_param_name,
          input.auth_type,
          input.auth_header_name,
          encrypted,
          input.latest_endpoint,
          input.sensors_endpoint,
          input.readings_endpoint,
          input.reading_values_endpoint,
          JSON.stringify(input.parameter_names),
          input.is_active,
          id,
        ],
      ),
    );

    return this.sanitize(rows[0]);
  }

  async remove(id: number) {
    const rows = returnedRows(
      await this.dataSource.query(
        `DELETE FROM sensor_api_source WHERE id = $1 RETURNING id`,
        [id],
      ),
    );
    if (!rows.length) throw new NotFoundException("Source API introuvable");
    return { deleted: true, id };
  }

  async testConnection(dto: TestSensorApiSourceDto) {
    await this.ensureSchema();
    const raw = dto.source_id
      ? await this.requireRaw(Number(dto.source_id))
      : null;
    const input = this.normalizeInput(dto, raw ?? undefined);
    const apiKey =
      this.cleanText(dto.api_key) ||
      (raw ? this.decryptSecret(raw.api_key_encrypted) : "");

    const result = await this.testRemote(input, apiKey);
    if (raw) {
      await this.updateTestStatus(raw.id, result.status, result.message);
      return { ...result, source: await this.findOne(raw.id) };
    }
    return result;
  }

  async sensors(id: number) {
    const raw = await this.requireRaw(id);
    const payload = await this.fetchExternal(raw, raw.sensors_endpoint);
    const data = this.normalizeSensorRows(payload);
    return {
      source: this.sanitize(raw),
      metadata: {
        endpoint: raw.sensors_endpoint,
        total: data.length,
      },
      data,
    };
  }

  async latest(id: number) {
    const raw = await this.requireRaw(id);
    const payload = await this.fetchExternal(raw, raw.latest_endpoint);
    const data = this.normalizeLatestRows(payload);
    return {
      source: this.sanitize(raw),
      metadata: {
        endpoint: raw.latest_endpoint,
        total: data.length,
      },
      data,
    };
  }

  async readings(id: number) {
    const raw = await this.requireRaw(id);
    const payload = await this.fetchExternal(raw, raw.readings_endpoint);
    const rows = this.extractRows(payload);
    return {
      source: this.sanitize(raw),
      metadata: {
        endpoint: raw.readings_endpoint,
        total: rows?.length ?? 0,
      },
      data: rows ?? [],
    };
  }

  async readingValues(id: number, query: Record<string, string | undefined>) {
    const raw = await this.requireRaw(id);
    const payload = await this.fetchExternal(
      raw,
      raw.reading_values_endpoint,
      query,
    );
    const rows = this.extractRows(payload);
    return {
      source: this.sanitize(raw),
      metadata: {
        endpoint: raw.reading_values_endpoint,
        total: rows?.length ?? 0,
      },
      data: rows ?? [],
    };
  }

  async syncLatest(id: number) {
    const raw = await this.requireRaw(id);
    const sensorsPayload = await this.fetchExternal(raw, raw.sensors_endpoint);
    let data = this.normalizeSensorRows(sensorsPayload);
    if (!data.length) {
      const latestPayload = await this.fetchExternal(raw, raw.latest_endpoint);
      data = this.normalizeLatestRows(latestPayload);
    }

    let sensorsUpserted = 0;
    let valuesInserted = 0;
    for (const item of data) {
      const sensor = await this.upsertSensor(raw.id, item);
      sensorsUpserted += 1;
      await this.upsertReadingType(raw.id, sensor.id, item);
      if (item.value !== null && item.measured_at) {
        const inserted = await this.insertSensorValue(sensor.id, item);
        if (inserted) valuesInserted += 1;
      }
    }

    return {
      success: true,
      message: "Synchronisation terminee",
      source: this.sanitize(raw),
      sensors_processed: data.length,
      sensors_upserted: sensorsUpserted,
      values_inserted: valuesInserted,
    };
  }

  private async testRemote(
    input: SourceInput,
    apiKey: string,
  ): Promise<TestConnectionResult> {
    const validation = this.validateForRemote(input, apiKey);
    if (validation) return validation;

    const checks: any = {
      base_url: true,
      api_key_present: Boolean(apiKey),
      sensors_endpoint: input.sensors_endpoint,
      latest_endpoint: input.latest_endpoint,
    };

    try {
      const sensorsPayload = await this.fetchExternalWithKey(
        input,
        apiKey,
        input.sensors_endpoint,
      );
      const rows = this.extractRows(sensorsPayload);
      if (!rows) {
        return this.testFailure(
          "UNRECOGNIZED_FORMAT",
          "Format de reponse non reconnu sur l'endpoint des capteurs",
          checks,
        );
      }
      checks.sensors_count = rows.length;
      if (rows.length > 0) {
        return this.testSuccess(
          `Connexion reussie: ${rows.length} capteur(s) detecte(s)`,
          checks,
        );
      }
    } catch (error) {
      const classified = this.classifyExternalError(error);
      if (
        classified.status === "INVALID_API_KEY" ||
        classified.status === "ENDPOINT_UNAVAILABLE" ||
        classified.status === "API_UNAVAILABLE"
      ) {
        return this.testFailure(classified.status, classified.message, checks);
      }
      checks.sensors_warning = classified.message;
    }

    try {
      const latestPayload = await this.fetchExternalWithKey(
        input,
        apiKey,
        input.latest_endpoint,
      );
      const rows = this.extractRows(latestPayload);
      if (!rows) {
        return this.testFailure(
          "UNRECOGNIZED_FORMAT",
          "Format de reponse non reconnu sur l'endpoint des dernieres valeurs",
          checks,
        );
      }
      checks.latest_count = rows.length;
      if (rows.length > 0) {
        return this.testSuccess(
          `Connexion reussie: ${rows.length} derniere(s) mesure(s) detectee(s)`,
          checks,
        );
      }
      return this.testFailure(
        "NO_SENSOR_FOUND",
        input.farm_external_id
          ? "Aucun capteur trouve. Verifiez l'identifiant de ferme."
          : "Aucun capteur trouve dans la reponse API.",
        checks,
      );
    } catch (error) {
      const classified = this.classifyExternalError(error);
      return this.testFailure(classified.status, classified.message, checks);
    }
  }

  private async fetchExternal(
    raw: any,
    endpoint: string,
    extraQuery: Record<string, string | undefined> = {},
  ) {
    const apiKey = this.decryptSecret(raw.api_key_encrypted);
    const input = this.normalizeInput({}, raw);
    return this.fetchExternalWithKey(input, apiKey, endpoint, extraQuery);
  }

  private async fetchExternalWithKey(
    input: SourceInput,
    apiKey: string,
    endpoint: string,
    extraQuery: Record<string, string | undefined> = {},
  ) {
    const url = this.buildEndpointUrl(input.base_url, endpoint);
    const farmParam = this.cleanText(input.farm_param_name) || "farm_id";
    if (input.farm_external_id) {
      url.searchParams.set(farmParam, input.farm_external_id);
    }
    for (const [key, value] of Object.entries(extraQuery)) {
      const clean = this.cleanText(value);
      if (clean) url.searchParams.set(key, clean);
    }

    const headers: Record<string, string> = { Accept: "application/json" };
    if (input.auth_type === "api_key_header") {
      headers[input.auth_header_name || "x-api-key"] = apiKey;
    } else if (input.auth_type === "bearer") {
      headers.Authorization = `Bearer ${apiKey}`;
    } else {
      url.searchParams.set(input.auth_header_name || "x-api-key", apiKey);
    }

    this.logger.log(
      `Sensor API request ${input.provider_name || "provider"} ${endpoint}`,
    );
    const isOnline = this.config.get<string>("NODE_ENV") === "production";
    if (isOnline) assertPublicHost(url.hostname);
    const response = await axios.get(url.toString(), {
      headers,
      timeout: this.defaultTimeout,
      ...(isOnline ? PUBLIC_ONLY : {}),
    });
    return response.data;
  }

  private normalizeSensorRows(payload: any): NormalizedSensorValue[] {
    const rows = this.extractRows(payload) ?? [];
    const output: NormalizedSensorValue[] = [];
    for (const row of rows) {
      const sensorId = this.cleanText(row?.id ?? row?.sensor_id);
      const sensorName = this.cleanText(
        row?.name ?? row?.sensor_name ?? row?.sensor,
      );
      const sensorType = this.cleanText(row?.type ?? row?.sensor_type);
      const location = this.cleanText(
        row?.location ?? row?.location_type ?? row?.farm_name,
      );
      const readings = this.asArray(row?.readings);
      if (readings.length) {
        for (const reading of readings) {
          output.push(
            this.normalizedValue({
              externalSensorId: sensorId,
              sensorName,
              sensorType,
              location,
              reading,
              row,
            }),
          );
        }
      } else {
        output.push(
          this.normalizedValue({
            externalSensorId: sensorId,
            sensorName,
            sensorType,
            location,
            reading: row,
            row,
          }),
        );
      }
    }
    return output;
  }

  private normalizeLatestRows(payload: any): NormalizedSensorValue[] {
    const rows = this.extractRows(payload) ?? [];
    return rows.map((row: any) => {
      return this.normalizedValue({
        externalSensorId: this.cleanText(row?.sensor_id),
        sensorName: this.cleanText(row?.sensor_name ?? row?.sensor),
        sensorType: this.cleanText(row?.sensor_type),
        location: this.cleanText(row?.farm_name ?? row?.location),
        reading: {
          id: row?.reading_id,
          label: row?.reading_label ?? row?.reading,
          type: row?.type,
          unit: row?.unit,
          latest_value: { value: row?.value, timestamp: row?.timestamp },
        },
        row,
      });
    });
  }

  private normalizedValue(input: {
    externalSensorId: string;
    sensorName: string;
    sensorType: string;
    location: string;
    reading: any;
    row: any;
  }): NormalizedSensorValue {
    const latest = this.objectValue(
      input.reading?.latest_value ?? input.reading?.latest,
    );
    const value = this.num(
      latest?.value ?? input.reading?.value ?? input.row?.value,
    );
    const measuredAt = this.cleanText(
      latest?.timestamp ??
        input.reading?.latest_timestamp ??
        input.reading?.timestamp ??
        input.row?.timestamp,
    );
    const readingId = this.cleanText(
      input.reading?.id ?? input.reading?.reading_id,
    );
    const readingLabel = this.cleanText(
      input.reading?.label ??
        input.reading?.reading_label ??
        input.reading?.reading ??
        input.row?.reading_label ??
        input.row?.reading,
    );
    const readingType = this.cleanText(input.reading?.type ?? input.row?.type);
    const unit = this.cleanText(input.reading?.unit ?? input.row?.unit);
    const sensorId = input.externalSensorId || input.sensorName || "sensor";
    const status = value === null || !measuredAt ? "donnees_absentes" : "ok";

    return {
      id: `${sensorId}:${readingId || readingLabel || readingType || "value"}`,
      external_sensor_id: sensorId,
      sensor_name: input.sensorName || sensorId,
      sensor_type: input.sensorType,
      location: input.location,
      external_reading_id: readingId,
      reading_label: readingLabel || readingType || "Mesure",
      reading_type: readingType,
      value,
      unit,
      measured_at: measuredAt || null,
      status,
      raw: input.row,
    };
  }

  private async upsertSensor(sourceId: number, item: NormalizedSensorValue) {
    const rows = await this.dataSource.query(
      `INSERT INTO iot_sensor (
         source_id, external_sensor_id, name, type, location, unit, status, updated_at
       )
       VALUES ($1,$2,$3,$4,$5,$6,$7,CURRENT_TIMESTAMP)
       ON CONFLICT (source_id, external_sensor_id)
       DO UPDATE SET
         name = EXCLUDED.name,
         type = EXCLUDED.type,
         location = EXCLUDED.location,
         unit = EXCLUDED.unit,
         status = EXCLUDED.status,
         updated_at = CURRENT_TIMESTAMP
       RETURNING *`,
      [
        sourceId,
        item.external_sensor_id,
        item.sensor_name,
        item.sensor_type,
        item.location,
        item.unit,
        item.status,
      ],
    );
    return rows[0];
  }

  private async upsertReadingType(
    sourceId: number,
    sensorId: number,
    item: NormalizedSensorValue,
  ) {
    await this.dataSource.query(
      `INSERT INTO iot_reading_type (
         source_id, sensor_id, external_reading_id, label, type, unit, updated_at
       )
       VALUES ($1,$2,$3,$4,$5,$6,CURRENT_TIMESTAMP)
       ON CONFLICT (source_id, sensor_id, external_reading_id, label, type)
       DO UPDATE SET
         unit = EXCLUDED.unit,
         updated_at = CURRENT_TIMESTAMP`,
      [
        sourceId,
        sensorId,
        item.external_reading_id || null,
        item.reading_label,
        item.reading_type || null,
        item.unit || null,
      ],
    );
  }

  private async insertSensorValue(
    sensorId: number,
    item: NormalizedSensorValue,
  ) {
    const rows = await this.dataSource.query(
      `INSERT INTO iot_sensor_value (
         sensor_id, reading_type, value, unit, measured_at, synced_at
       )
       VALUES ($1,$2,$3,$4,$5,CURRENT_TIMESTAMP)
       ON CONFLICT (sensor_id, reading_type, measured_at)
       DO NOTHING
       RETURNING id`,
      [
        sensorId,
        item.reading_label || item.reading_type || "Mesure",
        item.value,
        item.unit || null,
        item.measured_at ? new Date(item.measured_at) : null,
      ],
    );
    return rows.length > 0;
  }

  private normalizeInput(
    dto: UpsertSensorApiSourceDto,
    current?: any,
  ): SourceInput {
    const baseUrl = this.normalizeBaseUrl(
      dto.base_url !== undefined ? dto.base_url : current?.base_url,
    );
    const exploitationId = Number(
      dto.exploitation_id !== undefined
        ? dto.exploitation_id
        : current?.exploitation_id,
    );
    if (!Number.isFinite(exploitationId) || exploitationId <= 0) {
      throw new BadRequestException("L'exploitation est obligatoire");
    }
    if (!baseUrl || !this.isHttpUrl(baseUrl)) {
      throw new BadRequestException(
        "L'URL de base doit commencer par http:// ou https://",
      );
    }

    return {
      user_id: this.optionalNumber(
        dto.user_id !== undefined ? dto.user_id : current?.user_id,
      ),
      exploitation_id: exploitationId,
      source_name:
        this.cleanText(
          dto.source_name !== undefined
            ? dto.source_name
            : current?.source_name,
        ) || "Source API capteurs",
      provider_name:
        this.cleanText(
          dto.provider_name !== undefined
            ? dto.provider_name
            : current?.provider_name,
        ) || "Fournisseur IoT",
      base_url: baseUrl,
      farm_external_id:
        this.cleanText(
          dto.farm_external_id !== undefined
            ? dto.farm_external_id
            : current?.farm_external_id,
        ) || null,
      farm_param_name:
        this.cleanText(
          dto.farm_param_name !== undefined
            ? dto.farm_param_name
            : current?.farm_param_name,
        ) || "farm_id",
      auth_type: this.normalizeAuthType(
        this.cleanText(
          dto.auth_type !== undefined ? dto.auth_type : current?.auth_type,
        ),
      ),
      auth_header_name:
        this.cleanText(
          dto.auth_header_name !== undefined
            ? dto.auth_header_name
            : current?.auth_header_name,
        ) || "x-api-key",
      latest_endpoint: this.normalizeEndpoint(
        dto.latest_endpoint !== undefined
          ? dto.latest_endpoint
          : current?.latest_endpoint,
        "/latest",
      ),
      sensors_endpoint: this.normalizeEndpoint(
        dto.sensors_endpoint !== undefined
          ? dto.sensors_endpoint
          : current?.sensors_endpoint,
        "/sensors",
      ),
      readings_endpoint: this.normalizeEndpoint(
        dto.readings_endpoint !== undefined
          ? dto.readings_endpoint
          : current?.readings_endpoint,
        "/readings",
      ),
      reading_values_endpoint: this.normalizeEndpoint(
        dto.reading_values_endpoint !== undefined
          ? dto.reading_values_endpoint
          : current?.reading_values_endpoint,
        "/reading-values",
      ),
      parameter_names: this.normalizeParameters(
        dto.parameter_names !== undefined
          ? dto.parameter_names
          : current?.parameter_names,
      ),
      is_active:
        dto.is_active !== undefined && dto.is_active !== null
          ? Boolean(dto.is_active)
          : current?.is_active !== undefined
            ? Boolean(current.is_active)
            : true,
    };
  }

  private async requireRaw(id: number) {
    await this.ensureSchema();
    const rows = await this.dataSource.query(
      `SELECT * FROM sensor_api_source WHERE id = $1 LIMIT 1`,
      [id],
    );
    if (!rows.length) throw new NotFoundException("Source API introuvable");
    return rows[0];
  }

  private sanitize(row: any) {
    if (!row) return row;
    return {
      id: row.id,
      user_id: row.user_id,
      exploitation_id: row.exploitation_id,
      source_name: row.source_name,
      provider_name: row.provider_name,
      base_url: row.base_url,
      farm_external_id: row.farm_external_id,
      farm_param_name: row.farm_param_name,
      auth_type: row.auth_type,
      auth_header_name: row.auth_header_name,
      has_api_key: Boolean(row.api_key_encrypted),
      api_key_masked: row.api_key_encrypted ? "********" : null,
      latest_endpoint: row.latest_endpoint,
      sensors_endpoint: row.sensors_endpoint,
      readings_endpoint: row.readings_endpoint,
      reading_values_endpoint: row.reading_values_endpoint,
      parameter_names: row.parameter_names ?? [],
      is_active: row.is_active,
      last_test_status: row.last_test_status,
      last_test_message: row.last_test_message,
      last_test_at: row.last_test_at,
      created_at: row.created_at,
      updated_at: row.updated_at,
    };
  }

  private async ensureExploitationExists(id: number) {
    const rows = await this.dataSource.query(
      `SELECT id_exploitation FROM exploitation WHERE id_exploitation = $1`,
      [id],
    );
    if (!rows.length) throw new NotFoundException("Exploitation introuvable");
  }

  private async ensureUserExists(id: number) {
    const rows = await this.dataSource.query(
      `SELECT id_exploitant FROM exploitant WHERE id_exploitant = $1`,
      [id],
    );
    if (!rows.length) throw new NotFoundException("Utilisateur introuvable");
  }

  private async updateTestStatus(id: number, status: string, message: string) {
    await this.dataSource.query(
      `UPDATE sensor_api_source
       SET last_test_status = $1,
           last_test_message = $2,
           last_test_at = CURRENT_TIMESTAMP,
           updated_at = CURRENT_TIMESTAMP
       WHERE id = $3`,
      [status, message, id],
    );
  }

  private validateForRemote(
    input: SourceInput,
    apiKey: string,
  ): TestConnectionResult | null {
    if (!input.base_url || !this.isHttpUrl(input.base_url)) {
      return this.testFailure("INVALID_URL", "URL de base incorrecte", {});
    }
    if (!apiKey) {
      return this.testFailure("MISSING_API_KEY", "Cle API absente", {});
    }
    return null;
  }

  private testSuccess(message: string, checks: any): TestConnectionResult {
    return {
      success: true,
      status: "SUCCESS",
      message,
      checks,
    };
  }

  private testFailure(
    status: string,
    message: string,
    checks: any,
  ): TestConnectionResult {
    return {
      success: false,
      status,
      message,
      checks,
    };
  }

  private classifyExternalError(error: unknown) {
    if (!axios.isAxiosError(error)) {
      return {
        status: "API_UNAVAILABLE",
        message: error instanceof Error ? error.message : "API indisponible",
      };
    }
    if (error.code === "ECONNABORTED") {
      return {
        status: "TIMEOUT",
        message: "Délai d'attente dépassé",
      };
    }
    const statusCode = error.response?.status;
    if (statusCode === 401 || statusCode === 403) {
      return {
        status: "INVALID_API_KEY",
        message: "Clé API invalide ou authentification refusée",
      };
    }
    if (statusCode === 404) {
      return {
        status: "ENDPOINT_UNAVAILABLE",
        message: "Endpoint inaccessible",
      };
    }
    if (statusCode && statusCode >= 400) {
      return {
        status: "API_UNAVAILABLE",
        message: `API indisponible ou requête refusée (HTTP ${statusCode})`,
      };
    }
    return {
      status: "NETWORK_ERROR",
      message: "Probleme reseau lors de l'appel API",
    };
  }

  private extractRows(payload: any): any[] | null {
    if (Array.isArray(payload)) return payload;
    if (!payload || typeof payload !== "object") return null;
    if (Array.isArray(payload.data)) return payload.data;
    if (Array.isArray(payload.results)) return payload.results;
    if (Array.isArray(payload.items)) return payload.items;
    if (Array.isArray(payload.sensors)) return payload.sensors;
    if (Array.isArray(payload.readings)) return payload.readings;
    return null;
  }

  private buildEndpointUrl(baseUrl: string, endpoint: string) {
    const cleanBase = baseUrl.replace(/\/+$/, "");
    const cleanEndpoint = this.normalizeEndpoint(endpoint, "");
    return new URL(`${cleanBase}${cleanEndpoint}`);
  }

  private encryptSecret(value: string) {
    const iv = randomBytes(12);
    const cipher = createCipheriv("aes-256-gcm", this.encryptionKey(), iv);
    const encrypted = Buffer.concat([
      cipher.update(value, "utf8"),
      cipher.final(),
    ]);
    const tag = cipher.getAuthTag();
    return [
      iv.toString("base64"),
      tag.toString("base64"),
      encrypted.toString("base64"),
    ].join(":");
  }

  private decryptSecret(value: string) {
    const [ivText, tagText, encryptedText] = `${value ?? ""}`.split(":");
    if (!ivText || !tagText || !encryptedText) {
      throw new Error("Cle API enregistree illisible");
    }
    const decipher = createDecipheriv(
      "aes-256-gcm",
      this.encryptionKey(),
      Buffer.from(ivText, "base64"),
    );
    decipher.setAuthTag(Buffer.from(tagText, "base64"));
    return Buffer.concat([
      decipher.update(Buffer.from(encryptedText, "base64")),
      decipher.final(),
    ]).toString("utf8");
  }

  private encryptionKey() {
    return createHash("sha256").update(this.encryptionSecret).digest();
  }

  private cleanText(value: any) {
    return `${value ?? ""}`.trim();
  }

  private optionalNumber(value: any) {
    const parsed = Number(value);
    return Number.isFinite(parsed) && parsed > 0 ? parsed : null;
  }

  private normalizeBaseUrl(value: any) {
    return this.cleanText(value).replace(/\/+$/, "");
  }

  private normalizeEndpoint(value: any, fallback: string) {
    const text = this.cleanText(value) || fallback;
    if (!text) return "";
    return text.startsWith("/") ? text : `/${text}`;
  }

  private normalizeAuthType(value: string): SensorApiAuthType {
    if (value === "api_key_query" || value === "bearer") return value;
    return "api_key_header";
  }

  private normalizeParameters(value: any) {
    const fallback = [
      "farm_id",
      "sensor_id",
      "reading_id",
      "date_start",
      "date_end",
    ];
    const list = Array.isArray(value)
      ? value
      : typeof value === "string"
        ? value.split(",")
        : fallback;
    const clean = list.map((item) => this.cleanText(item)).filter(Boolean);
    return clean.length ? clean : fallback;
  }

  private isHttpUrl(value: string) {
    try {
      const url = new URL(value);
      return url.protocol === "http:" || url.protocol === "https:";
    } catch {
      return false;
    }
  }

  private asArray(value: any) {
    return Array.isArray(value) ? value : [];
  }

  private objectValue(value: any) {
    return value && typeof value === "object" && !Array.isArray(value)
      ? value
      : null;
  }

  private num(value: any) {
    const parsed = Number(value);
    return Number.isFinite(parsed) ? parsed : null;
  }
}
