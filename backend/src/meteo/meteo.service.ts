import { Injectable, Logger } from "@nestjs/common";
import { Cron } from "@nestjs/schedule";
import axios from "axios";
import { DataSource } from "typeorm";

type WeatherAlertSeverity = "info" | "warning" | "danger";

interface AgriWeatherAlert {
  id: string;
  source: "openweather" | "agrisense";
  type: string;
  severite: WeatherAlertSeverity;
  titre: string;
  description: string;
  conseil_agricole: string;
  debut: string | null;
  fin: string | null;
  tags: string[];
}

@Injectable()
export class MeteoService {
  private readonly logger = new Logger(MeteoService.name);
  private readonly locationNameCache = new Map<string, string | null>();

  constructor(private readonly dataSource: DataSource) {}

  async importForExploitation(idExploitation: number) {
    const exploitations = await this.dataSource.query(
      `SELECT * FROM exploitation WHERE id_exploitation = $1`,
      [idExploitation],
    );

    if (!exploitations.length) {
      return { message: "Exploitation introuvable" };
    }

    const exploitation = exploitations[0];
    if (exploitation.latitude === null || exploitation.longitude === null) {
      return {
        message: "Latitude et longitude manquantes pour cette exploitation",
      };
    }

    const latitude = Number(exploitation.latitude);
    const longitude = Number(exploitation.longitude);
    const url =
      `https://api.open-meteo.com/v1/forecast?latitude=${latitude}&longitude=${longitude}` +
      "&current=temperature_2m,relative_humidity_2m,precipitation,rain,wind_speed_10m,wind_direction_10m,weather_code,surface_pressure,is_day" +
      "&hourly=temperature_2m,relative_humidity_2m,precipitation_probability,precipitation,rain,wind_speed_10m,wind_gusts_10m,weather_code,surface_pressure,is_day" +
      "&timezone=auto&forecast_days=7";

    const response = await axios.get(url);
    const current = response.data.current ?? {};
    const result = await this.dataSource.query(
      `INSERT INTO meteo (
        id_exploitation,
        latitude,
        longitude,
        date_mesure,
        temperature,
        humidite,
        precipitation,
        pluie,
        vitesse_vent,
        direction_vent,
        code_meteo,
        source,
        payload
      ) VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10, $11, $12, $13)
      RETURNING *`,
      [
        idExploitation,
        latitude,
        longitude,
        current.time ? new Date(current.time) : new Date(),
        current.temperature_2m ?? null,
        current.relative_humidity_2m ?? null,
        current.precipitation ?? null,
        current.rain ?? null,
        current.wind_speed_10m ?? null,
        current.wind_direction_10m ?? null,
        current.weather_code ?? null,
        "Open-Meteo",
        current,
      ],
    );

    await this.saveHourlyForecasts(
      idExploitation,
      latitude,
      longitude,
      response.data,
    );

    return {
      meteo: await this.withLocationName(result[0]),
      source_payload: current,
      message: "Météo importée depuis Open-Meteo",
    };
  }

  private async saveHourlyForecasts(
    idExploitation: number,
    latitude: number,
    longitude: number,
    payload: any,
  ) {
    const hourly = payload.hourly ?? {};
    const times: string[] = hourly.time ?? [];

    // Une heure presente deux fois (changement d'heure) ferait echouer l'envoi.
    const forecasts = new Map<string, Record<string, unknown>>();
    times.forEach((time, index) => {
      const valueOf = (field: string) => hourly[field]?.[index] ?? null;
      forecasts.set(time, {
        time,
        temperature_2m: valueOf("temperature_2m"),
        relative_humidity_2m: valueOf("relative_humidity_2m"),
        precipitation_probability: valueOf("precipitation_probability"),
        precipitation: valueOf("precipitation"),
        rain: valueOf("rain"),
        wind_speed_10m: valueOf("wind_speed_10m"),
        wind_gusts_10m: valueOf("wind_gusts_10m"),
        weather_code: valueOf("weather_code"),
        surface_pressure: valueOf("surface_pressure"),
        is_day: valueOf("is_day"),
      });
    });
    if (forecasts.size === 0) return;

    // Un seul envoi : une requete par heure prenait 18 s avec la base cloud.
    await this.dataSource.query(
      `INSERT INTO meteo_prevision (
        id_exploitation,
        latitude,
        longitude,
        date_prevision,
        temperature,
        humidite,
        probabilite_precipitation,
        precipitation,
        pluie,
        vitesse_vent,
        rafales_vent,
        code_meteo,
        source,
        payload
      )
      SELECT
        $1::int,
        $2::numeric,
        $3::numeric,
        (heure->>'time')::timestamp,
        (heure->>'temperature_2m')::numeric,
        (heure->>'relative_humidity_2m')::numeric,
        (heure->>'precipitation_probability')::numeric,
        (heure->>'precipitation')::numeric,
        (heure->>'rain')::numeric,
        (heure->>'wind_speed_10m')::numeric,
        (heure->>'wind_gusts_10m')::numeric,
        (heure->>'weather_code')::int,
        'Open-Meteo',
        heure
      FROM jsonb_array_elements($4::jsonb) AS heure
      ON CONFLICT (id_exploitation, date_prevision)
      DO UPDATE SET
        temperature = EXCLUDED.temperature,
        humidite = EXCLUDED.humidite,
        probabilite_precipitation = EXCLUDED.probabilite_precipitation,
        precipitation = EXCLUDED.precipitation,
        pluie = EXCLUDED.pluie,
        vitesse_vent = EXCLUDED.vitesse_vent,
        rafales_vent = EXCLUDED.rafales_vent,
        code_meteo = EXCLUDED.code_meteo,
        source = EXCLUDED.source,
        payload = EXCLUDED.payload,
        created_at = CURRENT_TIMESTAMP`,
      [
        idExploitation,
        latitude,
        longitude,
        JSON.stringify([...forecasts.values()]),
      ],
    );
  }

  async historique(idExploitation: number) {
    return this.dataSource.query(
      `SELECT *
       FROM meteo
       WHERE id_exploitation = $1
       ORDER BY created_at DESC, date_mesure DESC NULLS LAST`,
      [idExploitation],
    );
  }

  async latest(idExploitation: number) {
    const row = await this.findLatestForExploitation(idExploitation);
    const { est_perimee: isStale, ...snapshot } = row ?? {};
    const latest = row ? snapshot : null;
    if (latest && !isStale) {
      return this.withLocationName(latest);
    }

    let imported: any;
    try {
      imported = await this.importForExploitation(idExploitation);
    } catch (error) {
      this.logger.warn(
        `Actualisation meteo impossible pour exploitation ${idExploitation}: ${
          error instanceof Error ? error.message : error
        }`,
      );
      if (latest) return this.withLocationName(latest);
      throw error;
    }

    if (imported.meteo) return imported.meteo;
    if (latest) return this.withLocationName(latest);

    return (
      imported ?? {
        message: "Aucune donnée météo trouvée pour cette exploitation",
      }
    );
  }

  // created_at n'a pas de fuseau horaire : seule l'horloge de la base, qui l'a
  // rempli, donne un age exact. Node le lirait comme une heure locale.
  private async findLatestForExploitation(idExploitation: number) {
    const result = await this.dataSource.query(
      `SELECT *,
              COALESCE(
                created_at < LOCALTIMESTAMP - INTERVAL '55 minutes',
                TRUE
              ) AS est_perimee
       FROM meteo
       WHERE id_exploitation = $1
       ORDER BY created_at DESC, date_mesure DESC NULLS LAST
       LIMIT 1`,
      [idExploitation],
    );

    return result[0] ?? null;
  }

  private async withLocationName(row: any) {
    if (!row) return row;

    const latitude = Number(row.latitude);
    const longitude = Number(row.longitude);
    if (!Number.isFinite(latitude) || !Number.isFinite(longitude)) {
      return row;
    }

    const locationName = await this.resolveLocationName(latitude, longitude);
    return {
      ...row,
      nom_lieu: locationName,
      location_name: locationName,
    };
  }

  private async resolveLocationName(latitude: number, longitude: number) {
    const cacheKey = `${latitude.toFixed(4)},${longitude.toFixed(4)}`;
    if (this.locationNameCache.has(cacheKey)) {
      return this.locationNameCache.get(cacheKey) ?? null;
    }

    const bigDataCloudName = await this.resolveLocationNameFromBigDataCloud(
      latitude,
      longitude,
      cacheKey,
    );
    if (bigDataCloudName) {
      this.locationNameCache.set(cacheKey, bigDataCloudName);
      return bigDataCloudName;
    }

    const nominatimName = await this.resolveLocationNameFromNominatim(
      latitude,
      longitude,
      cacheKey,
    );
    if (nominatimName) {
      this.locationNameCache.set(cacheKey, nominatimName);
      return nominatimName;
    }

    const gpsFallback = `Position GPS ${latitude.toFixed(4)}, ${longitude.toFixed(4)}`;
    this.locationNameCache.set(cacheKey, gpsFallback);
    return gpsFallback;
  }

  private async resolveLocationNameFromBigDataCloud(
    latitude: number,
    longitude: number,
    cacheKey: string,
  ) {
    try {
      const response = await axios.get(
        "https://api.bigdatacloud.net/data/reverse-geocode-client",
        {
          params: {
            latitude,
            longitude,
            localityLanguage: "fr",
          },
          timeout: 5000,
        },
      );
      return this.extractBigDataCloudLocationName(response.data);
    } catch (error) {
      this.logger.warn(
        `Nom de lieu BigDataCloud indisponible pour ${cacheKey}: ${
          error instanceof Error ? error.message : error
        }`,
      );
      return null;
    }
  }

  private async resolveLocationNameFromNominatim(
    latitude: number,
    longitude: number,
    cacheKey: string,
  ) {
    try {
      const response = await axios.get(
        "https://nominatim.openstreetmap.org/reverse",
        {
          params: {
            format: "jsonv2",
            lat: latitude,
            lon: longitude,
            zoom: 12,
            addressdetails: 1,
            "accept-language": "fr",
          },
          timeout: 5000,
          headers: {
            "User-Agent": "FilahaPilot-PFE/1.0",
            "Accept-Language": "fr",
          },
        },
      );
      return this.extractNominatimLocationName(response.data);
    } catch (error) {
      this.logger.warn(
        `Nom de lieu Nominatim indisponible pour ${cacheKey}: ${
          error instanceof Error ? error.message : error
        }`,
      );
      return null;
    }
  }

  private extractBigDataCloudLocationName(payload: any): string | null {
    const primary = this.cleanLocationPart(
      payload?.locality ?? payload?.city ?? payload?.localityInfo?.city,
    );
    const secondary = this.cleanLocationPart(payload?.principalSubdivision);
    const parts = [primary, secondary].filter(
      (part, index, all): part is string =>
        Boolean(part) && all.indexOf(part) === index,
    );

    if (parts.length > 0) {
      return parts.join(", ");
    }

    const administrative = Array.isArray(payload?.localityInfo?.administrative)
      ? payload.localityInfo.administrative
      : [];
    const names = administrative
      .map((item: any) => this.cleanLocationPart(item?.name))
      .filter((part: string | null, index: number, all: (string | null)[]) => {
        if (!part) return false;
        return all.indexOf(part) === index;
      })
      .slice(-2);

    return names.length > 0 ? names.join(", ") : null;
  }

  private extractNominatimLocationName(payload: any): string | null {
    const address = payload?.address ?? {};
    const primary =
      address.village ??
      address.town ??
      address.city ??
      address.municipality ??
      address.hamlet ??
      address.suburb ??
      address.county;
    const secondary = address.state ?? address.region ?? address.county;
    const parts = [primary, secondary]
      .map((part) => (typeof part === "string" ? part.trim() : ""))
      .filter((part, index, all) => part && all.indexOf(part) === index);

    if (parts.length > 0) {
      return parts.join(", ");
    }

    const displayName =
      typeof payload?.display_name === "string" ? payload.display_name : "";
    if (!displayName.trim()) return null;
    return displayName
      .split(",")
      .map((part) => part.trim())
      .filter(Boolean)
      .slice(0, 3)
      .join(", ");
  }

  private cleanLocationPart(value: unknown): string | null {
    if (typeof value !== "string") return null;
    const cleaned = value
      .replace(/\s+/g, " ")
      .replace(/\s*\(le\)\s*/gi, "")
      .trim();
    const genericParts = new Set([
      "afrique",
      "maghreb",
      "maroc",
      "maroc sauf sahara occidental",
      "provinces du nord",
      "europe",
      "europe de l'ouest",
      "union europeenne",
      "union européenne",
      "france",
      "france métropolitaine",
      "france metropolitaine",
      "ocean atlantique",
      "océan atlantique",
    ]);
    if (genericParts.has(cleaned.toLowerCase())) return null;
    return cleaned || null;
  }

  async previsions(idExploitation: number) {
    return this.dataSource.query(
      `SELECT *
       FROM meteo_prevision
       WHERE id_exploitation = $1
       ORDER BY date_prevision ASC`,
      [idExploitation],
    );
  }

  async alertes(idExploitation: number): Promise<any> {
    const location = await this.findExploitationLocation(idExploitation);
    if (!location) {
      return {
        id_exploitation: idExploitation,
        alerts: [],
        alertes: [],
        message:
          "Latitude et longitude manquantes pour cette exploitation. Impossible de calculer les alertes météo.",
      };
    }

    const locationName = await this.resolveLocationName(
      location.latitude,
      location.longitude,
    );
    const [openWeatherAlerts, filahaPilotAlerts] = await Promise.all([
      this.fetchOpenWeatherAlerts(location.latitude, location.longitude),
      this.buildAgronomicWeatherAlerts(idExploitation),
    ]);

    const alerts = [...openWeatherAlerts, ...filahaPilotAlerts].sort((a, b) => {
      const severityOrder: Record<WeatherAlertSeverity, number> = {
        danger: 0,
        warning: 1,
        info: 2,
      };
      return severityOrder[a.severite] - severityOrder[b.severite];
    });

    return {
      id_exploitation: idExploitation,
      latitude: location.latitude,
      longitude: location.longitude,
      nom_lieu: locationName,
      location_name: locationName,
      source_openweather_configuree: Boolean(this.openWeatherApiKey()),
      source_openweather:
        openWeatherAlerts.length > 0 ? "One Call API 3.0" : null,
      generated_at: new Date().toISOString(),
      alerts,
      alertes: alerts,
    };
  }

  private async findExploitationLocation(idExploitation: number) {
    const rows = await this.dataSource.query(
      `SELECT latitude, longitude
       FROM exploitation
       WHERE id_exploitation = $1`,
      [idExploitation],
    );
    const row = rows[0];
    const latitude = Number(row?.latitude);
    const longitude = Number(row?.longitude);
    if (!Number.isFinite(latitude) || !Number.isFinite(longitude)) {
      return null;
    }
    return { latitude, longitude };
  }

  private openWeatherApiKey() {
    return (
      process.env.OPENWEATHER_API_KEY ??
      process.env.OPENWEATHERMAP_API_KEY ??
      ""
    ).trim();
  }

  private async fetchOpenWeatherAlerts(
    latitude: number,
    longitude: number,
  ): Promise<AgriWeatherAlert[]> {
    const apiKey = this.openWeatherApiKey();
    if (!apiKey) return [];

    try {
      const response = await axios.get(
        "https://api.openweathermap.org/data/3.0/onecall",
        {
          params: {
            lat: latitude,
            lon: longitude,
            exclude: "current,minutely,hourly,daily",
            units: "metric",
            lang: "fr",
            appid: apiKey,
          },
          timeout: 8000,
        },
      );

      const alerts = Array.isArray(response.data?.alerts)
        ? response.data.alerts
        : [];
      return alerts.map((alert: any, index: number) =>
        this.mapOpenWeatherAlert(alert, index),
      );
    } catch (error) {
      this.logger.warn(
        `Alertes OpenWeather indisponibles: ${
          error instanceof Error ? error.message : error
        }`,
      );
      return [];
    }
  }

  private mapOpenWeatherAlert(alert: any, index: number): AgriWeatherAlert {
    const event = this.cleanAlertText(alert?.event) ?? "Alerte météo";
    const description =
      this.cleanAlertText(alert?.description) ??
      "Une alerte météorologique officielle est active sur la zone.";
    const tags = Array.isArray(alert?.tags)
      ? alert.tags.map((tag: unknown) => `${tag}`).filter(Boolean)
      : [];

    return {
      id: `openweather-${alert?.start ?? "unknown"}-${index}`,
      source: "openweather",
      type: "alerte_officielle",
      severite: this.openWeatherSeverity(event, tags),
      titre: event,
      description,
      conseil_agricole:
        "Vérifiez les opérations prévues au champ et adaptez les travaux sensibles comme les traitements, l'irrigation ou la récolte.",
      debut: this.unixDateToIso(alert?.start),
      fin: this.unixDateToIso(alert?.end),
      tags,
    };
  }

  private openWeatherSeverity(
    event: string,
    tags: string[],
  ): WeatherAlertSeverity {
    const haystack = `${event} ${tags.join(" ")}`.toLowerCase();
    if (
      /(warning|danger|orage|storm|thunder|flood|inondation|heat|canicule|gel|snow|neige|hail|grêle)/i.test(
        haystack,
      )
    ) {
      return "danger";
    }
    if (
      /(watch|advisory|avis|wind|vent|rain|pluie|fog|brouillard)/i.test(
        haystack,
      )
    ) {
      return "warning";
    }
    return "info";
  }

  private async buildAgronomicWeatherAlerts(
    idExploitation: number,
  ): Promise<AgriWeatherAlert[]> {
    const latest = await this.findLatestForExploitation(idExploitation);
    // Les previsions sont a l'heure locale, alors que NOW() suit la base (UTC).
    const forecasts = await this.dataSource.query(
      `SELECT *
       FROM meteo_prevision
       WHERE id_exploitation = $1
         AND date_prevision >= $2::timestamp - INTERVAL '1 hour'
         AND date_prevision <= $2::timestamp + INTERVAL '24 hours'
       ORDER BY date_prevision ASC`,
      [idExploitation, new Date()],
    );

    const temperatures = this.numericSeries(forecasts, "temperature");
    if (Number.isFinite(Number(latest?.temperature))) {
      temperatures.push(Number(latest.temperature));
    }

    const precipitations = this.numericSeries(forecasts, "precipitation");
    if (Number.isFinite(Number(latest?.precipitation))) {
      precipitations.push(Number(latest.precipitation));
    }

    const probabilities = this.numericSeries(
      forecasts,
      "probabilite_precipitation",
    );
    const winds = this.numericSeries(forecasts, "vitesse_vent");
    if (Number.isFinite(Number(latest?.vitesse_vent))) {
      winds.push(Number(latest.vitesse_vent));
    }
    const gusts = this.numericSeries(forecasts, "rafales_vent");
    const humidities = this.numericSeries(forecasts, "humidite");
    if (Number.isFinite(Number(latest?.humidite))) {
      humidities.push(Number(latest.humidite));
    }

    const alerts: AgriWeatherAlert[] = [];
    const now = new Date().toISOString();

    const maxWind = this.maxOf([...winds, ...gusts]);
    if (maxWind !== null && maxWind >= 20) {
      alerts.push({
        id: "agrisense-wind",
        source: "agrisense",
        type: "vent",
        severite: maxWind >= 35 ? "danger" : "warning",
        titre: maxWind >= 35 ? "Vent fort" : "Vent défavorable aux traitements",
        description: `Vent maximal prévu ou mesuré: ${this.round(maxWind)} km/h.`,
        conseil_agricole:
          "Évitez les traitements phytosanitaires et sécurisez les serres, filets, paillages et jeunes plants exposés.",
        debut: now,
        fin: null,
        tags: ["vent", "traitement"],
      });
    }

    const rainTotal = precipitations.reduce((sum, value) => sum + value, 0);
    const maxRainProbability = this.maxOf(probabilities);
    if (rainTotal >= 2 || (maxRainProbability ?? 0) >= 60) {
      alerts.push({
        id: "agrisense-rain",
        source: "agrisense",
        type: "pluie",
        severite:
          rainTotal >= 12 || (maxRainProbability ?? 0) >= 80
            ? "danger"
            : "warning",
        titre: "Pluie probable",
        description:
          maxRainProbability === null
            ? `Cumul de pluie prévu sur 24 h: ${this.round(rainTotal)} mm.`
            : `Probabilité maximale: ${this.round(maxRainProbability)} %, cumul prévu: ${this.round(rainTotal)} mm.`,
        conseil_agricole:
          "Reportez les traitements sensibles au lessivage et ajustez l'irrigation si la parcelle doit recevoir de la pluie.",
        debut: now,
        fin: null,
        tags: ["pluie", "irrigation", "traitement"],
      });
    }

    const maxTemperature = this.maxOf(temperatures);
    if (maxTemperature !== null && maxTemperature >= 34) {
      alerts.push({
        id: "agrisense-heat",
        source: "agrisense",
        type: "chaleur",
        severite: maxTemperature >= 38 ? "danger" : "warning",
        titre: "Risque de stress thermique",
        description: `Température maximale prévue ou mesurée: ${this.round(maxTemperature)} °C.`,
        conseil_agricole:
          "Surveillez le stress hydrique, privilégiez les interventions aux heures fraîches et vérifiez l'humidité du sol.",
        debut: now,
        fin: null,
        tags: ["chaleur", "stress_hydrique"],
      });
    }

    const minTemperature = this.minOf(temperatures);
    if (minTemperature !== null && minTemperature <= 5) {
      alerts.push({
        id: "agrisense-cold",
        source: "agrisense",
        type: "froid",
        severite: minTemperature <= 2 ? "danger" : "warning",
        titre: minTemperature <= 2 ? "Risque de gel" : "Température basse",
        description: `Température minimale prévue ou mesurée: ${this.round(minTemperature)} °C.`,
        conseil_agricole:
          "Protégez les cultures sensibles et évitez les interventions qui fragilisent les plants avant un épisode froid.",
        debut: now,
        fin: null,
        tags: ["froid", "gel"],
      });
    }

    const maxHumidity = this.maxOf(humidities);
    if (
      maxHumidity !== null &&
      maxHumidity >= 85 &&
      ((maxRainProbability ?? 0) >= 50 || rainTotal > 0)
    ) {
      alerts.push({
        id: "agrisense-disease-pressure",
        source: "agrisense",
        type: "pression_sanitaire",
        severite: "warning",
        titre: "Conditions favorables aux maladies",
        description: `Humidité maximale prévue ou mesurée: ${this.round(maxHumidity)} %.`,
        conseil_agricole:
          "Renforcez la surveillance sanitaire, surtout sur les cultures sensibles aux maladies foliaires.",
        debut: now,
        fin: null,
        tags: ["humidite", "surveillance_sanitaire"],
      });
    }

    return alerts;
  }

  private numericSeries(rows: any[], field: string) {
    return rows
      .map((row) => Number(row?.[field]))
      .filter((value) => Number.isFinite(value));
  }

  private maxOf(values: number[]) {
    if (values.length === 0) return null;
    return Math.max(...values);
  }

  private minOf(values: number[]) {
    if (values.length === 0) return null;
    return Math.min(...values);
  }

  private round(value: number) {
    return Math.round(value * 10) / 10;
  }

  private unixDateToIso(value: unknown) {
    const timestamp = Number(value);
    if (!Number.isFinite(timestamp) || timestamp <= 0) return null;
    return new Date(timestamp * 1000).toISOString();
  }

  private cleanAlertText(value: unknown) {
    if (typeof value !== "string") return null;
    const cleaned = value.replace(/\s+/g, " ").trim();
    return cleaned || null;
  }

  @Cron("0 * * * *")
  async importMeteoCron() {
    const exploitations = await this.dataSource.query(
      `SELECT id_exploitation
       FROM exploitation
       WHERE latitude IS NOT NULL
         AND longitude IS NOT NULL
       ORDER BY id_exploitation ASC`,
    );

    let importedCount = 0;
    try {
      for (const exploitation of exploitations) {
        try {
          await this.importForExploitation(
            Number(exploitation.id_exploitation),
          );
          importedCount += 1;
        } catch (error) {
          this.logger.warn(
            `Import meteo impossible pour exploitation ${exploitation.id_exploitation}: ${
              error instanceof Error ? error.message : error
            }`,
          );
        }
      }
      this.logger.log(
        `Import meteo automatique termine: ${importedCount}/${exploitations.length} exploitations`,
      );
    } catch (error) {
      this.logger.warn(
        `Import meteo automatique impossible: ${
          error instanceof Error ? error.message : error
        }`,
      );
    }
  }
}
